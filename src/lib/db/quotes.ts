import { lockReason, LOCK_TEXT } from "@/lib/quote-lock";
import { db } from "@/lib/db/client";
import {
  quotes,
  quoteSections,
  quoteItems,
  quoteItemImages,
  quoteYearCounters,
  quoteSignatures,
  companySettings,
  clients,
  users,
} from "@/lib/db/schema";
import { eq, asc, inArray, and, isNull, sql } from "drizzle-orm";
import { generateId } from "@/lib/utils";
import { calcItemTotal } from "@/lib/calculations";
import type { QuoteWithRelations } from "@/types";

export async function generateQuoteCode(): Promise<string> {
  const year = new Date().getFullYear();

  const [settings] = await db.select({ quotePrefix: companySettings.quotePrefix }).from(companySettings).limit(1);
  const prefix = settings?.quotePrefix ?? "PREV";

  // Incremento atomico: due richieste simultanee non possono ottenere lo
  // stesso numero (il vecchio select+update aveva una race condition che
  // generava codici duplicati e violava l'indice univoco).
  // Un codice già usato si salta: dopo «Azzera il contatore» i numeri di
  // quest'anno esistono già e violerebbero l'indice univoco.
  for (;;) {
    const [row] = await db
      .insert(quoteYearCounters)
      .values({ year, counter: 1 })
      .onConflictDoUpdate({
        target: quoteYearCounters.year,
        set: { counter: sql`${quoteYearCounters.counter} + 1` },
      })
      .returning({ counter: quoteYearCounters.counter });

    const code = `${prefix}-${year}-${String(row.counter).padStart(3, "0")}`;
    const [taken] = await db.select({ id: quotes.id }).from(quotes).where(eq(quotes.code, code)).limit(1);
    if (!taken) return code;
  }
}

// ─── Guardia modifiche ────────────────────────────────────────────────────────

export type QuoteEditGuard =
  | { ok: true; quote: typeof quotes.$inferSelect }
  | { ok: false; status: number; error: string };

/**
 * Verifica che un preventivo esista e sia modificabile: non nel cestino e non
 * bloccato (il lock è bypassabile solo dagli admin, che possono sbloccarlo).
 * Prima di questo controllo il lock era applicato solo nella UI.
 */
export async function checkQuoteEditable(
  quoteId: string,
  role: string,
  opts: { statusChange?: boolean } = {}
): Promise<QuoteEditGuard> {
  const [q] = await db.select().from(quotes).where(eq(quotes.id, quoteId)).limit(1);
  if (!q) return { ok: false, status: 404, error: "Preventivo non trovato" };
  if (q.deletedAt)
    return { ok: false, status: 409, error: "Il preventivo è nel cestino" };
  // Blocco (manuale o automatico, B1): gli admin passano sempre (l'interfaccia
  // chiede comunque di sbloccare prima); un preventivo "inviato" può cambiare
  // stato (accettato/rifiutato) anche bloccato: è il suo percorso normale.
  const reason = lockReason(q);
  if (reason && role !== "admin" && !(opts.statusChange && reason === "sent"))
    return { ok: false, status: 423, error: `${LOCK_TEXT[reason].title}: ${LOCK_TEXT[reason].body}` };
  return { ok: true, quote: q };
}

export async function getQuoteWithRelations(
  id: string
): Promise<QuoteWithRelations | null> {
  const [quote] = await db
    .select()
    .from(quotes)
    .leftJoin(clients, eq(quotes.clientId, clients.id))
    .innerJoin(users, eq(quotes.userId, users.id))
    .where(and(eq(quotes.id, id), isNull(quotes.deletedAt)))
    .limit(1);

  if (!quote) return null;

  const sections = await db
    .select()
    .from(quoteSections)
    .where(eq(quoteSections.quoteId, id))
    .orderBy(asc(quoteSections.orderIndex));

  const items =
    sections.length > 0
      ? await db
          .select()
          .from(quoteItems)
          .where(
            inArray(
              quoteItems.sectionId,
              sections.map((s) => s.id)
            )
          )
          .orderBy(asc(quoteItems.orderIndex))
      : [];

  const images =
    items.length > 0
      ? await db
          .select()
          .from(quoteItemImages)
          .where(
            inArray(
              quoteItemImages.itemId,
              items.map((i) => i.id)
            )
          )
          .orderBy(asc(quoteItemImages.orderIndex))
      : [];

  const itemMap = new Map(
    items.map((item) => [
      item.id,
      {
        ...item,
        images: images.filter((img) => img.itemId === item.id),
      },
    ])
  );

  const sectionsWithItems = sections.map((section) => ({
    ...section,
    items: items
      .filter((i) => i.sectionId === section.id)
      .map((i) => itemMap.get(i.id)!),
  }));

  const [sig] = await db
    .select()
    .from(quoteSignatures)
    .where(eq(quoteSignatures.quoteId, id))
    .orderBy(asc(quoteSignatures.signedAt))
    .limit(1);

  return {
    ...quote.quotes,
    client: quote.clients ?? null,
    author: {
      id: quote.users.id,
      name: quote.users.name,
      email: quote.users.email,
    },
    sections: sectionsWithItems,
    signature: sig ?? null,
  };
}

