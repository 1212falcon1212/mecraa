import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Put,
  Query,
  UnauthorizedException,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import type { AuthContext } from '../auth/auth-context.js';
import { DistrictResponseDto } from '../geo/dto/district-response.dto.js';
import type { PublicProfileDto } from './dto/public-profile.dto.js';
import { SetDistrictDto } from './dto/set-district.dto.js';
import { UpdateProfileDto } from './dto/update-profile.dto.js';
import {
  UsernameAvailabilityDto,
  UsernameAvailabilityQueryDto,
} from './dto/username-availability.dto.js';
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

  @Patch('me')
  async updateProfile(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: UpdateProfileDto,
  ): Promise<UserResponseDto> {
    const user = await this.usersService.updateProfile(auth.userId, dto);
    return this.usersService.toResponse(user);
  }

  @Get('username-availability')
  usernameAvailability(
    @CurrentAuth() auth: AuthContext,
    @Query() query: UsernameAvailabilityQueryDto,
  ): Promise<UsernameAvailabilityDto> {
    return this.usersService.checkUsername(auth.userId, query.username);
  }

  @Get('by-username/:username')
  publicProfile(
    @Param('username') username: string,
  ): Promise<PublicProfileDto> {
    return this.usersService.findPublicProfile(username);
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
