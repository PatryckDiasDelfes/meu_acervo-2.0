/**
 * Serializes the bounded history array for the dedicated JSONB column.
 * Decoding also accepts JSON text for compatibility with JSON transport layers.
 */
export function encodeInventoryHistory(history?: readonly string[]): string {
  return JSON.stringify(history ?? []);
}

export function decodeInventoryHistory(value: unknown): string[] {
  let parsed: unknown = value;
  if (typeof value === 'string') {
    try {
      parsed = JSON.parse(value);
    } catch {
      return [];
    }
  }
  if (!Array.isArray(parsed)) return [];
  return parsed
    .filter((entry): entry is string => typeof entry === 'string')
    .map((entry) => entry.slice(0, 500))
    .slice(0, 100);
}
