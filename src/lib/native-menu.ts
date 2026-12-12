import type { MouseEvent } from "react";
import type { NativeMenuItem } from "@/types/electron";

/** Voce del menu del tasto destro; "-" è una linea di separazione. */
export type MenuEntry = { label: string; onSelect: () => void; enabled?: boolean } | "-";

/**
 * Menu del tasto destro sulle righe delle liste (DF-022).
 * Nell'app desktop mostra il menu vero del sistema; nel browser non fa nulla
 * e resta il menu di sempre.
 */
export function openNativeMenu(e: MouseEvent, entries: (MenuEntry | false | null | undefined | "")[]) {
  const show = typeof window !== "undefined" ? window.electron?.showContextMenu : undefined;
  if (!show) return;
  const list = entries.filter(Boolean) as MenuEntry[];
  if (!list.length) return;
  e.preventDefault();
  e.stopPropagation();
  const items: NativeMenuItem[] = list.map((it, i) =>
    it === "-" ? { type: "separator" } : { id: String(i), label: it.label, enabled: it.enabled !== false }
  );
  void show(items).then((id) => {
    const chosen = id == null ? undefined : list[Number(id)];
    if (chosen && chosen !== "-") chosen.onSelect();
  });
}

/** Copia negli appunti senza far rumore se il permesso manca. */
export function copyText(text: string) {
  void navigator.clipboard?.writeText(text).catch(() => {});
}
