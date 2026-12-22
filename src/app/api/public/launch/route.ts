import { NextResponse } from "next/server";
import { LAUNCH_AT, LAUNCH_VERSION } from "@/lib/launch";

export const dynamic = "force-dynamic";

/**
 * Quando esce la nuova app Mac. La chiede l'app Electron (electron/handoff.ts):
 * decide il server, così l'uscita si può rimandare senza aggiornare l'app e
 * l'orologio del computer non conta.
 */
export function GET() {
  const now = Date.now();
  return NextResponse.json(
    { version: LAUNCH_VERSION, at: new Date(LAUNCH_AT).toISOString(), open: now >= LAUNCH_AT, opensInMs: Math.max(0, LAUNCH_AT - now) },
    { headers: { "Cache-Control": "no-store" } }
  );
}
