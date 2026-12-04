import type { District } from '../../geo/district.entity.js';
import { DistrictResponseDto } from '../../geo/dto/district-response.dto.js';
import type { User } from '../user.entity.js';
import type { UserStatsDto } from './user-response.dto.js';

/**
 * What any signed-in user may see of another user. Deliberately a separate
 * class from `UserResponseDto`: private fields such as the phone number
 * cannot leak by being added there.
 */
export class PublicProfileDto {
  id: string;
  username: string;
  displayName: string | null;
  bio: string | null;
  avatarUrl: string | null;
  district: DistrictResponseDto | null;
  stats: UserStatsDto;

  /** `username` is passed separately because it is nullable on [User]. */
  static from(
    user: User,
    username: string,
    district: District | null,
    avatarUrl: string | null,
  ): PublicProfileDto {
    const dto = new PublicProfileDto();
    dto.id = user.id;
    dto.username = username;
    dto.displayName = user.displayName;
    dto.bio = user.bio;
    dto.avatarUrl = avatarUrl;
    dto.district = district ? DistrictResponseDto.from(district) : null;
    // Engagement and the network are constant until their modules exist.
    dto.stats = {
      engagementScore: 0,
      postCount: user.postCount,
      networkCount: 0,
    };
    return dto;
  }
}
