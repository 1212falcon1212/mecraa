import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { type EntityManager, In, Repository } from 'typeorm';
import { Place, placeKey } from './entities/place.entity.js';
import { postError } from './posts.errors.js';

const SEARCH_LIMIT = 20;

@Injectable()
export class PlacesService {
  constructor(
    @InjectRepository(Place) private readonly places: Repository<Place>,
  ) {}

  /**
   * Places of one district whose name contains `query`; names that start
   * with it come first. Without a query, the district's places by name.
   */
  search(districtId: number, query: string | undefined): Promise<Place[]> {
    const key = query ? placeKey(query) : '';
    const builder = this.places
      .createQueryBuilder('place')
      .where('place.district_id = :districtId', { districtId });
    if (key !== '') {
      // The user's text is matched literally, not as a LIKE pattern.
      const literal = key.replace(/[\\%_]/g, '\\$&');
      builder
        .andWhere('place.name_key LIKE :contains', {
          contains: `%${literal}%`,
        })
        .orderBy('(place.name_key LIKE :prefix)', 'DESC')
        .setParameter('prefix', `${literal}%`);
    }
    return builder
      .addOrderBy('place.name_key', 'ASC')
      .limit(SEARCH_LIMIT)
      .getMany();
  }

  /** An existing place, which must be in `districtId`. */
  async requireInDistrict(id: string, districtId: number): Promise<Place> {
    const place = await this.places.findOneBy({ id });
    if (!place) {
      throw postError(404, 'place_not_found', 'Place not found');
    }
    if (place.districtId !== districtId) {
      throw postError(
        400,
        'place_outside_district',
        'The place is not in your district',
      );
    }
    return place;
  }

  /**
   * The place called `name` in the district, created if it does not exist.
   * The unique constraint settles two users adding the same name at once.
   */
  async findOrCreate(
    manager: EntityManager,
    districtId: number,
    name: string,
    createdBy: string,
  ): Promise<Place> {
    const nameKey = placeKey(name);
    await manager
      .createQueryBuilder()
      .insert()
      .into(Place)
      .values({ districtId, name, nameKey, createdBy })
      .orIgnore()
      .execute();
    return manager.findOneByOrFail(Place, { districtId, nameKey });
  }

  async findByIds(ids: string[]): Promise<Map<string, Place>> {
    if (ids.length === 0) {
      return new Map();
    }
    const found = await this.places.findBy({ id: In(ids) });
    return new Map(found.map((place) => [place.id, place]));
  }
}
