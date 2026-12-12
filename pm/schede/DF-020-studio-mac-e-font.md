# DF-020 · Vedere prima come sarà la nuova app Mac (mockup + scelta dei font)

| | |
|---|---|
| **Stato** | ✅ Chiusa (2026-12-12) |
| **Tipo** | 🔬 Studio |
| **Priorità** | P1 |
| **Taglia · Rischio** | M · basso (non tocca il codice dell'app) |
| **Piattaforme** | app Mac (e, per i font, sito e iPhone) |
| **Modello · effort** | Opus 5.5 · high |
| **Dipende da / sblocca** | — / DF-021, DF-022 |
| **Origine** | I-001 e I-002 del 2026-12-12 |
| **Branch · versione** | `claude/trusting-cray-0736d8` · nessuna (studio) |

## 1. L'idea, con le parole dell'utente
> La prima è un redesign dell'app per macOS. L'idea generale è quella di rendere l'app un po' più nativa, con tasti nativi ecc, ma ho paura di fare una schifezza […] desidero migliorare anche l'attuale impaginazione. ad esempio (naturalmente non prendendo alla lettera) l'app di claude è davvero molto bella.
> voglio anche modificare i font (naturalmente lasciando intoccabili quelli dei pdf generati). sarebbe molto figo creare un nostro font tipo Dieffe Sans e Dieffe Serif […]

## 2. Problema e valore
Thomas vuole un'app Mac più nativa e meglio impaginata, ma ha paura che il risultato sia brutto. Decidere guardando dei mockup costa poco e toglie il rischio di rifare il lavoro dopo.

## 3. Proposta decisa
Mockup HTML cliccabili (artifact privato o pagina in `pm/schede/allegati/`), **non** codice dell'app, della stessa schermata reale (elenco Preventivi + apertura di un preventivo, con barra laterale), in **3 stili**:
- **A · Attuale rifinito**: impaginazione migliorata, controlli di oggi.
- **B · Ibrido (favorito)**: cornice, barra laterale, menu e finestre di dialogo da macOS; tasti e tendine di oggi.
- **C · Molto nativo**: tutto in stile macOS, per vedere fin dove conviene arrivare.
Ogni stile mostrabile con **2–3 coppie di font** candidate per Dieffe Sans / Dieffe Serif (solo font open source con licenza OFL, vedi DF-021), in tema chiaro e scuro.
In B e C un interruttore **«tocco di Liquid Glass»** (materiali vetro leggeri su barra laterale, barra in alto e menu, senza contrasto con il resto), da accendere e spegnere per confronto (richiesta del 2026-12-12, I-003).

Scelte con Thomas (2026-12-12): prima i mockup; parti native volute = **barra laterale e finestra, menu e tasto destro, finestre di dialogo**; tasti e tendine restano quelli di oggi; font su tutte le piattaforme, redesign dell'impaginazione partendo dal Mac; font open rinominato.

**Miglioramenti proposti da Claude e accettati:** mockup prima del codice; font deciso insieme al redesign; font uguale su sito, Mac e iPhone.
**Proposti e rifiutati (non riproporre):** «tutto nativo» compresi tasti e tendine come strada di partenza (resta solo come stile C da confronto); font disegnato da zero.

## 4. Ambito
- **Dentro:** analisi dell'app Mac di oggi, 3 mockup, 2–3 coppie di font, una pagina di confronto, raccomandazione scritta.
- **Fuori:** nessuna modifica a `src/`, `electron/`, `ios/`. Nessun font PDF.
- **Piattaforme:** solo materiale di studio.

## 5. Analisi del database
Nessun impatto: è uno studio grafico.

## 6. Dove
- Shell Mac: `electron/main.ts` (finestra `hiddenInset`, `vibrancy: 'sidebar'`, semafori a 18/18), `electron/menu.ts`, `electron/context-menu.ts`, `electron/preload.ts`.
- Stile desktop: `src/app/globals.css`, sezione `[data-shell="desktop"]` / `[data-platform="mac"]` (≈30 regole; il Mac usa già SF Pro).
- Font oggi: `src/app/layout.tsx` (Inter + JetBrains Mono con `next/font/google`). PDF: `src/components/pdf-templates/` (intoccabili).
- Dialoghi: `src/components/ui/dialog.tsx`; 18 `confirm(` in `src/`.
- Restyling precedente (C1–C3, 4.9.0): `pm/archivio/2026-11-roadmap-A-D.md` §3 e `pm/archivio/allegati-A-D/01–03`: leggi solo quella sezione, per non disfare scelte già approvate.

## 7. Piano
1. Screenshot dell'app di oggi (sito in modalità desktop o app Mac) per la base dei mockup.
2. Ricerca font OFL simili per gusto ad Anthropic Sans / Serif (sans umanista-geometrica pulita; serif di testo morbida). Verifica la licenza di ognuno (OFL, eventuale Reserved Font Name che impedisce di rinominare).
3. Mockup A, B, C con selettore di font e tema.
4. Pagina di confronto con raccomandazione.
5. Mostra a Thomas, raccogli scelte, scrivi le decisioni in `pm/DECISIONI.md` e aggiorna DF-021 e DF-022 (stile, font, eventuale divisione di DF-022 in tappe).

## 8. Criteri di accettazione
- [x] 3 stili della stessa schermata, cliccabili, chiaro e scuro
- [x] 2–3 coppie di font, ognuna con licenza verificata e scritta (nome, link, licenza, RFN sì/no)
- [x] raccomandazione chiara (uno stile, una coppia)
- [x] Thomas ha scelto; decisioni in `pm/DECISIONI.md`; DF-021 e DF-022 aggiornate e senza domande aperte
- [x] nessun file dell'app modificato

## 9. Rischi
Basso. Unico rischio: mockup troppo diversi dall'app vera → usare dati e schermate reali (senza toccare preventivi reali: solo lettura).

## 10. Domande aperte
Nessuna.

## 11. Prompt
````
Modello: Opus 5.5 · Effort: high · Modalità: normale · Worktree: sì

Lavora la scheda DF-020 «Vedere prima come sarà la nuova app Mac (mockup + scelta dei font)» del project management di Dieffe Preventivi.

1. Leggi, in quest'ordine: pm/REGOLE.md, pm/BACKLOG.md, pm/schede/DF-020-studio-mac-e-font.md. Dell'archivio leggi solo §3 (Fase C) di pm/archivio/2026-11-roadmap-A-D.md.
2. Segna la scheda 🔧 In corso (scheda e backlog), con branch e data.
3. Obiettivo: mostrarmi 3 mockup cliccabili (A attuale rifinito, B ibrido, C molto nativo) della schermata Preventivi dell'app Mac, ognuno provabile con 2–3 coppie di font open source candidate per Dieffe Sans / Dieffe Serif, e consigliarmi uno stile e una coppia. Negli stili B e C aggiungi un interruttore «tocco di Liquid Glass» leggero (barra laterale, barra in alto, menu) che non vada in contrasto con il resto.
4. Parti da: electron/main.ts, electron/menu.ts, electron/context-menu.ts, src/app/globals.css (sezione [data-shell="desktop"]), src/app/layout.tsx, src/components/ui/dialog.tsx. Prendi ispirazione dalla qualità dell'app desktop di Claude (impaginazione, spazi, gerarchia), senza copiarla.
5. Vincoli: non modificare src/, electron/, ios/; non toccare i font dei PDF; solo font con licenza OFL o simile che permetta modifica e cambio nome (verifica e scrivi la licenza di ognuno); tasti e tendine restano quelli di oggi negli stili A e B; database solo in lettura.
6. Fermati e chiedimi prima di: scegliere lo stile o i font finali (li scelgo io guardando i mockup); pubblicare qualsiasi mockup in modo condiviso.
7. È fatta quando sono veri tutti i criteri del §8 della scheda. Scrivi l'esito nella scheda e aggiorna DF-021 e DF-022 con le mie scelte.
8. Non pubblicare l'app: è uno studio. Porta la scheda a ✅ quando ho scelto.
````

## 12. Registro
| Data | Cosa |
|---|---|
| 2026-12-12 | Idee registrate (I-001, I-002); scelte con Thomas; scheda pronta |
| 2026-12-12 | Presa in carico (branch `claude/trusting-cray-0736d8`) |
| 2026-12-12 | Mockup A/B/C + 3 coppie di font pronti (`allegati/DF-020/mockup.html`, artifact privato); licenze verificate |
| 2026-12-12 | Thomas sceglie **B**, ma con pagine a tutta finestra (come l'app di Claude); scarta i font del primo giro perché troppo semplici. Secondo giro: 12 sans e 12 serif confrontati, 3+3 nel mockup; in attesa della scelta dei font |
| 2026-12-12 | Thomas sceglie **Host Grotesk + Crimson Pro**; ricorda editor invariato e angoli concentrici; chiede il logo Dieffe nella barra laterale (aggiunto al mockup). Decisioni scritte, DF-021 e DF-022 aggiornate. **Chiusa ✅** |
| 2026-12-12 | Aggiunta alla scheda la richiesta «tocco di Liquid Glass» (I-003) dopo l'inizio del lavoro: non è entrata nei mockup, si valuta in DF-022 |

## 13. Esito
**Stato:** ✅ chiusa il 2026-12-12. Scelte di Thomas:
- **Stile B · Ibrido, con pagine a tutta finestra** (come nell'app di Claude) e barra laterale trasparente invariata, con il **logo Dieffe** in cima sotto i semafori.
- **Dieffe Sans = Host Grotesk**, **Dieffe Serif = Crimson Pro** (Crimson Pro non era tra i 3 serif proposti: scelto da Thomas dal campionario; OFL 1.1, nessun nome riservato, cifre tabellari sì).
- **Editor del preventivo e tabelle restano come oggi** (impaginazione attuale).
- **Angoli concentrici** (raggio esterno = interno + distanza).
Tutto scritto in `pm/DECISIONI.md`, DF-021 e DF-022.

**Dove guardarli**
- File: `pm/schede/allegati/DF-020/mockup.html` (un solo file con i font dentro: si apre anche senza rete). Licenze: `pm/schede/allegati/DF-020/licenze-font/OFL-*.txt`.
- Artifact privato (lo vede solo Thomas): https://claude.ai/artifact/2A9vA87Rs5qxwppBQ7V4vU. Non condiviso.
- Selettori in alto: stile A/B/C, Sans, Serif, tema. Clic su un preventivo per aprirlo, tasto destro sulle righe, cestino → conferma, «Nuovo preventivo», tendine Stato e Ordina.

**Dati:** codici, titoli, stati e date dall'archivio vero (lettura in produzione, 2026-12-12: 39 preventivi, 4 extra, 12 inviati); **nomi dei clienti, indirizzi e importi inventati**, perché il repository è pubblico.

**Stile scelto da Thomas (2026-12-12): B · Ibrido, con una modifica**
- Barra laterale trasparente «da Finder» come nel mockup: «perfetta».
- **Pagine a tutta finestra**, come nell'app di Claude: il contenuto non è più un pannello staccato con il trasparente intorno (`.desktop-panel` con margine 7 px e raggio 10). Arriva ai bordi della finestra e una riga sottile lo separa dalla barra laterale.
- Restano dal mockup B: barra in alto con indietro/avanti e ricerca ⌘K, elenco in un'unica tabella a righe sottili, titolo grande in Serif, menu nativo col tasto destro, conferme con l'avviso di macOS, **tasti, tendine e finestre con campi di oggi**.
- Scartati: A (cambia troppo poco) e C (tasti e tendine macOS).

**Font, primo giro (scartato il 12/12, «troppo semplici»):** Hanken Grotesk + Source Serif 4, Instrument Sans + Newsreader, Figtree + Literata.

**Font, secondo giro:** confrontati 12 sans e 12 serif OFL, tenuti i 3+3 più vicini allo stile Anthropic e più sofisticati. Licenze verificate il 2026-12-12 sui file OFL.txt ufficiali (`github.com/google/fonts/ofl/<nome>/OFL.txt`) e sui repository originali.
| Font | Ruolo | Licenza | RFN | Fonte | Cifre tabellari |
|---|---|---|---|---|---|
| Host Grotesk | Sans | SIL OFL 1.1 | No | github.com/Element-Type/HostGrotesk | sì (con `tnum`) |
| Red Hat Text | Sans | SIL OFL 1.1 | **Sì, «Red Hat»** nell'originale (marchio): rinominandolo non lo usiamo | github.com/RedHatOfficial/RedHatFont | sì |
| Familjen Grotesk | Sans | SIL OFL 1.1 | No | github.com/Familjen-Sthlm/Familjen-Grotesk | sì |
| Fraunces | Serif | SIL OFL 1.1 | No | github.com/undercasetype/Fraunces | **no** |
| Newsreader | Serif | SIL OFL 1.1 | No | github.com/productiontype/Newsreader | sì |
| Instrument Serif | Serif | SIL OFL 1.1 | No | github.com/Instrument/instrument-serif | **no** (un solo peso) |
| **Crimson Pro** (scelto) | Serif | SIL OFL 1.1 | No | github.com/Fonthausen/CrimsonPro | sì (`tnum`) |
Tutti hanno la «€».

**Raccomandazione di Claude (non seguita per il serif):** **Host Grotesk → Dieffe Sans** e **Fraunces con SOFT 50, WONK 0 → Dieffe Serif** (versione «morbida» fissata: è anche il primo ritocco che rende il font nostro). Serif solo per titoli delle pagine, titolo del preventivo e cifre grandi isolate; gli importi in colonna restano in Dieffe Sans (Fraunces non ha cifre tabellari). Alternative: Newsreader (serif più classico), Red Hat Text (sans più tranquillo).

**Prove fatte (browser integrato):** A, B (a tutta finestra, con logo), C in chiaro e scuro; Crimson Pro con cifre tabellari; tutti i font caricati; apertura preventivo; menu del tasto destro; conferme; foglio «Nuovo preventivo»; tendine; spostamento nel cestino; nessun errore in console. **Non provato:** dentro l'app Electron vera (è uno studio, non codice dell'app).

**File dell'app modificati:** nessuno (solo `pm/`).

**Dopo la scelta:** decisioni in `pm/DECISIONI.md`; DF-021 e DF-022 aggiornate, senza domande aperte. Prossimo passo: DF-021 (font), poi DF-022 (Mac).

Nota: la tela di design vuota creata per sbaglio durante il lavoro è stata eliminata il 2026-12-12 su richiesta di Thomas.
