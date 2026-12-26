import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsInt,
  IsIn,
  IsDateString,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  ValidateNested,
  Matches,
  ValidateIf,
} from 'class-validator';

export class TransferInventory {
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(120)
  series?: string;

  @ApiProperty({ required: false }) @IsOptional() @IsInt() @Min(0) @Max(10000)
  volume?: number;

  @ApiProperty({ required: false }) @IsOptional() @IsInt() @Min(0) @Max(10000)
  total?: number;

  @ApiProperty({ required: false }) @IsOptional() @IsInt() @Min(0) @Max(9999999999)
  paid?: number;

  @ApiProperty({ required: false }) @IsOptional() @IsInt() @Min(0) @Max(9999999999)
  value?: number;

  @ApiProperty({ required: false, enum: ['BRL','USD'] })
  @ValidateIf((_, value) => value !== undefined) @IsIn(['BRL','USD'])
  paidCurrency?: 'BRL' | 'USD';

  @ApiProperty({ required: false, enum: ['BRL','USD'] })
  @ValidateIf((_, value) => value !== undefined) @IsIn(['BRL','USD'])
  valueCurrency?: 'BRL' | 'USD';

  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(120)
  source?: string;

  @ApiProperty({ required: false })
  @ValidateIf((_, value) => value !== undefined && value !== '')
  @IsString() @Matches(/^\d{4}-\d{2}-\d{2}$/)
  @IsDateString({ strict: true })
  date?: string;

  @ApiProperty({ required: false, type: [String], maxItems: 1000 })
  @IsOptional() @IsArray() @ArrayMaxSize(1000) @IsString({ each: true })
  @MaxLength(500, { each: true })
  history?: string[];
}

export class TransferItem {
  @ApiProperty({ format: 'uuid' }) @IsUUID() id!: string;
  @ApiProperty({ format: 'uuid' }) @IsUUID() editionId!: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(300)
  title?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(300)
  author?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(160)
  edition?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(120)
  publisher?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(80)
  category?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(120)
  location?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(80)
  condition?: string;
  @ApiProperty({ required: false, type: TransferInventory })
  @IsOptional() @ValidateNested() @Type(() => TransferInventory)
  inventory?: TransferInventory;
}
