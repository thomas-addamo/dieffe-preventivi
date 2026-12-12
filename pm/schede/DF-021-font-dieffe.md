# DF-021 · Il font di Dieffe: Dieffe Sans e Dieffe Serif su sito, Mac e iPhone

| | |
|---|---|
| **Stato** | 📝 Pronta |
| **Tipo** | 🎨 Grafica |
| **Priorità** | P2 |
| **Taglia · Rischio** | M · medio (tocca tutta l'interfaccia) |
| **Piattaforme** | sito · app Mac · iPhone |
| **Modello · effort** | Opus 5.5 · high |
| **Dipende da / sblocca** | DF-020 (coppia di font scelta) / DF-022 |
| **Origine** | I-002 del 2026-12-12 |
| **Branch · versione** | — |

## 1. L'idea, con le parole dell'utente
> voglio anche modificare i font (naturalmente lasciando intoccabili quelli dei pdf generati). sarebbe molto figo creare un nostro font tipo Dieffe Sans e Dieffe Serif, che assomigli molto a quello attualmente utilizzato da Antropich Sans. Non so come si creano i font e non credo nemmeno si possa fare.

## 2. Problema e valore
Oggi il sito usa Inter, il Mac SF Pro, l'iPhone il font di sistema: tre identità diverse. Un font proprio dà carattere all'app e la rende riconoscibile ovunque.

## 3. Proposta decisa
Si può fare senza disegnare un font da zero: si parte dai due font open source scelti da Thomas in DF-020 (2026-12-12) e si rinominano **Dieffe Sans** e **Dieffe Serif**. Copiare Anthropic Sans/Serif no: sono proprietari.

| Diventa | Font di partenza | Fonte ufficiale | Licenza | Nome riservato | Cifre tabellari |
|---|---|---|---|---|---|
| **Dieffe Sans** | Host Grotesk (Element Type), variabile 300–800 | github.com/Element-Type/HostGrotesk (copia Google Fonts: github.com/google/fonts/tree/main/ofl/hostgrotesk) | SIL OFL 1.1 | no | sì (`tnum`) |
| **Dieffe Serif** | Crimson Pro (Jacques Le Bailly / Fonthausen), variabile 200–900 | github.com/Fonthausen/CrimsonPro (copia Google Fonts: github.com/google/fonts/tree/main/ofl/crimsonpro) | SIL OFL 1.1 | no | sì (`tnum`, verificato nel mockup) |

Licenze verificate il 2026-12-12; testi in `pm/schede/allegati/DF-020/licenze-font/`. Nel file OFL di Dieffe Sans/Serif restano le righe di copyright originali.
- **Sans**: tutto il testo dell'interfaccia, su sito, Mac e iPhone. Importi con cifre tabellari.
- **Serif**: solo titoli delle pagine (es. «Preventivi», peso ~500) e cifre grandi isolate (totali della dashboard e delle statistiche). Non nelle tabelle e non nell'editor del preventivo.
- **Ritocchi ai glifi:** nessuno deciso; solo nuovo nome (tabella `name`) e sottoinsieme latino. Altri ritocchi si chiedono a Thomas.
- **PDF**: intoccabili.
- Aspetto di riferimento: mockup `pm/schede/allegati/DF-020/mockup.html` (selettori Sans «Host Grotesk», Serif «Crimson Pro»).

**Miglioramenti accettati:** stesso font su sito, Mac e iPhone; partenza da OFL.
**Rifiutati (non riproporre):** font disegnato da zero; copia di Anthropic Sans.

## 4. Ambito
- **Dentro:** file del font (sorgente + `woff2` variabile per il web, `ttf/otf` per iOS), file di licenza OFL con il nome del font originale, sostituzione di Inter nel sito e di SF Pro nell'app Mac, font personalizzato nell'app iPhone, cifre tabellari negli importi.
- **Fuori:** font dei PDF (`src/components/pdf-templates/`), JetBrains Mono (resta per il codice), impaginazione (è DF-022).

## 5. Analisi del database
Nessun impatto.

## 6. Dove
- `src/app/layout.tsx` (oggi `next/font/google` Inter → `next/font/local` con Dieffe Sans/Serif; leggi prima la guida in `node_modules/next/dist/docs/` su `next/font/local`).
- `src/app/globals.css`: `--font-sans` (riga ~147), `body` (~158), regola `[data-shell="desktop"] body` (~457) che oggi forza SF Pro sul Mac.
- iOS: `ios/project.yml` (`UIAppFonts` in Info), `ios/Dieffe/Resources/`, viste in `ios/Dieffe/Native/` (un `Font` di app centrale invece di `.font(.body)` sparsi).
- Strumenti per ritocchi e rinomina: `fonttools` (pyftsubset, rinomina tabella `name`), eventualmente FontForge.

## 7. Piano
1. Scarica i font scelti in DF-020 da fonte ufficiale (GitHub/Google Fonts) in una cartella pulita; verifica licenza e Reserved Font Name (se c'è RFN il nome originale non può restare: va bene perché lo cambiamo).
2. Ritocchi minimi concordati + rinomina con fonttools; genera woff2 (sottoinsieme latino) e ttf.
3. Sito/Mac: `next/font/local`, variabili CSS, togli l'override SF Pro; verifica peso e caricamento (niente salti di testo).
4. iPhone: registra i font, stile tipografico centrale, Dynamic Type mantenuto.
5. Controlla PDF: identici a prima (confronta un PDF generato prima e dopo su un preventivo di prova, non reale).

## 8. Criteri di accettazione
- [ ] Dieffe Sans visibile su sito (1440 e 375 px, chiaro e scuro), app Mac e iPhone
- [ ] Dieffe Serif solo nei titoli delle pagine e nelle cifre grandi isolate (non tabelle, non editor)
- [ ] importi allineati (cifre tabellari)
- [ ] PDF generati identici a prima
- [ ] licenza OFL inclusa nel repo e nell'app (Impostazioni → Informazioni, o file)
- [ ] Dynamic Type su iPhone funziona ancora
- [ ] test di `pm/REGOLE.md` §3

## 9. Rischi
Testi che vanno a capo diversamente (larghezze diverse) → controllo delle schermate principali. Peso della pagina → woff2 variabile e sottoinsieme. Ritorno indietro: rimettere Inter in `layout.tsx`.

## 10. Domande aperte
Nessuna dopo DF-020 (coppia di font e ritocchi decisi lì).

## 11. Prompt
````
Modello: Opus 5.5 · Effort: high · Modalità: normale · Worktree: sì

Lavora la scheda DF-021 «Il font di Dieffe: Dieffe Sans e Dieffe Serif su sito, Mac e iPhone» del project management di Dieffe Preventivi.

1. Leggi, in quest'ordine: pm/REGOLE.md, pm/BACKLOG.md, pm/schede/DF-021-font-dieffe.md, e l'esito di pm/schede/DF-020-studio-mac-e-font.md (font scelti). Non leggere l'archivio.
2. Segna la scheda 🔧 In corso (scheda e backlog), con branch e data.
3. Obiettivo: creare Dieffe Sans e Dieffe Serif dai font OFL scelti in DF-020 (ritocchi minimi e nuovo nome) e usarli su sito, app Mac e app iPhone, lasciando identici i PDF.
4. Parti da: src/app/layout.tsx, src/app/globals.css (--font-sans e la regola [data-shell="desktop"] body), ios/project.yml, ios/Dieffe/Native/. Prima di next/font/local leggi la guida in node_modules/next/dist/docs/.
5. Vincoli: non toccare src/components/pdf-templates/ né i font dei PDF; scarica i font solo dalla fonte ufficiale indicata in DF-020; includi la licenza OFL; mantieni Dynamic Type su iPhone; nessuna scrittura sul DB; per provare i PDF usa solo un preventivo di prova su un ramo Neon di prova, mai un preventivo reale.
6. Fermati e chiedimi prima di: ritocchi ai glifi diversi da quelli scritti in DF-020; usare il Serif in punti non decisi.
7. È fatta quando sono veri tutti i criteri del §8 della scheda e i test di pm/REGOLE.md §3. Scrivi l'esito nella scheda, compreso ciò che non hai potuto provare.
8. Non pubblicare: porta la scheda a 🧪 Da pubblicare e chiedimi se pubblicare.
````

## 12. Registro
| Data | Cosa |
|---|---|
| 2026-12-12 | Idea registrata (I-002); strada decisa: font OFL rinominato |
| 2026-12-12 | DF-020 chiusa: Host Grotesk → Dieffe Sans, Crimson Pro → Dieffe Serif; nessun ritocco ai glifi |

## 13. Esito
—
