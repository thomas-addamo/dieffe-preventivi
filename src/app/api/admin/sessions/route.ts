import { NextResponse } from "next/server";
import { db } from "@/lib/db/client";
import { sessions } from "@/lib/db/schema";
import { desc, gt, sql } from "drizzle-orm";
import { requireRole } from "@/lib/permissions/guard";

/** Le sessioni attive per l'app Mac: gli stessi dati della pagina web, senza i token. */
export async function GET() {
  const { error, session } = await requireRole("admin");
  if (error) return error;

  const rows = await db
    .select({
      id: sessions.id,
      userId: sessions.userId,
      ipAddress: sessions.ipAddress,
      userAgent: sessions.userAgent,
      createdAt: sessions.createdAt,
      expiresAt: sessions.expiresAt,
      isImpersonated: sessions.isImpersonated,
    })
    .from(sessions)
    .where(gt(sessions.expiresAt, sql`now()`))
    .orderBy(desc(sessions.createdAt));

  return NextResponse.json({ currentId: session.session.id, sessions: rows });
}
