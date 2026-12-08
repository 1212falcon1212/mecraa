import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  UnauthorizedException,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import { UsersService } from '../users/users.service.js';
import { CreatePostDto } from './dto/create-post.dto.js';
import {
  PlaceSearchQueryDto,
  PostPageQueryDto,
} from './dto/list-queries.dto.js';
import type {
  PlaceDetailDto,
  PlaceResponseDto,
  PostPageDto,
  PostResponseDto,
} from './dto/post-response.dto.js';
import { PlacesService } from './places.service.js';
import { postError } from './posts.errors.js';
import { PostsService } from './posts.service.js';

@Controller('posts')
@UseGuards(AccessTokenGuard)
export class PostsController {
  constructor(private readonly posts: PostsService) {}

  @Post()
  create(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: CreatePostDto,
  ): Promise<PostResponseDto> {
    return this.posts.create(auth.userId, dto);
  }

  @Get(':id')
  findOne(
    @CurrentAuth() auth: AuthContext,
    @Param(
      'id',
      new ParseUUIDPipe({
        exceptionFactory: () =>
          postError(404, 'post_not_found', 'Post not found'),
      }),
    )
    id: string,
  ): Promise<PostResponseDto> {
    return this.posts.findVisible(id, auth.userId);
  }
}

/** A user's posts, addressed the same way as their profile. */
@Controller('users')
@UseGuards(AccessTokenGuard)
export class UserPostsController {
  constructor(private readonly posts: PostsService) {}

  @Get('by-username/:username/posts')
  list(
    @CurrentAuth() auth: AuthContext,
    @Param('username') username: string,
    @Query() query: PostPageQueryDto,
  ): Promise<PostPageDto> {
    return this.posts.listByUsername(
      username,
      auth.userId,
      query.limit,
      query.cursor,
    );
  }
}

@Controller('places')
@UseGuards(AccessTokenGuard)
export class PlacesController {
  constructor(
    private readonly places: PlacesService,
    private readonly posts: PostsService,
    private readonly users: UsersService,
  ) {}

  /** A place with its district and how many posts were shared there. */
  @Get(':id')
  async find(@Param('id', ParseUUIDPipe) id: string): Promise<PlaceDetailDto> {
    const [detail] = await this.posts.placeDetails([
      await this.places.require(id),
    ]);
    if (!detail) {
      throw postError(404, 'place_not_found', 'Place not found');
    }
    return detail;
  }

  /** The posts shared at a place that the signed-in user may see. */
  @Get(':id/posts')
  async listPosts(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Query() query: PostPageQueryDto,
  ): Promise<PostPageDto> {
    const place = await this.places.require(id);
    return this.posts.listByPlace(
      place.id,
      auth.userId,
      query.limit,
      query.cursor,
    );
  }

  /** Places in the signed-in user's district, for tagging a post. */
  @Get()
  async search(
    @CurrentAuth() auth: AuthContext,
    @Query() query: PlaceSearchQueryDto,
  ): Promise<PlaceResponseDto[]> {
    const user = await this.users.findById(auth.userId);
    if (!user) {
      throw new UnauthorizedException();
    }
    if (user.districtId === null) {
      throw postError(409, 'district_required', 'Your district is not known');
    }
    const places = await this.places.search(user.districtId, query.query);
    return places.map((place) => ({ id: place.id, name: place.name }));
  }
}
