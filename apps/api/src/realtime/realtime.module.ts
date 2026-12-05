import { Module } from '@nestjs/common';
import { RealtimeHub } from './realtime.hub.js';

/** The open sockets, shared by every module that pushes events. */
@Module({
  providers: [RealtimeHub],
  exports: [RealtimeHub],
})
export class RealtimeModule {}
