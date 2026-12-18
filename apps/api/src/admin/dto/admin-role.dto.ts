import { ApiProperty } from '@nestjs/swagger';
import { IsEmail, IsIn, IsString, MaxLength } from 'class-validator';

export class AdminRoleDto {
  @ApiProperty({ format: 'email', maxLength: 254 })
  @IsEmail()
  @MaxLength(254)
  declare email: string;

  @ApiProperty({ enum: ['user', 'admin'] })
  @IsString()
  @IsIn(['user', 'admin'])
  declare role: 'user' | 'admin';
}
