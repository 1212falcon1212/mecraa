import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { District } from './district.entity.js';
import type { ProvinceResponseDto } from './dto/district-response.dto.js';

/**
 * How far outside every boundary a position may be and still resolve to the
 * nearest district. Covers piers, shorelines and simplified borders.
 */
export const BOUNDARY_TOLERANCE_METERS = 2000;

@Injectable()
export class GeoService {
  constructor(
    @InjectRepository(District)
    private readonly districts: Repository<District>,
  ) {}

  /**
   * Finds the district containing a position, or the nearest one within
   * {@link BOUNDARY_TOLERANCE_METERS}. The coordinates are used for this
   * query only; nothing about them is stored or logged.
   */
  resolve(latitude: number, longitude: number): Promise<District | null> {
    return this.districts
      .createQueryBuilder('district')
      .where(
        `ST_DWithin(
          district.boundary,
          ST_SetSRID(ST_MakePoint(:longitude, :latitude), 4326)::geography,
          :tolerance
        )`,
      )
      .orderBy(
        `ST_Distance(
          district.boundary,
          ST_SetSRID(ST_MakePoint(:longitude, :latitude), 4326)::geography
        )`,
      )
      .setParameters({
        latitude,
        longitude,
        tolerance: BOUNDARY_TOLERANCE_METERS,
      })
      .limit(1)
      .getOne();
  }

  findDistrictById(id: number): Promise<District | null> {
    return this.districts.findOneBy({ id });
  }

  async listProvinces(): Promise<ProvinceResponseDto[]> {
    const rows = await this.districts
      .createQueryBuilder('district')
      .select('district.province_code', 'code')
      .addSelect('MIN(district.province_name)', 'name')
      .groupBy('district.province_code')
      .getRawMany<{ code: number; name: string }>();
    return sortByTurkishName(
      rows.map((row) => ({ code: Number(row.code), name: row.name })),
    );
  }

  async listDistricts(provinceCode: number): Promise<District[]> {
    return sortByTurkishName(await this.districts.findBy({ provinceCode }));
  }
}

const turkish = new Intl.Collator('tr');

/** Sorts in Turkish alphabetical order (ç after c, ı before i, ...). */
function sortByTurkishName<T extends { name: string }>(items: T[]): T[] {
  return items.sort((a, b) => turkish.compare(a.name, b.name));
}
