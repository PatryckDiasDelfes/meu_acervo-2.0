import type { ExternalEdition } from './isbn-lookup.service.js';
import { normalizeIsbn } from './isbn.js';

type Provider = (isbn: string, signal: AbortSignal) => Promise<ExternalEdition | null>;

async function request(url: URL, signal: AbortSignal) {
  const response = await fetch(url, {
    headers: { Accept: 'application/json', 'User-Agent': 'MeuAcervo/2.0' },
    redirect: 'error',
    signal,
  });
  if (response.status === 404 && url.hostname === 'brasilapi.com.br') return null;
  if (!response.ok) throw new Error('Provider unavailable');
  const data: unknown = await response.json();
  if (!data || typeof data !== 'object' || Array.isArray(data)) throw new Error('Invalid response');
  return data as Record<string, unknown>;
}

function edition(isbn: string, title: unknown, publisher: unknown, authors: unknown): ExternalEdition {
  if (typeof title !== 'string' || !title.trim()) throw new Error('Invalid title');
  const author = Array.isArray(authors)
    ? authors
        .map((a) => (typeof a === 'string' ? a : a?.name))
        .filter((name) => typeof name === 'string')
        .join(', ')
        .trim()
        .slice(0, 200)
    : '';
  return {
    isbn,
    ...(author ? { author } : {}),
    title: title.trim().slice(0, 250),
    publisher: typeof publisher === 'string' ? publisher.trim().slice(0, 160) || null : null,
  };
}

const openLibrary: Provider = async (isbn, signal) => {
  const key = 'ISBN:' + isbn;
  const url = new URL('https://openlibrary.org/api/books');
  url.search = new URLSearchParams({ bibkeys: key, jscmd: 'data', format: 'json' }).toString();
  const data = await request(url, signal);
  if (!data) return null;
  const book = data[key] as { title?: unknown; authors?: unknown; publishers?: { name?: unknown }[] } | undefined;
  if (book === undefined) return null;
  return edition(isbn, book.title, book.publishers?.[0]?.name, book.authors);
};

const brasilApi: Provider = async (isbn, signal) => {
  if (!/^978(85|65)/.test(isbn)) return null;
  const data = await request(new URL('https://brasilapi.com.br/api/isbn/v1/' + isbn), signal);
  if (!data) return null;
  if (typeof data.isbn !== 'string' || normalizeIsbn(data.isbn) !== isbn) return null;
  return edition(isbn, data.title, data.publisher, data.authors);
};

const googleBooks: Provider = async (isbn, signal) => {
  const url = new URL('https://www.googleapis.com/books/v1/volumes');
  url.searchParams.set('q', 'isbn:' + isbn);
  const key = process.env.GOOGLE_BOOKS_API_KEY?.trim();
  if (key) url.searchParams.set('key', key);
  const data = await request(url, signal);
  if (!data || data.totalItems === 0) return null;
  if (!Array.isArray(data.items)) throw new Error('Invalid response');
  for (const item of data.items) {
    const info = item?.volumeInfo;
    const ids: unknown = info?.industryIdentifiers;
    if (
      Array.isArray(ids) &&
      ids.some((id) => typeof id?.identifier === 'string' && normalizeIsbn(id.identifier) === isbn)
    ) {
      return edition(isbn, info.title, info.publisher, info.authors);
    }
  }
  return null;
};

export const isbnProviders: readonly Provider[] = [openLibrary, brasilApi, googleBooks];
