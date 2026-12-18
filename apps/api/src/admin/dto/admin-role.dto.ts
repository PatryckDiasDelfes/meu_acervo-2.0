import { IsEmail, IsIn, IsString, MaxLength } from 'class-validator';

export class AdminRoleDto {
  @IsEmail()
  @MaxLength(254)
  declare email: string;

  @IsString()
  @IsIn(['user', 'admin'])
  declare role: 'user' | 'admin';
}
