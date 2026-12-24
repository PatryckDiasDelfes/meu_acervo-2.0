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

function authorsOf(value: unknown): string | undefined {
  if (typeof value === 'string') return value.trim() || undefined;
  if (!Array.isArray(value)) return undefined;
  const names = value.flatMap((entry) => {
    if (typeof entry === 'string') return [entry.trim()];
    if (!entry || typeof entry !== 'object') return [];
    const person = entry as Record<string, unknown>;
    const role = [person.role, person.type, person.contribution]
      .filter((item): item is string => typeof item === 'string')
      .join(' ').normalize('NFD').replace(/[\\u0300-\\u036f]/g, '').toLowerCase();
    // Translation credits must never be promoted to the work's author,
    // even when a provider combines multiple roles in the same field.
    if (/(translator|tradutor|translation|traducao)/i.test(role)) return [];
    if (role && !/(author|writer|autor|escritor)/i.test(role)) return [];
    return typeof person.name === 'string' ? [person.name.trim()] : [];
  }).filter(Boolean);
  const unique = [...new Map(names.map((name) => [name.toLocaleLowerCase(), name])).values()];
  return unique.length ? unique.join(', ').slice(0, 200) : undefined;
}

function cleanPublisher(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const original = value.trim().replace(/\s+/g, ' ');
  if (!original) return null;
  return original.replace(/\s+(?:company|co\.?|incorporated|inc\.?|limited|ltd\.?)$/i, '').trim().slice(0, 160) || original.slice(0, 160);
}

function formatMetadata(title: string, subtitle?: string): Pick<ExternalEdition, 'editorialFormat' | 'volumeNumber' | 'originalVolumeStart' | 'originalVolumeEnd'> {
  const text = [title, subtitle].filter(Boolean).join(' ').toLowerCase();
  let editorialFormat: ExternalEdition['editorialFormat'];
  if (/\b3\s*(?:em|in|-)\s*1\b|\btrês\s+em\s+um\b/.test(text)) editorialFormat = 'three_in_one';
  else if (/\b2\s*(?:em|in|-)\s*1\b|\bdois\s+em\s+um\b/.test(text)) editorialFormat = 'two_in_one';
  else if (/\bomnibus\b/.test(text)) editorialFormat = 'omnibus';
  else if (/\bremix\b/.test(text)) editorialFormat = 'remix';
  else if (/\bbox(?:\s*set)?\b/.test(text)) editorialFormat = 'box';
  else if (/\b(?:edição|edition)\s+(?:especial|special)\b/.test(text)) editorialFormat = 'special';
  const volumeMatch = text.match(/\b(?:volume|vol\.?|v\.?)\s*(\d{1,4})\b/);
  const volumeNumber = volumeMatch?.[1];
  const count = editorialFormat === 'three_in_one' ? 3 : editorialFormat === 'two_in_one' ? 2 : undefined;
  const number = volumeNumber ? Number(volumeNumber) : undefined;
  return {
    ...(editorialFormat ? { editorialFormat } : {}),
    ...(volumeNumber ? { volumeNumber } : {}),
    ...(count && number ? { originalVolumeStart: (number - 1) * count + 1, originalVolumeEnd: number * count } : {}),
  };
}

function edition(isbn: string, title: unknown, subtitle: unknown, publisher: unknown, authors: unknown): ExternalEdition {
  if (typeof title !== 'string' || !title.trim()) throw new Error('Invalid title');
  const cleanTitle = title.trim().slice(0, 250);
  const cleanSubtitle = typeof subtitle === 'string' ? subtitle.trim().slice(0, 250) || undefined : undefined;
  const author = authorsOf(authors);
  return {
    isbn,
    ...(author ? { author } : {}),
    title: cleanTitle,
    ...(cleanSubtitle ? { subtitle: cleanSubtitle } : {}),
    publisher: cleanPublisher(publisher),
    ...formatMetadata(cleanTitle, cleanSubtitle),
  };
}

const openLibrary: Provider = async (isbn, signal) => {
  const key = 'ISBN:' + isbn;
  const url = new URL('https://openlibrary.org/api/books');
  url.search = new URLSearchParams({ bibkeys: key, jscmd: 'data', format: 'json' }).toString();
  const data = await request(url, signal);
  if (!data) return null;
  const book = data[key] as { title?: unknown; subtitle?: unknown; authors?: unknown; publishers?: { name?: unknown }[] } | undefined;
  if (book === undefined) return null;
  return edition(isbn, book.title, book.subtitle, book.publishers?.[0]?.name, book.authors);
};

const brasilApi: Provider = async (isbn, signal) => {
  if (!/^978(85|65)/.test(isbn)) return null;
  const data = await request(new URL('https://brasilapi.com.br/api/isbn/v1/' + isbn), signal);
  if (!data) return null;
  if (typeof data.isbn !== 'string' || normalizeIsbn(data.isbn) !== isbn) return null;
  return edition(isbn, data.title, data.subtitle, data.publisher, data.authors);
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
    if (Array.isArray(ids) && ids.some((id) => typeof id?.identifier === 'string' && normalizeIsbn(id.identifier) === isbn)) {
      return edition(isbn, info.title, info.subtitle, info.publisher, info.authors);
    }
  }
  return null;
};

export const isbnProviders: readonly Provider[] = [openLibrary, brasilApi, googleBooks];
