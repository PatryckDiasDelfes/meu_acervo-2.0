export function normalizeIsbn(input: string): string | null {
  const value = input.trim().replace(/^ISBN(?:[-\s]?(?:10|13))?\s*:?\s*/i, '')
    .replace(/[\s-]/g, '').toUpperCase();
  if (/^\d{9}[\dX]$/.test(value)) {
    const sum = [...value].reduce((total, digit, index) =>
      total + (digit === 'X' ? 10 : Number(digit)) * (10 - index), 0);
    return sum % 11 === 0 ? value : null;
  }
  if (/^97[89]\d{10}$/.test(value)) {
    const sum = [...value].reduce((total, digit, index) =>
      total + Number(digit) * (index % 2 ? 3 : 1), 0);
    return sum % 10 === 0 ? value : null;
  }
  return null;
}
