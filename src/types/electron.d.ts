// Tipi globali per il bridge Electron esposto da electron/preload.ts.
// Necessario qui (oltre che nel preload) perché il build Next esclude la cartella
// electron/ e altrimenti non vedrebbe il tipo di window.electron usato negli hook.
//
// I metodi marcati opzionali non esistono nelle app desktop ≤ 3.12 (wrapper
// precedente): la web app deve sempre controllarne la presenza.

export interface DesktopUpdateInfo {
  version: string;
  downloadUrl: string;
  pageUrl: string;
}

/** Stato dell'aggiornamento automatico (wrapper ≥ 3.14). */
export interface DesktopUpdateStatus {
  state: "idle" | "downloading" | "ready" | "error";
  version?: string;
  progress?: number;
  canAutoInstall?: boolean;
  downloadUrl?: string;
  pageUrl?: string;
  error?: string;
}

/** Passaggio alla nuova app Mac, Dieffe 5 (wrapper ≥ 4.18, electron/handoff.ts). */
export interface DesktopHandoffStatus {
  /** unsupported: questo computer resta con l'app Electron. */
  state: "idle" | "unsupported" | "downloading" | "ready" | "opening" | "waiting" | "blocked" | "error";
  progress?: number;
  error?: string;
}

export interface ElectronBridge {
  isElectron: boolean;
  shellVersion?: string | null;
  platform?: "mac" | "win" | "linux" | null;
  getVersion: () => Promise<string>;
  getPlatform: () => Promise<string>;
  openExternal: (url: string) => Promise<void>;
  onOnlineStatus: (callback: (isOnline: boolean) => void) => () => void;
  onUpdateAvailable: (callback: (info?: DesktopUpdateInfo) => void) => () => void;
  getKnownUpdate?: () => Promise<DesktopUpdateInfo | null>;
  onUpdateStatus?: (callback: (status: DesktopUpdateStatus) => void) => () => void;
  getUpdateStatus?: () => Promise<DesktopUpdateStatus>;
  installUpdate?: () => void;
  checkForUpdates?: () => Promise<void>;
  openReleases?: () => void;
  setTheme?: (theme: "light" | "dark" | "system") => void;
  setBadgeCount?: (count: number) => void;
  onNavigate?: (callback: (path: string) => void) => () => void;
  /** Menu nativo del tasto destro (app desktop con DF-022): id della voce scelta o null. */
  showContextMenu?: (items: NativeMenuItem[]) => Promise<string | null>;
  onHandoffStatus?: (callback: (status: DesktopHandoffStatus) => void) => () => void;
  getHandoffStatus?: () => Promise<DesktopHandoffStatus>;
  startHandoff?: () => void;
  postponeHandoff?: () => void;
  openPrivacySettings?: () => void;
  /** Finestra di conferma nativa (app desktop con DF-022): true se si conferma. */
  showConfirm?: (options: NativeConfirmOptions) => Promise<boolean>;
}

export interface NativeConfirmOptions {
  message: string;
  detail?: string;
  confirmLabel?: string;
  destructive?: boolean;
}

export interface NativeMenuItem {
  id?: string;
  label?: string;
  enabled?: boolean;
  type?: "separator";
}

declare global {
  interface Window {
    electron?: ElectronBridge;
    /** Presente quando la pagina accetta navigazioni dai menu nativi. */
    __dieffeNavigate?: () => void;
    /** App iPhone: navigazione richiesta dalla tab bar nativa. */
    __dieffeIOSNavigate?: (path: string) => void;
  }
}

export {};
