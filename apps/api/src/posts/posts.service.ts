import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, In, QueryFailedError, Repository } from 'typeorm';
import { DistrictResponseDto } from '../geo/dto/district-response.dto.js';
import { GeoService } from '../geo/geo.service.js';
import { MediaService } from '../media/media.service.js';
import type { User } from '../users/user.entity.js';
import { UsersService } from '../users/users.service.js';
import type { CreatePostDto } from './dto/create-post.dto.js';
import type {
  PostAuthorDto,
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

const UNIQUE_VIOLATION = '23505';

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
      throw postError(400, 'post_input_invalid', 'A photo post needs a photo');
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
      if (!asset || used) {
        throw mediaInvalid();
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

    const [response] = await this.toResponses([post]);
    return response;
  }

  /**
   * A single post, if `viewerId` may see it. Posts that are hidden from the
   * viewer are reported exactly like posts that do not exist.
   */
  async findVisible(id: string, viewerId: string): Promise<PostResponseDto> {
    const post = await this.posts.findOneBy({ id });
    if (!post || !canSee(post, viewerId)) {
      throw notFound();
    }
    const [response] = await this.toResponses([post]);
    if (!response) {
      throw notFound();
    }
    return response;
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

    const builder = this.posts
      .createQueryBuilder('post')
      .where('post.author_id = :authorId', { authorId: profile.id });
    if (profile.id !== viewerId) {
      // Until connections exist, `network` posts are the author's alone.
      builder.andWhere("post.visibility = 'public'");
    }
    if (cursor !== undefined) {
      const after = decodeCursor(cursor);
      builder.andWhere('(post.created_at, post.id) < (:createdAt, :id)', after);
    }
    const rows = await builder
      .orderBy('post.created_at', 'DESC')
      .addOrderBy('post.id', 'DESC')
      .limit(limit + 1)
      .getMany();

    const page = rows.slice(0, limit);
    const last = page.at(-1);
    return {
      items: await this.toResponses(page),
      nextCursor: rows.length > limit && last ? encodeCursor(last) : null,
    };
  }

  /**
   * Builds API representations. Posts whose author is no longer an active
   * account with a profile are left out.
   */
  private async toResponses(posts: Post[]): Promise<PostResponseDto[]> {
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

    const users: User[] = [];
    for (const authorId of unique(posts.map((post) => post.authorId))) {
      const user = await this.users.findById(authorId);
      if (user) {
        users.push(user);
      }
    }
    const avatarUrls = await this.users.avatarUrls(users);
    const authors = new Map<string, PostAuthorDto>();
    for (const user of users) {
      const author = toAuthor(user, avatarUrls.get(user.id) ?? null);
      if (author) {
        authors.set(user.id, author);
      }
    }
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
      if (!author || !district) {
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
        },
      ];
    });
  }
}

function canSee(post: Post, viewerId: string): boolean {
  return post.authorId === viewerId || post.visibility === 'public';
}

function toAuthor(user: User, avatarUrl: string | null): PostAuthorDto | null {
  if (user.status !== 'active' || user.username === null) {
    return null;
  }
  return {
    id: user.id,
    username: user.username,
    displayName: user.displayName,
    avatarUrl,
  };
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
    'The photo does not exist, is not yours or is already used',
  );
}

function encodeCursor(post: Post): string {
  return Buffer.from(`${post.createdAt.toISOString()}|${post.id}`).toString(
    'base64url',
  );
}

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

function decodeCursor(cursor: string): { createdAt: Date; id: string } {
  const [time, id, ...rest] = Buffer.from(cursor, 'base64url')
    .toString('utf8')
    .split('|');
  const createdAt = new Date(time ?? '');
  if (
    rest.length > 0 ||
    id === undefined ||
    !UUID.test(id) ||
    Number.isNaN(createdAt.getTime())
  ) {
    throw postError(400, 'post_input_invalid', 'The cursor is not valid');
  }
  return { createdAt, id };
}

function isUniqueViolation(error: unknown): boolean {
  return (
    error instanceof QueryFailedError &&
    (error.driverError as { code?: string } | undefined)?.code ===
      UNIQUE_VIOLATION
  );
}
