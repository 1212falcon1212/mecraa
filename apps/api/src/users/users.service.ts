import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { QueryFailedError, Repository } from 'typeorm';
import { User } from './user.entity.js';

const UNIQUE_VIOLATION = '23505';

@Injectable()
export class UsersService {
  constructor(
    @InjectRepository(User) private readonly users: Repository<User>,
  ) {}

  findById(id: string): Promise<User | null> {
    return this.users.findOneBy({ id });
  }

  findByPhone(phone: string): Promise<User | null> {
    return this.users.findOneBy({ phone });
  }

  /**
   * Returns the account for a verified phone number, creating it on first
   * sign-in. Phone numbers are unique, so a concurrent first sign-in from
   * another device resolves to the same account.
   */
  async findOrCreateByPhone(
    phone: string,
  ): Promise<{ user: User; created: boolean }> {
    const existing = await this.findByPhone(phone);
    if (existing) {
      return { user: existing, created: false };
    }

    try {
      const user = await this.users.save(this.users.create({ phone }));
      return { user, created: true };
    } catch (error) {
      if (isUniqueViolation(error)) {
        const user = await this.users.findOneByOrFail({ phone });
        return { user, created: false };
      }
      throw error;
    }
  }
}

function isUniqueViolation(error: unknown): boolean {
  return (
    error instanceof QueryFailedError &&
    (error.driverError as { code?: string } | undefined)?.code ===
      UNIQUE_VIOLATION
  );
}
