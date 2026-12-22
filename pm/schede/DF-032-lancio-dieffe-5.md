# DF-032 · Dieffe 5: annuncio, countdown e passaggio dalla vecchia app Mac

| | |
|---|---|
| **Stato** | 🚀 Online dal 2026-12-22 (4.18.0 + `mac-v5.0.0`) |
| **Tipo** | ✨⚙️ |
| **Priorità** | P0 (data fissa: **24 dicembre 2026, ore 12:00**) |
| **Taglia · Rischio** | L · alto (tocca l'app installata sui computer) |
| **Piattaforme** | sito · app Electron · app Mac nuova |
| **Dipende da / sblocca** | DF-024 / DF-030 |
| **Origine** | I-005 del 2026-12-22 |
| **Branch · versione** | `claude/df-023-prototipo` (dev) · 4.18.0, poi 5.0.0 |

## 1. L'idea, con le parole dell'utente
> «crea una grafica animata che si riempie a schermo intero […] per 10 secondi all'apertura. Non si può togliere. Dopo i 10 secondi sparisce, e si riduce a icona in alto con un countdown.» · «L'animazione falla durare anche un po' di più.»
> «L'iscrizione all'Apple Developer non ce l'ho […] La autorizziamo la prima volta e le altre si autoinstalla tranquillamente. […] sono d'accordissimo. Procediamo»

## 2. Annuncio
- Data in un punto solo: `src/lib/launch.ts`. Animazione di **14 secondi**, non si chiude; poi diventa l'icona con il countdown (`src/components/shared/launch/`). Si rivede toccando l'icona (lì si può chiudere).
- Non ricompare entro 3 ore. Se si ricarica la pagina a metà, riparte. Mai nelle pagine dei clienti né nell'app iPhone.
- Alle 12:00 cambia da solo in «Dieffe 5», anche a pagina aperta. L'icona resta 14 giorni.

## 3. Passaggio (`electron/handoff.ts`, dalla 4.18.0)
Solo Mac con chip Apple e macOS 27. Chiede la data al server, scarica la nuova app da GitHub (`mac-v…`), controlla impronta e firma, la mette in Applicazioni al clic o alla prossima apertura, la apre e **aspetta che si entri** (`pronta.json`, scritto da `mac/…/App/Handoff.swift`). Solo allora si chiude e va nel Cestino. Se non si apre, spiega come autorizzarla e resta al suo posto. Riscaricata dopo, non si sposta di nuovo.

## 4. Aggiornamenti della nuova app (`mac/…/App/Updater.swift`)
Ogni 6 ore; si installa alla chiusura o con «Aggiorna». Pacchetto: `mac/Tools/rilascio.sh`. **Firma ad hoc**: il certificato di sviluppo contiene l'email di Thomas e il repository è pubblico.
Per questo l'accesso non sta più nel Portachiavi (chiederebbe la password a ogni aggiornamento) ma in un file privato dell'utente, `accesso.plist`. Il Portachiavi non si legge più: sul Mac di Thomas ci sono ancora le voci della versione di prova (tolta il 2026-12-22 su sua richiesta: la scarica al lancio come tutti) e leggerle farebbe comparire la richiesta della password.

## 5. Database
Nessun impatto: nessuna tabella e nessuna query nuova. `/api/public/launch` risponde solo con la data.

## 6. Prove (2026-12-22, su copie con nomi e cartelle diversi)
- [x] animazione, icona, riapertura, cambio alle 12:00 a pagina aperta; 1440 e 375 px; pagina di presentazione
- [x] aggiornamento: impronta sbagliata e firma rotta rifiutate, versione buona installata alla chiusura e con «Riavvia»
- [x] passaggio: senza accesso la vecchia resta, con l'accesso va nel Cestino; rinvio; vecchia riscaricata
- [ ] prima autorizzazione («Apri comunque») su un altro Mac: qui non si può provare
- [x] il download vero da GitHub: impronta e firma giuste

## 7. Cosa manca, in ordine
1. ✅ Fatto il 2026-12-22: sito 4.18.0 su `main`, build Electron `v4.18.0`, `mac/Tools/rilascio.sh pubblica` (`mac-v5.0.0`, mai `v5.0.0`, mai «latest»). Da qui il 24 alle 12:00 parte tutto da solo.
2. Controllare che l'app Electron di Thomas si aggiorni alla 4.18.0 **prima** del 24.
3. Il 24: versione 5.0.0 per sito e iPhone (con `important: true`), con un altro «Sì, pubblica».

**Come si torna indietro:** spostare la data in `launch.ts` e pubblicare il sito ferma annuncio e passaggio per tutti.
