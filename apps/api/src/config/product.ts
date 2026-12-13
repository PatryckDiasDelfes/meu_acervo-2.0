function integer(name: string, fallback: number, min: number, max: number): number {
  const raw = process.env[name];
  if (raw === undefined || raw === '') return fallback;
  const value = Number(raw);
  if (!Number.isSafeInteger(value) || value < min || value > max) {
    throw new Error(`${name} deve ser um inteiro entre ${min} e ${max}.`);
  }
  return value;
}

// This ceiling leaves room for base64 in the API's 8 MB JSON parser.
export const coverBodyCeiling = 5 * 1024 * 1024;

export function productConfig() {
  return {
    premiumAmountCents: integer('MP_AMOUNT_CENTS', 1990, 1, 10000000),
    xpPerChapter: integer('XP_PER_CHAPTER', 1, 1, 100),
    xpPerLevel: integer('XP_PER_LEVEL', 100, 1, 100000),
    mascotBadgeLevel: integer('MASCOT_BADGE_LEVEL', 2, 1, 10000),
    mascotScarfLevel: integer('MASCOT_SCARF_LEVEL', 3, 1, 10000),
    mascotCrownLevel: integer('MASCOT_CROWN_LEVEL', 5, 1, 10000),
    coverMaxBytes: integer('COVER_MAX_BYTES', 4 * 1024 * 1024, 65536, coverBodyCeiling),
  };
}
