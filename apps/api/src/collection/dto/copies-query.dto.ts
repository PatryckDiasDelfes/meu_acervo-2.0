import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsOptional, IsUUID, IsIn } from 'class-validator';
import { CatalogQuery } from '../../catalog/dto/catalog-query.dto.js';

export class CopiesQuery extends CatalogQuery {
  @ApiPropertyOptional({enum:['1']}) @IsOptional() @IsIn(['1']) includeArchived?: string;

  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  editionId?: string;
}
