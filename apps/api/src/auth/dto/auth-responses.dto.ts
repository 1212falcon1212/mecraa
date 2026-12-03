import type { UserResponseDto } from '../../users/dto/user-response.dto.js';

export class OtpRequestedDto {
  /** How long the code stays valid. */
  expiresInSeconds: number;
  /** How long the client must wait before asking for another code. */
  resendInSeconds: number;
}

export class TokensDto {
  accessToken: string;
  refreshToken: string;
  /** Lifetime of the access token. */
  accessTokenExpiresInSeconds: number;
}

export class SessionDto extends TokensDto {
  user: UserResponseDto;
  /** True when this sign-in created the account. */
  isNewUser: boolean;
}
