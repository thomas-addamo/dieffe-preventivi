import { NextResponse } from "next/server";
import { requireRole } from "@/lib/permissions/guard";

/**
 * Il listino non c'è più (I-004): al suo posto le voci dei preventivi passati
 * (/api/quotes/past-items). Resta solo questa risposta vuota, per le app iPhone
 * non ancora aggiornate. Si può togliere quando lo sono tutte.
 */
export async function GET() {
  const { error } = await requireRole("admin", "editor", "viewer");
  if (error) return error;
  return NextResponse.json([]);
}
