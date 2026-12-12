# DF-022 · App Mac più nativa e impaginata meglio

| | |
|---|---|
| **Stato** | 🚀 Online da verificare |
| **Tipo** | 🎨 Grafica |
| **Priorità** | P1 |
| **Taglia · Rischio** | L · medio |
| **Piattaforme** | app Mac (e sito da computer, perché il Mac mostra il sito) |
| **Modello · effort** | Opus 5.5 · xhigh · modalità Piano |
| **Dipende da / sblocca** | DF-020 (stile scelto), meglio dopo DF-021 / — |
| **Origine** | I-001 del 2026-12-12 |
| **Branch · versione** | `claude/project-changes-documentation-e7b724` · 4.16.0 |

## 1. L'idea, con le parole dell'utente
> rendere l'app un po' più nativa, con tasti nativi ecc, ma ho paura di fare una schifezza […] desidero migliorare anche l'attuale impaginazione. ad esempio (naturalmente non prendendo alla lettera) l'app di claude è davvero molto bella. […] ora tasti e tendine mi piacciono, ma certe cose mi piacerebbe renderle native.

## 2. Problema e valore
L'app Mac è già in parte nativa (finestra con barra integrata, vibrancy, SF Pro, menu), ma sembra ancora un sito dentro una finestra in alcuni punti e l'impaginazione si può migliorare. Thomas la usa ogni giorno.

