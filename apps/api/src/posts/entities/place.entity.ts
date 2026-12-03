import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryGeneratedColumn,
} from 'typeorm';

/** A venue users tag posts with: a name inside a district, no coordinates. */
@Entity({ name: 'places' })
export class Place {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'district_id', type: 'integer' })
  districtId: number;

  @Column({ type: 'varchar', length: 80 })
  name: string;

  /** Normalised name; unique within the district. See `placeKey`. */
  @Column({ name: 'name_key', type: 'varchar', length: 80 })
  nameKey: string;

  @Column({ name: 'created_by', type: 'uuid', nullable: true })
  createdBy: string | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

/** Collapses runs of whitespace and trims. */
export function cleanPlaceName(name: string): string {
  return name.trim().replace(/\s+/g, ' ');
}

/** The form place names are compared in: Turkish lower case, single spaces. */
export function placeKey(name: string): string {
  return cleanPlaceName(name).toLocaleLowerCase('tr-TR');
}
