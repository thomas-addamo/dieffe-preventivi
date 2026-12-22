"use client";

import { useEffect, useRef } from "react";
import { ArrowRight, Loader2, X } from "lucide-react";
import { useElectron } from "@/hooks/use-electron";
import { LAUNCH_DOWNLOAD } from "@/lib/launch";
import { useLaunchStore } from "@/lib/stores/launch";
import { cn } from "@/lib/utils";
import { LaunchDust } from "./LaunchDust";
import { LaunchLogo } from "./LaunchLogo";
import styles from "./launch.module.css";

/** «Dieffe 5 è arrivata»: nell'app Electron guida il passaggio alla nuova app. */
export function LaunchArrived({ onClose }: { onClose: () => void }) {
  const root = useRef<HTMLDivElement>(null);
  const { electron } = useElectron();
  const handoff = useLaunchStore((s) => s.handoff);
  const state = handoff?.state ?? "none";
  // Mentre la nuova app si apre questa resta ferma qui, poi si chiude da sola.
  const isMoving = state === "opening" || state === "waiting";

  useEffect(() => {
    root.current?.focus({ preventScroll: true });
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape" && !isMoving) onClose();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [isMoving, onClose]);

  function later() {
    electron?.postponeHandoff?.();
    onClose();
  }

  return (
    <div ref={root} role="dialog" aria-modal="true" aria-labelledby="dieffe5-titolo" tabIndex={-1} className={cn(styles.stage, styles.stageIn)}>
      <div className={styles.aurora} aria-hidden />
      <LaunchDust />
      <div className={styles.arrived}>
        <LaunchLogo className="h-20 w-20" />
        <h2 id="dieffe5-titolo" className={styles.title}>
          Dieffe <span className={styles.five}>5</span>
        </h2>

        {state === "ready" && (
          <>
            <p className={styles.subtitle}>È già sul tuo Mac. Aprila, accedi, e questa vecchia app va nel Cestino da sola.</p>
            <div className={styles.actions}>
              <button type="button" className={styles.primary} onClick={() => electron?.startHandoff?.()}>
                Apri Dieffe 5 <ArrowRight className="h-4 w-4" />
              </button>
              <button type="button" className={styles.secondary} onClick={later}>
                Alla prossima apertura
              </button>
            </div>
          </>
        )}

        {state === "downloading" && (
          <>
            <p className={styles.subtitle}>La sto scaricando: puoi continuare a lavorare, ti avviso io.</p>
            <div className={styles.bar} role="progressbar" aria-valuenow={handoff?.progress ?? 0} aria-valuemin={0} aria-valuemax={100}>
              <span style={{ width: `${handoff?.progress ?? 0}%` }} />
            </div>
            <button type="button" className={styles.secondary} onClick={onClose}>
              Continua a lavorare
            </button>
          </>
        )}

        {isMoving && (
          <>
            <p className={styles.subtitle}>
              {state === "opening" ? "Apro la nuova app…" : "Accedi nella nuova app con la tua email e password. Appena sei dentro, questa si chiude e va nel Cestino."}
            </p>
            <Loader2 className="h-6 w-6 animate-spin opacity-70" />
          </>
        )}

        {state === "blocked" && (
          <>
            <p className={styles.subtitle}>
              Il Mac chiede il tuo permesso, solo per la prima volta: in Privacy e sicurezza, in fondo, premi «Apri comunque» accanto a Dieffe. Poi torna qui.
            </p>
            <div className={styles.actions}>
              <button type="button" className={styles.primary} onClick={() => electron?.openPrivacySettings?.()}>
                Apri Privacy e sicurezza
              </button>
              <button type="button" className={styles.secondary} onClick={() => electron?.startHandoff?.()}>
                Riprova
              </button>
            </div>
          </>
        )}

        {state === "error" && (
          <>
            <p className={styles.subtitle}>Non sono riuscito a prepararla. Questa app continua a funzionare come sempre: riprovo più tardi.</p>
            <div className={styles.actions}>
              <button type="button" className={styles.primary} onClick={() => electron?.startHandoff?.()}>
                Riprova ora
              </button>
              <button type="button" className={styles.secondary} onClick={onClose}>
                Chiudi
              </button>
            </div>
          </>
        )}

        {(state === "none" || state === "idle" || state === "unsupported") && (
          <>
            <p className={styles.subtitle}>
              {electron
                ? "La nuova app è per i Mac con macOS 27. Qui continui a lavorare con questa, come sempre."
                : "La nuova app è per i Mac con macOS 27: scaricala, trascinala in Applicazioni e aprila. Solo la prima volta il Mac chiede il permesso: Privacy e sicurezza, «Apri comunque». Dal browser continui come sempre."}
            </p>
            <div className={styles.actions}>
              {!electron && (
                <a className={styles.primary} href={LAUNCH_DOWNLOAD}>
                  Scarica Dieffe 5 per Mac
                </a>
              )}
              <button type="button" className={styles.secondary} onClick={onClose}>
                Ho capito
              </button>
            </div>
          </>
        )}
      </div>

      {!isMoving && (
        <button type="button" onClick={onClose} className={styles.close} aria-label="Chiudi">
          <X className="h-4 w-4" />
        </button>
      )}
    </div>
  );
}
