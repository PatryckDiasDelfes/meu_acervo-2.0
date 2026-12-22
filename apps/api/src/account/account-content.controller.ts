import { BadRequestException, Body, Controller, ForbiddenException, Get, Header,
  NotFoundException, Param, ParseUUIDPipe, Put, Query, Req, ServiceUnavailableException, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { IsBoolean, IsString, MaxLength, ValidateIf } from 'class-validator';
import sharp from 'sharp';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';
import { Database } from '../database/database.module.js';

class ReviewInput {
  @ApiProperty({ maxLength: 2000 })
  @IsString()
  @MaxLength(2000)
  value!: string;

  @ApiPropertyOptional()
  @ValidateIf((_object, value: unknown) => value !== undefined)
  @IsBoolean()
  onlyIfAbsent?: boolean;
}

class PhotoInput {
  @ApiProperty({ maxLength: 333336 })
  @IsString()
  @MaxLength(333336)
  value!: string;

  @ApiPropertyOptional()
  @ValidateIf((_object, value: unknown) => value !== undefined)
  @IsBoolean()
  onlyIfAbsent?: boolean;
}

class ContentResponse {
  @ApiProperty({
    type: String,
    nullable: true,
    description: 'Nulo quando ainda não foi cadastrado, vazio quando foi removido.',
  })
  value!: string | null;
}

@ApiTags('Conta e privacidade')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('account')
export class AccountContentController {
  constructor(private readonly database: Database) {}

  private owner(req: AccountRequest, owner: string) {
    if (req.accountId !== owner) throw new ForbiddenException('A conta ativa mudou.');
    return req.accountId;
  }

  @Get('profile-photo')
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ type: ContentResponse })
  photo(@Req() req: AccountRequest, @Query('owner') owner: string) {
    return this.content(this.owner(req, owner), null);
  }

  @Put('profile-photo')
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ type: ContentResponse })
  async savePhoto(@Req() req: AccountRequest, @Query('owner') owner: string, @Body() input: PhotoInput) {
    const account = this.owner(req, owner);
    let value = '';
    if (input.value) {
      try {
        const source = Buffer.from(input.value, 'base64');
        if (source.length > 250000 || source.toString('base64') !== input.value) throw new Error();
        const image = sharp(source, { limitInputPixels: 2000000, failOn: 'error' });
        const { format } = await image.metadata();
        if (!['jpeg', 'png', 'webp', 'heif'].includes(format ?? '')) throw new Error();
        value = (await image.rotate().resize(384, 384, {
          fit: 'inside', withoutEnlargement: true,
        }).webp({ quality: 75 }).timeout({ seconds: 3 }).toBuffer()).toString('base64');
      } catch {
        throw new BadRequestException('Selecione uma imagem válida de até 250 KB.');
      }
    }
    return this.content(account, null, { ...input, value });
  }

  @Get('reviews/:edition')
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ type: ContentResponse })
  review(@Req() req: AccountRequest, @Query('owner') owner: string, @Param('edition', ParseUUIDPipe) edition: string) {
    return this.content(this.owner(req, owner), edition);
  }

  @Put('reviews/:edition')
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ type: ContentResponse })
  saveReview(@Req() req: AccountRequest, @Query('owner') owner: string,
    @Param('edition', ParseUUIDPipe) edition: string, @Body() input: ReviewInput) {
    return this.content(this.owner(req, owner), edition, { ...input, value: input.value.trim() });
  }

  private async content(owner: string, edition: string | null, input?: ReviewInput) {
    const relation = edition === null ? 'system.account_profile_photos' : 'reading.book_reviews';
    const columns = edition === null ? 'owner_id' : 'owner_id, edition_id';
    const values = edition === null ? '$1, $2' : '$1, $2, $3';
    const key = edition === null ? [owner] : [owner, edition];
    const where = edition === null ? 'owner_id=$1' : 'owner_id=$1 and edition_id=$2';
    try {
      return await this.database.asUser(owner, async db => {
        if (input !== undefined) {
          if (edition !== null && !(await db.query('select 1 from catalog.editions where id=$1', [edition])).rowCount) {
            throw new NotFoundException('Edição não encontrada.');
          }
          await db.query(`insert into ${relation} (${columns}, value) values (${values})
            on conflict (${columns}) do ${input.onlyIfAbsent ? 'nothing' : 'update set value=excluded.value'}`,
          [...key, input.value]);
        }
        const { rows } = await db.query<{ value: string }>(`select value from ${relation} where ${where}`, key);
        return { value: rows[0]?.value ?? null };
      }, input === undefined ? undefined : { serialize: true });
    } catch (error) {
      if (error && typeof error === 'object' && 'code' in error && error.code === '42P01') {
        throw new ServiceUnavailableException('A sincronização deste conteúdo está temporariamente indisponível.');
      }
      throw error;
    }
  }
}
