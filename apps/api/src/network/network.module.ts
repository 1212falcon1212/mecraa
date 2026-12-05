import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { NotificationsModule } from '../notifications/notifications.module.js';
import { UsersModule } from '../users/users.module.js';
import { Block } from './block.entity.js';
import { Connection } from './connection.entity.js';
import { NetworkController, ProfilesController } from './network.controller.js';
import { NetworkService } from './network.service.js';

@Module({
  imports: [
    TypeOrmModule.forFeature([Connection, Block]),
    UsersModule,
    NotificationsModule,
  ],
  controllers: [NetworkController, ProfilesController],
  providers: [NetworkService],
  exports: [NetworkService],
})
export class NetworkModule {}
