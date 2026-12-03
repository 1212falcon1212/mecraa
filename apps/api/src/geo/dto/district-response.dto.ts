import type { District } from '../district.entity.js';

export class DistrictResponseDto {
  id: number;
  name: string;
  provinceCode: number;
  provinceName: string;

  static from(district: District): DistrictResponseDto {
    const dto = new DistrictResponseDto();
    dto.id = district.id;
    dto.name = district.name;
    dto.provinceCode = district.provinceCode;
    dto.provinceName = district.provinceName;
    return dto;
  }
}

export class ProvinceResponseDto {
  code: number;
  name: string;
}
