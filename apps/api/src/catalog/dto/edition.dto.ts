import { ApiProperty } from '@nestjs/swagger';
import { categories, type Category } from '../catalog.constants.js';
import type { EditorialFormat } from '../isbn-lookup.service.js';

export class Edition {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare workId: string;
  @ApiProperty({ type: String, nullable: true, required: false }) declare author?: string | null;
  @ApiProperty({ type: Boolean, required: false }) declare externalCover?: boolean;
  @ApiProperty() declare title: string;
  @ApiProperty({ type: String, required: false }) declare subtitle?: string;
  @ApiProperty({ enum: categories }) declare category: Category;
  @ApiProperty() declare label: string;
  @ApiProperty() declare isPrivate: boolean;
  @ApiProperty({ type: String, nullable: true }) declare publisher: string | null;
  @ApiProperty({ type: String, nullable: true }) declare isbn: string | null;
  @ApiProperty({ enum: ['standard', 'two_in_one', 'three_in_one', 'omnibus', 'remix', 'special', 'box', 'other'], required: false }) declare editorialFormat?: EditorialFormat;
  @ApiProperty({ type: String, required: false }) declare volumeNumber?: string;
  @ApiProperty({ type: Number, required: false }) declare originalVolumeStart?: number;
  @ApiProperty({ type: Number, required: false }) declare originalVolumeEnd?: number;
  @ApiProperty({ type: String, required: false }) declare editorialFormatLabel?: string;
  @ApiProperty({ type: [String], required: false }) declare metadataSources?: string[];
  @ApiProperty({ enum: ['unknown', 'manual', 'external'], required: false }) declare metadataOrigin?: 'unknown' | 'manual' | 'external';
}
