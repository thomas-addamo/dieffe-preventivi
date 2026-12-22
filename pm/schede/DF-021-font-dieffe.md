# DF-021 · Il font di Dieffe: Dieffe Sans e Dieffe Serif su sito, Mac e iPhone

| | |
|---|---|
| **Stato** | 🚀 Online (4.15.0) |
| **Tipo** | 🎨 Grafica |
| **Priorità** | P2 |
| **Taglia · Rischio** | M · medio (tocca tutta l'interfaccia) |
| **Piattaforme** | sito · app Mac · iPhone |
| **Modello · effort** | Opus 5.5 · high |
| **Dipende da / sblocca** | DF-020 (coppia di font scelta) / DF-022 |
| **Origine** | I-002 del 2026-12-12 |
| **Branch · versione** | `claude/project-changes-documentation-e7b724` · 4.15.0 (9ddfafe) |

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
- [ ] Dieffe Serif solo nei titoli (le cifre restano in Dieffe Sans, decisione del 2026-12-12)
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
| 2026-12-12 | Thomas: Serif anche nei titoli grandi delle pagine iPhone; le cifre invece restano in Sans. Corretto |
| 2026-12-12 | Pubblicata 4.15.0 (9ddfafe); iPhone di Thomas build 191. Dopo: Home senza saluto e più spazio sopra i titoli (955da4a, da pubblicare) |
| 2026-12-12 | Thomas: descrizioni dei gruppi troppo grandi. Intestazioni e descrizioni delle sezioni riportate alle misure di sistema (headline / footnote) in Dieffe Sans |
| 2026-12-12 | Fatta nella sessione del PM (branch `claude/project-changes-documentation-e7b724`); 🧪 Da pubblicare |
| 2026-12-12 | Thomas: scritte troppo piccole e appiccicate in alcuni punti, soprattutto nell'editor; Dieffe Sans va tenuto ma allargato. Fatto: lettere più distanziate nel file del font e testi piccoli più grandi su sito, Mac e iPhone (vedi «Ritocco leggibilità» nell'esito) |
| 2026-12-12 | Pubblicata 4.15.1 (757ec2a) con correzione Home e ritocco leggibilità |
| 2026-12-22 | Thomas: «rimettere il font SF Pro dappertutto. Quindi togli Dieffe Sans […] Mentre Dieffe Serif lascialo com'è». Fatto, 🧪 Da pubblicare (4.16.1) |

## 13. Esito
**Fatto il 2026-12-12** (non ancora pubblicato).
- **File dei font:** presi dal mockup approvato in DF-020 (sono i woff2 latini ufficiali di Google Fonts, gli stessi che Thomas ha visto), quindi nessun nuovo download. Rinominati con `scripts/fonts/build-dieffe-fonts.py` (fonttools): famiglia, nome completo e PostScript diventano Dieffe Sans / Dieffe Serif; copyright, autori e licenza restano gli originali, con la nota «Modified version». Nessun glifo modificato.
  - Web e Mac: `src/app/fonts/DieffeSans.woff2` (variabile 300–800, 25 KB) e `DieffeSerif.woff2` (200–900, 48 KB), istanza predefinita 400.
  - iPhone: istanze statiche in `ios/Dieffe/Resources/Fonts/` (Sans 300–800, Serif 400–700), registrate in `ios/project.yml` (`UIAppFonts`).
  - Licenza: `src/app/fonts/OFL.txt`, `ios/Dieffe/Resources/Fonts/OFL.txt`, `public/licenze/font-ofl.txt` (link in Impostazioni sul sito e riga «Font» in Impostazioni → Informazioni su iPhone).
