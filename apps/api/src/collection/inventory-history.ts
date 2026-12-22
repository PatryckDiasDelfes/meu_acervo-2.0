/**
 * Stores the legacy free-text inventory history in the existing acquisition
 * history note column. This keeps older rows readable and avoids a parallel
 * history table for data that belongs to the same acquisition event.
 */
export function encodeInventoryHistory(history?: readonly string[]): string | null {
  if (!history?.length) return null;
  return JSON.stringify(history);
}

export function decodeInventoryHistory(value: unknown): string[] {
  if (typeof value !== 'string' || value.trim().length === 0) return [];
  try {
    const parsed: unknown = JSON.parse(value);
    if (Array.isArray(parsed)) {
      return parsed
        .filter((entry): entry is string => typeof entry === 'string')
        .map((entry) => entry.slice(0, 500))
        .slice(0, 100);
    }
  } catch {
    // Older note values were free text, not serialized history arrays.
  }
  return [value.slice(0, 500)];
}
