import { IsInt, IsNumber, IsOptional, Max, Min } from 'class-validator';

/**
 * Either a position (`latitude` and `longitude`) or a `districtId` picked by
 * hand. The position is resolved to a district and then discarded.
 */
export class SetDistrictDto {
  @IsOptional()
  @IsNumber()
  @Min(-90)
  @Max(90)
  latitude?: number;

  @IsOptional()
  @IsNumber()
  @Min(-180)
  @Max(180)
  longitude?: number;

  @IsOptional()
  @IsInt()
  @Min(1)
  districtId?: number;
}
