"use client";

import { useEffect, useRef } from "react";
import styles from "./launch.module.css";

const COUNT = 150;
const COLORS = ["0,183,233", "120,170,255", "255,255,255", "150,120,255"];

/** Polvere di luce: si raccoglie verso il logo, esplode con il titolo, poi galleggia. */
export function LaunchDust() {
  const ref = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const canvas = ref.current;
    const ctx = canvas?.getContext("2d");
    if (!canvas || !ctx || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    let width = 0;
    let height = 0;
    const resize = () => {
      const scale = Math.min(window.devicePixelRatio || 1, 2);
      width = canvas.clientWidth;
      height = canvas.clientHeight;
      canvas.width = width * scale;
      canvas.height = height * scale;
      ctx.setTransform(scale, 0, 0, scale, 0, 0);
    };
    resize();
    window.addEventListener("resize", resize);

    const dust = Array.from({ length: COUNT }, (_, i) => {
      const angle = Math.random() * Math.PI * 2;
      const far = Math.max(width, height) * (0.35 + Math.random() * 0.45);
      return {
        x: width / 2 + Math.cos(angle) * far,
        y: height / 2 + Math.sin(angle) * far,
        vx: 0,
        vy: 0,
        size: 0.6 + Math.random() * 1.9,
        color: COLORS[i % COLORS.length],
        twinkle: Math.random() * Math.PI * 2,
        kick: 5 + Math.random() * 13,
        burst: false,
      };
    });

    const began = performance.now();
    let last = began;
    let frame = 0;
    const draw = (time: number) => {
      const t = (time - began) / 1000;
      const step = Math.min(2.5, (time - last) / 16.7);
      last = time;
      ctx.clearRect(0, 0, width, height);
      for (const p of dust) {
        const dx = width / 2 - p.x;
        const dy = height / 2 - p.y;
        const d = Math.hypot(dx, dy) || 1;
        if (t < 3.25) {
          // Una spirale verso il centro.
          const pull = 0.04 + t * 0.085;
          p.vx += ((dx / d) * pull - (dy / d) * pull * 0.75) * step;
          p.vy += ((dy / d) * pull + (dx / d) * pull * 0.75) * step;
          p.vx *= 0.975 ** step;
          p.vy *= 0.975 ** step;
        } else if (!p.burst) {
          p.burst = true;
          const a = Math.atan2(-dy, -dx) + (Math.random() - 0.5) * 0.7;
          p.vx = Math.cos(a) * p.kick;
          p.vy = Math.sin(a) * p.kick;
        } else {
          p.vx *= 0.955 ** step;
          p.vy *= 0.955 ** step;
          p.vx += Math.sin(t * 0.7 + p.twinkle) * 0.006 * step;
          p.vy -= 0.006 * step;
        }
        p.x += p.vx * step;
        p.y += p.vy * step;
        const speed = Math.hypot(p.vx, p.vy);
        const alpha = Math.min(1, t * 1.5) * (0.35 + 0.35 * Math.sin(t * 2 + p.twinkle) + Math.min(0.3, speed * 0.05));
        ctx.strokeStyle = ctx.fillStyle = `rgba(${p.color},${Math.max(0, alpha).toFixed(3)})`;
        ctx.beginPath();
        if (speed > 2) {
          ctx.lineWidth = p.size;
          ctx.lineCap = "round";
          ctx.moveTo(p.x, p.y);
          ctx.lineTo(p.x - p.vx * 2.2, p.y - p.vy * 2.2);
          ctx.stroke();
        } else {
          ctx.arc(p.x, p.y, p.size, 0, Math.PI * 2);
          ctx.fill();
        }
      }
      frame = requestAnimationFrame(draw);
    };
    frame = requestAnimationFrame(draw);
    return () => {
      cancelAnimationFrame(frame);
      window.removeEventListener("resize", resize);
    };
  }, []);

  return <canvas ref={ref} className={styles.dust} aria-hidden />;
}
