"use client";

import { useCallback, useEffect, useRef } from "react";
import { X } from "lucide-react";
import { useElectron } from "@/hooks/use-electron";
import { isIOSApp } from "@/lib/ios-app";
import { LAUNCH_AT, countdown, launchPhase, shouldOpenShow } from "@/lib/launch";
import { useLaunchStore, useNow } from "@/lib/stores/launch";
import { cn } from "@/lib/utils";
import { LaunchArrived } from "./LaunchArrived";
import { LaunchDust } from "./LaunchDust";
import { LaunchLogo } from "./LaunchLogo";
import styles from "./launch.module.css";

// Annuncio di Dieffe 5 a pagina intera (DF-032). A ogni apertura del sito e
// dell'app Electron dura 14 secondi e non si può chiudere (scelte di Thomas), poi
// si riduce nell'icona in alto con il conto alla rovescia. L'app iPhone ha il suo
// (ios/Dieffe/Native/Launch); mai nelle pagine per i clienti.

const SHOW_MS = 14_000;
const SHRINK_MS = 820;
const SEEN_KEY = "dieffe5-annuncio";
const ARRIVED_KEY = "dieffe5-arrivata";

/** `sessionStorage` dura quanto la finestra: chiusa e riaperta, è una nuova apertura. */
type Memory = "localStorage" | "sessionStorage";

function read(key: string, memory: Memory): number | null {
  try {
    const value = Number(window[memory].getItem(key));
    return Number.isFinite(value) && value > 0 ? value : null;
  } catch {
    return null;
  }
}

function remember(key: string, memory: Memory) {
  try {
    window[memory].setItem(key, String(Date.now()));
  } catch {
    // Senza memoria si rivede alla prossima apertura.
  }
}

/** Una scheda aperta da un link del sito stesso: l'app era già aperta. */
function isOpenedFromHere(): boolean {
  return window.history.length <= 1 && document.referrer.startsWith(`${window.location.origin}/`);
}

function visiblePill(): DOMRect | null {
  for (const el of document.querySelectorAll<HTMLElement>("[data-launch-pill]")) {
    const r = el.getBoundingClientRect();
    if (r.width > 0 && r.height > 0) return r;
  }
  return null;
}

/** Nella pagina di presentazione (`isLanding`) c'è solo l'annuncio: vista lì, dopo l'accesso non si ripete. */
export function LaunchShow({ isLanding = false }: { isLanding?: boolean }) {
  const { view, open, setHandoff, handoff } = useLaunchStore();
  const { electron } = useElectron();

  // All'apertura: prima dell'uscita l'annuncio, dopo (una volta) «è arrivata».
  useEffect(() => {
    if (isIOSApp()) return;
    // L'app Electron passa di qui solo per andare all'accesso.
    if (isLanding && window.electron?.isElectron) return;
    const now = Date.now();
    if (shouldOpenShow(now, read(SEEN_KEY, "sessionStorage"))) {
      if (!isOpenedFromHere()) open("opening");
    } else if (!isLanding && launchPhase(now) === "out" && !read(ARRIVED_KEY, "localStorage")) {
      remember(ARRIVED_KEY, "localStorage");
      open("arrived");
    }
    return () => open(null);
  }, [open, isLanding]);

  // Si segna come vista solo alla fine: ricaricare la pagina non la salta.
  const finish = useCallback(() => {
    remember(SEEN_KEY, "sessionStorage");
    open(null);
  }, [open]);

  // App Electron: a che punto è il passaggio alla nuova app.
  useEffect(() => {
    if (!electron?.onHandoffStatus) return;
    electron.getHandoffStatus?.().then((s) => s && setHandoff(s)).catch(() => {});
    return electron.onHandoffStatus(setHandoff);
  }, [electron, setHandoff]);

  // La nuova app è scaricata: lo si dice, senza coprire chi sta scrivendo.
  const isReady = handoff?.state === "ready";
  useEffect(() => {
    if (!isReady) return;
    const el = document.activeElement;
    const isWriting = el instanceof HTMLElement && (el.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(el.tagName));
    if (!isWriting && !document.querySelector('[role="dialog"]')) open("arrived");
  }, [isReady, open]);

  if (view === "arrived") return <LaunchArrived onClose={() => open(null)} />;
  if (view) return <Stage key={view} locked={view === "opening"} onDone={finish} />;
  return null;
}

