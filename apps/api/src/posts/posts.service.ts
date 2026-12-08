import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  DataSource,
  In,
  MoreThan,
  Repository,
  type SelectQueryBuilder,
} from 'typeorm';
import { decodeCursor, encodeCursor } from '../common/cursor.js';
import { isUniqueViolation } from '../common/db-errors.js';
import { EngagementService } from '../engagement/engagement.service.js';
import { DistrictResponseDto } from '../geo/dto/district-response.dto.js';
import { GeoService } from '../geo/geo.service.js';
import { MediaService } from '../media/media.service.js';
import { NetworkService } from '../network/network.service.js';
import {
  type PostDocument,
  SearchIndexService,
} from '../search/search-index.service.js';
import { profileError } from '../users/users.errors.js';
import { UsersService } from '../users/users.service.js';
import type { CreatePostDto } from './dto/create-post.dto.js';
import type {
  PlaceDetailDto,
  PostPageDto,
  PostResponseDto,
} from './dto/post-response.dto.js';
import type { Place } from './entities/place.entity.js';
import {
  Post,
  PostMedia,
  TEXT_POST_MAX_LENGTH,
} from './entities/post.entity.js';
import { PlacesService } from './places.service.js';
import { postError } from './posts.errors.js';

const REINDEX_BATCH = 500;

/** Which posts a feed shows. */
export type FeedScope =
  | { kind: 'district'; districtId: number }
  | { kind: 'authors'; authorIds: string[] };

@Injectable()
export class PostsService {
  constructor(
    @InjectRepository(Post) private readonly posts: Repository<Post>,
    @InjectRepository(PostMedia)
    private readonly postMedia: Repository<PostMedia>,
    private readonly dataSource: DataSource,
    private readonly users: UsersService,
    private readonly geo: GeoService,
    private readonly media: MediaService,
    private readonly places: PlacesService,
    private readonly network: NetworkService,
    private readonly engagement: EngagementService,
    private readonly searchIndex: SearchIndexService,
  ) {}

  /**
   * Creates a post in the author's current district. The district comes
   * from the account, never from the request.
   */
  async create(authorId: string, dto: CreatePostDto): Promise<PostResponseDto> {
    const author = await this.users.findById(authorId);
    if (!author || author.username === null) {
      throw postError(409, 'profile_required', 'Set up your profile first');
    }
    const districtId = author.districtId;
    if (districtId === null) {
      throw postError(409, 'district_required', 'Your district is not known');
    }

    const text = dto.text === undefined || dto.text === '' ? null : dto.text;
    if (dto.type === 'text') {
      // Counted in code points, like the database and the mobile app do.
      if (text === null || Array.from(text).length > TEXT_POST_MAX_LENGTH) {
        throw postError(
          400,
          'post_input_invalid',
          `A text post needs 1 to ${TEXT_POST_MAX_LENGTH} characters`,
        );
      }
      if (dto.mediaId !== undefined) {
        throw postError(
          400,
          'post_input_invalid',
          'A text post cannot carry media',
        );
      }
    } else if (dto.mediaId === undefined) {
      throw postError(
        400,
        'post_input_invalid',
        `A ${dto.type} post needs its ${dto.type}`,
      );
    }
    if (dto.placeId !== undefined && dto.placeName !== undefined) {
      throw postError(
        400,
        'post_input_invalid',
        'Send either placeId or placeName',
      );
    }

    if (dto.mediaId !== undefined) {
      const asset = await this.media.findOwned(dto.mediaId, authorId);
      const used =
        asset && (await this.postMedia.existsBy({ mediaId: asset.id }));
      if (!asset || used || asset.claimedAt || asset.kind !== dto.type) {
        throw mediaInvalid();
      }
      if (asset.status !== 'ready') {
        throw postError(
          409,
          'media_processing',
          'The video is not ready yet or could not be processed',
        );
      }
    }
    const existingPlace =
      dto.placeId === undefined
        ? null
        : await this.places.requireInDistrict(dto.placeId, districtId);

    let post: Post;
    try {
      post = await this.dataSource.transaction(async (manager) => {
        const place: Place | null =
          dto.placeName === undefined
            ? existingPlace
            : await this.places.findOrCreate(
                manager,
                districtId,
                dto.placeName,
                authorId,
              );
        const created = await manager.save(
          manager.create(Post, {
            authorId,
            type: dto.type,
            body: text,
            districtId,
            placeId: place?.id ?? null,
            visibility: dto.visibility,
            commentsEnabled: dto.commentsEnabled ?? true,
          }),
        );
        if (dto.mediaId !== undefined) {
          await manager.insert(PostMedia, {
            postId: created.id,
            position: 0,
            mediaId: dto.mediaId,
          });
        }
        await this.users.adjustPostCount(authorId, 1, manager);
        return created;
      });
    } catch (error) {
      // Two requests raced to attach the same photo; the constraint decided.
      if (isUniqueViolation(error)) {
        throw mediaInvalid();
      }
      throw error;
    }

    this.searchIndex.upsert('posts', await this.documents([post]));
    const [response] = await this.toResponses([post], authorId);
    return response;
  }

