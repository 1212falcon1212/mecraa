import { Injectable, Logger, type OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { EnvironmentVariables } from '../config/env.validation.js';

export type SearchIndexName = 'people' | 'places' | 'posts';

/** An account with a profile, findable in its district. */
export interface PersonDocument {
  id: string;
  username: string;
  displayName: string | null;
  districtId: number;
}

export interface PlaceDocument {
  id: string;
  name: string;
  districtId: number;
}

export interface PostDocument {
  id: string;
  text: string | null;
  placeName: string | null;
  placeId: string | null;
  authorId: string;
  districtId: number;
  visibility: string;
  /** Milliseconds since the epoch. */
  createdAt: number;
}

interface IndexDocuments {
  people: PersonDocument;
  places: PlaceDocument;
  posts: PostDocument;
}

export interface IndexQuery {
  q: string;
  /** A Meilisearch filter expression. */
  filter: string;
  limit: number;
  offset: number;
}

export interface IndexHits {
  ids: string[];
  /** Meilisearch's estimate of how many documents match. */
  total: number;
}

/** Thrown when Meilisearch cannot be reached or refuses a request. */
export class SearchEngineError extends Error {}

const SETTINGS: Record<
  SearchIndexName,
  { searchableAttributes: string[]; filterableAttributes: string[] }
> = {
  people: {
    searchableAttributes: ['username', 'displayName'],
    filterableAttributes: ['id', 'districtId'],
  },
  places: {
    searchableAttributes: ['name'],
    filterableAttributes: ['districtId'],
  },
  posts: {
    searchableAttributes: ['text', 'placeName'],
    filterableAttributes: ['authorId', 'districtId', 'visibility', 'placeId'],
  },
};

const INDEXES = Object.keys(SETTINGS) as SearchIndexName[];
const REQUEST_TIMEOUT_MS = 10_000;
const TASK_POLL_MS = 25;
const TASK_WAIT_MS = 15_000;

/**
 * The Meilisearch indexes behind search. They only say which ids match;
 * what a result shows, and whether the reader may see it, comes from the
 * database.
 *
 * Writes neither delay nor fail the request that caused them: they are
 * sent in the background, a write Meilisearch did not take is logged, and
 * `npm run search:reindex` rebuilds the indexes.
 */
@Injectable()
export class SearchIndexService implements OnModuleInit {
  private readonly logger = new Logger(SearchIndexService.name);
  private readonly host: string;
  private readonly key: string;
  private readonly prefix: string;

  /**
   * The most recent task Meilisearch accepted from this process, per
   * index: it works through each index in order, but not through all of
   * them in one order.
   */
  private readonly lastTasks = new Map<string, number>();

  /** Settles when every change handed over so far has been sent. */
  private writes: Promise<void> = Promise.resolve();

  constructor(config: ConfigService<EnvironmentVariables, true>) {
    this.host = config.get('MEILI_HOST', { infer: true }).replace(/\/+$/, '');
    this.key = config.get('MEILI_MASTER_KEY', { infer: true });
    this.prefix = config.get('MEILI_INDEX_PREFIX', { infer: true });
  }

  async onModuleInit(): Promise<void> {
    try {
      await this.configure();
    } catch (error) {
      // A stopped Meilisearch should not keep the API from starting.
      this.logger.warn(`Could not prepare the indexes: ${String(error)}`);
    }
  }

  /** Creates the indexes if needed and applies their settings. */
  async configure(): Promise<void> {
    for (const index of INDEXES) {
      await this.enqueue('POST', '/indexes', {
        uid: this.uid(index),
        primaryKey: 'id',
      });
      await this.enqueue(
        'PATCH',
        `/indexes/${this.uid(index)}/settings`,
        SETTINGS[index],
      );
    }
  }

  /** Adds or replaces documents, without making the caller wait. */
  upsert<I extends SearchIndexName>(
    index: I,
    documents: IndexDocuments[I][],
  ): void {
    if (documents.length > 0) {
      this.write(index, 'POST', '/documents', documents);
    }
  }

  /** Takes documents out, without making the caller wait. */
  remove(index: SearchIndexName, ids: string[]): void {
    if (ids.length > 0) {
      this.write(index, 'POST', '/documents/delete-batch', ids);
    }
  }

  /** Empties an index. Throws [SearchEngineError] when that fails. */
  async clear(index: SearchIndexName): Promise<void> {
    await this.enqueue('DELETE', `/indexes/${this.uid(index)}/documents`);
  }

  /** Ids of the matching documents, best first. Throws [SearchEngineError]. */
  async search(index: SearchIndexName, query: IndexQuery): Promise<IndexHits> {
    const body = await this.request(
      'POST',
      `/indexes/${this.uid(index)}/search`,
      {
        q: query.q,
        filter: query.filter,
        limit: query.limit,
        offset: query.offset,
        attributesToRetrieve: ['id'],
      },
    );
    const result = body as {
      hits?: { id: string }[];
      estimatedTotalHits?: number;
    };
    const ids = (result.hits ?? []).map((hit) => hit.id);
    return { ids, total: result.estimatedTotalHits ?? ids.length };
  }

  /**
   * Waits until Meilisearch has worked through everything this process
   * sent. Tests and the reindex command use it; requests never wait.
   */
  async flush(): Promise<void> {
    await this.writes;
    const deadline = Date.now() + TASK_WAIT_MS;
    for (const task of this.lastTasks.values()) {
      for (;;) {
        const body = (await this.request('GET', `/tasks/${task}`)) as {
          status?: string;
        };
        if (body.status !== 'enqueued' && body.status !== 'processing') {
          break;
        }
        if (Date.now() > deadline) {
          throw new SearchEngineError('Meilisearch did not finish in time');
        }
        await new Promise((resolve) => setTimeout(resolve, TASK_POLL_MS));
      }
    }
  }

  /**
   * Sends a change after the ones before it, so that they reach
   * Meilisearch in the order they happened.
   */
  private write(
    index: SearchIndexName,
    method: string,
    path: string,
    body: unknown,
  ): void {
    this.writes = this.writes.then(async () => {
      try {
        await this.enqueue(method, `/indexes/${this.uid(index)}${path}`, body);
      } catch (error) {
        this.logger.warn(
          `Could not update the ${index} index: ${String(error)}`,
        );
      }
    });
  }

  private async enqueue(
    method: string,
    path: string,
    body?: unknown,
  ): Promise<void> {
    const task = (await this.request(method, path, body)) as {
      taskUid?: number;
      indexUid?: string;
    };
    if (typeof task.taskUid === 'number') {
      const index = task.indexUid ?? '';
      this.lastTasks.set(
        index,
        Math.max(this.lastTasks.get(index) ?? 0, task.taskUid),
      );
    }
  }

  private async request(
    method: string,
    path: string,
    body?: unknown,
  ): Promise<unknown> {
    let response: Response;
    try {
      response = await fetch(`${this.host}${path}`, {
        method,
        headers: {
          authorization: `Bearer ${this.key}`,
          ...(body === undefined ? {} : { 'content-type': 'application/json' }),
        },
        body: body === undefined ? undefined : JSON.stringify(body),
        signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
      });
    } catch (error) {
      throw new SearchEngineError(
        `Meilisearch is unreachable: ${String(error)}`,
      );
    }
    if (!response.ok) {
      throw new SearchEngineError(
        `Meilisearch answered ${response.status} to ${method} ${path}`,
      );
    }
    return response.json();
  }

  private uid(index: SearchIndexName): string {
    return `${this.prefix}_${index}`;
  }
}

/** A string or id as a quoted Meilisearch filter value. */
export function filterValue(value: string): string {
  return `"${value.replace(/[\\"]/g, '\\$&')}"`;
}
