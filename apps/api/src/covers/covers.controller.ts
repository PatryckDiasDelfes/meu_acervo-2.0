import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Body, Controller, Get, Header, Param, ParseUUIDPipe, Put, Req, StreamableFile, UseGuards } from '@nestjs/common';
import { CoverInput, CopyCoverInput, RemoveCopyCoverInput } from './dto/cover-input.dto.js';
import { Covers } from './covers.service.js';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';
import { productConfig } from '../config/product.js';

@ApiTags('Capas privadas')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('catalog/editions/:edition/cover')
export class CoversController {
  constructor(private readonly covers: Covers) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ schema:{ type:'string',format:'binary' } })
  async get(@Req() req: AccountRequest,@Param('edition',ParseUUIDPipe) edition: string) {
    return new StreamableFile(await this.covers.get(req.accountId,edition),{type:'image/webp'});
  }

  @Put()
  save(@Req() req: AccountRequest,@Param('edition',ParseUUIDPipe) edition: string,@Body() input: CoverInput) {
    return this.covers.save(req.accountId,edition,input);
  }
}

@ApiTags('Capas privadas')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('catalog/covers')
export class CoverSettingsController {
  @Get('settings')
  settings() { return { maxBytes: productConfig().coverMaxBytes }; }
}

@ApiTags('Capas privadas')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('collection/copies/:copy/cover')
export class CopyCoversController {
  constructor(private readonly covers: Covers) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ schema: { type: 'string', format: 'binary' } })
  async get(@Req() req: AccountRequest, @Param('copy', ParseUUIDPipe) copy: string) {
    const image = await this.covers.get(req.accountId, copy, 'copy');
    return new StreamableFile(image, { type: 'image/webp' });
  }

  @Get('version')
  @Header('Cache-Control', 'private, no-store')
  version(@Req() req: AccountRequest, @Param('copy', ParseUUIDPipe) copy: string) {
    return this.covers.copyVersion(req.accountId, copy);
  }

  @Put('remove')
  remove(@Req() req: AccountRequest, @Param('copy', ParseUUIDPipe) copy: string, @Body() input: RemoveCopyCoverInput) {
    return this.covers.removeCopy(req.accountId, copy, input.expectedVersion);
  }

  @Put()
  save(@Req() req: AccountRequest, @Param('copy', ParseUUIDPipe) copy: string, @Body() input: CopyCoverInput) {
    return this.covers.save(req.accountId, copy, input, 'copy', input.ifMissing, input.expectedVersion);
  }
}
