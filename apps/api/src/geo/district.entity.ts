import { Column, Entity, PrimaryGeneratedColumn } from 'typeorm';

/**
 * A district (ilçe). The PostGIS `boundary` column is deliberately not
 * mapped: it is large and only ever used inside spatial queries.
 */
@Entity({ name: 'districts' })
export class District {
  @PrimaryGeneratedColumn('identity', { generatedIdentity: 'ALWAYS' })
  id: number;

  /** Licence plate code of the province (il), 1 to 81. */
  @Column({ name: 'province_code', type: 'smallint' })
  provinceCode: number;

  @Column({ name: 'province_name', type: 'varchar', length: 40 })
  provinceName: string;

  @Column({ type: 'varchar', length: 60 })
  name: string;
}
