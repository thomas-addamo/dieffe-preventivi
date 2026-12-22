import { useEffect, useState } from "react";
import { create } from "zustand";
import type { DesktopHandoffStatus } from "@/types/electron";

// Annuncio di Dieffe 5 (DF-032): cosa si vede adesso a pagina intera.
//   opening → all'apertura, 14 secondi, non si chiude
//   replay  → riaperto dall'icona in alto, si chiude quando si vuole
//   arrived → è uscita

export type LaunchView = "opening" | "replay" | "arrived" | null;

export const useLaunchStore = create<{
  view: LaunchView;
  handoff: DesktopHandoffStatus | null;
  open: (view: LaunchView) => void;
  setHandoff: (handoff: DesktopHandoffStatus) => void;
}>((set) => ({
  view: null,
  handoff: null,
  open: (view) => set({ view }),
  setHandoff: (handoff) => set({ handoff }),
}));

/** L'ora, aggiornata ogni secondo; null sul server e al primo disegno. */
export function useNow(active = true): number | null {
  const [now, setNow] = useState<number | null>(null);
  useEffect(() => {
    if (!active) return;
    let timer: ReturnType<typeof setTimeout>;
    const tick = () => {
      setNow(Date.now());
      // Al cambio del secondo, non un secondo dopo: le cifre non saltano.
      timer = setTimeout(tick, 1000 - (Date.now() % 1000) + 5);
    };
    timer = setTimeout(tick, 0);
    return () => clearTimeout(timer);
  }, [active]);
  return now;
}
