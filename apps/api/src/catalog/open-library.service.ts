import { BadRequestException, Injectable, NotFoundException, ServiceUnavailableException } from '@nestjs/common';
import { ApiProperty } from '@nestjs/swagger';
import { normalizeIsbn } from './isbn.js';

export class ExternalEdition {
  @ApiProperty() declare isbn: string;
  @ApiProperty() declare title: string;
  @ApiProperty({ type: String, nullable: true }) declare publisher: string | null;
}

type CacheEntry = { edition: ExternalEdition | null; expiresAt: number };
const unavailable = 'A Open Library está indisponível. Tente novamente ou cadastre o livro manualmente.';

@Injectable()
export class OpenLibraryService {
  private readonly cache = new Map<string, CacheEntry>();
  private readonly pending = new Map<string, Promise<CacheEntry>>();

  async lookup(input: string): Promise<ExternalEdition> {
    const isbn = normalizeIsbn(input);
    if (!isbn) throw new BadRequestException('Informe um ISBN válido de 10 ou 13 caracteres.');
    const entry = this.cache.get(isbn);
    const result = entry && entry.expiresAt > Date.now() ? entry : await this.load(isbn);
    if (!result.edition) {
      throw new NotFoundException('ISBN não encontrado na Open Library.');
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
    const key = 'ISBN:' + isbn;
    const url = new URL('https://openlibrary.org/api/books');
    url.search = new URLSearchParams({ bibkeys: key, jscmd: 'data', format: 'json' }).toString();
    try {
      const response = await fetch(url, {
        headers: { Accept: 'application/json', 'User-Agent': 'MeuAcervo/2.0' },
        redirect: 'error',
        signal: AbortSignal.timeout(4500),
      });
      if (!response.ok) throw new Error('Open Library response failed');
      const data = await response.json() as Record<string, { title?: unknown; publishers?: Array<{ name?: unknown }> }>;
      if (!data || typeof data !== 'object' || Array.isArray(data)) throw new Error('Invalid response');
      const book = data[key];
      if (book === undefined) return null;
      if (typeof book?.title !== 'string' || !book.title.trim()) throw new Error('Invalid title');
      const publisher = Array.isArray(book.publishers) ? book.publishers[0]?.name : undefined;
      return {
        isbn,
        title: book.title.trim().slice(0, 250),
        publisher: typeof publisher === 'string' ? publisher.trim().slice(0, 160) || null : null,
      };
    } catch {
      throw new ServiceUnavailableException(unavailable);
    }
  }
}
