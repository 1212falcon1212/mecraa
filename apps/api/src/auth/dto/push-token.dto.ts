import { IsString, MaxLength, MinLength } from 'class-validator';

export class PushTokenDto {
  /** The token the push provider gave this installation of the app. */
  @IsString()
  @MinLength(1)
  @MaxLength(4096)
  token: string;
}
