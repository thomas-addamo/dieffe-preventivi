// ─────────────────────────────────────────────────────────────────────────────
// Uscita di Dieffe 5 (DF-032) — FONTE UNICA di data e ora.
//
// La usano l'annuncio (LaunchShow, sito e app Electron) e il passaggio
// automatico dalla vecchia alla nuova app Mac (/api/public/launch, letta da
// electron/handoff.ts). Per rimandare l'uscita basta cambiare LAUNCH_AT qui,
// oppure NEXT_PUBLIC_LAUNCH_AT su Vercel, e pubblicare.
// ─────────────────────────────────────────────────────────────────────────────

/** 24 dicembre 2026, ore 12:00 in Italia. */
export const LAUNCH_AT = Date.parse(process.env.NEXT_PUBLIC_LAUNCH_AT || "2026-12-24T12:00:00+01:00");
export const LAUNCH_VERSION = "5.0.0";
/** La nuova app su GitHub: etichette «mac-v…», separate da quelle di Electron («v…»). */
export const LAUNCH_DOWNLOAD = `https://github.com/thomas-addamo/dieffe-preventivi/releases/download/mac-v${LAUNCH_VERSION}/Dieffe-mac.zip`;

/** Per quanto tempo dopo l'uscita si continua a dire che è arrivata. */
const CELEBRATE_MS = 14 * 24 * 60 * 60 * 1000;

export type LaunchPhase = "before" | "out" | "over";

export function launchPhase(now: number, at = LAUNCH_AT): LaunchPhase {
  if (now < at) return "before";
  return now < at + CELEBRATE_MS ? "out" : "over";
}

export interface Countdown {
  days: number;
  hours: number;
  minutes: number;
  seconds: number;
}

export function countdown(now: number, at = LAUNCH_AT): Countdown {
  const left = Math.max(0, Math.ceil((at - now) / 1000));
  return {
    days: Math.floor(left / 86400),
    hours: Math.floor((left % 86400) / 3600),
    minutes: Math.floor((left % 3600) / 60),
    seconds: left % 60,
  };
}

const two = (n: number) => String(n).padStart(2, "0");

/** «1g 04:12:09», per l'icona in alto. */
export function shortCountdown(now: number, at = LAUNCH_AT): string {
  const c = countdown(now, at);
  const clock = `${two(c.hours)}:${two(c.minutes)}:${two(c.seconds)}`;
  return c.days ? `${c.days}g ${clock}` : clock;
}

/** L'annuncio si vede a ogni apertura dell'app e del sito. `lastSeen` vale solo per la
 *  finestra (o scheda) aperta: ricaricare la pagina nel giro di poco non è un'apertura,
 *  ritrovarla dopo mezz'ora (browser riaperto con le sue schede) sì. */
export const SHOW_AGAIN_MS = 30 * 60 * 1000;

export function shouldOpenShow(now: number, lastSeen: number | null, at = LAUNCH_AT): boolean {
  if (launchPhase(now, at) !== "before") return false;
  return lastSeen === null || lastSeen > now || now - lastSeen > SHOW_AGAIN_MS;
}
