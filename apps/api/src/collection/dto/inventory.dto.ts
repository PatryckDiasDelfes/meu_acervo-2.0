import { ApiProperty } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  ArrayUnique,
  IsArray,
  IsInt,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  ValidateIf,
  IsDateString,
  Matches,
} from 'class-validator';

export class InventoryInput {
  @ApiProperty() @IsString() @MaxLength(120) series!: string;
  @ApiProperty() @IsInt() @Min(0) @Max(10000) volume!: number;
  @ApiProperty() @IsInt() @Min(0) @Max(10000) total!: number;
  @ApiProperty() @IsInt() @Min(0) @Max(9999999999) paid!: number;
  @ApiProperty() @IsInt() @Min(0) @Max(9999999999) value!: number;
  @ApiProperty() @IsString() @MaxLength(120) source!: string;
  @ApiProperty() @IsString() @MaxLength(80) condition!: string;
  @ApiProperty()
  @ValidateIf((_, v) => v !== '')
  @Matches(/^\d{4}-\d{2}-\d{2}$/)
  @IsDateString({ strict: true })
  date!: string;

  @ApiProperty({ type: [String], required: false, maxItems: 100 })
  @ValidateIf((_, value) => value !== undefined)
  @IsArray() @ArrayMaxSize(100) @IsString({ each: true }) @MaxLength(500, { each: true })
  history?: string[];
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
