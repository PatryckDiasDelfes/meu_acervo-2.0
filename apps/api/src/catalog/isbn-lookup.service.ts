import { Optional, BadRequestException, Injectable, NotFoundException, ServiceUnavailableException } from '@nestjs/common';
import { ApiProperty } from '@nestjs/swagger';
import { Database } from '../database/database.module.js';
import { isbnProviders } from './isbn-providers.js';
import { normalizeIsbn } from './isbn.js';

export type EditorialFormat = 'standard' | 'two_in_one' | 'three_in_one' | 'omnibus' | 'remix' | 'special' | 'box' | 'other';

const providerIds = ['open_library', 'brasil_api', 'google_books'] as const;
type ProviderMeasurement = {
  providerId: typeof providerIds[number];
  outcome: 'success' | 'miss' | 'failure';
  durationMs: number;
  value: ExternalEdition | null;
};

export class ExternalEdition {
  @ApiProperty() declare isbn: string;
  @ApiProperty({ required: false, type: String }) declare author?: string;
  @ApiProperty() declare title: string;
  @ApiProperty({ type: String, required: false }) declare subtitle?: string;
  @ApiProperty({ type: String, nullable: true }) declare publisher: string | null;
  @ApiProperty({ enum: ['standard', 'two_in_one', 'three_in_one', 'omnibus', 'remix', 'special', 'box', 'other'], required: false }) declare editorialFormat?: EditorialFormat;
  @ApiProperty({ type: String, required: false }) declare volumeNumber?: string;
  @ApiProperty({ type: Number, required: false }) declare originalVolumeStart?: number;
  @ApiProperty({ type: Number, required: false }) declare originalVolumeEnd?: number;
  @ApiProperty({ type: [String], required: false, enum: ['open_library', 'brasil_api', 'google_books'] }) declare metadataSources?: string[];
}

type CacheEntry = { edition: ExternalEdition | null; expiresAt: number };
const unavailable = 'A busca externa está indisponível. Tente novamente ou cadastre o livro manualmente.';

function mergeMetadata(results: ExternalEdition[]): ExternalEdition | null {
  if (!results.length) return null;
  const primary = results[0];
  const titleVotes = new Map<string, { title: string; count: number; order: number }>();
  results.forEach((item, order) => {
    const key = item.title.trim().toLocaleLowerCase();
    const current = titleVotes.get(key);
    titleVotes.set(key, { title: current?.title ?? item.title, count: (current?.count ?? 0) + 1, order: current?.order ?? order });
  });
  const consensusTitle = [...titleVotes.values()].sort((a, b) => b.count - a.count || a.order - b.order)[0].title;
  const first = <K extends keyof ExternalEdition>(key: K): ExternalEdition[K] | undefined =>
    results.find((item) => item[key] !== undefined && item[key] !== null && item[key] !== '')?.[key];
  return {
    isbn: primary.isbn,
    title: consensusTitle,
    publisher: first('publisher') ?? null,
    ...(first('author') ? { author: first('author') } : {}),
    ...(first('subtitle') ? { subtitle: first('subtitle') } : {}),
    ...(first('editorialFormat') ? { editorialFormat: first('editorialFormat') } : {}),
    ...(first('volumeNumber') ? { volumeNumber: first('volumeNumber') } : {}),
    ...(first('originalVolumeStart') !== undefined ? { originalVolumeStart: first('originalVolumeStart') } : {}),
    ...(first('originalVolumeEnd') !== undefined ? { originalVolumeEnd: first('originalVolumeEnd') } : {}),
    metadataSources: [...new Set(results.flatMap((item) => item.metadataSources ?? []))],
  };
}

@Injectable()
export class IsbnLookupService {
  private readonly cache = new Map<string, CacheEntry>();
  private readonly pending = new Map<string, Promise<CacheEntry>>();

  constructor(@Optional() private readonly database?: Database) {}

  async lookup(input: string, accountId?: string): Promise<ExternalEdition> {
    const isbn = normalizeIsbn(input);
    if (!isbn) throw new BadRequestException('Informe um ISBN válido de 10 ou 13 caracteres.');
    const entry = this.cache.get(isbn);
    const result = entry && entry.expiresAt > Date.now() ? entry : await this.load(isbn, accountId);
    if (!result.edition) throw new NotFoundException('ISBN não encontrado nas fontes externas.');
    return result.edition;
  }

  private load(isbn: string, accountId?: string): Promise<CacheEntry> {
    const pending = this.pending.get(isbn);
    if (pending) return pending;
    const request = this.fetchEdition(isbn, accountId).then(edition => {
      const entry = { edition, expiresAt: Date.now() + (edition ? 3600000 : 300000) };
      this.cache.delete(isbn);
      if (this.cache.size >= 256) this.cache.delete(this.cache.keys().next().value!);
      this.cache.set(isbn, entry);
      return entry;
    }).finally(() => this.pending.delete(isbn));
    this.pending.set(isbn, request);
    return request;
  }

  private async recordMetrics(accountId: string | undefined, measurements: ProviderMeasurement[]) {
    if (!accountId || !this.database) return;
    try {
      await this.database.asUser(accountId, async db => {
        for (const measurement of measurements) {
          await db.query(
            'select system.record_catalog_source_result($1, $2, $3)',
            [measurement.providerId, measurement.outcome, measurement.durationMs],
          );
        }
      });
    } catch {
      // A falha de telemetria não pode interromper a consulta bibliográfica.
    }
  }

  private async fetchEdition(isbn: string, accountId?: string): Promise<ExternalEdition | null> {
    const measurements = await Promise.all(isbnProviders.map(async (provider, index): Promise<ProviderMeasurement> => {
      const startedAt = Date.now();
      try {
        const value = await provider(isbn, AbortSignal.timeout(4500));
        return {
          providerId: providerIds[index],
          outcome: value ? 'success' : 'miss',
          durationMs: Date.now() - startedAt,
          value,
        };
      } catch {
        return {
          providerId: providerIds[index],
          outcome: 'failure',
          durationMs: Date.now() - startedAt,
          value: null,
        };
      }
    }));
    await this.recordMetrics(accountId, measurements);
    const editions = measurements.flatMap(item =>
      item.value ? [{ ...item.value, metadataSources: [item.providerId] }] : [],
    );
    const failed = measurements.some(item => item.outcome === 'failure');
    const merged = mergeMetadata(editions);
    if (merged) return merged;
    if (failed) throw new ServiceUnavailableException(unavailable);
    return null;
  }
}
