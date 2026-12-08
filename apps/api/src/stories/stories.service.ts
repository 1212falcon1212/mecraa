import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, In, Repository } from 'typeorm';
import { decodeCursor, encodeCursor } from '../common/cursor.js';
import { isUniqueViolation } from '../common/db-errors.js';
import { DistrictResponseDto } from '../geo/dto/district-response.dto.js';
import { GeoService } from '../geo/geo.service.js';
import { MediaService } from '../media/media.service.js';
import { NetworkService } from '../network/network.service.js';
import { profileError } from '../users/users.errors.js';
import type { Place } from '../posts/entities/place.entity.js';
import { PlacesService } from '../posts/places.service.js';
import { PostsService } from '../posts/posts.service.js';
import { UsersService } from '../users/users.service.js';
import type { CreateStoryDto } from './dto/create-story.dto.js';
import type {
  StoryArchiveDto,
  StoryGroupDto,
  StoryRailDto,
  StoryResponseDto,
  StoryViewerPageDto,
} from './dto/story-response.dto.js';
import {
  Story,
  STORY_ARCHIVE_LIMIT,
  STORY_LIFETIME_MS,
  StoryArchive,
  StoryView,
} from './entities/story.entity.js';
import { storyError } from './stories.errors.js';
import { orderGroups } from './story-rail.js';

/** The rail does not page; it shows the most recent stories up to this. */
const RAIL_STORY_LIMIT = 300;

const ACTIVE = 'story.expires_at > now()';

@Injectable()
export class StoriesService {
  constructor(
    @InjectRepository(Story) private readonly stories: Repository<Story>,
    @InjectRepository(StoryView)
    private readonly views: Repository<StoryView>,
    @InjectRepository(StoryArchive)
    private readonly archive: Repository<StoryArchive>,
    private readonly dataSource: DataSource,
    private readonly users: UsersService,
    private readonly geo: GeoService,
    private readonly media: MediaService,
    private readonly places: PlacesService,
    private readonly posts: PostsService,
    private readonly network: NetworkService,
  ) {}

  /**
   * Shares a story in the author's current district. The district comes
   * from the account, never from the request.
   */
  async create(
    authorId: string,
    dto: CreateStoryDto,
  ): Promise<StoryResponseDto> {
    const author = await this.users.findById(authorId);
    if (!author || author.username === null) {
      throw storyError(409, 'profile_required', 'Set up your profile first');
    }
    const districtId = author.districtId;
    if (districtId === null) {
      throw storyError(409, 'district_required', 'Your district is not known');
    }
    if (dto.placeId !== undefined && dto.placeName !== undefined) {
      throw storyError(
        400,
        'story_input_invalid',
        'Send either placeId or placeName',
      );
    }

    const asset = await this.media.findOwned(dto.mediaId, authorId);
    if (
      !asset ||
      asset.kind !== dto.type ||
      asset.claimedAt ||
      (await this.posts.usesMedia(asset.id))
    ) {
      throw mediaInvalid();
    }
    if (asset.status !== 'ready') {
      throw storyError(
        409,
        'media_processing',
        'The video is not ready yet or could not be processed',
      );
    }
    const existingPlace =
      dto.placeId === undefined
        ? null
        : await this.places.requireInDistrict(dto.placeId, districtId);

    // Claiming keeps the file out of posts and messages from here on.
    if (!(await this.media.claim(asset.id, authorId))) {
      throw mediaInvalid();
    }
    let story: Story;
    try {
      story = await this.dataSource.transaction(async (manager) => {
        const place: Place | null =
          dto.placeName === undefined
            ? existingPlace
            : await this.places.findOrCreate(
                manager,
                districtId,
                dto.placeName,
                authorId,
              );
        return manager.save(
          manager.create(Story, {
            authorId,
            type: dto.type,
            mediaId: asset.id,
            caption:
              dto.caption === undefined || dto.caption === ''
                ? null
                : dto.caption,
            districtId,
            placeId: place?.id ?? null,
            visibility: dto.visibility,
            expiresAt: new Date(Date.now() + STORY_LIFETIME_MS),
          }),
        );
      });
    } catch (error) {
      if (isUniqueViolation(error)) {
        throw mediaInvalid();
      }
      await this.media.release(asset.id);
      throw error;
    }

    const [response] = await this.toResponses([story], authorId);
    return response;
  }

