import { app, BrowserWindow, net, shell } from 'electron';
import { execFile } from 'child_process';
import { accessSync, constants, existsSync, mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from 'fs';
import { homedir, tmpdir } from 'os';
import { join } from 'path';
import { promisify } from 'util';
import { APP_URL, GITHUB_REPO, isDev, isMac } from './config';
import { currentAppBundle, download, forgetUpdate, isNewer, log, type GithubAsset } from './updates';

const run = promisify(execFile);

// ─────────────────────────────────────────────────────────────────────────────
// Passaggio alla nuova app Mac, Dieffe 5 (DF-032).
//
//   1. il server dice quando si può (GET /api/public/launch);
//   2. si scarica la nuova app da GitHub (etichette «mac-v…») e si controllano
//      impronta e firma, come per gli aggiornamenti;
//   3. al clic, o alla prossima apertura, si mette in Applicazioni e si apre;
//   4. SOLO quando la nuova app scrive che qualcuno è entrato («pronta.json»)
//      questa si chiude e va nel Cestino. Se qualcosa va storto resta tutto
//      com'è: nessuno rimane senza programma.
//
// Su Windows e sui Mac senza macOS 27 non succede niente. Chi dopo il passaggio
// riscarica questa app da GitHub può usarla: non si sposta da sola due volte.
// ─────────────────────────────────────────────────────────────────────────────

export interface HandoffStatus {
  state: 'idle' | 'unsupported' | 'downloading' | 'ready' | 'opening' | 'waiting' | 'blocked' | 'error';
  progress?: number;
  error?: string;
}

interface Memory {
  /** Rimandato: alla prossima apertura si passa senza richiederlo. */
  postponed?: boolean;
  /** Già fatto una volta su questo computer. */
  done?: string;
}

const NEW_APP_ID = 'it.dieffe.preventivi.mac';
const NEW_APP_NAME = 'Dieffe.app';
const ASSET_NAME = 'Dieffe-mac.zip';
const TAG = /^mac-v(\d+\.\d+\.\d+)$/;
const MIN_MACOS = 27;
const RETRY_MS = 30 * 60 * 1000;
const MAX_WAIT_MS = 6 * 60 * 60 * 1000;

/** Lo scrive la nuova app quando si è dentro (mac/…/App/Handoff.swift). */
const READY_FILE = join(homedir(), 'Library', 'Application Support', NEW_APP_ID, 'pronta.json');

let status: HandoffStatus = { state: 'idle' };
let prepared: string | null = null; // la nuova app scaricata, non ancora in Applicazioni
let workDir: string | null = null;
let busy = false;
let getWin: () => BrowserWindow | null = () => null;

function setStatus(next: HandoffStatus) {
  if (next.state !== status.state) log(`passaggio: ${next.state}${next.error ? ` — ${next.error}` : ''}`);
  status = next;
  const win = getWin();
  if (win && !win.isDestroyed()) win.webContents.send('handoff-status', status);
}

export const getHandoffStatus = () => status;

// ─── Memoria ────────────────────────────────────────────────────────────────

const memoryFile = () => join(app.getPath('userData'), 'passaggio.json');

function readMemory(): Memory {
  try {
    return JSON.parse(readFileSync(memoryFile(), 'utf8')) as Memory;
  } catch {
    return {};
  }
}

function writeMemory(next: Memory) {
  try {
    writeFileSync(memoryFile(), JSON.stringify(next));
  } catch {
    // Si richiederà la prossima volta.
  }
}

// ─── Preparazione ───────────────────────────────────────────────────────────

function isSupported(): boolean {
  return isMac && process.arch === 'arm64' && Number(process.getSystemVersion().split('.')[0]) >= MIN_MACOS;
}

/** Applicazioni, o quella personale se la prima non si può scrivere. */
function applicationsFolder(): string {
  try {
    accessSync('/Applications', constants.W_OK);
    return '/Applications';
  } catch {
    const own = join(homedir(), 'Applications');
    mkdirSync(own, { recursive: true });
    return own;
  }
}

async function plist(bundle: string, key: string): Promise<string> {
  const { stdout } = await run('/usr/bin/plutil', ['-extract', key, 'raw', '-o', '-', join(bundle, 'Contents', 'Info.plist')]);
  return stdout.trim();
}

/** Versione della nuova app già installata, o null. */
async function installedVersion(bundle: string): Promise<string | null> {
  if (!existsSync(bundle)) return null;
  if ((await plist(bundle, 'CFBundleIdentifier')) !== NEW_APP_ID) throw new Error(`in Applicazioni c'è un'altra app con nome ${NEW_APP_NAME}`);
  return plist(bundle, 'CFBundleShortVersionString');
}

async function latestNewApp(): Promise<{ version: string; asset: GithubAsset }> {
  const res = await net.fetch(`https://api.github.com/repos/${GITHUB_REPO}/releases?per_page=30`, {
    headers: { Accept: 'application/vnd.github+json', 'User-Agent': 'DieffePreventivi-Desktop' },
  });
  if (!res.ok) throw new Error(`GitHub HTTP ${res.status}`);
  const releases = (await res.json()) as { tag_name: string; draft: boolean; prerelease: boolean; assets: GithubAsset[] }[];
  let best: { version: string; asset: GithubAsset } | null = null;
  for (const release of releases) {
    const version = TAG.exec(release.tag_name)?.[1];
    const asset = release.assets?.find((a) => a.name === ASSET_NAME);
    if (!version || !asset || release.draft || release.prerelease) continue;
    if (!best || isNewer(version, best.version)) best = { version, asset };
  }
  if (!best) throw new Error('la nuova app non è ancora su GitHub');
  return best;
}

async function verify(bundle: string) {
  await run('/usr/bin/codesign', ['--verify', '--deep', '--strict', bundle]);
  if ((await plist(bundle, 'CFBundleIdentifier')) !== NEW_APP_ID) throw new Error('pacchetto non riconosciuto');
}

function cleanup() {
  prepared = null;
  if (workDir) rmSync(workDir, { recursive: true, force: true });
  workDir = null;
}

/** Scarica e controlla la nuova app, se non c'è già. */
async function prepare() {
  const target = join(applicationsFolder(), NEW_APP_NAME);
  const installed = await installedVersion(target);
  const latest = await latestNewApp().catch((e: Error) => {
    // Già installata: si può passare anche se GitHub non risponde.
    if (installed) return null;
    throw e;
  });
  if (installed && (!latest || !isNewer(latest.version, installed))) return;
  if (!latest) return;
  // Installata ma vecchia: se è aperta ci pensa lei ad aggiornarsi.
  if (installed && (await isRunning(target))) return;

  cleanup();
  workDir = mkdtempSync(join(tmpdir(), 'dieffe-5-'));
  const zip = join(workDir, ASSET_NAME);
  setStatus({ state: 'downloading', progress: 0 });
  await download(latest.asset, zip, (progress) => setStatus({ state: 'downloading', progress }));
  const folder = join(workDir, 'app');
  await run('/usr/bin/ditto', ['-x', '-k', zip, folder]);
  const bundle = join(folder, NEW_APP_NAME);
  if (!existsSync(bundle)) throw new Error('pacchetto non valido');
  await verify(bundle);
  prepared = bundle;
}

/** La nuova app installata qui è aperta? (Non basta il nome: conta la cartella.) */
async function isRunning(bundle: string): Promise<boolean> {
  try {
    const { stdout } = await run('/bin/ps', ['-axo', 'comm=']);
    return stdout.split('\n').some((line) => line.startsWith(`${bundle}/Contents/MacOS/`));
  } catch {
    return false;
  }
}

// ─── Passaggio ──────────────────────────────────────────────────────────────

async function install(): Promise<string> {
  const target = join(applicationsFolder(), NEW_APP_NAME);
  if (!prepared || !workDir) return target;
  // Quella che c'era si tiene da parte finché la nuova non è a posto.
  const backup = join(workDir, 'precedente.app');
  const had = (await installedVersion(target)) !== null;
  if (had) renameSync(target, backup);
  try {
    await run('/usr/bin/ditto', [prepared, target]);
    await verify(target);
  } catch (error) {
    rmSync(target, { recursive: true, force: true });
    if (had) renameSync(backup, target);
    throw error;
  }
  cleanup();
  return target;
}

function readyStamp(): number {
  try {
    return statSync(READY_FILE).mtimeMs;
  } catch {
    return 0;
  }
}

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

/** Mette in Applicazioni la nuova app, la apre e aspetta che qualcuno sia dentro. */
export async function startHandoff() {
  if (busy || !['ready', 'blocked', 'error'].includes(status.state)) return;
  if (status.state === 'error') return void tick();
  busy = true;
  try {
    setStatus({ state: 'opening' });
    const target = await install();
    const began = Date.now();
    try {
      await run('/usr/bin/open', [target]);
    } catch (error) {
      log(`passaggio: la nuova app non si apre — ${(error as Error).message}`);
      return setStatus({ state: 'blocked' });
    }
    // Il Mac può fermarla senza dare errore: se dopo un po' non gira, serve il permesso.
    for (let i = 0; i < 12 && !(await isRunning(target)); i++) await sleep(1000);
    if (!(await isRunning(target))) return setStatus({ state: 'blocked' });
    setStatus({ state: 'waiting' });
    while (readyStamp() < began) {
      await sleep(1000);
      // Chiusa prima di entrare: si torna al punto di partenza.
      if (!(await isRunning(target))) return setStatus({ state: 'ready' });
    }
    await retire();
  } catch (error) {
    setStatus({ state: 'error', error: (error as Error).message });
  } finally {
    busy = false;
  }
}

/** Ultimo atto: questa app si chiude e va nel Cestino (da lì si può riprendere). */
async function retire() {
  // Le ultime parole scritte qui partono da sole dopo poco: un attimo in più.
  await sleep(3000);
  writeMemory({ done: new Date().toISOString() });
  forgetUpdate();
  const bundle = currentAppBundle();
  if (bundle && !isDev && !bundle.startsWith('/Volumes/')) {
    try {
      await shell.trashItem(bundle);
      log('passaggio: fatto, app nel Cestino');
    } catch (error) {
      log(`passaggio: fatto, ma non riesco ad andare nel Cestino — ${(error as Error).message}`);
    }
  }
  app.quit();
}

/** «Alla prossima apertura». */
export function postponeHandoff() {
  writeMemory({ ...readMemory(), postponed: true });
}

export function openPrivacySettings() {
  void shell.openExternal('x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Security');
}

// ─── Quando ─────────────────────────────────────────────────────────────────

async function tick() {
  let next = RETRY_MS;
  try {
    const res = await net.fetch(new URL('/api/public/launch', APP_URL).toString(), { cache: 'no-store' });
    if (!res.ok) throw new Error(`server HTTP ${res.status}`);
    const launch = (await res.json()) as { open: boolean; opensInMs: number };
    if (!launch.open) {
      // Un po' di secondi a caso: non tutti insieme. Si richiede comunque ogni 6 ore, se la data cambia.
      next = Math.min(launch.opensInMs + 1000 + Math.random() * 4000, MAX_WAIT_MS);
    } else {
      await prepare();
      setStatus({ state: 'ready' });
      if (readMemory().postponed) {
        writeMemory({});
        void startHandoff();
      }
      return;
    }
  } catch (error) {
    cleanup();
    setStatus({ state: 'error', error: (error as Error).message });
  }
  setTimeout(() => void tick(), next);
}

export function startHandoffChecks(getWindow: () => BrowserWindow | null) {
  getWin = getWindow;
  if (!isSupported() || readMemory().done) {
    status = { state: 'unsupported' };
    return;
  }
  setTimeout(() => void tick(), 5000);
}
