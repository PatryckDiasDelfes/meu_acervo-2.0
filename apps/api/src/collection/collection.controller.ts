import { Acervo } from './dto/acervo.dto.js';
import { AcervoInput } from './dto/acervo-input.dto.js';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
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
  list(@Req() request: AccountRequest) {
    return this.collection.list(request.accountId);
  }

  @Put(':acervoId')
  @ApiOkResponse({ type: Acervo })
  create(@Req() request: AccountRequest, @Param('acervoId', ParseUUIDPipe) id: string, @Body() input: AcervoInput) {
    return this.collection.create(request.accountId, id, input);
  }

  @Get(':acervoId/copies')
  @ApiOkResponse({ type: CopiesPage })
  copies(@Req() request: AccountRequest, @Param('acervoId', ParseUUIDPipe) id: string, @Query() query: CopiesQuery) {
    return this.collection.copies(request.accountId, id, query);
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
