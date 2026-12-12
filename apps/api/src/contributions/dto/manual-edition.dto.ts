import { ApiProperty } from '@nestjs/swagger';
import { EditorialFields } from './editorial-fields.dto.js';
import { IsUUID, IsOptional, IsString, MaxLength, IsBoolean } from 'class-validator';

export class ManualEdition extends EditorialFields {
  @ApiProperty({required:false}) @IsOptional() @IsString() @MaxLength(200) author?: string;
  @ApiProperty({required:false}) @IsOptional() @IsBoolean() externalCover?: boolean;
  @ApiProperty({ format: 'uuid' }) @IsUUID() editionId!: string;
}
