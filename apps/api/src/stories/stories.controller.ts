import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import {
  CreateStoryDto,
  StoryViewersQueryDto,
} from './dto/create-story.dto.js';
import type {
  StoryArchiveDto,
  StoryRailDto,
  StoryResponseDto,
  StoryViewerPageDto,
} from './dto/story-response.dto.js';
import { storyError } from './stories.errors.js';
import { StoriesService } from './stories.service.js';

const storyId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () =>
      storyError(404, 'story_not_found', 'Story not found'),
  });

@Controller('stories')
@UseGuards(AccessTokenGuard)
export class StoriesController {
  constructor(private readonly stories: StoriesService) {}

  @Post()
  create(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: CreateStoryDto,
  ): Promise<StoryResponseDto> {
    return this.stories.create(auth.userId, dto);
  }

  /** The stories of the home rail, grouped by who shared them. */
  @Get('rail')
  rail(@CurrentAuth() auth: AuthContext): Promise<StoryRailDto> {
    return this.stories.rail(auth.userId);
  }

  /** The stories the caller keeps past their 24 hours. */
  @Get('archive')
  listArchive(@CurrentAuth() auth: AuthContext): Promise<StoryArchiveDto> {
    return this.stories.listArchive(auth.userId);
  }

  @Get(':id')
  findOne(
    @CurrentAuth() auth: AuthContext,
    @Param('id', storyId()) id: string,
  ): Promise<StoryResponseDto> {
    return this.stories.findVisible(id, auth.userId);
  }

  /** Who watched the caller's own story. */
  @Get(':id/viewers')
  viewers(
    @CurrentAuth() auth: AuthContext,
    @Param('id', storyId()) id: string,
    @Query() query: StoryViewersQueryDto,
  ): Promise<StoryViewerPageDto> {
    return this.stories.viewers(id, auth.userId, query.limit, query.cursor);
  }

  @Post(':id/view')
  @HttpCode(204)
  markSeen(
    @CurrentAuth() auth: AuthContext,
    @Param('id', storyId()) id: string,
  ): Promise<void> {
    return this.stories.markSeen(id, auth.userId);
  }

  @Put(':id/archive')
  @HttpCode(204)
  addToArchive(
    @CurrentAuth() auth: AuthContext,
    @Param('id', storyId()) id: string,
  ): Promise<void> {
    return this.stories.addToArchive(id, auth.userId);
  }

  @Delete(':id/archive')
  @HttpCode(204)
  removeFromArchive(
    @CurrentAuth() auth: AuthContext,
    @Param('id', storyId()) id: string,
  ): Promise<void> {
    return this.stories.removeFromArchive(id, auth.userId);
  }

  @Delete(':id')
  @HttpCode(204)
  remove(
    @CurrentAuth() auth: AuthContext,
    @Param('id', storyId()) id: string,
  ): Promise<void> {
    return this.stories.remove(id, auth.userId);
  }
}

/** A user's running stories, addressed the same way as their profile. */
@Controller('users')
@UseGuards(AccessTokenGuard)
export class UserStoriesController {
  constructor(private readonly stories: StoriesService) {}

  @Get('by-username/:username/stories')
  list(
    @CurrentAuth() auth: AuthContext,
    @Param('username') username: string,
  ): Promise<StoryResponseDto[]> {
    return this.stories.listByUsername(username, auth.userId);
  }
}
