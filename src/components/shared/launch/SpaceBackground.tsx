"use client";

import { useEffect, useRef } from "react";
import styles from "./launch.module.css";

const STARS = 130;
const COLORS = ["255,255,255", "255,255,255", "120,170,255", "0,183,233", "150,120,255"];
const FRAME_MS = 1000 / 30;

/** Lo spazio dell'annuncio, ma calmo: sta dietro la Dashboard fino all'uscita di
 *  Dieffe 5. Stelle che scorrono piano e, ogni tanto, una stella cadente. */
export function SpaceBackground() {
  const ref = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const canvas = ref.current;
    const ctx = canvas?.getContext("2d");
    if (!canvas || !ctx) return;
    const isCalm = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

    // Posizioni da 0 a 1: ridimensionando la finestra le stelle restano sparse.
    const stars = Array.from({ length: STARS }, (_, i) => {
      const depth = Math.random();
      return {
        x: Math.random(),
        y: Math.random(),
        size: 0.5 + depth * 1.2,
        speed: 1.5 + depth * 6,
        color: COLORS[i % COLORS.length],
        glow: 0.25 + depth * 0.5,
        twinkle: Math.random() * Math.PI * 2,
      };
    });

    let width = 0;
    let height = 0;
    let frame = 0;
    let last = 0;
    let comet = { at: 5, x: 0.7, y: 0.1 };

    const draw = (t: number) => {
      ctx.clearRect(0, 0, width, height);
      for (const s of stars) {
        const x = (((s.x * width - s.speed * t) % width) + width) % width;
        const y = (((s.y * height - s.speed * 0.35 * t) % height) + height) % height;
        const alpha = s.glow * (0.7 + 0.3 * Math.sin(t * 0.9 + s.twinkle));
        ctx.fillStyle = `rgba(${s.color},${alpha.toFixed(3)})`;
        ctx.beginPath();
        ctx.arc(x, y, s.size, 0, Math.PI * 2);
        ctx.fill();
      }
      const p = (t - comet.at) / 1.1;
      if (p > 1) {
        comet = { at: t + 9 + Math.random() * 9, x: 0.35 + Math.random() * 0.6, y: Math.random() * 0.35 };
      } else if (p > 0) {
        const x = comet.x * width - p * 420;
        const y = comet.y * height + p * 190;
        const tail = ctx.createLinearGradient(x, y, x + 130, y - 59);
        tail.addColorStop(0, `rgba(190,225,255,${(0.75 * Math.sin(p * Math.PI)).toFixed(3)})`);
        tail.addColorStop(1, "rgba(190,225,255,0)");
        ctx.strokeStyle = tail;
        ctx.lineWidth = 1.6;
        ctx.beginPath();
        ctx.moveTo(x, y);
        ctx.lineTo(x + 130, y - 59);
        ctx.stroke();
      }
    };

    const resize = () => {
      const scale = Math.min(window.devicePixelRatio || 1, 2);
      width = canvas.clientWidth;
      height = canvas.clientHeight;
      canvas.width = width * scale;
      canvas.height = height * scale;
      ctx.setTransform(scale, 0, 0, scale, 0, 0);
      draw(last / 1000);
    };
    const observer = new ResizeObserver(resize);
    observer.observe(canvas);

    const loop = (time: number) => {
      frame = requestAnimationFrame(loop);
      if (time - last < FRAME_MS) return;
      last = time;
      draw(time / 1000);
    };
    if (!isCalm) {
      comet.at = performance.now() / 1000 + 5;
      frame = requestAnimationFrame(loop);
    }
    return () => {
      cancelAnimationFrame(frame);
      observer.disconnect();
    };
  }, []);

  return (
    <div className={styles.spaceSky} aria-hidden>
      <div className={styles.aurora} />
      <canvas ref={ref} className={styles.dust} />
    </div>
  );
}
