import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  ArrayUnique,
  IsArray,
  IsInt,
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  ValidateIf,
  IsDateString,
  Matches,
  ValidateNested,
} from 'class-validator';

export class InventoryInput {
  @ApiProperty() @IsString() @MaxLength(120) series!: string;
  @ApiProperty() @IsInt() @Min(0) @Max(10000) volume!: number;
  @ApiProperty() @IsInt() @Min(0) @Max(10000) total!: number;
  @ApiProperty({ required: false }) @IsOptional() @IsInt() @Min(0) @Max(1000000) expectedMetadataVersion?: number;
  @ApiProperty() @IsInt() @Min(0) @Max(9999999999) paid!: number;
  @ApiProperty() @IsInt() @Min(0) @Max(9999999999) value!: number;
  @ApiProperty({ required: false, enum: ['BRL','USD'] })
  @ValidateIf((_, value) => value !== undefined) @IsIn(['BRL','USD']) paidCurrency?: 'BRL' | 'USD';
  @ApiProperty({ required: false, enum: ['BRL','USD'] })
  @ValidateIf((_, value) => value !== undefined) @IsIn(['BRL','USD']) valueCurrency?: 'BRL' | 'USD';
  @ApiProperty() @IsString() @MaxLength(120) source!: string;
  @ApiProperty() @IsString() @MaxLength(80) condition!: string;
  @ApiProperty()
  @ValidateIf((_, v) => v !== '')
  @Matches(/^\d{4}-\d{2}-\d{2}$/)
  @IsDateString({ strict: true })
  date!: string;
}

export class BatchInput {
  @ApiProperty({ required: false, type: [String] })
  @ValidateIf((_, v) => v !== undefined)
  @IsArray() @ArrayMaxSize(100) @Matches(/^(?:-|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$/i, { each: true })
  expectedShelves?: string[];
  @ApiProperty({ required: false }) @ValidateIf((_, v) => v !== undefined) @IsUUID() operationId?: string;
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(100)
  @ArrayUnique()
  @IsUUID(undefined, { each: true })
  ids!: string[];
  @ApiProperty() @IsUUID() destination!: string;
  @ApiProperty({ type: String, nullable: true }) @ValidateIf((_, v) => v !== null) @IsUUID() shelf!: string | null;
}

export class BatchConditionItem {
  @ApiProperty() @IsUUID() id!: string;
  @ApiProperty() @IsString() @MaxLength(80) condition!: string;
  @ApiProperty() @IsString() @MaxLength(80) expectedCondition!: string;
}

export class BatchConditionInput {
  @ApiProperty() @IsUUID() operationId!: string;
  @ApiProperty({ type: [BatchConditionItem] })
  @IsArray() @ArrayMinSize(1) @ArrayMaxSize(100)
  @ValidateNested({ each: true }) @Type(() => BatchConditionItem)
  items!: BatchConditionItem[];
}

export class SeriesMetadataItem {
  @ApiProperty() @IsUUID() id!: string;
  @ApiProperty() @IsString() @MaxLength(120) series!: string;
  @ApiProperty() @IsInt() @Min(0) @Max(10000) volume!: number;
  @ApiProperty() @IsInt() @Min(0) @Max(10000) total!: number;
  @ApiProperty() @IsInt() @Min(0) @Max(1000000) expectedVersion!: number;
}

export class BatchSeriesMetadataInput {
  @ApiProperty() @IsUUID() operationId!: string;
  @ApiProperty({ type: [SeriesMetadataItem] })
  @IsArray() @ArrayMinSize(1) @ArrayMaxSize(100) @ArrayUnique((item: SeriesMetadataItem) => item.id)
  @ValidateNested({ each: true }) @Type(() => SeriesMetadataItem)
  items!: SeriesMetadataItem[];
}
