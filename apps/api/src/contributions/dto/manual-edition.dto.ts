import { ApiProperty } from '@nestjs/swagger';
import { EditorialFields } from './editorial-fields.dto.js';
import { IsUUID, IsOptional, IsString, MaxLength, IsBoolean, IsIn, IsInt, Min } from 'class-validator';
import { Transform } from 'class-transformer';
import { clean } from './clean.js';

export class ManualEdition extends EditorialFields {
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(200) author?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsBoolean() externalCover?: boolean;
  @ApiProperty({ required: false }) @Transform(clean) @IsOptional() @IsString() @MaxLength(250) subtitle?: string;
  @ApiProperty({ required: false, enum: ['standard','two_in_one','three_in_one','omnibus','remix','special','box','other'] })
  @IsOptional() @IsIn(['standard','two_in_one','three_in_one','omnibus','remix','special','box','other'])
  editorialFormat?: string;
  @ApiProperty({ required: false }) @Transform(clean) @IsOptional() @IsString() @MaxLength(80) editorialFormatLabel?: string;
  @ApiProperty({ required: false }) @Transform(clean) @IsOptional() @IsString() @MaxLength(32) volumeNumber?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsInt() @Min(1) originalVolumeStart?: number;
  @ApiProperty({ required: false }) @IsOptional() @IsInt() @Min(1) originalVolumeEnd?: number;
  @ApiProperty({ format: 'uuid' }) @IsUUID() editionId!: string;
}
