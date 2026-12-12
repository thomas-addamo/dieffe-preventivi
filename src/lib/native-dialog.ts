import type { NativeConfirmOptions } from "@/types/electron";

/**
 * Chiede conferma prima di un'azione (DF-022).
 * Nell'app Mac apre il foglio di sistema con il nome dell'azione sul pulsante;
 * nel browser e nell'app Mac vecchia usa il confirm() di sempre.
 */
export async function askConfirm(
  message: string,
  options: Omit<NativeConfirmOptions, "message"> = {}
): Promise<boolean> {
  const show = typeof window !== "undefined" ? window.electron?.showConfirm : undefined;
  if (show) {
    try {
      return await show({ message, ...options });
    } catch {
      // App Mac senza il canale: si ricade sul confirm del browser.
    }
  }
  return window.confirm(options.detail ? `${message}\n\n${options.detail}` : message);
}
