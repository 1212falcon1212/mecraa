import {
  Body,
  Controller,
  Get,
  Put,
  UnauthorizedException,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import type { AuthContext } from '../auth/auth-context.js';
import { DistrictResponseDto } from '../geo/dto/district-response.dto.js';
import { SetDistrictDto } from './dto/set-district.dto.js';
import type { UserResponseDto } from './dto/user-response.dto.js';
import { UsersService } from './users.service.js';

@Controller('users')
@UseGuards(AccessTokenGuard)
export class UsersController {
  constructor(private readonly usersService: UsersService) {}

  @Get('me')
  async me(@CurrentAuth() auth: AuthContext): Promise<UserResponseDto> {
    const user = await this.usersService.findById(auth.userId);
    if (!user) {
      throw new UnauthorizedException();
    }
    return this.usersService.toResponse(user);
  }

  @Put('me/district')
  async setDistrict(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: SetDistrictDto,
  ): Promise<DistrictResponseDto> {
    const district = await this.usersService.setDistrict(auth.userId, dto);
    return DistrictResponseDto.from(district);
  }
}