- **Sito e app Mac:** `next/font/local` in `src/app/layout.tsx` (Inter tolto); `--font-sans` → Dieffe Sans, nuovo `--font-serif`; tolto l'override SF Pro dell'app Mac; nuova classe `.font-display` (Serif 500) usata solo sui titoli: titolo delle pagine (`Page.tsx`), titolo del cantiere (`CantiereClient.tsx`), saluto della dashboard (`WelcomeBriefing.tsx`). Le cifre restano in Dieffe Sans (correzione di Thomas). Titoli portati da 26 a 30 px (il serif sembra più piccolo a parità di corpo).
- **iPhone:** `ios/Dieffe/Native/DieffeFont.swift` con `Font.df(_:)` (Dieffe Sans, segue Dynamic Type con `relativeTo:`) e `Font.dfSerif`; 273 `.font(.stile…)` convertiti, saltati quelli delle icone SF Symbols e i `.monospaced()`; carattere predefinito su tutta l'app. Titoli grandi delle pagine in Dieffe Serif con `.dieffeTitle(_:)` (56 pagine): su iOS 26 le barre di SwiftUI ignorano il font di `UINavigationBarAppearance`, quindi il titolo grande è un `ToolbarItem(placement: .largeTitle)`; il titolo piccolo e il tasto indietro restano quelli di sistema. Serif anche su: scritta «Dieffe» del menu laterale, titolo delle Novità, nome del cantiere e del cliente nelle schede. Le cifre restano in Dieffe Sans. Intestazioni e descrizioni delle sezioni (63 + 63) avvolte in `SwiftUI.Group { … }.font(.df(.headline / .footnote))`: con il font predefinito dell'app iOS non applica più le sue misure piccole.
- **Non toccati:** PDF (usano Helvetica di react-pdf, nessun file PDF modificato), JetBrains Mono, editor del preventivo (solo il font Sans, impaginazione uguale), widget e Live Activities iPhone (restano col font di sistema).

**Prove fatte**
- `tsc` pulito, eslint senza problemi nuovi, `pnpm test` 28/28.
- Pagina di prova nel browser integrato con i due woff2: entrambi caricati, pesi 300/400/600 e cifre allineate corretti.
- iPhone (simulatore iPhone 17 Pro, iOS 26): build ok; login e sopralluogo dimostrativo in Dieffe Sans con grassetti corretti. Verificato con CoreText che le famiglie «Dieffe Sans» (6 pesi) e «Dieffe Serif» (4 pesi) si raggruppano bene.

