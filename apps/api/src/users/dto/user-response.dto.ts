import type { AccountType, User } from '../user.entity.js';

/** The signed-in user's own account, as returned by the API. */
export class UserResponseDto {
  id: string;
  phone: string;
  accountType: AccountType;

  static from(user: User): UserResponseDto {
    const dto = new UserResponseDto();
    dto.id = user.id;
    dto.phone = user.phone;
    dto.accountType = user.accountType;
    return dto;
  }
}
