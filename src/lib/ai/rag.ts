import { db } from '../db/client';
import { quotes, quoteSections, quoteItems, clients } from '../db/schema';
import { ilike, or, eq, isNull, desc, and } from 'drizzle-orm';
import { toPlainText } from '../rich-text';

export type QuoteItemResult = {
  description: string;
  unitOfMeasure: string;
  unitPrice: number;
  quantity: number;
  total: number;
  quoteCode: string;
  quoteTitle: string;
  clientName: string | null;
  quoteDate: string | null;
  quoteStatus: string | null;
};

export async function searchAll(query: string): Promise<{
  quoteItems: QuoteItemResult[];
}> {
  const keywords = query
    .toLowerCase()
    .split(/\s+/)
    .filter((w) => w.length > 3)
    .slice(0, 5);

  if (keywords.length === 0) return { quoteItems: [] };

  const itemConditions = keywords.map((k) => ilike(quoteItems.description, `%${k}%`));

  const items = await db
      .select({
        description: quoteItems.description,
        unitOfMeasure: quoteItems.unitOfMeasure,
        unitPrice: quoteItems.unitPrice,
        quantity: quoteItems.quantity,
        total: quoteItems.total,
        quoteCode: quotes.code,
        quoteTitle: quotes.title,
        clientName: clients.name,
        quoteDate: quotes.createdAt,
        quoteStatus: quotes.status,
      })
      .from(quoteItems)
      .innerJoin(quoteSections, eq(quoteItems.sectionId, quoteSections.id))
      .innerJoin(quotes, eq(quoteSections.quoteId, quotes.id))
      .leftJoin(clients, eq(quotes.clientId, clients.id))
      .where(and(isNull(quotes.deletedAt), or(...itemConditions)))
      .orderBy(desc(quotes.createdAt))
      .limit(20);

  return { quoteItems: items as QuoteItemResult[] };
}

// ─── Price intelligence (per il suggerimento prezzo) ──────────────────────────

export interface PriceIntel {
  history: { description: string; unitOfMeasure: string; unitPrice: number; quoteCode: string; clientName: string | null; date: string | null }[];
  stats: { count: number; min: number; max: number; avg: number; lastPrice: number | null; lastDate: string | null } | null;
}

/**
 * Raccoglie l'intelligenza prezzo per una descrizione: storico reale dei preventivi
 * (con statistiche min/max/media/ultimo).
 * È la base per un suggerimento "spiegabile".
 */
export async function buildPriceIntel(description: string): Promise<PriceIntel> {
  const keywords = description
    .toLowerCase()
    .split(/\s+/)
    .filter((w) => w.length > 3)
    .slice(0, 5);

  if (keywords.length === 0) return { history: [], stats: null };

  const itemConditions = keywords.map((k) => ilike(quoteItems.description, `%${k}%`));

  const history = await db
      .select({
        description: quoteItems.description,
        unitOfMeasure: quoteItems.unitOfMeasure,
        unitPrice: quoteItems.unitPrice,
        quoteCode: quotes.code,
        clientName: clients.name,
        date: quotes.createdAt,
      })
      .from(quoteItems)
      .innerJoin(quoteSections, eq(quoteItems.sectionId, quoteSections.id))
      .innerJoin(quotes, eq(quoteSections.quoteId, quotes.id))
      .leftJoin(clients, eq(quotes.clientId, clients.id))
      .where(and(isNull(quotes.deletedAt), or(...itemConditions)))
      .orderBy(desc(quotes.createdAt))
      .limit(15);

  const prices = history.map((h) => h.unitPrice).filter((p) => p > 0);
  const stats =
    prices.length > 0
      ? {
          count: prices.length,
          min: Math.min(...prices),
          max: Math.max(...prices),
          avg: Math.round((prices.reduce((a, b) => a + b, 0) / prices.length) * 100) / 100,
          lastPrice: history[0]?.unitPrice ?? null,
          lastDate: history[0]?.date?.substring(0, 10) ?? null,
        }
      : null;

  return {
    history: history.map((h) => ({
      ...h,
      description: toPlainText(h.description),
      date: h.date?.substring(0, 10) ?? null,
    })),
    stats,
  };
}

export async function buildSearchContext(query: string): Promise<string> {
  const keywords = query
    .toLowerCase()
    .split(/\s+/)
    .filter((w) => w.length > 3)
    .slice(0, 5);

  if (keywords.length === 0) return '';

  const itemConditions = keywords.map((k) => ilike(quoteItems.description, `%${k}%`));

  const items = await db
      .select({
        description: quoteItems.description,
        unitOfMeasure: quoteItems.unitOfMeasure,
        unitPrice: quoteItems.unitPrice,
        quantity: quoteItems.quantity,
        total: quoteItems.total,
        quoteCode: quotes.code,
        quoteTitle: quotes.title,
        clientName: clients.name,
        quoteDate: quotes.createdAt,
        quoteStatus: quotes.status,
      })
      .from(quoteItems)
      .innerJoin(quoteSections, eq(quoteItems.sectionId, quoteSections.id))
      .innerJoin(quotes, eq(quoteSections.quoteId, quotes.id))
      .leftJoin(clients, eq(quotes.clientId, clients.id))
      .where(and(isNull(quotes.deletedAt), or(...itemConditions)))
      .orderBy(desc(quotes.createdAt))
      .limit(20);

  let context = '';

  if (items.length > 0) {
    context += `\n=== PREVENTIVI AZIENDALI (dati reali) ===\n`;
    items.forEach((item) => {
      const date = item.quoteDate?.substring(0, 10) ?? 'N/D';
      const status: Record<string, string> = {
        draft: 'bozza', sent: 'inviato', accepted: 'accettato',
        rejected: 'rifiutato', archived: 'archiviato',
      };
      context +=
        `- "${toPlainText(item.description)}" | ${item.unitOfMeasure} | €${item.unitPrice}/u.m. | ` +
        `qtà: ${item.quantity} | totale riga: €${item.total?.toFixed(2)} | ` +
        `Preventivo ${item.quoteCode} "${item.quoteTitle}" | ` +
        `Cliente: ${item.clientName ?? 'N/D'} | Data: ${date} | ` +
        `Stato: ${status[item.quoteStatus ?? ''] ?? item.quoteStatus}\n`;
    });
  }

  return context;
}