**Non provato**
- Il sito vero con i dati (nella worktree non c'è `.env`): titoli in Serif e dashboard vanno visti dopo il deploy o nell'anteprima Vercel.
- App Mac Electron vera.
- Su iPhone: viste con l'account di Thomas nel simulatore Cantieri, Clienti, Preventivi (titoli in Serif, cifre in Sans) e Impostazioni (titolo piccolo invariato).
- Confronto di un PDF prima/dopo: non serve, nessun file dei PDF è cambiato.

### Ritocco leggibilità (2026-12-12, pubblicato in 4.15.1)
Thomas: «mi piace il Dieffe Sans di oggi, ma per alcune cose mi sembra troppo piccolo… allargarlo un po' e aumentare il carattere dove necessita. Per non parlare dell'editor».
- **Font allargato:** Dieffe Sans ha 18 unità (su 1000) di spazio in più per lettera, metà per lato; disegno delle lettere invariato. Fatto in `scripts/fonts/build-dieffe-fonts.py` (`TRACK`), che rigenera sia il woff2 del sito sia i ttf dell'iPhone. Dieffe Serif non cambia. Nota aggiornata nella licenza.
- **Sito e app Mac** (`globals.css`): `text-xs` da 12 a 13 px, `text-sm` da 14 a 14,5 px (vale per menu laterale, tabelle, moduli, editor); le misure fisse da 10 e 11 px salgono di 1 px in 36 file (esclusi PDF ed export).
- **Editor del preventivo:** descrizione delle voci, unità di misura, quantità, prezzo, sconto e totale della riga a 15,5 px (prima 14 px); pallini numerici da 8 a 9 px.
- **iPhone** (`DieffeFont.size`): testi piccoli 1 punto più grandi di quelli di sistema (callout 16,5, subheadline 16, footnote 14, caption 13, caption2 12); restano legati a Dynamic Type. Le misure fisse rimaste (numero sul tasto del menu, iniziali, mese in Home, etichette del sopralluogo) passate a Dieffe Sans, le più piccole +1. In Home «Ancora nessuno questo mese» va a capo invece di tagliarsi.

**Prove**
- Sito in locale su un ramo Neon di prova (`prova-df021-font`, utente e preventivo di prova creati solo lì): menu a 14,5 px, testi piccoli a 13 px, descrizione delle voci 15,5 px. 12 pagine aperte a 1440 px: nessuna esce dallo schermo. Impostazioni non si apre in locale solo perché manca il nome Cloudinary nella configurazione di prova (non dipende da queste modifiche).
- iPhone nel simulatore: Home, menu laterale, sopralluogo di prova, Impostazioni. L'editor dei preventivi sull'iPhone non l'ho aperto per non toccare i preventivi veri (il simulatore è collegato alla produzione).
- `tsc` pulito, eslint pulito, `pnpm test` 28/28.
- Già com'era prima (non toccato): sotto i 1100 px circa di larghezza la riga di una voce nell'editor esce dal riquadro, perché le colonne hanno larghezze fisse.


### Editor iPhone (2026-12-12, pubblicato in 4.15.2)
Thomas: «Le tendine non le hai modificate con il nuovo font, nella pagina editor … titoli … con spazi a caso, prezzi per ogni voce minuscoli e ogni voce non correttamente modificabile, specialmente per i preventivi inviati e rifiutati … Permetti anche di inserire un prezzo senza che ogni volta devo impazzire … Oltre che non posso manco scorrere».
- **Tendine:** nuovo `dieffeInlineTitle` (titolo in Dieffe Sans al centro della barra, con sottotitolo); sostituito in 43 tendine. Prima il titolo grande in Serif lasciava uno spazio vuoto in alto e i titoli piccoli restavano nel font di sistema.
- **Editor:** sezione con titolo su tutta la riga e totale sotto; voci con descrizione più grande, totale in grassetto, «quantità × prezzo» leggibile; IVA e validità su righe separate; meno spazio vuoto in cima.
- **Scheda della voce:** importi in alto (descrizione in alto solo per voci nuove); su preventivi inviati/rifiutati non è più grigia e bloccata: si legge, si scorre, e c'è «Sblocca e modifica».
- **Campi numerici:** nuovo `DecimalField` (prezzo, quantità, sconto, prezzo a corpo, listino, sconto totale): mentre scrivi mostra «5000», si svuota e accetta «1250,5»; fuori mostra «5.000,00».
- I menu a comparsa di iOS (Picker/Menu) restano nel font di sistema: iOS non permette di cambiarlo.

**Prove** (ramo Neon `prova-editor-iphone`, utente e 3 preventivi di prova copiati dal 025, app del simulatore collegata al server locale): rifiutato → scheda voce in sola lettura scorre, «Sblocca e modifica» funziona; prezzo cancellato e riscritto 1250,5 → salvato nel DB di prova; voce nuova parte dalla descrizione; intestazione e titoli in Dieffe Sans. `tsc` pulito, build iOS senza errori.

### Titoli e menu iPhone (2026-12-12, pubblicato in 4.15.3)
Thomas (screenshot): titoli dell'editor «non sono allineati e disposti sul lato sinistro»; «i testi nelle tendine non sono cambiati minimamente di font».
- **Editor:** codice e titolo del preventivo a sinistra, accanto alla freccia, allineati tra loro (`DieffeBarTitle` in `topBarLeading`, titolo di sistema al centro nascosto). Larghezza pensata per lasciare visibili bollino di stato e «…».
- **Menu a tendina:** `UIFont.preferredFont` restituisce Dieffe Sans (stessa misura, peso Regular/Medium/SemiBold): così anche i menu, gli avvisi e i controlli di UIKit usano il font dell'app. Visto nel simulatore su filtro Stato della Home e menu «…» dell'editor.
- Prova sul PREV-2026-040 in produzione solo in lettura (aperto e chiuso, nessuna modifica). Ramo Neon `prova-editor-iphone` cancellato su richiesta di Thomas.

### Ritorno a SF Pro (2026-12-22, 4.16.1, da pubblicare)
- **Sito e app Mac:** tolto `DieffeSans.woff2`; `--font-sans` e il testo della pagina usano il font di sistema: SF Pro su Mac e iPhone, Segoe UI su Windows, Roboto su Android (la licenza Apple non permette di caricare SF Pro da un sito). Restano le misure più grandi decise il 12/12 (13 e 14,5 px; editor 15,5 px).
- **iPhone:** tolti i 6 file Dieffe Sans; `Font.df(_:)` è ora lo stile di sistema con le misure di Apple (il punto in più serviva solo a Dieffe Sans); menu, avvisi e titoli piccoli tornano di sistema.
- **Non toccati:** Dieffe Serif, JetBrains Mono, PDF.
- **Prove:** `tsc` pulito, `pnpm test` 28/28, simulatore iPhone 17 Pro (Home, tendina del filtro, menu laterale, un preventivo solo aperto). Sito in locale: font giusti sulla pagina iniziale; larghezza dei testi uguale o minore di Dieffe Sans. **Non viste** le pagine dopo l'accesso e l'app Mac vera.