export async function createQuote(
  userId: string,
  data: {
    title: string;
    clientId?: string | null;
    projectAddress?: string | null;
    vatRate?: number;
    notes?: string | null;
    paymentTerms?: string | null;
    validUntil?: string | null;
  }
) {
  const code = await generateQuoteCode();
  const id = generateId();

  // Valori predefiniti org-wide impostati dall'admin (IVA, condizioni, note):
  // usati solo se il preventivo non ne specifica di propri.
  const [settings] = await db
    .select({
      defaultVatRate: companySettings.defaultVatRate,
      defaultPaymentTerms: companySettings.defaultPaymentTerms,
      defaultQuoteNotes: companySettings.defaultQuoteNotes,
    })
    .from(companySettings)
    .limit(1);

  await db.insert(quotes).values({
    id,
    code,
    title: data.title,
    clientId: data.clientId ?? null,
    userId,
    vatRate: data.vatRate ?? settings?.defaultVatRate ?? 22,
    notes: data.notes ?? settings?.defaultQuoteNotes ?? null,
    paymentTerms: data.paymentTerms ?? settings?.defaultPaymentTerms ?? null,
    validUntil: data.validUntil ?? null,
    projectAddress: data.projectAddress ?? null,
  });
  return id;
}

export async function updateQuoteField(
  quoteId: string,
  field: Partial<typeof quotes.$inferInsert>
) {
  await db
    .update(quotes)
    .set({ ...field, updatedAt: new Date().toISOString() })
    .where(eq(quotes.id, quoteId));
}

export async function upsertSection(
  quoteId: string,
  data: {
    id?: string;
    code: string;
    title: string;
    description?: string | null;
    orderIndex: number;
    sectionNote?: string | null;
    isOptional?: boolean;
    isOptionalIncluded?: boolean;
    lumpSum?: boolean;
    lumpSumPrice?: number | null;
  }
) {
  const id = data.id ?? generateId();

  const [existing] = data.id
    ? await db
        .select()
        .from(quoteSections)
        .where(eq(quoteSections.id, data.id))
        .limit(1)
    : [];

  if (existing) {
    await db
      .update(quoteSections)
      .set({
        code: data.code,
        title: data.title,
        description: data.description ?? null,
        orderIndex: data.orderIndex,
        sectionNote: data.sectionNote ?? null,
        isOptional: data.isOptional ?? false,
        isOptionalIncluded: data.isOptionalIncluded ?? false,
        lumpSum: data.lumpSum ?? false,
        lumpSumPrice: data.lumpSumPrice ?? null,
      })
      .where(eq(quoteSections.id, id));
  } else {
    await db.insert(quoteSections).values({
      id,
      quoteId,
      code: data.code,
      title: data.title,
      description: data.description ?? null,
      orderIndex: data.orderIndex,
      sectionNote: data.sectionNote ?? null,
      isOptional: data.isOptional ?? false,
      isOptionalIncluded: data.isOptionalIncluded ?? false,
      lumpSum: data.lumpSum ?? false,
      lumpSumPrice: data.lumpSumPrice ?? null,
    });
  }
  return id;
}

export async function upsertItem(
  sectionId: string,
  data: {
    id?: string;
    description: string;
    unitOfMeasure: string;
    quantity: number;
    unitPrice: number;
    discount: number;
    notes?: string | null;
    orderIndex: number;
  }
) {
  const id = data.id ?? generateId();
  const total = calcItemTotal(data.quantity, data.unitPrice, data.discount);

  const [existing] = data.id
    ? await db
        .select()
        .from(quoteItems)
        .where(eq(quoteItems.id, data.id))
        .limit(1)
    : [];

  if (existing) {
    await db
      .update(quoteItems)
      .set({
        // La voce può essere stata spostata in un'altra sezione dello stesso preventivo.
        sectionId,
        description: data.description,
        unitOfMeasure: data.unitOfMeasure,
        quantity: data.quantity,
        unitPrice: data.unitPrice,
        discount: data.discount,
        total,
        notes: data.notes ?? null,
        orderIndex: data.orderIndex,
      })
      .where(eq(quoteItems.id, id));
  } else {
    await db.insert(quoteItems).values({
      id,
      sectionId,
      description: data.description,
      unitOfMeasure: data.unitOfMeasure,
      quantity: data.quantity,
      unitPrice: data.unitPrice,
      discount: data.discount,
      total,
      notes: data.notes ?? null,
      orderIndex: data.orderIndex,
    });
  }
  return id;
}