  /**
   * The story, if it is still running and `viewerId` may see it: public
   * stories are open to everyone, `network` stories to the author and the
   * author's connections. Anything else is reported as not existing.
   */
  async requireVisible(id: string, viewerId: string): Promise<Story> {
    const story = await this.stories
      .createQueryBuilder('story')
      .where('story.id = :id', { id })
      .andWhere(ACTIVE)
      .getOne();
    const visible =
      story &&
      (story.authorId === viewerId ||
        (!(await this.network.isBlockedBetween(story.authorId, viewerId)) &&
          (story.visibility === 'public' ||
            (await this.network.areConnected(story.authorId, viewerId)))));
    if (!story || !visible) {
      throw notFound();
    }
    return story;
  }

  /** A single story, if it is still running and `viewerId` may see it. */
  async findVisible(id: string, viewerId: string): Promise<StoryResponseDto> {
    const story = await this.requireVisible(id, viewerId);
    const [response] = await this.toResponses([story], viewerId);
    if (!response) {
      throw notFound();
    }
    return response;
  }

  /**
   * The running stories among `ids` that `viewerId` may see, by id. The
   * rest are simply missing from the result.
   */
  async findManyVisible(
    ids: string[],
    viewerId: string,
  ): Promise<Map<string, StoryResponseDto>> {
    if (ids.length === 0) {
      return new Map();
    }
    const rows = await this.stories
      .createQueryBuilder('story')
      .where('story.id IN (:...ids)', { ids: unique(ids) })
      .andWhere(ACTIVE)
      .getMany();
    const hidden = new Set(await this.network.hiddenIds(viewerId));
    const connected = new Set(await this.network.connectedIds(viewerId));
    const visible = rows.filter(
      (story) =>
        story.authorId === viewerId ||
        (!hidden.has(story.authorId) &&
          (story.visibility === 'public' || connected.has(story.authorId))),
    );
    const responses = await this.toResponses(visible, viewerId);
    return new Map(responses.map((story) => [story.id, story]));
  }

  /**
   * Who watched one of the caller's own stories, most recent first. Only
   * the author is told; for everyone else the story does not exist here.
   */
  async viewers(
    id: string,
    authorId: string,
    limit: number,
    cursor: string | undefined,
  ): Promise<StoryViewerPageDto> {
    const story = await this.stories.findOneBy({ id, authorId });
    if (!story) {
      throw notFound();
    }
    const builder = this.views
      .createQueryBuilder('view')
      .where('view.story_id = :storyId', { storyId: id });
    if (cursor !== undefined) {
      const after = decodeCursor(cursor);
      if (!after) {
        throw storyError(400, 'story_input_invalid', 'The cursor is not valid');
      }
      builder.andWhere(
        '(view.viewed_at, view.viewer_id) < (:createdAt, :id)',
        after,
      );
    }
    const hidden = await this.network.hiddenIds(authorId);
    if (hidden.length > 0) {
      builder.andWhere('view.viewer_id NOT IN (:...hidden)', { hidden });
    }
    const rows = await builder
      .orderBy('view.viewed_at', 'DESC')
      .addOrderBy('view.viewer_id', 'DESC')
      .limit(limit + 1)
      .getMany();

    const page = rows.slice(0, limit);
    const last = page.at(-1);
    const people = await this.users.summaries(page.map((row) => row.viewerId));
    return {
      // Suspended accounts are absent from the summaries.
      items: page.flatMap((row) => {
        const user = people.get(row.viewerId);
        return user ? [{ user, viewedAt: row.viewedAt.toISOString() }] : [];
      }),
      nextCursor:
        rows.length > limit && last
          ? encodeCursor({ createdAt: last.viewedAt, id: last.viewerId })
          : null,
    };
  }

  /**
   * What the home rail shows: the caller's own stories, everything their
   * connections shared, and the public stories of their district.
   */
  async rail(viewerId: string): Promise<StoryRailDto> {
    const viewer = await this.users.findById(viewerId);
    const connected = await this.network.connectedIds(viewerId);
    const hidden = new Set(await this.network.hiddenIds(viewerId));

    const builder = this.stories.createQueryBuilder('story').where(ACTIVE);
    const scopes = ['story.author_id = :viewerId'];
    if (connected.length > 0) {
      scopes.push('story.author_id IN (:...connected)');
    }
    if (viewer?.districtId != null) {
      scopes.push(
        "(story.district_id = :districtId AND story.visibility = 'public')",
      );
    }
    const rows = await builder
      .andWhere(`(${scopes.join(' OR ')})`, {
        viewerId,
        connected,
        districtId: viewer?.districtId,
      })
      .orderBy('story.created_at', 'DESC')
      .addOrderBy('story.id', 'DESC')
      .limit(RAIL_STORY_LIMIT)
      .getMany();

    // Oldest first: the order one person's stories are watched in.
    const visible = rows
      .filter((story) => !hidden.has(story.authorId))
      .reverse();
    const responses = await this.toResponses(visible, viewerId);

    const friends = new Set(connected);
    const groups = new Map<string, StoryGroupDto>();
    const mine: StoryResponseDto[] = [];
    for (const story of responses) {
      if (story.author.id === viewerId) {
        mine.push(story);
        continue;
      }
      const group = groups.get(story.author.id) ?? {
        author: story.author,
        connected: friends.has(story.author.id),
        hasUnseen: false,
        stories: [],
      };
      group.stories.push(story);
      group.hasUnseen ||= !story.seenByMe;
      groups.set(story.author.id, group);
    }
    return { mine, groups: orderGroups([...groups.values()]) };
  }

