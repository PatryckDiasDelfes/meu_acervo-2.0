import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsOptional, IsUUID } from 'class-validator';
import { CatalogQuery } from '../../catalog/dto/catalog-query.dto.js';

export class CopiesQuery extends CatalogQuery {
  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  editionId?: string;
}
