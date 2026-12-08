import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  type EntityManager,
  In,
  MoreThan,
  QueryFailedError,
  Repository,
} from 'typeorm';
import type { District } from '../geo/district.entity.js';
import { geoError } from '../geo/geo.errors.js';
import { GeoService } from '../geo/geo.service.js';
import { MediaService } from '../media/media.service.js';
import {
  type PersonDocument,
  SearchIndexService,
} from '../search/search-index.service.js';
import { PublicProfileDto } from './dto/public-profile.dto.js';
import type { SetDistrictDto } from './dto/set-district.dto.js';
import type { UpdateProfileDto } from './dto/update-profile.dto.js';
import type { UsernameAvailabilityDto } from './dto/username-availability.dto.js';
import { UserResponseDto } from './dto/user-response.dto.js';
import type { UserSummaryDto } from './dto/user-summary.dto.js';
import { normalizeTurkishMobile } from '../auth/phone.js';
import { User } from './user.entity.js';
import {
  isReservedUsername,
  isValidUsername,
  normalizeUsername,
} from './username.js';
import { profileError } from './users.errors.js';

const UNIQUE_VIOLATION = '23505';
const REINDEX_BATCH = 500;

function personDocument(user: User): PersonDocument | null {
  if (
    user.status !== 'active' ||
    user.username === null ||
    user.districtId === null
  ) {
    return null;
  }
  return {
    id: user.id,
    username: user.username,
    displayName: user.displayName,
    districtId: user.districtId,
  };
}

const EMAIL_CONSTRAINT = 'uq_users_email';

@Injectable()
export class UsersService {
  constructor(
    @InjectRepository(User) private readonly users: Repository<User>,
    private readonly geo: GeoService,
    private readonly media: MediaService,
    private readonly searchIndex: SearchIndexService,
  ) {}

  /**
   * Puts the user into the people index, or takes them out when they
   * cannot be found: no profile yet, no district, or not active.
   */
  private async syncSearch(user: User): Promise<void> {
    const document = personDocument(user);
    if (document) {
      this.searchIndex.upsert('people', [document]);
    } else {
      this.searchIndex.remove('people', [user.id]);
    }
  }

  /** Writes every findable user to the people index; returns how many. */
  async reindexSearch(): Promise<number> {
    let total = 0;
    let after: string | null = null;
    for (;;) {
      const batch: User[] = await this.users.find({
        where: after === null ? {} : { id: MoreThan(after) },
        order: { id: 'ASC' },
        take: REINDEX_BATCH,
      });
      const documents = batch.flatMap((user) => personDocument(user) ?? []);
      this.searchIndex.upsert('people', documents);
      total += documents.length;
      const last = batch.at(-1);
      if (batch.length < REINDEX_BATCH || !last) {
        return total;
      }
      after = last.id;
    }
  }

  /** Builds the API representation of a user, including their district. */
  async toResponse(user: User): Promise<UserResponseDto> {
    const district =
      user.districtId === null
        ? null
        : await this.geo.findDistrictById(user.districtId);
    return UserResponseDto.from(user, district, await this.avatarUrl(user));
  }

  /**
   * The profile other users see. Suspended accounts and users who have not
   * set up a profile are reported as not found, like names that do not
   * exist, so the answer does not reveal which of these it is.
   */
  async findPublicProfile(rawUsername: string): Promise<PublicProfileDto> {
    const username = normalizeUsername(rawUsername);
    const user = isValidUsername(username)
      ? await this.users.findOneBy({ username, status: 'active' })
      : null;
    if (!user || user.username === null) {
      throw profileError(404, 'user_not_found', 'User not found');
    }
    const district =
      user.districtId === null
        ? null
        : await this.geo.findDistrictById(user.districtId);
    return PublicProfileDto.from(
      user,
      user.username,
      district,
      await this.avatarUrl(user),
    );
  }

  /**
   * Changes the profile fields that were sent. Usernames are unique; the
   * database constraint settles two users asking for the same name at once.
   */
  async updateProfile(userId: string, dto: UpdateProfileDto): Promise<User> {
    const changes: Partial<
      Pick<User, 'username' | 'displayName' | 'bio' | 'email'>
    > = {};
    if (dto.email !== undefined) {
      changes.email = dto.email;
    }
    if (dto.username !== undefined) {
      if (isReservedUsername(dto.username)) {
        throw profileError(
          400,
          'username_reserved',
          'This username is reserved',
        );
      }
      changes.username = dto.username;
    }
    if (dto.displayName !== undefined) {
      changes.displayName = dto.displayName;
    }
    if (dto.bio !== undefined) {
      changes.bio = dto.bio === '' ? null : dto.bio;
    }

    if (Object.keys(changes).length > 0) {
      try {
        await this.users.update({ id: userId }, changes);
      } catch (error) {
        if (isUniqueViolation(error)) {
          throw violatedConstraint(error) === EMAIL_CONSTRAINT
            ? profileError(409, 'email_taken', 'E-mail address is in use')
            : profileError(409, 'username_taken', 'Username is taken');
        }
        throw error;
      }
    }
    const user = await this.users.findOneByOrFail({ id: userId });
    if (changes.username !== undefined || changes.displayName !== undefined) {
      await this.syncSearch(user);
    }
    return user;
  }