  private async documents(posts: Post[]): Promise<PostDocument[]> {
    const places = await this.places.findByIds(
      unique(posts.flatMap((post) => post.placeId ?? [])),
    );
    return posts.map((post) => ({
      id: post.id,
      text: post.body,
      placeName:
        post.placeId === null ? null : (places.get(post.placeId)?.name ?? null),
      placeId: post.placeId,
      authorId: post.authorId,
      districtId: post.districtId,
      visibility: post.visibility,
      createdAt: post.createdAt.getTime(),
    }));
  }

  /** Writes every post to the posts index; returns how many. */
  async reindexSearch(): Promise<number> {
    let total = 0;
    let after: string | null = null;
    for (;;) {
      const batch: Post[] = await this.posts.find({
        where: after === null ? {} : { id: MoreThan(after) },
        order: { id: 'ASC' },
        take: REINDEX_BATCH,
      });
      this.searchIndex.upsert('posts', await this.documents(batch));
      total += batch.length;
      const last = batch.at(-1);
      if (batch.length < REINDEX_BATCH || !last) {
        return total;
      }
      after = last.id;
    }
  }

  /**
   * How many public posts were shared at each place. Places without one
   * are missing from the result.
   */
  async countPublicByPlace(placeIds: string[]): Promise<Map<string, number>> {
    if (placeIds.length === 0) {
      return new Map();
    }
    const rows = await this.posts
      .createQueryBuilder('post')
      .select('post.place_id', 'placeId')
      .addSelect('COUNT(*)::int', 'count')
      .where('post.place_id IN (:...placeIds)', { placeIds })
      .andWhere("post.visibility = 'public'")
      .groupBy('post.place_id')
      .getRawMany<{ placeId: string; count: number }>();
    return new Map(rows.map((row) => [row.placeId, row.count]));
  }

  /** Places with their district and post counter, in the given order. */
  async placeDetails(places: Place[]): Promise<PlaceDetailDto[]> {
    const counts = await this.countPublicByPlace(
      places.map((place) => place.id),
    );
    const details: PlaceDetailDto[] = [];
    for (const place of places) {
      const district = await this.geo.findDistrictById(place.districtId);
      if (district) {
        details.push({
          id: place.id,
          name: place.name,
          district: DistrictResponseDto.from(district),
          postCount: counts.get(place.id) ?? 0,
        });
      }
    }
    return details;
  }

  /**
   * The posts shared at a place, newest first: the public ones, and the
   * `network` ones of the viewer and their connections.
   */
  async listByPlace(
    placeId: string,
    viewerId: string,
    limit: number,
    cursor: string | undefined,
  ): Promise<PostPageDto> {
    const authorIds = [
      viewerId,
      ...(await this.network.connectedIds(viewerId)),
    ];
    const builder = this.posts
      .createQueryBuilder('post')
      .where('post.place_id = :placeId', { placeId })
      .andWhere(
        "(post.visibility = 'public' OR post.author_id IN (:...authorIds))",
        { authorIds },
      );
    return this.page(builder, viewerId, limit, cursor);
  }

  /**
   * The post, if `viewerId` may see it: public posts are open to everyone,
   * `network` posts to the author and the author's connections. Posts that
   * are hidden from the viewer are reported exactly like posts that do not
   * exist.
   */
  async requireVisible(id: string, viewerId: string): Promise<Post> {
    const post = await this.posts.findOneBy({ id });
    const visible =
      post &&
      (post.authorId === viewerId ||
        (!(await this.network.isBlockedBetween(post.authorId, viewerId)) &&
          (post.visibility === 'public' ||
            (await this.network.areConnected(post.authorId, viewerId)))));
    if (!post || !visible) {
      throw notFound();
    }
    return post;
  }

  /** A single post, if `viewerId` may see it. */
  async findVisible(id: string, viewerId: string): Promise<PostResponseDto> {
    const post = await this.requireVisible(id, viewerId);
    const [response] = await this.toResponses([post], viewerId);
    if (!response) {
      throw notFound();
    }
    return response;
  }

  /**
   * The posts among `ids` that `viewerId` may see, by id. The rest are
   * simply missing from the result.
   */
  /** True when a post already carries the media asset. */
  usesMedia(mediaId: string): Promise<boolean> {
    return this.postMedia.existsBy({ mediaId });
  }

  async findManyVisible(
    ids: string[],
    viewerId: string,
  ): Promise<Map<string, PostResponseDto>> {
    if (ids.length === 0) {
      return new Map();
    }
    const rows = await this.posts.findBy({ id: In(unique(ids)) });
    const hidden = new Set(await this.network.hiddenIds(viewerId));
    const connected = new Set(await this.network.connectedIds(viewerId));
    const visible = rows.filter(
      (post) =>
        post.authorId === viewerId ||
        (!hidden.has(post.authorId) &&
          (post.visibility === 'public' || connected.has(post.authorId))),
    );
    const responses = await this.toResponses(visible, viewerId);
    return new Map(responses.map((post) => [post.id, post]));
  }