  /**
   * Remembers that `viewerId` watched the story. Watching again, or
   * watching one's own story, changes nothing.
   */
  async markSeen(id: string, viewerId: string): Promise<void> {
    const story = await this.requireVisible(id, viewerId);
    if (story.authorId === viewerId) {
      return;
    }
    await this.views
      .createQueryBuilder()
      .insert()
      .values({ storyId: story.id, viewerId })
      .orIgnore()
      .execute();
  }

  /**
   * The running stories of one person, oldest first, as `viewerId` may see
   * them: everything for the person themselves and their connections,
   * public stories for everyone else.
   */
  async listByUsername(
    username: string,
    viewerId: string,
  ): Promise<StoryResponseDto[]> {
    // Throws the usual "user not found" for unknown or suspended accounts.
    const profile = await this.users.findPublicProfile(username);
    if (await this.network.isBlockedBetween(profile.id, viewerId)) {
      throw profileError(404, 'user_not_found', 'User not found');
    }
    const builder = this.stories
      .createQueryBuilder('story')
      .where('story.author_id = :authorId', { authorId: profile.id })
      .andWhere(ACTIVE);
    const seesAll =
      profile.id === viewerId ||
      (await this.network.areConnected(profile.id, viewerId));
    if (!seesAll) {
      builder.andWhere("story.visibility = 'public'");
    }
    const rows = await builder
      .orderBy('story.created_at', 'ASC')
      .addOrderBy('story.id', 'ASC')
      .getMany();
    return this.toResponses(rows, viewerId);
  }

  /**
   * The stories the caller keeps, most recently archived first. They stay
   * here after their 24 hours; nobody else is shown them.
   */
  async listArchive(userId: string): Promise<StoryArchiveDto> {
    const kept = await this.archive.find({
      where: { userId },
      order: { archivedAt: 'DESC', storyId: 'DESC' },
    });
    const rows = await this.stories.findBy({
      id: In(kept.map((entry) => entry.storyId)),
    });
    const byId = new Map(
      (await this.toResponses(rows, userId)).map((story) => [story.id, story]),
    );
    return {
      items: kept.flatMap((entry) => byId.get(entry.storyId) ?? []),
      limit: STORY_ARCHIVE_LIMIT,
    };
  }

  /**
   * Keeps one of the caller's own stories. The archive holds
   * [STORY_ARCHIVE_LIMIT] stories; the one archived longest ago makes room
   * for a new one. Archiving twice changes nothing.
   */
  async addToArchive(id: string, userId: string): Promise<void> {
    const story = await this.stories.findOneBy({ id, authorId: userId });
    if (!story) {
      throw notFound();
    }
    const dropped = await this.dataSource.transaction(async (manager) => {
      // One change at a time per archive, so that the limit holds.
      await manager.query('SELECT pg_advisory_xact_lock(hashtext($1))', [
        `story_archive:${userId}`,
      ]);
      await manager
        .createQueryBuilder()
        .insert()
        .into(StoryArchive)
        .values({ storyId: story.id, userId })
        .orIgnore()
        .execute();
      const overflow = await manager.find(StoryArchive, {
        where: { userId },
        order: { archivedAt: 'DESC', storyId: 'DESC' },
        skip: STORY_ARCHIVE_LIMIT,
      });
      if (overflow.length > 0) {
        await manager.delete(StoryArchive, {
          storyId: In(overflow.map((entry) => entry.storyId)),
        });
      }
      return overflow.map((entry) => entry.storyId);
    });
    await this.discardEnded(dropped);
  }

  /** Takes a story out of the caller's archive, if it is there. */
  async removeFromArchive(id: string, userId: string): Promise<void> {
    const story = await this.stories.findOneBy({ id, authorId: userId });
    if (!story) {
      throw notFound();
    }
    await this.archive.delete({ storyId: story.id, userId });
    await this.discardEnded([story.id]);
  }

