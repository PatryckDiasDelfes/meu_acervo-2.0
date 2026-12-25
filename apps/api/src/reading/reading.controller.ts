import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Billing } from '../billing/billing.service.js';
import { Body, Controller, ForbiddenException, Get, HttpCode, Param, ParseUUIDPipe, Put, Query, Req, UseGuards } from '@nestjs/common';
import { Goal } from './dto/goal.dto.js';
import { ManualPages } from './dto/manual-pages.dto.js';
import { MarkChapters } from './dto/mark-chapters.dto.js';
import { MarkRange } from './dto/mark-range.dto.js';
import { MarkVolume } from './dto/mark-volume.dto.js';
import { PageTotals } from './dto/page-totals.dto.js';
import { Progress } from './dto/progress.dto.js';
import { Reading } from './reading.service.js';
import { ReadingDay } from './dto/reading-day.dto.js';
import { Reread } from './dto/reread.dto.js';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';

@ApiTags('Leitura')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('reading')
export class ReadingController {
  constructor(private readonly reading: Reading, private readonly billing: Billing) {}

  @Get('works/:id')
  @ApiOkResponse({ type: Progress })
  progress(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.reading.progress(req.accountId, id);
  }

  @Put('works/:id/chapters')
  @HttpCode(204) @ApiNoContentResponse()
  mark(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string, @Body() input: MarkChapters) {
    return this.reading.mark(req.accountId, id, input);
  }

  @Put('works/:id/range')
  @HttpCode(204) @ApiNoContentResponse()
  async range(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string, @Body() input: MarkRange) {
    if (!req.premium && !(await this.billing.access(req.accountId))) {
      throw new ForbiddenException('A automação por intervalo exige acesso Premium.');
    }
    return this.reading.markRange(req.accountId,id,input);
  }

  @Put('volumes/:id')
  @HttpCode(204) @ApiNoContentResponse()
  volume(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string, @Body() input: MarkVolume) {
    return this.reading.markVolume(req.accountId, id, input);
  }

  @Get('pages')
  @ApiOkResponse({ type: PageTotals })
  totals(@Req() req: AccountRequest, @Query() query: ReadingDay) {
    return this.reading.totals(req.accountId, query.day, query.from, query.to);
  }

  @Put('pages/rereads/:chapter')
  @HttpCode(204) @ApiNoContentResponse()
  reread(@Req() req: AccountRequest, @Param('chapter',ParseUUIDPipe) chapter: string, @Body() input: Reread) {
    return this.reading.recordReread(req.accountId,chapter,input);
  }

  @Put('pages/manual')
  @HttpCode(204) @ApiNoContentResponse()
  manual(@Req() req: AccountRequest, @Body() input: ManualPages) {
    return this.reading.setManual(req.accountId, input);
  }

  @Put('pages/goal')
  @HttpCode(204) @ApiNoContentResponse()
  goal(@Req() req: AccountRequest, @Body() input: Goal) {
    return this.reading.setGoal(req.accountId, input);
  }
}
