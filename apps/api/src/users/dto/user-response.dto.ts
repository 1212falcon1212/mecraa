import type { District } from '../../geo/district.entity.js';
import { DistrictResponseDto } from '../../geo/dto/district-response.dto.js';
import type { AccountType, User } from '../user.entity.js';

export class UserStatsDto {
  engagementScore: number;
  postCount: number;
  networkCount: number;
}

/** The signed-in user's own account, as returned by the API. */
export class UserResponseDto {
  id: string;
  phone: string;
  /** Null until registration is completed. */
  email: string | null;
  /** False until the user has chosen a password. */
  hasPassword: boolean;
  accountType: AccountType;
  /** Null until the user has set up their profile. */
  username: string | null;
  displayName: string | null;
  bio: string | null;
  /** Null when the user has no profile photo. */
  avatarUrl: string | null;
  /** Null until the user's district has been determined. */
  district: DistrictResponseDto | null;
  stats: UserStatsDto;

  static from(
    user: User,
    district: District | null,
    avatarUrl: string | null,
  ): UserResponseDto {
    const dto = new UserResponseDto();
    dto.id = user.id;
    dto.phone = user.phone;
    dto.email = user.email;
    dto.hasPassword = user.passwordHash !== null;
    dto.accountType = user.accountType;
    dto.username = user.username;
    dto.displayName = user.displayName;
    dto.bio = user.bio;
    dto.avatarUrl = avatarUrl;
    dto.district = district ? DistrictResponseDto.from(district) : null;
    dto.stats = {
      engagementScore: user.engagementScore,
      postCount: user.postCount,
      networkCount: user.networkCount,
    };
    return dto;
  }
}
