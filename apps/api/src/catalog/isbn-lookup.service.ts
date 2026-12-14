import { isbnProviders } from './isbn-providers.js';
import { BadRequestException, Injectable, NotFoundException, ServiceUnavailableException } from '@nestjs/common';
import { ApiProperty } from '@nestjs/swagger';
import { normalizeIsbn } from './isbn.js';

export class ExternalEdition {
  @ApiProperty() declare isbn: string;
  @ApiProperty({required:false,type:String}) declare author?: string;
  @ApiProperty() declare title: string;
  @ApiProperty({ type: String, nullable: true }) declare publisher: string | null;
}

type CacheEntry = { edition: ExternalEdition | null; expiresAt: number };
const unavailable = 'A busca externa está indisponível. Tente novamente ou cadastre o livro manualmente.';

@Injectable()
export class IsbnLookupService {
  private readonly cache = new Map<string, CacheEntry>();
  private readonly pending = new Map<string, Promise<CacheEntry>>();

  async lookup(input: string): Promise<ExternalEdition> {
    const isbn = normalizeIsbn(input);
    if (!isbn) throw new BadRequestException('Informe um ISBN válido de 10 ou 13 caracteres.');
    const entry = this.cache.get(isbn);
    const result = entry && entry.expiresAt > Date.now() ? entry : await this.load(isbn);
    if (!result.edition) {
      throw new NotFoundException('ISBN não encontrado nas fontes externas.');
    }
    return result.edition;
  }

  private load(isbn: string): Promise<CacheEntry> {
    const pending = this.pending.get(isbn);
    if (pending) return pending;
    const request = this.fetchEdition(isbn).then(edition => {
      const entry = { edition, expiresAt: Date.now() + (edition ? 3600000 : 300000) };
      this.cache.delete(isbn);
      if (this.cache.size >= 256) this.cache.delete(this.cache.keys().next().value!);
      this.cache.set(isbn, entry);
      return entry;
    }).finally(() => this.pending.delete(isbn));
    this.pending.set(isbn, request);
    return request;
  }

  private async fetchEdition(isbn: string): Promise<ExternalEdition | null> {
    let failed = false;
    for (const provider of isbnProviders) {
      try {
        const edition = await provider(isbn, AbortSignal.timeout(4500));
        if (edition) return edition;
      } catch {
        failed = true;
      }
    }
    if (failed) throw new ServiceUnavailableException(unavailable);
    return null;
  }
}