function Stage({ locked, onDone }: { locked: boolean; onDone: () => void }) {
  const root = useRef<HTMLDivElement>(null);
  const leaving = useRef(false);

  /** Tutta la pagina si stringe fino a diventare l'icona in alto. */
  const leave = useCallback(() => {
    const el = root.current;
    if (!el || leaving.current) return;
    leaving.current = true;
    const pill = visiblePill();
    const calm = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    el.dataset.leaving = "";
    const frames: Keyframe[] =
      pill && !calm
        ? [
            { clipPath: "inset(0px 0px 0px 0px round 0px)" },
            {
              clipPath: `inset(${pill.top}px ${window.innerWidth - pill.right}px ${window.innerHeight - pill.bottom}px ${pill.left}px round ${pill.height / 2}px)`,
            },
          ]
        : [{ opacity: 1 }, { opacity: 0 }];
    const run = el.animate(frames, { duration: calm ? 200 : SHRINK_MS, easing: "cubic-bezier(0.7, 0, 0.16, 1)", fill: "forwards" });
    run.onfinish = onDone;
    run.oncancel = onDone;
  }, [onDone]);

  useEffect(() => {
    const el = root.current;
    const before = document.activeElement;
    el?.focus({ preventScroll: true });
    const timer = setTimeout(leave, SHOW_MS);
    // Sotto non si scrive e non si naviga per sbaglio mentre l'annuncio copre la pagina.
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape" && !locked) leave();
      if (!e.metaKey && !e.ctrlKey) {
        e.stopPropagation();
        if (e.key !== "Enter" && e.key !== " ") e.preventDefault();
      }
    };
    window.addEventListener("keydown", onKey, true);
    return () => {
      clearTimeout(timer);
      window.removeEventListener("keydown", onKey, true);
      if (before instanceof HTMLElement) before.focus({ preventScroll: true });
    };
  }, [leave, locked]);

  return (
    <div ref={root} role="dialog" aria-modal="true" aria-label="Dieffe 5 arriva il 24 dicembre alle 12" tabIndex={-1} className={styles.stage}>
      <div className={styles.aurora} aria-hidden />
      <LaunchDust />
      <div className={styles.scenes}>
        <div className={cn(styles.scene, styles.sceneLogo)} aria-hidden>
          <LaunchLogo className={styles.logo} pieceClassName={styles.piece} />
          <span className={styles.ring} />
        </div>

        <div className={cn(styles.scene, styles.sceneTitle)}>
          <p className={styles.kicker}>Sta per arrivare</p>
          <h2 className={styles.title}>
            Dieffe <span className={styles.five}>5</span>
          </h2>
          <p className={styles.subtitle}>Riscritta da zero. Fatta per il Mac.</p>
        </div>

        <div className={cn(styles.scene, styles.sceneApp)}>
          <MiniApp />
          <div className={styles.captions}>
            <p>Un&apos;app vera per il Mac</p>
            <p>Veloce anche nei preventivi più lunghi</p>
            <p>Lavora anche senza connessione</p>
          </div>
        </div>

        <div className={cn(styles.scene, styles.sceneDate)}>
          <p className={styles.kicker}>24 dicembre, ore 12:00</p>
          <BigCountdown />
          <p className={styles.subtitle}>Dieffe 5 su Mac e iPhone</p>
        </div>
      </div>

      {locked ? (
        <span className={styles.progress} aria-hidden />
      ) : (
        <button type="button" onClick={leave} className={styles.close} aria-label="Chiudi l'annuncio">
          <X className="h-4 w-4" />
        </button>
      )}
    </div>
  );
}

export function BigCountdown() {
  const now = useNow();
  const c = countdown(now ?? LAUNCH_AT);
  const parts = [
    { value: c.days, label: c.days === 1 ? "giorno" : "giorni" },
    { value: c.hours, label: c.hours === 1 ? "ora" : "ore" },
    { value: c.minutes, label: "minuti" },
    { value: c.seconds, label: "secondi" },
  ];
  return (
    <div className={styles.countdown} style={now === null ? { visibility: "hidden" } : undefined} role="timer" aria-live="off">
      {parts.map((p) => (
        <div key={p.label[0] + p.label.length} className={styles.unit}>
          <span key={p.value} className={styles.digits}>
            {String(p.value).padStart(2, "0")}
          </span>
          <span className={styles.unitLabel}>{p.label}</span>
        </div>
      ))}
    </div>
  );
}

/** Una finestra della nuova app, con dati inventati. */
function MiniApp() {
  const rows = [
    ["Ristrutturazione bagno", "8.450 €", "#34c759"],
    ["Rifacimento tetto", "27.900 €", "#0a84ff"],
    ["Cappotto termico", "41.200 €", "#34c759"],
    ["Pavimenti in gres", "6.300 €", "#8e8e93"],
  ];
  return (
    <div className={styles.window} aria-hidden>
      <div className={styles.side}>
        <span className={styles.lights}>
          <i /> <i /> <i />
        </span>
        {["Home", "Preventivi", "Clienti", "Cantieri", "Statistiche"].map((label, i) => (
          <span key={label} className={cn(styles.navItem, i === 0 && styles.navOn)}>
            {label}
          </span>
        ))}
      </div>
      <div className={styles.main}>
        <p className={styles.hello}>Buongiorno</p>
        <div className={styles.hero}>
          <span>
            <small>Accettati a dicembre</small>
            <b>52.400 €</b>
          </span>
          <span className={styles.bars}>
            {[34, 52, 40, 66, 58, 92].map((h, i) => (
              <i key={i} style={{ height: `${h}%`, animationDelay: `${7.5 + i * 0.07}s` }} />
            ))}
          </span>
        </div>
        {rows.map(([name, total, color]) => (
          <p key={name} className={styles.row}>
            <i style={{ background: color }} />
            <span>{name}</span>
            <b>{total}</b>
          </p>
        ))}
      </div>
    </div>
  );
}
