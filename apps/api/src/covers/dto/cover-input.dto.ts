import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsBase64, IsBoolean, IsOptional, MaxLength } from 'class-validator';
import { coverBodyCeiling } from '../../config/product.js';

export class CoverInput {
  @ApiProperty({ format: 'byte' })
  @IsBase64() @MaxLength(4 * Math.ceil(coverBodyCeiling / 3))
  data!: string;
}

export class CopyCoverInput extends CoverInput {
  @ApiPropertyOptional({ description: 'Preserva a capa individual que já existe.' })
  @IsOptional() @IsBoolean()
  ifMissing?: boolean;
}
