import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import { PostPageQueryDto } from '../posts/dto/list-queries.dto.js';
import type { PostPageDto } from '../posts/dto/post-response.dto.js';
import { FeedService } from './feed.service.js';

@Controller('feed')
@UseGuards(AccessTokenGuard)
export class FeedController {
  constructor(private readonly feed: FeedService) {}

  /** Kent Duvarı of the caller's district. */
  @Get('city')
  city(
    @CurrentAuth() auth: AuthContext,
    @Query() query: PostPageQueryDto,
  ): Promise<PostPageDto> {
    return this.feed.city(auth.userId, query.limit, query.cursor);
  }

  /** Posts of the caller's connections. */
  @Get('network')
  network(
    @CurrentAuth() auth: AuthContext,
    @Query() query: PostPageQueryDto,
  ): Promise<PostPageDto> {
    return this.feed.connections(auth.userId, query.limit, query.cursor);
  }
}
