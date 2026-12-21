import { ExternalEdition, IsbnLookupService } from './isbn-lookup.service.js';
import { ApiBearerAuth, ApiNotFoundResponse, ApiOkResponse, ApiQuery, ApiServiceUnavailableResponse, ApiTags } from '@nestjs/swagger';
import { CatalogPage } from './dto/catalog-page.dto.js';
import { CatalogQuery } from './dto/catalog-query.dto.js';
import { CatalogService } from './catalog.service.js';
import { Controller, Get, Query, Req, UseGuards } from '@nestjs/common';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';

@ApiTags('Catálogo')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('catalog/editions')
export class CatalogController {
  constructor(private readonly catalog: CatalogService, private readonly isbnLookup: IsbnLookupService) {}

  @Get('isbn-lookup')
  @ApiQuery({ name: 'isbn', type: String, required: true })
  @ApiOkResponse({ type: ExternalEdition })
  @ApiNotFoundResponse({ description: 'ISBN ausente da fonte externa.' })
  @ApiServiceUnavailableResponse({ description: 'Fonte externa temporariamente indisponível.' })
  lookup(@Req() request: AccountRequest, @Query('isbn') isbn: unknown) {
    return this.isbnLookup.lookup(
      typeof isbn === 'string' && isbn.length <= 80 ? isbn : '',
      request.accountId,
    );
  }

  @Get()
  @ApiOkResponse({ type: CatalogPage })
  search(@Req() request: AccountRequest, @Query() query: CatalogQuery) {
    return this.catalog.search(request.accountId, query);
  }
}
