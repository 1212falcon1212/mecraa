import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { District } from './district.entity.js';
import { GeoController } from './geo.controller.js';
import { GeoService } from './geo.service.js';

@Module({
  imports: [TypeOrmModule.forFeature([District])],
  controllers: [GeoController],
  providers: [GeoService],
  exports: [GeoService],
})
export class GeoModule {}
