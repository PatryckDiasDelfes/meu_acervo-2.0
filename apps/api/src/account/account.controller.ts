import type { Response } from 'express';
import { AccountService } from './account.service.js';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Body, Controller, Get, Header, Put, Req, Res, UseGuards } from '@nestjs/common';
import { DeletionConfirmation } from './dto/deletion-confirmation.dto.js';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';

@ApiTags('Conta e privacidade')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('account')
export class AccountController {
  constructor(private readonly account: AccountService) {}

  @Put('deletion')
  erase(@Req() req: AccountRequest, @Body() input: DeletionConfirmation) {
    return this.account.erase(req, input);
  }

  @Get('export')
  @Header('Cache-Control', 'private, no-store')
  export(@Req() req: AccountRequest) {
    return this.account.export(req);
  }

  @Get('export/archive')
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ schema: { type:'string', format:'binary' } })
  async exportArchive(
    @Req() req: AccountRequest,
    @Res({ passthrough: true }) response: Response,
  ) {
    const controller = new AbortController();
    const close = () => controller.abort();
    response.once('close', close);
    try {
      const archive = await this.account.exportArchive(req, controller.signal);
      archive.getStream().once('close', () => response.off('close', close));
      return archive;
    } catch (error) {
      response.off('close', close);
      throw error;
    }
  }
}