  /**
   * Deletes those of `ids` that have ended. Out of the archive, an ended
   * story is shown to nobody any more, so it and its file can go.
   */
  private async discardEnded(ids: string[]): Promise<void> {
    if (ids.length === 0) {
      return;
    }
    const ended = await this.stories
      .createQueryBuilder('story')
      .where('story.id IN (:...ids)', { ids })
      .andWhere('story.expires_at <= now()')
      .getMany();
    for (const story of ended) {
      await this.stories.delete({ id: story.id });
      await this.media.remove(story.mediaId);
    }
  }

  /** Deletes the author's own story together with its file. */
  async remove(id: string, authorId: string): Promise<void> {
    const story = await this.stories.findOneBy({ id, authorId });
    if (!story) {
      throw notFound();
    }
    await this.stories.delete({ id: story.id });
    await this.media.remove(story.mediaId);
  }

  /**
   * Builds API representations. Stories whose author is no longer an
   * active account with a profile are left out.
   */
  private async toResponses(
    stories: Story[],
    viewerId: string,
  ): Promise<StoryResponseDto[]> {
    if (stories.length === 0) {
      return [];
    }
    const assets = await this.media.findByIds(
      stories.map((story) => story.mediaId),
    );
    const places = await this.places.findByIds(
      unique(stories.flatMap((story) => story.placeId ?? [])),
    );
    const authors = await this.users.summaries(
      stories.map((story) => story.authorId),
    );
    const seen = new Set(
      (
        await this.views.findBy({
          viewerId,
          storyId: In(stories.map((story) => story.id)),
        })
      ).map((view) => view.storyId),
    );
    const own = stories.filter((story) => story.authorId === viewerId);
    const archived = new Set(
      own.length === 0
        ? []
        : (
            await this.archive.findBy({
              storyId: In(own.map((story) => story.id)),
            })
          ).map((entry) => entry.storyId),
    );
    const viewCounts = await this.viewCounts(
      stories.filter((story) => story.authorId === viewerId),
      viewerId,
    );
    const districts = new Map<number, DistrictResponseDto>();
    for (const districtId of unique(stories.map((story) => story.districtId))) {
      const district = await this.geo.findDistrictById(districtId);
      if (district) {
        districts.set(districtId, DistrictResponseDto.from(district));
      }
    }

    return stories.flatMap((story) => {
      const author = authors.get(story.authorId);
      const district = districts.get(story.districtId);
      const asset = assets.get(story.mediaId);
      if (!author || !district || !asset) {
        return [];
      }
      const place = story.placeId === null ? null : places.get(story.placeId);
      return [
        {
          id: story.id,
          type: story.type,
          caption: story.caption,
          media: this.media.toResponse(asset),
          place: place ? { id: place.id, name: place.name } : null,
          district,
          visibility: story.visibility,
          createdAt: story.createdAt.toISOString(),
          expiresAt: story.expiresAt.toISOString(),
          author,
          seenByMe: story.authorId === viewerId || seen.has(story.id),
          viewCount:
            story.authorId === viewerId
              ? (viewCounts.get(story.id) ?? 0)
              : null,
          archived: archived.has(story.id),
        },
      ];
    });
  }

  /**
   * How many people watched each of the author's `stories`. People on
   * either side of a block with the author are not counted, as they are
   * not listed.
   */
  private async viewCounts(
    stories: Story[],
    authorId: string,
  ): Promise<Map<string, number>> {
    if (stories.length === 0) {
      return new Map();
    }
    const builder = this.views
      .createQueryBuilder('view')
      .select('view.story_id', 'story_id')
      .addSelect('COUNT(*)::int', 'count')
      .where('view.story_id IN (:...ids)', {
        ids: stories.map((story) => story.id),
      });
    const hidden = await this.network.hiddenIds(authorId);
    if (hidden.length > 0) {
      builder.andWhere('view.viewer_id NOT IN (:...hidden)', { hidden });
    }
    const rows = await builder
      .groupBy('view.story_id')
      .getRawMany<{ story_id: string; count: number }>();
    return new Map(rows.map((row) => [row.story_id, row.count]));
  }
}

function unique<T>(values: T[]): T[] {
  return [...new Set(values)];
}

function notFound() {
  return storyError(404, 'story_not_found', 'Story not found');
}

function mediaInvalid() {
  return storyError(
    400,
    'media_invalid',
    'The media does not exist, is not yours or is already used',
  );
}
