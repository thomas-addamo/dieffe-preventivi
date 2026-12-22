"use client";

import { launchPhase, shortCountdown } from "@/lib/launch";
import { useLaunchStore, useNow } from "@/lib/stores/launch";
import { cn } from "@/lib/utils";
import { LaunchLogo } from "./LaunchLogo";
import styles from "./launch.module.css";

/** L'icona in alto: dove si riduce l'annuncio, con il conto alla rovescia. */
export function LaunchPill({ className }: { className?: string }) {
  const now = useNow();
  const view = useLaunchStore((s) => s.view);
  const open = useLaunchStore((s) => s.open);
  if (now === null) return null;
  const phase = launchPhase(now);
  if (phase === "over") return null;
  const isOut = phase === "out";

  return (
    <button
      type="button"
      data-launch-pill
      onClick={() => open(isOut ? "arrived" : "replay")}
      title={isOut ? "Dieffe 5 è arrivata" : "Dieffe 5 esce il 24 dicembre alle 12:00"}
      aria-label={isOut ? "Dieffe 5 è arrivata: scopri di più" : "Dieffe 5 esce il 24 dicembre alle 12: rivedi l'annuncio"}
      className={cn(styles.pill, view === "opening" && styles.pillHidden, className)}
    >
      <LaunchLogo className="h-4 w-4 shrink-0" />
      <span className="tabular-nums">{isOut ? "Dieffe 5 è qui" : shortCountdown(now)}</span>
    </button>
  );
}
