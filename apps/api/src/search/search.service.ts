import { Injectable, UnauthorizedException } from '@nestjs/common';
import { NetworkService } from '../network/network.service.js';
import type {
  PlaceDetailDto,
  PostResponseDto,
} from '../posts/dto/post-response.dto.js';
import { PlacesService } from '../posts/places.service.js';
import { PostsService } from '../posts/posts.service.js';
import type { UserSummaryDto } from '../users/dto/user-summary.dto.js';
import { UsersService } from '../users/users.service.js';
import type {
  SearchGroupDto,
  SearchQueryDto,
  SearchResponseDto,
} from './dto/search.dto.js';
import {
  filterValue,
  SearchEngineError,
  type SearchIndexName,
  SearchIndexService,
} from './search-index.service.js';
import { searchError } from './search.errors.js';

/** How many results of each kind the overview shows. */
export const OVERVIEW_LIMITS: Record<SearchIndexName, number> = {
  people: 3,
  places: 3,
  posts: 6,
};
export const SEARCH_PAGE_SIZE = 20;

/**
 * A filter names every connection, so only this many are considered; the
 * `network` posts of further connections are not found.
 */
export const SEARCH_CONNECTION_LIMIT = 1000;

/** Meilisearch does not page past this by default. */
const MAX_OFFSET = 1000;

interface Scope {
  viewerId: string;
  districtId: number;
  hidden: string[];
  connected: string[];
}

/**
 * Search within the viewer's district. Meilisearch says which ids match;
 * every result is then read from the database, where visibility is
 * checked again, so a stale index never shows what the viewer may not see.
 */
@Injectable()
export class SearchService {
  constructor(
    private readonly index: SearchIndexService,
    private readonly users: UsersService,
    private readonly network: NetworkService,
    private readonly places: PlacesService,
    private readonly posts: PostsService,
  ) {}

  async search(
    viewerId: string,
    query: SearchQueryDto,
  ): Promise<SearchResponseDto> {
    const viewer = await this.users.findById(viewerId);
    if (!viewer) {
      throw new UnauthorizedException();
    }
    if (viewer.districtId === null) {
      throw searchError(409, 'district_required', 'Your district is not known');
    }
    const offset = query.cursor === undefined ? 0 : Number(query.cursor);
    if (query.type === 'all' ? offset !== 0 : offset >= MAX_OFFSET) {
      throw searchError(400, 'search_input_invalid', 'The cursor is not valid');
    }
    const scope: Scope = {
      viewerId,
      districtId: viewer.districtId,
      hidden: await this.network.hiddenIds(viewerId),
      connected: (await this.network.connectedIds(viewerId)).slice(
        0,
        SEARCH_CONNECTION_LIMIT,
      ),
    };
    const wants = (type: SearchIndexName) =>
      query.type === 'all' || query.type === type;
    const limit = (type: SearchIndexName) =>
      query.type === 'all' ? OVERVIEW_LIMITS[type] : SEARCH_PAGE_SIZE;

    try {
      const [people, places, posts] = await Promise.all([
        wants('people')
          ? this.people(scope, query.q, limit('people'), offset)
          : null,
        wants('places')
          ? this.placesIn(scope, query.q, limit('places'), offset)
          : null,
        wants('posts')
          ? this.postsFor(scope, query.q, limit('posts'), offset)
          : null,
      ]);
      return { people, places, posts };
    } catch (error) {
      if (error instanceof SearchEngineError) {
        throw searchError(
          503,
          'search_unavailable',
          'Search is not available right now',
        );
      }
      throw error;
    }
  }

  private async people(
    scope: Scope,
    q: string,
    limit: number,
    offset: number,
  ): Promise<SearchGroupDto<UserSummaryDto>> {
    const filter = [
      `districtId = ${scope.districtId}`,
      // Nobody searches for themselves.
      `id NOT IN [${[scope.viewerId, ...scope.hidden].map(filterValue).join(', ')}]`,
    ].join(' AND ');
    const hits = await this.index.search('people', {
      q,
      filter,
      limit,
      offset,
    });
    const summaries = await this.users.summaries(hits.ids);
    const hidden = new Set(scope.hidden);
    return group(
      hits.ids.flatMap((id) =>
        hidden.has(id) ? [] : (summaries.get(id) ?? []),
      ),
      hits,
      limit,
      offset,
    );
  }

  private async placesIn(
    scope: Scope,
    q: string,
    limit: number,
    offset: number,
  ): Promise<SearchGroupDto<PlaceDetailDto>> {
    const hits = await this.index.search('places', {
      q,
      filter: `districtId = ${scope.districtId}`,
      limit,
      offset,
    });
    const found = await this.places.findByIds(hits.ids);
    const details = await this.posts.placeDetails(
      hits.ids.flatMap((id) => {
        const place = found.get(id);
        return place && place.districtId === scope.districtId ? [place] : [];
      }),
    );
    return group(details, hits, limit, offset);
  }

  private async postsFor(
    scope: Scope,
    q: string,
    limit: number,
    offset: number,
  ): Promise<SearchGroupDto<PostResponseDto>> {
    const authors = [scope.viewerId, ...scope.connected]
      .map(filterValue)
      .join(', ');
    const clauses = [
      `districtId = ${scope.districtId}`,
      `(visibility = public OR authorId IN [${authors}])`,
    ];
    if (scope.hidden.length > 0) {
      clauses.push(
        `authorId NOT IN [${scope.hidden.map(filterValue).join(', ')}]`,
      );
    }
    const hits = await this.index.search('posts', {
      q,
      filter: clauses.join(' AND '),
      limit,
      offset,
    });
    const visible = await this.posts.findManyVisible(hits.ids, scope.viewerId);
    return group(
      hits.ids.flatMap((id) => {
        const post = visible.get(id);
        return post && post.district.id === scope.districtId ? [post] : [];
      }),
      hits,
      limit,
      offset,
    );
  }
}

function group<T>(
  items: T[],
  hits: { ids: string[]; total: number },
  limit: number,
  offset: number,
): SearchGroupDto<T> {
  const next = offset + limit;
  return {
    items,
    total: hits.total,
    nextCursor:
      hits.ids.length === limit && next < hits.total && next < MAX_OFFSET
        ? String(next)
        : null,
  };
}