  /**
   * Makes the uploaded photo the user's profile photo. The photo it replaces
   * is deleted, since nothing else can refer to it.
   */
  async setAvatar(userId: string, file: Buffer | undefined): Promise<User> {
    const asset = await this.media.uploadAvatar(userId, file);
    const previous = await this.users.findOneByOrFail({ id: userId });
    await this.users.update({ id: userId }, { avatarMediaId: asset.id });
    if (previous.avatarMediaId !== null) {
      await this.media.remove(previous.avatarMediaId);
    }
    return this.users.findOneByOrFail({ id: userId });
  }

  /** Removes the profile photo, if there is one. */
  async removeAvatar(userId: string): Promise<User> {
    const user = await this.users.findOneByOrFail({ id: userId });
    if (user.avatarMediaId !== null) {
      await this.users.update({ id: userId }, { avatarMediaId: null });
      await this.media.remove(user.avatarMediaId);
      user.avatarMediaId = null;
    }
    return user;
  }

  /** Where the user's profile photo is downloaded from, if they have one. */
  async avatarUrl(user: User): Promise<string | null> {
    return (await this.avatarUrls([user])).get(user.id) ?? null;
  }

  /** Profile photo addresses by user id; users without a photo are absent. */
  async avatarUrls(users: User[]): Promise<Map<string, string>> {
    const assets = await this.media.findByIds(
      users.flatMap((user) => user.avatarMediaId ?? []),
    );
    const urls = new Map<string, string>();
    for (const user of users) {
      const asset =
        user.avatarMediaId === null
          ? undefined
          : assets.get(user.avatarMediaId);
      const url = asset ? this.media.toResponse(asset).url : null;
      if (url !== null) {
        urls.set(user.id, url);
      }
    }
    return urls;
  }

  /** Whether `username` (already normalised) can be used by this user. */
  async checkUsername(
    userId: string,
    username: string,
  ): Promise<UsernameAvailabilityDto> {
    if (!isValidUsername(username)) {
      return { username, available: false, reason: 'invalid' };
    }
    if (isReservedUsername(username)) {
      return { username, available: false, reason: 'reserved' };
    }
    const owner = await this.users.findOneBy({ username });
    if (owner && owner.id !== userId) {
      return { username, available: false, reason: 'taken' };
    }
    return { username, available: true };
  }

  /**
   * Sets the user's district from a position or from a district picked by
   * hand. Only the district id and how it was determined are stored.
   */
  async setDistrict(userId: string, dto: SetDistrictDto): Promise<District> {
    const hasLatitude = dto.latitude !== undefined;
    const hasLongitude = dto.longitude !== undefined;
    const hasDistrict = dto.districtId !== undefined;
    const isValid = hasDistrict
      ? !hasLatitude && !hasLongitude
      : hasLatitude && hasLongitude;
    if (!isValid) {
      throw geoError(
        400,
        'district_input_invalid',
        'Send either latitude and longitude, or districtId',
      );
    }

    let district: District | null;
    if (dto.districtId !== undefined) {
      district = await this.geo.findDistrictById(dto.districtId);
      if (!district) {
        throw geoError(404, 'district_not_found', 'District not found');
      }
    } else {
      district = await this.geo.resolve(dto.latitude!, dto.longitude!);
      if (!district) {
        throw geoError(
          422,
          'location_unsupported',
          'This position is not inside a supported district',
        );
      }
    }

    await this.users.update(
      { id: userId },
      {
        districtId: district.id,
        districtSource: hasDistrict ? 'manual' : 'gps',
        districtUpdatedAt: new Date(),
      },
    );
    // People are found in the district they are in now.
    await this.syncSearch(await this.users.findOneByOrFail({ id: userId }));
    return district;
  }

  /**
   * Changes the user's post counter. Called by the posts module inside the
   * transaction that creates or removes the post.
   */
  async adjustPostCount(
    userId: string,
    delta: number,
    manager: EntityManager,
  ): Promise<void> {
    await manager.increment(User, { id: userId }, 'postCount', delta);
  }

