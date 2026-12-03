import { CanActivate, ExecutionContext, Injectable } from '@nestjs/common';
import type { AuthenticatedRequest } from './auth-context.js';
import { authError } from './auth.errors.js';
import { SessionService } from './session.service.js';

const BEARER_PREFIX = 'Bearer ';

/** Requires a valid access token for a session that has not been revoked. */
@Injectable()
export class AccessTokenGuard implements CanActivate {
  constructor(private readonly sessions: SessionService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const header = request.headers.authorization;
    if (!header?.startsWith(BEARER_PREFIX)) {
      throw authError(401, 'unauthorized', 'Access token is missing');
    }

    request.auth = await this.sessions.verifyAccessToken(
      header.slice(BEARER_PREFIX.length),
    );
    return true;
  }
}
