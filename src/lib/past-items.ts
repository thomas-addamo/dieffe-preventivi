// ─────────────────────────────────────────────────────────────────────────────
// Le voci già scritte nei preventivi: si ritrovano mentre se ne scrive una nuova
// (tendina «Dai preventivi passati»). Hanno preso il posto del listino (I-004):
// niente da tenere in ordine, sono i preventivi stessi.
// Stesse regole dell'app Mac (mac/DieffePrototype/Data/PastItems.swift).
// ─────────────────────────────────────────────────────────────────────────────

export interface PastItemRow {
  id: string;
  /** Con i formati, com'era scritta. */
  description: string;
  unitOfMeasure: string;
  unitPrice: number;
  quoteId: string;
  quoteCode: string;
  clientName: string | null;
  quoteDate: string;
}

export interface PastItem extends PastItemRow {
  /** Senza formati, su una riga. */
  text: string;
  /** In quanti preventivi c'è, uguale e allo stesso prezzo. */
  count: number;
}

export function foldText(text: string): string {
  return text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().trim();
}

const SKIPPED = new Set(["con", "del", "della", "dei", "delle", "dal", "dalla", "per", "sul", "sulla", "alla", "gli", "una", "uno"]);

/** Dalle più recenti, senza ripetere quelle uguali per testo, unità e prezzo. */
export function mergePastItems(rows: PastItemRow[], toPlain: (text: string) => string): PastItem[] {
  const found = new Map<string, PastItem>();
  for (const row of [...rows].sort((a, b) => b.quoteDate.localeCompare(a.quoteDate))) {
    const text = toPlain(row.description).replace(/\s+/g, " ").trim();
    if (text.length < 3) continue;
    const key = `${foldText(text)}|${row.unitOfMeasure}|${row.unitPrice}`;
    const same = found.get(key);
    if (!same) found.set(key, { ...row, text, count: 1 });
    else if (same.quoteId !== row.quoteId) same.count += 1;
  }
  return [...found.values()];
}

/** Le più simili a quello che si sta scrivendo. */
export function similarPastItems(items: PastItem[], typed: string, limit = 5): PastItem[] {
  const text = foldText(typed);
  const words = [...new Set(text.split(/[^\p{L}\p{N}]+/u).filter((w) => w.length > 2 && !SKIPPED.has(w)))];
  if (words.length === 0) return [];
  const scored = items.flatMap((item) => {
    const key = foldText(item.text);
    const score = key === text ? 0 : words.filter((w) => key.includes(w)).length;
    return score > 0 ? [{ item, score }] : [];
  });
  // Chi ha solo una parola in comune su tante non somiglia davvero.
  const best = Math.max(0, ...scored.map((s) => s.score));
  return scored
    .filter((s) => s.score * 2 >= best)
    .sort((a, b) => b.score - a.score || b.item.count - a.item.count || b.item.quoteDate.localeCompare(a.item.quoteDate))
    .slice(0, limit)
    .map((s) => s.item);
}
