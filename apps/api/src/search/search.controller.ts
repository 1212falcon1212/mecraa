import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import { SearchQueryDto, type SearchResponseDto } from './dto/search.dto.js';
import { SearchService } from './search.service.js';

@Controller('search')
@UseGuards(AccessTokenGuard)
export class SearchController {
  constructor(private readonly search: SearchService) {}

  /** People, places and posts of the signed-in user's district. */
  @Get()
  find(
    @CurrentAuth() auth: AuthContext,
    @Query() query: SearchQueryDto,
  ): Promise<SearchResponseDto> {
    return this.search.search(auth.userId, query);
  }
}
