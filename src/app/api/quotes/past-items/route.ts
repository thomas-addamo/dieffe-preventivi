import { NextRequest, NextResponse } from "next/server";
import { and, eq, isNull, ne } from "drizzle-orm";
import { requireRole } from "@/lib/permissions/guard";
import { db } from "@/lib/db/client";
import { clients, quoteItems, quotes, quoteSections } from "@/lib/db/schema";
import { mergePastItems } from "@/lib/past-items";
import { toPlainText } from "@/lib/rich-text";

/** Le voci già scritte nei preventivi (cestino escluso). `?exclude=` toglie quello aperto. */
export async function GET(req: NextRequest) {
  const { error } = await requireRole("admin", "editor");
  if (error) return error;

  const exclude = new URL(req.url).searchParams.get("exclude");
  const rows = await db
    .select({
      id: quoteItems.id,
      description: quoteItems.description,
      unitOfMeasure: quoteItems.unitOfMeasure,
      unitPrice: quoteItems.unitPrice,
      quoteId: quotes.id,
      quoteCode: quotes.code,
      clientName: clients.name,
      quoteDate: quotes.createdAt,
    })
    .from(quoteItems)
    .innerJoin(quoteSections, eq(quoteItems.sectionId, quoteSections.id))
    .innerJoin(quotes, eq(quoteSections.quoteId, quotes.id))
    .leftJoin(clients, eq(quotes.clientId, clients.id))
    .where(and(isNull(quotes.deletedAt), exclude ? ne(quotes.id, exclude) : undefined));

  return NextResponse.json(mergePastItems(rows, toPlainText));
}