## 3. Proposta decisa
Si realizza lo stile scelto da Thomas in DF-020 (2026-12-12): **B · Ibrido, con pagine a tutta finestra**. Riferimento: `pm/schede/allegati/DF-020/mockup.html`, stile B (privato anche su https://claude.ai/artifact/2A9vA87Rs5qxwppBQ7V4vU).
- **Pagine a tutta finestra**, come nell'app di Claude: via il pannello staccato `.desktop-panel` (margine `--desk-gap` 7 px, raggio `--desk-radius` 10, ombra). Il contenuto arriva ai bordi della finestra, sfondo pieno, separato dalla barra laterale da una riga sottile (0,5 px).
- **Barra laterale** trasparente (vibrancy) come nel mockup, «perfetta» per Thomas: **logo Dieffe** in cima sotto i semafori (con «Dieffe Preventivi / Dieffe Ristrutturazioni», come fa già `Sidebar.tsx` sul Mac), voci con contatori, sezione Amministrazione, utente in fondo.
- **Barra in alto** della pagina: indietro/avanti, percorso, ricerca ⌘K, notifiche; riga sottile sotto.
- **Elenco preventivi** in un'unica tabella a righe sottili, titolo grande in Dieffe Serif (DF-021).
- **Angoli concentrici** ovunque: raggio esterno = raggio interno + distanza. Finestra 17 − margine 7 → voci della barra laterale 10; su macOS precedenti (`data-os-legacy`, finestra 10) ricalcolare. Vale anche per schede e riquadri dentro le pagine.
- **Editor del preventivo: resta com'è oggi**, con la sua impaginazione e le sue tabelle (sezioni, voci, totali). Cambia solo la cornice intorno (pagina a tutta finestra) e, con DF-021, il font. La vista del preventivo nel mockup è solo indicativa.

Diventano nativi, per scelta di Thomas (2026-12-12):
- **Barra laterale e finestra**: sidebar trasparente rifinita, barra del titolo, spazi e semafori allineati.
- **Menu e tasto destro**: menu della barra in alto e menu contestuali veri di macOS su tutte le liste (preventivi, clienti, cantieri).
- **Finestre di dialogo**: conferme e avvisi con il dialogo di macOS (`dialog.showMessageBox` via preload) quando si è nell'app Mac; sul sito restano quelli di oggi.
Restano come oggi: **tasti e tendine**.
Più: nuova impaginazione (spazi, gerarchia, larghezze) come nel mockup approvato.

**Accettati:** mockup prima (DF-020); dialoghi nativi solo nell'app Mac.
**Rifiutati (non riproporre):** tasti e tendine in stile macOS.

## 4. Ambito
- **Dentro:** `electron/` (finestra, menu, menu contestuali, nuovo canale per i dialoghi), CSS desktop, impaginazione delle schermate principali.
- **Fuori:** iPhone, PDF, font (DF-021), logica dei preventivi, **impaginazione e tabelle dell'editor del preventivo** (restano come oggi).
- **Tappe pubblicabili:** **a** cornice a tutta finestra + barra laterale con logo + angoli concentrici; **b** menu e tasto destro; **c** finestre di dialogo native; **d** impaginazione delle schermate (elenchi, dashboard), editor del preventivo escluso.

## 5. Analisi del database
Nessun impatto: solo interfaccia.

## 6. Dove
- `electron/main.ts` (righe ~80–90: `hiddenInset`, `trafficLightPosition`, `vibrancy`), `electron/menu.ts`, `electron/context-menu.ts`, `electron/preload.ts`, `src/types/electron.d.ts`, `src/hooks/use-electron.ts`, `src/components/shared/DesktopBridge.tsx`.
- `src/app/globals.css` sezione `[data-shell="desktop"]` / `[data-platform="mac"]`.
- Dialoghi: `src/components/ui/dialog.tsx` e i 18 `confirm(` in `src/` → un helper unico `chiediConferma()` che usa il dialogo nativo nel Mac e quello di oggi altrove.
- Mockup approvato e decisioni: esito di `pm/schede/DF-020-studio-mac-e-font.md`.

## 7. Piano
In modalità Piano: proponi il piano per tappe a–d, poi realizza una tappa per volta, ognuna provata e pubblicabile da sola.

## 8. Criteri di accettazione
- [x] app Mac a tutta finestra come lo stile B (cornice, barra in alto), chiaro e scuro — provata nell'app Electron di prova; `data-os-legacy` non provato (nessun Mac con macOS precedente)
- [x] logo Dieffe nella barra laterale; angoli concentrici (c'erano già)
- [x] editor del preventivo e tabelle con la stessa impaginazione di oggi (non toccati)
- [x] menu contestuale nativo su preventivi, clienti, cantieri
- [x] conferme native nel Mac; sul sito nel browser invariato
- [x] sito nel browser (1440, 768 e 375 px) non peggiorato
- [~] Windows: il codice Electron compila (`tsc -p electron`); build Windows non provata
- [x] test di `pm/REGOLE.md` §3: build ok; lint senza errori nei file toccati (gli errori di `pnpm lint` sono in file compilati e in file non toccati, c'erano già)
- Impaginazione delle liste a tabella (stile B): **rifiutata** da Thomas, le liste restano a schede

## 9. Rischi
Due stili mescolati (metà nativo, metà web) → seguire il mockup. Sito rotto da CSS desktop → regole sempre sotto `[data-shell="desktop"]`. Ritorno indietro: ogni tappa è un commit a sé.

## 10. Domande aperte
Nessuna dopo DF-020.

## 11. Prompt
````
Modello: Opus 5.5 · Effort: xhigh · Modalità: Piano · Worktree: sì

Lavora la scheda DF-022 «App Mac più nativa e impaginata meglio» del project management di Dieffe Preventivi.

1. Leggi, in quest'ordine: pm/REGOLE.md, pm/BACKLOG.md, pm/schede/DF-022-redesign-mac.md e l'esito di pm/schede/DF-020-studio-mac-e-font.md (stile e mockup approvati). Non leggere l'archivio.
2. Segna la scheda 🔧 In corso (scheda e backlog), con branch e data.
3. Obiettivo: rendere l'app Mac come il mockup approvato in DF-020: barra laterale e finestra, menu e tasto destro, finestre di dialogo native; tasti e tendine restano quelli di oggi; impaginazione nuova.
4. Parti da: electron/main.ts, electron/menu.ts, electron/context-menu.ts, electron/preload.ts, src/hooks/use-electron.ts, src/app/globals.css (sezione [data-shell="desktop"]), src/components/ui/dialog.tsx e i confirm( in src/.
5. Vincoli: tutte le regole CSS nuove sotto [data-shell="desktop"] così il sito nel browser non cambia; l'editor del preventivo e le sue tabelle mantengono l'impaginazione di oggi; angoli concentrici; dialoghi nativi solo nell'app Mac; non toccare iPhone, PDF, font (DF-021); nessuna scrittura sul DB; lavora per tappe a–d, una alla volta.
6. Fermati e chiedimi prima di: ogni scelta grafica che il mockup non copre; passare alla tappa successiva (mostrami gli screenshot della tappa finita).
7. È fatta quando sono veri tutti i criteri del §8 della scheda e i test di pm/REGOLE.md §3. Scrivi l'esito nella scheda, compreso ciò che non hai potuto provare.
8. Non pubblicare: porta la scheda a 🧪 Da pubblicare e chiedimi se pubblicare.
````

## 12. Registro
| Data | Cosa |
|---|---|
| 2026-12-12 | Idea registrata (I-001); parti native scelte; scheda pronta in attesa di DF-020 |
| 2026-12-12 | DF-020 chiusa: stile B a tutta finestra, logo nella barra laterale, editor invariato, angoli concentrici |
| 2026-12-12 | Presa in carico. Tappa a: pagine a tutta finestra (`.desktop-panel` senza margine né raggio, riga 0,5 px verso la barra laterale), barra in alto con indietro/avanti e ricerca a destra (300 px). Logo nella barra laterale e voci concentriche (17 − 7 = 10) c'erano già. Vista nel browser con la cornice Mac simulata, chiaro e scuro; non ancora nell'app Electron vera |
| 2026-12-12 | Tappa a provata nell'app Electron vera (sito locale): a tutta finestra ok. Le immagini mostrate prima nel browser avevano il CSS vecchio in cache: ora controllate di nuovo |
| 2026-12-12 | Tappa b: tasto destro con menu nativo macOS su preventivi (Apri, Copia codice, Duplica…, Sposta nel cestino…), clienti (Mostra scheda, Modifica…, Copia email/telefono, Elimina…) e cantieri (Apri cantiere, Mostra sulla mappa, Calendario, Note). Canale `show-context-menu` in `electron/context-menu.ts` + `window.electron.showContextMenu`; nel sito o con l'app Mac vecchia resta il menu di sempre. Barra dei menu in alto già completa, nessun cambio. Provato nell'app Electron: menu visibili, «Apri» porta al preventivo. **Serve una nuova versione dell'app Mac** perché il tasto destro nuovo compaia |
| 2026-12-12 | Tappa c: le 18 conferme del sito (`confirm()`) passano da `askConfirm()` in `src/lib/native-dialog.ts`. Nell'app Mac è un foglio macOS attaccato alla finestra, con il nome dell'azione sul pulsante («Elimina», «Sposta nel cestino», «Revoca», «Continua senza salvare») e il dettaglio in piccolo; nelle azioni che non si possono annullare (cantiere, cliente, utente) Invio sceglie «Annulla». Nel sito e nell'app Mac vecchia resta il confirm() di sempre. Il `prompt()` per rinominare un documento resta com'è (il foglio di sistema non ha un campo di testo). Provato nell'app Electron: foglio visibile, «Annulla» → no, «Elimina» → sì |
| 2026-12-12 | Tappa d: provato l'elenco preventivi del Mac a tabella con righe sottili come nel mockup B (commit 64086fe). Thomas: «le liste così non mi piacciono per nulla, mi piacevano com'erano prima». Annullato (revert 7bb939c): preventivi, clienti e cantieri restano a schede anche sul Mac |

## 13. Esito
Fatte le tappe a, b e c; la d (liste a tabella) provata e annullata su richiesta di Thomas.
- **a** pagine a tutta finestra, indietro/avanti, ricerca a destra (4d3a3e9)
- **b** tasto destro nativo su preventivi, clienti, cantieri (899221b)
- **c** 18 conferme native con `askConfirm()` (94e4940)
- Versione 4.16.0 preparata, changelog senza `important`.

**Per pubblicare servono due passi:** il sito (push su `main`, Vercel) e **una nuova app Mac** (tag `v4.16.0` → GitHub Actions «Build app desktop» → Release; l'app si aggiorna da lì). Senza la nuova app Mac il tasto destro e le conferme restano quelli di prima; la cornice a tutta finestra invece arriva subito col sito.

**Pubblicata il 2026-12-12:** sito su `main` (9e7d91d) e tag `v4.16.0` per la nuova app Mac. Ramo Neon `prova-df022-mac` cancellato il 2026-12-12 su richiesta di Thomas.

**Non provato:** macOS precedente a 26 (`data-os-legacy`), build Windows, l'app Mac compilata vera (provata la copia di sviluppo collegata al sito locale).
