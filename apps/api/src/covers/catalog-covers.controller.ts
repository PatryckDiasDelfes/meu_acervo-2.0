import {
  BadRequestException, Body, ConflictException, Controller, ForbiddenException,
  Get, Header, NotFoundException, Param, ParseUUIDPipe, Put, Query, Req, StreamableFile, UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProperty, ApiQuery, ApiTags } from '@nestjs/swagger';
import { Equals, IsString, MaxLength, ValidateIf } from 'class-validator';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';
import { Database } from '../database/database.module.js';
import { Review } from '../contributions/dto/review.dto.js';
import { Covers } from './covers.service.js';

class ShareCoverConsent {
  @ApiProperty({ enum: [true] })
  @Equals(true)
  consent!: true;
}

class CoverReview extends Review {
  @ApiProperty({ required: false, maxLength: 500, description: 'Obrigatório ao recusar uma capa.' })
  @ValidateIf((input: CoverReview) => input.status === 'rejected')
  @IsString()
  @MaxLength(500)
  reason?: string;
}

const imageResponse = { schema: { type: 'string', format: 'binary' } };

@ApiTags('Capas do catálogo')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('catalog')
export class CatalogCoversController {
  constructor(private readonly db: Database, private readonly covers: Covers) {}

  @Put('shared-covers/:edition')
  async submit(
    @Req() req: AccountRequest,
    @Param('edition', ParseUUIDPipe) edition: string,
    @Body() input: ShareCoverConsent,
  ) {
    if (input.consent !== true) throw new BadRequestException('Autorize o envio da capa.');
    const image = await this.covers.get(req.accountId, edition);
    if (image.length > 2097152) throw new BadRequestException('A capa excede 2 MiB.');
    return this.db.asUser(req.accountId, async db => {
      const result = await db.query<{ id: string }>(`
        insert into catalog.cover_requests (edition_id, owner_id, isbn, image)
        select e.id, $1, e.isbn, $3 from catalog.editions e
          join catalog.works w on w.id=e.work_id
        where e.id=$2 and w.publication='published'
        on conflict (owner_id, edition_id) where status='pending' do nothing
        returning id
      `, [req.accountId, edition, image]);
      if (result.rowCount) return { id: result.rows[0].id, status: 'pending' };
      const pending = await db.query<{ id: string }>(`
        select id from catalog.cover_requests where owner_id=$1 and edition_id=$2 and status='pending'
      `, [req.accountId, edition]);
      if (pending.rows[0]) return { id: pending.rows[0].id, status: 'pending' };
      throw new NotFoundException('Publique a edição no catálogo antes de contribuir com a capa.');
    }, { serialize: true });
  }

  @Get('shared-covers/:edition')
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse(imageResponse)
  async lookup(@Req() req: AccountRequest, @Param('edition', ParseUUIDPipe) edition: string) {
    const image = await this.db.asUser(req.accountId, async db => {
      const { rows } = await db.query<{ image: Buffer }>(`
        select r.image from catalog.cover_requests r
        join catalog.editions e on e.id=r.edition_id
        join catalog.works w on w.id=e.work_id
        where r.edition_id=$1 and r.status='approved' and w.publication='published'
          and e.isbn is not distinct from r.isbn
        order by r.reviewed_at desc, r.id desc limit 1
      `, [edition]);
      return rows[0]?.image;
    });
    if (!image) throw new NotFoundException('A edição ainda não tem capa aprovada.');
    return new StreamableFile(image, { type: 'image/webp' });
  }

  @Get('cover-requests')
  @ApiQuery({ name: 'editionId', required: false, schema: { type: 'string', format: 'uuid' } })
  @Header('Cache-Control', 'private, no-store')
  own(
    @Req() req: AccountRequest,
    @Query('editionId', new ParseUUIDPipe({ optional: true })) edition?: string,
  ) {
    return this.list(req.accountId, false, edition);
  }

  @Get('cover-requests/moderation')
  @Header('Cache-Control', 'private, no-store')
  queue(@Req() req: AccountRequest) {
    this.requireModerator(req);
    return this.list(req.accountId, true);
  }

  private list(owner: string, moderate: boolean, edition?: string) {
    return this.db.asUser(owner, async db => (await db.query(`
      select r.id, r.edition_id as "editionId", w.title, e.label, e.publisher, r.isbn, r.status,
        r.rejection_reason as "rejectionReason", (r.owner_id=$1) as own
      from catalog.cover_requests r join catalog.editions e on e.id=r.edition_id
        join catalog.works w on w.id=e.work_id
      where ${moderate ? "r.status='pending'" : 'r.owner_id=$1'}
        and ($2::uuid is null or r.edition_id=$2)
      order by r.consented_at desc, r.id desc limit 100
    `, [owner, edition ?? null])).rows, moderate ? { catalogModerator: true } : undefined);
  }

  @Get('cover-requests/:id/image')
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse(imageResponse)
  async preview(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string) {
    this.requireModerator(req);
    const image = await this.db.asUser(req.accountId, async db => {
      const { rows } = await db.query<{ image: Buffer }>(
        "select image from catalog.cover_requests where id=$1 and status='pending'", [id],
      );
      return rows[0]?.image;
    }, { catalogModerator: true });
    if (!image) throw new NotFoundException('Capa indisponível para revisão.');
    return new StreamableFile(image, { type: 'image/webp' });
  }

  @Put('cover-requests/:id/review')
  async review(
    @Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string, @Body() input: CoverReview,
  ) {
    this.requireModerator(req);
    const reason = input.status === 'rejected' ? input.reason?.trim() : null;
    if (input.status === 'rejected' && !reason) {
      throw new BadRequestException('Informe o motivo da recusa.');
    }
    return this.db.asUser(req.accountId, async db => {
      const result = await db.query(`
        update catalog.cover_requests r
        set status=$2, reviewed_at=now(), reviewer_id=$3, rejection_reason=$4,
          image=case when $2='rejected' then null else r.image end
        where r.id=$1 and r.status='pending' and r.owner_id<>$3
          and ($2='rejected' or exists (
            select 1 from catalog.editions e join catalog.works w on w.id=e.work_id
            where e.id=r.edition_id and w.publication='published' and e.isbn is not distinct from r.isbn
          ))
      `, [id, input.status, req.accountId, reason]);
      if (!result.rowCount) throw new ConflictException('A solicitação mudou ou pertence à sua conta.');
      return { status: input.status };
    }, { catalogModerator: true });
  }

  @Put('cover-requests/:id/withdraw')
  async withdraw(@Req() req: AccountRequest, @Param('id', ParseUUIDPipe) id: string) {
    await this.db.asUser(req.accountId, db => db.query(
      'delete from catalog.cover_requests where id=$1 and owner_id=$2', [id, req.accountId],
    ), { serialize: true });
    return { withdrawn: true };
  }

  private requireModerator(req: AccountRequest) {
    if (!req.catalogModerator) throw new ForbiddenException('Acesso de moderação necessário.');
  }
}
