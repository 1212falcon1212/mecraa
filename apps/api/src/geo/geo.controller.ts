import {
  Controller,
  Get,
  Param,
  ParseIntPipe,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import {
  DistrictResponseDto,
  ProvinceResponseDto,
} from './dto/district-response.dto.js';
import { GeoService } from './geo.service.js';

/** Lists for picking a district by hand when location is unavailable. */
@Controller('geo')
@UseGuards(AccessTokenGuard)
export class GeoController {
  constructor(private readonly geoService: GeoService) {}

  @Get('provinces')
  provinces(): Promise<ProvinceResponseDto[]> {
    return this.geoService.listProvinces();
  }

  @Get('provinces/:code/districts')
  async districts(
    @Param('code', ParseIntPipe) code: number,
  ): Promise<DistrictResponseDto[]> {
    const districts = await this.geoService.listDistricts(code);
    return districts.map((district) => DistrictResponseDto.from(district));
  }
}