  /** Like [adjustPostCount], for the network module's connection counter. */
  async adjustNetworkCount(
    userId: string,
    delta: number,
    manager: EntityManager,
  ): Promise<void> {
    await manager.increment(User, { id: userId }, 'networkCount', delta);
  }

  /**
   * Changes the cached engagement score. Called by the engagement module in
   * the transaction that writes the event the change comes from.
   */
  async adjustEngagementScore(
    userId: string,
    delta: number,
    manager: EntityManager,
  ): Promise<void> {
    await manager.increment(User, { id: userId }, 'engagementScore', delta);
  }

  /** Replaces the cached engagement score with a freshly derived one. */
  async setEngagementScore(userId: string, score: number): Promise<void> {
    await this.users.update({ id: userId }, { engagementScore: score });
  }

  /**
   * How users appear next to their posts, comments and connections, by id.
   * Suspended accounts and users without a profile are absent.
   */
  /** Those of `ids` that are active accounts showing their presence. */
  async showingPresence(ids: string[]): Promise<Set<string>> {
    const wanted = [...new Set(ids)];
    if (wanted.length === 0) {
      return new Set();
    }
    const rows = await this.users.find({
      select: { id: true },
      where: { id: In(wanted), status: 'active', showPresence: true },
    });
    return new Set(rows.map((row) => row.id));
  }

  async setShowPresence(userId: string, showPresence: boolean): Promise<void> {
    await this.users.update({ id: userId }, { showPresence });
  }

  async summaries(ids: string[]): Promise<Map<string, UserSummaryDto>> {
    const wanted = [...new Set(ids)];
    if (wanted.length === 0) {
      return new Map();
    }
    const users = await this.users.findBy({ id: In(wanted), status: 'active' });
    const avatarUrls = await this.avatarUrls(users);
    const result = new Map<string, UserSummaryDto>();
    for (const user of users) {
      if (user.username !== null) {
        result.set(user.id, {
          id: user.id,
          username: user.username,
          displayName: user.displayName,
          avatarUrl: avatarUrls.get(user.id) ?? null,
        });
      }
    }
    return result;
  }

  findById(id: string): Promise<User | null> {
    return this.users.findOneBy({ id });
  }

  findByPhone(phone: string): Promise<User | null> {
    return this.users.findOneBy({ phone });
  }

  /**
   * The account a sign-in names by phone number, e-mail address or
   * username. A run of digits can be a phone number or a username, so the
   * phone number is tried first.
   */
  async findByIdentifier(identifier: string): Promise<User | null> {
    const phone = normalizeTurkishMobile(identifier);
    const byPhone = phone === null ? null : await this.findByPhone(phone);
    if (byPhone) {
      return byPhone;
    }
    const lowered = normalizeUsername(identifier);
    if (lowered.includes('@')) {
      return this.users.findOneBy({ email: lowered });
    }
    return isValidUsername(lowered)
      ? this.users.findOneBy({ username: lowered })
      : null;
  }

  /** Stores a new password hash and forgets the wrong attempts before it. */
  async setPasswordHash(userId: string, passwordHash: string): Promise<void> {
    await this.users.update(
      { id: userId },
      { passwordHash, failedLogins: 0, lockedUntil: null },
    );
  }

  /**
   * Counts a wrong password. The attempt that reaches `maxAttempts` locks
   * password sign-in for `lockSeconds` and starts the count again.
   */
  async recordFailedLogin(
    userId: string,
    maxAttempts: number,
    lockSeconds: number,
  ): Promise<void> {
    await this.users.query(
      `UPDATE users
          SET failed_logins = CASE WHEN failed_logins + 1 >= $2 THEN 0
                                   ELSE failed_logins + 1 END,
              locked_until = CASE WHEN failed_logins + 1 >= $2
                                  THEN now() + make_interval(secs => $3)
                                  ELSE locked_until END
        WHERE id = $1`,
      [userId, maxAttempts, lockSeconds],
    );
  }

  async clearFailedLogins(userId: string): Promise<void> {
    await this.users.update(
      { id: userId },
      { failedLogins: 0, lockedUntil: null },
    );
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

function violatedConstraint(error: unknown): string | undefined {
  return (
    (error as QueryFailedError).driverError as
      { constraint?: string } | undefined
  )?.constraint;
}

function isUniqueViolation(error: unknown): boolean {
  return (
    error instanceof QueryFailedError &&
    (error.driverError as { code?: string } | undefined)?.code ===
      UNIQUE_VIOLATION
  );
}
