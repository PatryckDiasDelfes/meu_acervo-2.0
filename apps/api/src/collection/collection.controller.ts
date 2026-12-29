import { SyncInput } from './dto/sync.dto.js';
import { RevisionInput } from './dto/revision.dto.js';
import { PageQuery } from '../catalog/dto/page-query.dto.js';
import { InventoryInput, BatchInput, BatchConditionInput, BatchSeriesMetadataInput } from './dto/inventory.dto.js';
import { Acervo } from './dto/acervo.dto.js';
import { AcervoInput } from './dto/acervo-input.dto.js';
import { ApiBearerAuth, ApiOkResponse, ApiQuery, ApiTags } from '@nestjs/swagger';
import { Body, Controller, Get, Param, ParseUUIDPipe, Put, Query, Req, UseGuards } from '@nestjs/common';
import { CollectionService } from './collection.service.js';
import { CopiesPage } from './dto/copies-page.dto.js';
import { CopiesQuery } from './dto/copies-query.dto.js';
import { Registration } from './dto/registration.dto.js';
import { RegistrationInput } from './dto/registration-input.dto.js';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';

@ApiTags('Acervo')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('collection/acervos')
export class CollectionController {
  constructor(private readonly collection: CollectionService) {}

  @Get()
  @ApiOkResponse({ type: [Acervo] })
  @ApiQuery({ name: 'revisions', required: false, enum: ['1'] })
  list(@Req() request: AccountRequest, @Query('revisions') revisions?: string) {
    if (revisions === '1') return this.collection.revisions(request.accountId);
    return this.collection.list(request.accountId);
  }

  @Put(':acervoId')
  @ApiOkResponse({ type: Acervo })
  create(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) id: string,
    @Body() input: AcervoInput,
  ) {
    return this.collection.create(request.accountId, id, input);
  }

  @Put(':acervoId/sync')
  syncPage(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) id: string,
    @Body() input: SyncInput,
  ) {
    return this.collection.syncPage(request.accountId, id, input);
  }

  @Get(':acervoId/copies')
  @ApiOkResponse({ type: CopiesPage })
  copies(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) id: string,
    @Query() query: CopiesQuery,
  ) {
    return this.collection.copies(request.accountId, id, query);
  }

  @Put(':acervoId/shelves/:shelfId/remove')
  removeShelf(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervoId: string,
    @Param('shelfId', ParseUUIDPipe) shelfId: string,
  ) {
    return this.collection.removeShelf(request.accountId, acervoId, shelfId);
  }

  @Put(':acervoId/shelves/:shelfId/name')
  renameShelf(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervoId: string,
    @Param('shelfId', ParseUUIDPipe) shelfId: string,
    @Body() input: AcervoInput,
  ) {
    return this.collection.renameShelf(request.accountId, acervoId, shelfId, input.name);
  }

  @Put(':acervoId/copies/:copy/revisions/:id')
  revise(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervo: string,
    @Param('copy', ParseUUIDPipe) copy: string,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: RevisionInput,
  ) {
    return this.collection.revise(request.accountId, acervo, copy, id, input);
  }

  @Put(':acervoId/batch')
  batch(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervoId: string,
    @Body() input: BatchInput,
  ) {
    return this.collection.batch(request.accountId, acervoId, input);
  }

  @Put(':acervoId/batch-series-metadata')
  batchSeriesMetadata(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervoId: string,
    @Body() input: BatchSeriesMetadataInput,
  ) {
    return this.collection.batchSeriesMetadata(request.accountId, acervoId, input);
  }

  @Put(':acervoId/batch-condition')
  batchCondition(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervoId: string,
    @Body() input: BatchConditionInput,
  ) {
    return this.collection.batchCondition(request.accountId, acervoId, input);
  }

  @Put(':acervoId/copies/:copy/inventory/:id')
  saveInventory(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervoId: string,
    @Param('copy', ParseUUIDPipe) copy: string,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: InventoryInput,
  ) {
    return this.collection.saveInventory(request.accountId, acervoId, copy, id, input);
  }

  @Get(':acervoId/copies/:copy/inventory')
  copyInventory(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervoId: string,
    @Param('copy', ParseUUIDPipe) copy: string,
  ) {
    return this.collection.inventory(request.accountId, acervoId, copy);
  }

  @Get(':acervoId/inventory')
  inventory(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervoId: string,
    @Query() query: PageQuery,
  ) {
    return this.collection.inventory(request.accountId, acervoId, undefined, query.offset);
  }

  @Put(':acervoId/copies/:copyId/destination/:destinationId')
  move(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) source: string,
    @Param('copyId', ParseUUIDPipe) copy: string,
    @Param('destinationId', ParseUUIDPipe) destination: string,
  ) {
    return this.collection.move(request.accountId, source, copy, destination);
  }

  @Put(':acervoId/registrations/:registrationId')
  @ApiOkResponse({ type: Registration })
  register(
    @Req() request: AccountRequest,
    @Param('acervoId', ParseUUIDPipe) acervoId: string,
    @Param('registrationId', ParseUUIDPipe) id: string,
    @Body() input: RegistrationInput,
  ) {
    return this.collection.register(request.accountId, acervoId, id, input);
  }
}
