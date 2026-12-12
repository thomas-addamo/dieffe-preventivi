# DF-020 · Vedere prima come sarà la nuova app Mac (mockup + scelta dei font)

| | |
|---|---|
| **Stato** | 📝 Pronta |
| **Tipo** | 🔬 Studio |
| **Priorità** | P1 |
| **Taglia · Rischio** | M · basso (non tocca il codice dell'app) |
| **Piattaforme** | app Mac (e, per i font, sito e iPhone) |
| **Modello · effort** | Opus 5.5 · high |
| **Dipende da / sblocca** | — / DF-021, DF-022 |
| **Origine** | I-001 e I-002 del 2026-12-12 |
| **Branch · versione** | — |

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
- [ ] 3 stili della stessa schermata, cliccabili, chiaro e scuro
- [ ] 2–3 coppie di font, ognuna con licenza verificata e scritta (nome, link, licenza, RFN sì/no)
- [ ] raccomandazione chiara (uno stile, una coppia)
- [ ] Thomas ha scelto; decisioni in `pm/DECISIONI.md`; DF-021 e DF-022 aggiornate e senza domande aperte
- [ ] nessun file dell'app modificato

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
| 2026-12-12 | Aggiunto l'interruttore «tocco di Liquid Glass» (I-003) |

## 13. Esito
—