  /** A user's posts, newest first, limited to what `viewerId` may see. */
  async listByUsername(
    username: string,
    viewerId: string,
    limit: number,
    cursor: string | undefined,
  ): Promise<PostPageDto> {
    // Throws the usual "user not found" for unknown or suspended accounts.
    const profile = await this.users.findPublicProfile(username);
    if (await this.network.hasBlocked(profile.id, viewerId)) {
      throw profileError(404, 'user_not_found', 'User not found');
    }

    const builder = this.posts
      .createQueryBuilder('post')
      .where('post.author_id = :authorId', { authorId: profile.id });
    const seesAll =
      profile.id === viewerId ||
      (await this.network.areConnected(profile.id, viewerId));
    if (!seesAll) {
      builder.andWhere("post.visibility = 'public'");
    }
    return this.page(builder, viewerId, limit, cursor);
  }

  /**
   * A feed, newest first. A district feed holds the district's public
   * posts; an authors feed holds everything those authors posted, so the
   * caller passes only authors whose `network` posts the viewer may see.
   */
  async listFeed(
    scope: FeedScope,
    viewerId: string,
    limit: number,
    cursor: string | undefined,
  ): Promise<PostPageDto> {
    const builder = this.posts.createQueryBuilder('post');
    if (scope.kind === 'district') {
      builder
        .where('post.district_id = :districtId', scope)
        .andWhere("post.visibility = 'public'");
    } else if (scope.authorIds.length === 0) {
      return { items: [], nextCursor: null };
    } else {
      builder.where('post.author_id IN (:...authorIds)', scope);
    }
    return this.page(builder, viewerId, limit, cursor);
  }

  private async page(
    builder: SelectQueryBuilder<Post>,
    viewerId: string,
    limit: number,
    cursor: string | undefined,
  ): Promise<PostPageDto> {
    if (cursor !== undefined) {
      const after = decodeCursor(cursor);
      if (!after) {
        throw postError(400, 'post_input_invalid', 'The cursor is not valid');
      }
      builder.andWhere('(post.created_at, post.id) < (:createdAt, :id)', after);
    }
    // Neither side of a block sees the other's posts, wherever they are.
    const hidden = await this.network.hiddenIds(viewerId);
    if (hidden.length > 0) {
      builder.andWhere('post.author_id NOT IN (:...hidden)', { hidden });
    }
    const rows = await builder
      .orderBy('post.created_at', 'DESC')
      .addOrderBy('post.id', 'DESC')
      .limit(limit + 1)
      .getMany();

    const page = rows.slice(0, limit);
    const last = page.at(-1);
    return {
      items: await this.toResponses(page, viewerId),
      nextCursor: rows.length > limit && last ? encodeCursor(last) : null,
    };
  }

  /**
   * Builds API representations. Posts whose author is no longer an active
   * account with a profile are left out.
   */
  private async toResponses(
    posts: Post[],
    viewerId: string,
  ): Promise<PostResponseDto[]> {
    if (posts.length === 0) {
      return [];
    }
    const postIds = posts.map((post) => post.id);
    const links = await this.postMedia.find({
      where: { postId: In(postIds) },
      order: { position: 'ASC' },
    });
    const assets = await this.media.findByIds(
      links.map((link) => link.mediaId),
    );
    const places = await this.places.findByIds(
      unique(posts.flatMap((post) => post.placeId ?? [])),
    );

    const authors = await this.users.summaries(
      posts.map((post) => post.authorId),
    );
    const engagement = await this.engagement.summarize(postIds, viewerId);
    const districts = new Map<number, DistrictResponseDto>();
    for (const districtId of unique(posts.map((post) => post.districtId))) {
      const district = await this.geo.findDistrictById(districtId);
      if (district) {
        districts.set(districtId, DistrictResponseDto.from(district));
      }
    }

    return posts.flatMap((post) => {
      const author = authors.get(post.authorId);
      const district = districts.get(post.districtId);
      const counts = engagement.get(post.id);
      if (!author || !district || !counts) {
        return [];
      }
      const place = post.placeId === null ? null : places.get(post.placeId);
      return [
        {
          id: post.id,
          type: post.type,
          text: post.body,
          media: links
            .filter((link) => link.postId === post.id)
            .flatMap((link) => {
              const asset = assets.get(link.mediaId);
              return asset ? [this.media.toResponse(asset)] : [];
            }),
          place: place ? { id: place.id, name: place.name } : null,
          district,
          visibility: post.visibility,
          commentsEnabled: post.commentsEnabled,
          createdAt: post.createdAt.toISOString(),
          author,
          likeCount: counts.likeCount,
          commentCount: counts.commentCount,
          shareCount: counts.shareCount,
          likedByMe: counts.likedByMe,
        },
      ];
    });
  }
}

function unique<T>(values: T[]): T[] {
  return [...new Set(values)];
}

function notFound() {
  return postError(404, 'post_not_found', 'Post not found');
}

function mediaInvalid() {
  return postError(
    400,
    'media_invalid',
    'The media does not exist, is not yours or is already used',
  );
}
