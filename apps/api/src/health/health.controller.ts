import { Controller, Get, ServiceUnavailableException } from '@nestjs/common';
import { HealthService } from './health.service.js';

export interface HealthResponse {
  status: 'ok' | 'error';
  database: 'up' | 'down';
}

@Controller('health')
export class HealthController {
  constructor(private readonly healthService: HealthService) {}

  @Get()
  async check(): Promise<HealthResponse> {
    if (!(await this.healthService.isDatabaseUp())) {
      const body: HealthResponse = { status: 'error', database: 'down' };
      throw new ServiceUnavailableException(body);
    }

    return { status: 'ok', database: 'up' };
  }
}
