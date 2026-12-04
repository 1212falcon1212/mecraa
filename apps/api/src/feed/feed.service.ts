import { Injectable, UnauthorizedException } from '@nestjs/common';
import { NetworkService } from '../network/network.service.js';
import type { PostPageDto } from '../posts/dto/post-response.dto.js';
import { postError } from '../posts/posts.errors.js';
import { PostsService } from '../posts/posts.service.js';
import { UsersService } from '../users/users.service.js';

@Injectable()
export class FeedService {
  constructor(
    private readonly users: UsersService,
    private readonly network: NetworkService,
    private readonly posts: PostsService,
  ) {}

  /**
   * Kent Duvarı: the public posts of the district the viewer is in, newest
   * first. The district comes from the account, never from the request.
   */
  async city(
    viewerId: string,
    limit: number,
    cursor: string | undefined,
  ): Promise<PostPageDto> {
    const viewer = await this.users.findById(viewerId);
    if (!viewer) {
      throw new UnauthorizedException();
    }
    if (viewer.districtId === null) {
      throw postError(409, 'district_required', 'Your district is not known');
    }
    return this.posts.listFeed(
      { kind: 'district', districtId: viewer.districtId },
      viewerId,
      limit,
      cursor,
    );
  }

  /** Everything the viewer's connections posted, wherever they are. */
  async connections(
    viewerId: string,
    limit: number,
    cursor: string | undefined,
  ): Promise<PostPageDto> {
    return this.posts.listFeed(
      { kind: 'authors', authorIds: await this.network.connectedIds(viewerId) },
      viewerId,
      limit,
      cursor,
    );
  }
}
