import type { District } from '../../geo/district.entity.js';
import { DistrictResponseDto } from '../../geo/dto/district-response.dto.js';
import type { AccountType, User } from '../user.entity.js';

/** The signed-in user's own account, as returned by the API. */
export class UserResponseDto {
  id: string;
  phone: string;
  accountType: AccountType;
  /** Null until the user's district has been determined. */
  district: DistrictResponseDto | null;

  static from(user: User, district: District | null): UserResponseDto {
    const dto = new UserResponseDto();
    dto.id = user.id;
    dto.phone = user.phone;
    dto.accountType = user.accountType;
    dto.district = district ? DistrictResponseDto.from(district) : null;
    return dto;
  }
}
