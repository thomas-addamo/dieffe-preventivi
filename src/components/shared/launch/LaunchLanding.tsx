"use client";

import { ArrowRight } from "lucide-react";
import { LAUNCH_DOWNLOAD, launchPhase } from "@/lib/launch";
import { useNow } from "@/lib/stores/launch";
import { cn } from "@/lib/utils";
import { LaunchLogo } from "./LaunchLogo";
import { BigCountdown } from "./LaunchShow";
import styles from "./launch.module.css";

/** L'annuncio nella pagina di presentazione, per chi non ha ancora fatto l'accesso. */
export function LaunchLanding() {
  const now = useNow();
  const phase = now === null ? "before" : launchPhase(now);
  if (phase === "over") return null;
  return (
    <section aria-label="Dieffe 5" className="mx-auto max-w-5xl px-4 pb-16 sm:px-6">
      <div className={styles.landing}>
        <div className={styles.aurora} aria-hidden />
        <div className={styles.landingBody}>
          <LaunchLogo className="h-14 w-14" />
          <h2 className={cn(styles.title, styles.landingTitle)}>
            Dieffe <span className={styles.five}>5</span>
          </h2>
          {phase === "before" ? (
            <>
              <p className={styles.subtitle}>La nuova app per Mac, riscritta da zero. 24 dicembre, ore 12:00.</p>
              <BigCountdown />
            </>
          ) : (
            <>
              <p className={styles.subtitle}>La nuova app per Mac è arrivata. Serve macOS 27.</p>
              <a className={styles.primary} href={LAUNCH_DOWNLOAD}>
                Scarica per Mac <ArrowRight className="h-4 w-4" />
              </a>
            </>
          )}
        </div>
      </div>
    </section>
  );
}
