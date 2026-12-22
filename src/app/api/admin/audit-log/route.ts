import { NextResponse } from "next/server";
import { db } from "@/lib/db/client";
import { auditLog, quotes, sites, users } from "@/lib/db/schema";
import { desc, eq } from "drizzle-orm";
import { requireRole } from "@/lib/permissions/guard";

/** Il registro per l'app Mac: gli ultimi 500 eventi come la pagina web, con il
 *  nome di ciò che riguardano (codice del preventivo, cantiere o utente). */
export async function GET() {
  const { error } = await requireRole("admin");
  if (error) return error;

  const [rows, people] = await Promise.all([
    db
      .select({
        id: auditLog.id,
        action: auditLog.action,
        entityType: auditLog.entityType,
        entityId: auditLog.entityId,
        changes: auditLog.changes,
        createdAt: auditLog.createdAt,
        userId: auditLog.userId,
        quoteCode: quotes.code,
        siteName: sites.name,
      })
      .from(auditLog)
      .leftJoin(quotes, eq(auditLog.entityId, quotes.id))
      .leftJoin(sites, eq(auditLog.entityId, sites.id))
      .orderBy(desc(auditLog.createdAt))
      .limit(500),
    db.select({ id: users.id, name: users.name }).from(users),
  ]);
  const names = new Map(people.map((u) => [u.id, u.name]));

  return NextResponse.json(
    rows.map(({ quoteCode, siteName, ...row }) => ({
      ...row,
      subject: quoteCode ?? siteName ?? (row.entityId ? names.get(row.entityId) : null) ?? null,
    }))
  );
}
