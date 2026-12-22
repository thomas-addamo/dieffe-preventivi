# DF-023 · Nuova app Mac nativa in Swift: progetto e prototipo vero

| | |
|---|---|
| **Stato** | 🔧 In corso (prototipo) |
| **Tipo** | 🔬 Studio + 🎨 Grafica |
| **Priorità** | P1 |
| **Taglia · Rischio** | L · basso (nessun dato reale: il prototipo usa dati finti) |
| **Piattaforme** | app Mac (nuova, Swift). Sito, iPhone e DB non si toccano |
| **Modello · effort** | Opus 5.5 · high · modalità Piano |
| **Dipende da / sblocca** | — / DF-024 … DF-030 (tutto il progetto) |
| **Origine** | I-003 del 2026-12-12, ripresa il 2026-12-21 |
| **Branch · versione** | `claude/df-023-prototipo` → `dev` · uscita unica 5.0.0 a fine progetto |

## 1. L'idea, con le parole dell'utente
> sento la necessità di convertire completamente l'app in swift utilizzando il liquid glass ecc, quindi a macos 27. […] dovrai creare un branch dev per la costruzione del nuovo programma che naturalmente farà sempre riferimento al server. Voglio però qualcosa di studiato nei mini dettagli, che appaia bello e non come i soliti programmi per mac che sono realizzati non tanto visivamente belli. […] Dovrà essere progettato nei minimi dettagli e avere un interfaccia che si avvicini anche leggermente a quella per iPhone. […] fare qualcosa di modernissimo, che utilizza le migliori strumentazioni per un concreto stile liquid glass, naturalmente inserendo tutte le animazioni vere e proprie di apple, anche per le tendine.

## 2. Problema e valore
L'app Mac di oggi è Electron: mostra il sito in una finestra. È già rifinita (DF-022), ma resta un sito: niente vero Liquid Glass, animazioni web, menu e tendine non di sistema. Thomas la usa ogni giorno. Un'app Swift nativa per macOS 27 dà il vetro vero, le animazioni Apple, la tastiera e le finestre del Mac, e condivide il codice con l'app iPhone (già SwiftUI, ~20.000 righe).

Uso reale (sessioni degli ultimi 60 giorni, 2026-12-21): app Mac 2 utenti, **entrambi su macOS 27**; app Windows nessuno; iPhone 2 utenti.

## 3. Proposta decisa
Tutto il progetto è descritto nei dettagli in **`pm/schede/allegati/DF-023/PROGETTO.md`** (principi, finestra, colori, font, vetro, animazioni, ogni schermata, architettura, tappe, rischi).

Scelte di Thomas (2026-12-21):
- uscita **solo quando è tutta pronta** (5.0.0), niente beta intermedie sui Mac di lavoro;
- **Electron si ritira** a fine progetto; Windows usa il sito;
- grafica decisa con un **prototipo vero in Swift** con dati finti;
- **stessa anima dell'iPhone, impaginata da Mac**;
- **solo macOS 27**.

Questa scheda: **il prototipo**. Una vera app Mac (target separato, dati finti scritti nel codice, nessuna chiamata al server) con:
1. finestra, barra laterale in vetro con logo, barra degli strumenti a gruppi, sottotitolo;
2. **Home** con saluto in serif, KPI con cifre che scorrono, aperti di recente, scheda briefing con la sfera;
3. **Preventivi** a schede, filtri a capsule di vetro che si fondono, selezione multipla con la **barra d'azione galleggiante** che nasce dalla barra in alto, tasto destro nativo, scorrimento a due dita;
4. **Editor del preventivo** con l'impaginazione di oggi (sezioni, voci, totali) + ispettore a destra, totali che scorrono quando si cambia una quantità, riordino delle voci col trascinamento di macOS 27;
5. **Tendine e popover**: scelta del cliente con ricerca, stato, voce dal listino; foglio «Nuovo preventivo»; conferma nativa «Sposta nel cestino»; avviso «Salvato»;
6. **Accesso** con la scheda di vetro sullo sfondo animato;
7. chiaro e scuro, Riduci trasparenza, Riduci movimento.

**Miglioramenti proposti da Claude e accettati:** prototipo vero invece del mockup web; codice condiviso iPhone/Mac (DieffeKit, da DF-024); ritiro di Electron.
**Proposti, da decidere dopo il prototipo:** §12 di `PROGETTO.md` (finestre multiple, annulla/ripeti, Touch ID, Spotlight, trascina PDF, icona nella barra dei menu, widget, Handoff).
**Proposti e rifiutati (non riproporre):** beta accanto all'app di oggi durante i lavori.

## 4. Ambito
- **Dentro:** `mac/` (nuova cartella: `project.yml` XcodeGen, target `DieffePrototype`), `pm/`.
- **Fuori (non fare):** server, DB, app iPhone (`ios/` si legge e si copia, non si modifica), app Electron, sito, pubblicazione.
- **Piattaforme:** solo un'app Mac di prova che non va sui Mac di lavoro.

## 5. Analisi del database
Nessun impatto: il prototipo usa dati finti e non chiama il server. Per l'intero progetto il server non cambia (stesse API dell'iPhone); le misure si rifanno nelle tappe che leggono dati veri (DF-025 in poi).

## 6. Dove
- Progetto: `pm/schede/allegati/DF-023/PROGETTO.md` (da seguire alla lettera; le parti «[prototipo]» si decidono qui).
- Da copiare/riusare dall'iPhone: `ios/Dieffe/Native/DieffeFont.swift` e i font in `ios/Dieffe/Resources/Fonts/`, `ios/Dieffe/Native/Components.swift` (`StatusBadge`, `QuoteRow`), `ios/Dieffe/Data/Models.swift` e `QuoteModels.swift` (forma dei dati finti), `ios/Dieffe/Native/Survey/SurveyOrb.swift` (sfera), `ios/Dieffe/Resources/Assets.xcassets` (AccentColor, Logo), `ios/project.yml` (come è fatto XcodeGen).
- Editor di oggi da imitare nell'impaginazione: `src/app/(app)/preventivi/[id]/page.tsx` e i suoi componenti.
- Guide Apple in Xcode: `/Applications/Xcode.app/Contents/PlugIns/IDEIntelligenceChat.framework/Versions/A/Resources/` (`AdditionalDocumentation/SwiftUI-Implementing-Liquid-Glass-Design.md`, `swiftui-whats-new-27*`, `SwiftUI-New-Toolbar-Features.md`).

## 7. Piano
1. Modalità Piano: proponi la struttura di `mac/` e la lista dei file del prototipo.
2. Design system: `Theme.swift`, `Motion.swift`, font, componenti.
3. Finestra + barra laterale + barra degli strumenti → screenshot a Thomas.
4. Home → Preventivi → Editor → tendine e fogli → Accesso, con screenshot a ogni passo.
5. Prova chiaro/scuro, Riduci trasparenza, Riduci movimento, finestra stretta (1080 px) e larga (1920 px).
6. Thomas prova il prototipo: le sue correzioni vanno nel `PROGETTO.md` (sezione «Esito del prototipo»), poi si scrivono le schede DF-024 → DF-030 con i prompt.

## 8. Criteri di accettazione
- [ ] `xcodegen` + build Xcode del target `DieffePrototype` senza errori né avvisi nuovi, deployment target macOS 27.0
- [ ] le 6 schermate/situazioni del §3 navigabili con mouse e tastiera (⌘1…⌘8, ⌘N, ⌘F, ⌘A, Esc)
- [ ] vetro solo sullo strato di comando (tabella §5 di `PROGETTO.md`); nessun testo importante su vetro
- [ ] animazioni del §6 di `PROGETTO.md` visibili: vetro che si divide/fonde, cifre che scorrono, icone animate, righe che entrano/escono, riordino
- [ ] tendine, menu, popover, fogli e conferme di sistema
- [ ] chiaro e scuro; Riduci trasparenza e Riduci movimento rispettati
- [ ] finestra a 1080 × 700 senza testi tagliati o sovrapposti; a schermo intero
- [ ] font Dieffe Sans/Serif come in `pm/DECISIONI.md` (serif solo nei titoli)
- [ ] screenshot di ogni schermata (chiaro e scuro) allegati in `pm/schede/allegati/DF-023/`
- [ ] Thomas ha provato il prototipo e ha dato l'ok allo stile (o le correzioni sono scritte)

## 9. Rischi
- **Il prototipo piace ma è «finto»**: deve usare solo componenti che poi useremo davvero (niente effetti impossibili con i dati veri).
- **Gusto**: se lo stile non convince, si corregge qui, che costa poco, non nelle tappe successive.
- Ritorno indietro: è tutto in `mac/DieffePrototype/`, si può cancellare senza toccare nient'altro.

## 10. Domande aperte
Nessuna per il prototipo. Per DF-030: firma e notarizzazione (serve l'Apple Developer Program?), canale degli aggiornamenti.

## 11. Prompt
````
Modello: Opus 5.5 · Effort: high · Modalità: Piano · Worktree: sì (dal ramo dev)

Lavora la scheda DF-023 «Nuova app Mac nativa in Swift: progetto e prototipo vero» del project management di Dieffe Preventivi.

1. Leggi, in quest'ordine: pm/REGOLE.md, pm/BACKLOG.md, pm/schede/DF-023-app-mac-swift.md e tutto pm/schede/allegati/DF-023/PROGETTO.md. Non leggere l'archivio.
2. Lavora su un branch nato da `dev` e alla fine fai il merge in `dev` (mai su main). Segna la scheda 🔧 In corso (scheda e backlog), con branch e data.
3. Obiettivo: un prototipo vero dell'app Mac in SwiftUI per macOS 27 (target DieffePrototype in mac/, XcodeGen), con dati finti e senza server, che mostri finestra, barra laterale, Home, Preventivi, Editor, tendine/fogli/conferme e Accesso come descritto nel PROGETTO.md, con Liquid Glass e animazioni Apple.
4. Parti da: PROGETTO.md §2–§7, ios/project.yml, ios/Dieffe/Native/DieffeFont.swift, ios/Dieffe/Native/Components.swift, ios/Dieffe/Data/Models.swift e QuoteModels.swift, ios/Dieffe/Native/Survey/SurveyOrb.swift, ios/Dieffe/Resources/. Prima di usare un'API di SwiftUI 27 leggi la guida Apple relativa in /Applications/Xcode.app/Contents/PlugIns/IDEIntelligenceChat.framework/Versions/A/Resources/ (swiftui-whats-new-27*, AdditionalDocumentation/SwiftUI-Implementing-Liquid-Glass-Design.md, SwiftUI-New-Toolbar-Features.md) e controlla nell'SDK che esista su macOS.
5. Vincoli: solo mac/ e pm/; non modificare ios/, src/, electron/, il DB; vetro solo sullo strato di comando; liste a schede (niente tabelle a righe sottili per preventivi, clienti, cantieri); impaginazione dell'editor come quella di oggi; angoli concentrici; Dieffe Serif solo nei titoli; componenti di sistema per menu, tendine, popover, fogli e conferme.
6. Fermati e chiedimi prima di: scelte grafiche che il PROGETTO.md non copre o lascia «[prototipo]»; passare da una schermata alla successiva (mostrami gli screenshot, chiaro e scuro).
7. È fatta quando sono veri tutti i criteri del §8 della scheda. Scrivi l'esito nella scheda e le correzioni di Thomas nel PROGETTO.md («Esito del prototipo»), compreso ciò che non hai potuto provare.
8. Non pubblicare nulla e non installare il prototipo sui Mac di lavoro. Alla fine proponi le schede DF-024 → DF-030 aggiornate con l'esito.
````

## 12. Registro
| Data | Cosa |
|---|---|
| 2026-12-12 | Idea registrata (I-003): «in futuro, dopo DF-022» |
| 2026-12-21 | Thomas la vuole ora. Scelte: uscita unica a fine progetto, Electron ritirata, prototipo vero, stessa anima dell'iPhone da Mac, solo macOS 27. Letta la documentazione Apple di Xcode 27.3 e verificate le API nell'SDK macOS 27.3. Scritto `PROGETTO.md`. Creato il ramo `dev` e la PR in bozza `dev → main` |

| 2026-12-21 | Prototipo preso in carico (branch `claude/df-023-prototipo` da `dev`). Tappa 1: progetto Xcode, design system, cornice |
| 2026-12-21 | Tappa 1 fatta: `mac/project.yml` (XcodeGen, macOS 27, Swift 6, font e logo presi da `ios/`), design system (`Theme`, `Motion`, `DieffeFont` per Mac), finestra con barra laterale (logo, Nuovo preventivo in vetro tinto, sezioni con contatori, aperti di recente, amministrazione, cestino, utente), barra in alto (titolo + sottotitolo, notifiche e ＋ in una capsula di vetro, ricerca), menu Vai ⌘1…⌘8, foglio Nuovo preventivo. Build senza errori. Nota: su macOS 27 la barra laterale di sistema è attaccata al bordo (come in Note), non più staccata come in macOS 26. Da decidere: blu d'accento nel tema scuro (bianco su `#60A5FA` si legge poco). Screenshot `01-cornice-*.jpg` |
| 2026-12-21 | Thomas: la barra laterale va migliorata «drasticamente», tutto allineato. Rifatta (PROGETTO.md §3.1): una griglia sola misurata sulle righe di sistema, Nuovo preventivo come riga, Cestino nell'elenco, Recenti come righe vere (tastiera, clic destro), Amministrazione chiusa di partenza, utente da solo in fondo, blu più deciso nel tema scuro. Su richiesta di Thomas, tendine dei gruppi con l'animazione di sistema. Trovati e corretti: gruppo che partiva chiuso e non si apriva più (con la freccia nostra; ora gruppi di sistema), «Nuovo preventivo» tagliato con la barra stretta, pallino grigio poco visibile sulla riga selezionata, freccia dei gruppi fuori colonna. Provati: chiaro, scuro, barra stretta e larga, frecce della tastiera, apri/chiudi dei gruppi. Non provati: l'animazione vista dal vivo (le foto la prendono solo prima o dopo), VoiceOver. Screenshot `02-barra-laterale-*.jpg` |
| 2026-12-21 | Home fatta (PROGETTO.md §7.2): saluto, riquadro del mese con grafico che risponde al puntatore, 4 riquadri rapidi, Da seguire, Il punto del giorno con la sfera, Aperti di recente. Dati finti allargati (date di modifica, 6 mesi). Trovati e corretti: cifre che ripartivano da zero a ogni ridimensionamento, titolo del riquadro del mese che andava a capo, centesimi nella cifra grande. Provati: chiaro, scuro, finestra larga, a 1080 pt, con e senza barra laterale, clic su Da seguire (si apre e va in cima ai recenti), passaggio del puntatore sul grafico e sui riquadri. Non provati: «Riduci movimento», VoiceOver. Screenshot `03-home-*.jpg` |
| 2026-12-21 | Thomas: «Aperti di recente» va nella pagina Preventivi, e la Home va disposta meglio, «non per forza tutto deve stare dentro delle card». Fatto: una sola scheda (il mese); il punto del giorno accanto, come testo aperto; quattro numeri in riga divisi da linee; Da seguire come elenco aperto. Pagina Preventivi con i recenti in cima (l'archivio arriva al passo dopo). Provati: chiaro, scuro, larga, stretta, pagina Preventivi. Screenshot `03-home-*.jpg` (sostituiti) e `04-preventivi-recenti-scuro.jpg` (poi sostituito) |
| 2026-12-21 | Pagina Preventivi fatta (PROGETTO.md §7.3): filtri a capsule in vetro fissi in alto, Cliente e Ordina, schede divise per mese, selezione come nel Finder, barra d'azione in vetro, clic destro, cestino con conferma di sistema. Trovati e corretti: capsule che andavano a capo con la finestra stretta; «premi» di VoiceOver che apriva invece di selezionare. Provati: chiaro, scuro, stretta, filtro Accettati, selezione di 1 e di 2, cestino (conferma, schede che si richiudono, contatori). Non provati: le tendine Stato/Cliente/Ordina e il clic destro (lo strumento delle foto non apre i menu ad app in secondo piano), ⇧-clic, ⌘A, Esc, ⌫. Screenshot `04-preventivi-*.jpg` |
| 2026-12-21 | Thomas: «voglio la disposizione in elenco come è sempre stato, mantenendo lo stesso stile». Preventivi rifatti **in elenco** (PROGETTO.md §7.3): un riquadro con gli angoli tondi per mese, righe con stato/data/importo in colonna, extra apribili sotto la riga, selezione come nel Finder con frecce ↑↓. Provato e scartato l'elenco standard del Mac (`List`): la selezione di sistema sporgeva dal riquadro e rendeva il testo bianco su fondo chiaro. Trovato e corretto: «+1 extra» non raggiungibile con VoiceOver (ora è un'azione della riga). Provati: chiaro, scuro, stretta, selezione, ⇧↓, Esc. Non provati: clic reale su «+1 extra» (lo strumento delle foto preme la riga), tendine e clic destro. Thomas: l'**editor va fatto come nell'app Mac di oggi (Electron/sito), non come l'iPhone**; fermarsi prima di cominciarlo. Screenshot `04-preventivi-*.jpg` (sostituiti) |
| 2026-12-21 | Thomas: i font «sembrano troppo schiacciati, piccoli e i grassetti rendono poco visibili i testi». Confronto nel prototipo (`05-font-*.jpg`: oggi / tutto SF Pro / misto); Thomas sceglie **tutto SF Pro**. Fatto: `.df` ora è SF Pro con corpi 1,5–2 pt più grandi; alzate anche le dimensioni fisse piccole (titoli dei gruppi della barra laterale, ruolo, etichette del grafico, giorni, codici). Dieffe Serif resta nei titoli grandi. Decisione in `pm/DECISIONI.md`. Ricontrollati: Home chiaro, Preventivi scuro e stretta. Non ricontrollati con il carattere nuovo: Home scuro e stretta (foto `03-home-scuro/stretta` sono ancora del carattere vecchio). |
| 2026-12-21 | Editor: studiato quello di oggi (`src/components/quote-editor/` e l'app Electron, solo guardato un preventivo già inviato e bloccato, niente modificato). Mostrato a Thomas un disegno della versione Mac. Thomas sceglie: schede vere del Mac, voci come oggi, Sopralluogo e Assistente nel pannello di destra, IVA solo nel riepilogo. Proposta e scelte in PROGETTO §7.4. Editor non ancora costruito. |
| 2026-12-22 | Editor costruito nel prototipo: intestazione, sezioni e voci sul posto, pannello Riepilogo/Sopralluogo/Assistente, blocco, Annulla e Ripristina propri, menu «Preventivo» e «Formato». Su richiesta di Thomas: **formattazione delle descrizioni** (grassetto, corsivo, sottolineato, barrato, elenchi) nello stesso formato di `src/lib/rich-text.ts`, confrontato su 12 testi: identico. Assistente rivisto (risposte formattate, copia, nuova conversazione). Corretta una chiusura dell'app: `accessibilityLabel` su un testo selezionabile manda macOS 27.2 in ricorsione. **Da provare:** schede del Mac, trascinamento di voci e sezioni, finestra stretta, anteprima PDF, listino, tendine. Thomas ha altri ritocchi da chiedere |
| 2026-12-22 | Ritocchi chiesti da Thomas all'editor. **1. Lentezza** («lagga tantissimo», soprattutto l'editor): non dipendeva dalla versione di prova; ogni riga si ridisegnava a ogni punto di larghezza e a ogni modifica del preventivo. Lavoro del Mac, prima → dopo, sul preventivo di prova (12 voci): ridimensionare 93 → 37–41 ms a passo, pannello destro 457 → 271–281, barra laterale 455 → 281–283, scrivere una descrizione 28 → 12, un numero 38 → 18; scorrere ~9 (uguale in media, ma tolto lo scatto da 50 ms delle righe che nascevano durante lo scorrimento). Home ferma o in movimento: 13 → 4 (la sfera dell'assistente). Con 72 voci resta più lento: ridimensionare 107, pannelli 420–460. **2. Trascinamento** rifatto (PROGETTO §7.4). **3. Listino**: il segnalibro ora si toglie. **4. Tasti in vetro** nel pannello, bassi. Corretti anche: tasto scelto poco leggibile al buio, riquadro blu sulla prima voce dei preventivi bloccati. **Provati** con il mouse: voce spostata nella sezione e in un'altra, sezione spostata, Annulla, segnalibro acceso e spento, voce salvata o presa dal listino e poi eliminata, Tab, voce nuova, sezione chiusa, tasti del pannello, chiaro, scuro, bloccato, finestra stretta. Scorrimento ai bordi visto solo con un trascinamento simulato. **Non provati:** Esc durante il trascinamento, schede del Mac, anteprima PDF, tendine, clic destro, VoiceOver, «Riduci movimento». Foto `07-*.jpg` |
| 2026-12-22 | Thomas sui ritocchi all'editor: «è fluido e funziona bene». Chiede l'**elenco dei preventivi nella barra laterale**, che nell'app Electron si apriva scorrendo dalla freccia di «Preventivi». Fatto (PROGETTO §3.1). Trovato e corretto: aprendo un preventivo il cursore saltava nella casella dell'assistente, e frecce ed Esc non arrivavano più all'elenco (succedeva anche dal menu normale). Provati: chiaro, scuro, barra stretta e larga, clic sulla freccia e sulla riga, extra, ricerca con e senza risultati, Invio, ↓, Esc, ←, →, comando dal menu Vai. Non provati: ⇧⌘2 premuto davvero (provata la voce di menu), ↓ dalla ricerca all'elenco, clic destro, «Riduci movimento», VoiceOver. Thomas chiede anche che a destra ci sia **sempre il Riepilogo** quando si apre un preventivo o si cambia scheda: fatto (prima il pannello ricordava l'ultima pagina); provato aprendo dall'elenco, con il pannello chiuso e passando tra le schede del Mac. Screenshot `08-*.jpg` |
| 2026-12-22 | Thomas sull'elenco laterale: «straordinario». Due difetti nella **Home**, corretti: la barra in alto cambiava colore durante l'entrata (si muoveva tutta la pagina, sfondo compreso; ora solo il contenuto, anche in Preventivi) e il grafico dei mesi saltava sotto il puntatore (rifatto con colonne nostre a posto fisso; ora anche i nomi dei mesi sono centrati). Provati: apertura al rallentatore a finestra attiva, puntatore simulato fermo su ogni mese e in passaggio dall'uno all'altro. Fatta la pagina **Lavori extra** (PROGETTO §7.5) con il foglio «Nuovo lavoro extra» e ⇧⌘N nel menu File. Trovato e corretto: **⌫ non faceva nulla**, nemmeno in Preventivi. Provati: chiaro, scuro, finestra stretta, pagina vuota, filtro, ricerca, clic, ↓, ⇧↓, Esc, ⌫ con la conferma fino in fondo, foglio con clic, frecce e Invio, «Aggiungi un altro extra», ritorno dall'editor; Preventivi: selezione, frecce, Invio. Non provati: doppio clic, clic destro, tendine Cliente/Ordina/Stato, ⇧⌘N premuto davvero, VoiceOver, «Riduci movimento». Screenshot `09-*.jpg`, `03-home-chiaro.jpg` sostituito |
| 2026-12-22 | «Sì, Clienti». Fatta la pagina **Clienti** (PROGETTO §7.6), con l'impianto di oggi e non a tre colonne: elenco a tutta larghezza, scheda del cliente in un foglio, modifica nello stesso foglio, «Nuovo cliente…» nel menu File. Dall'editor «Scheda cliente» apre la scheda sopra il preventivo, e il menu del cliente usa l'elenco vero e crea davvero quelli nuovi. Trovato e corretto: Esc nella modifica chiudeva tutto il foglio. Provati: chiaro, scuro, finestra stretta, pagina vuota, filtri, ricerca (anche telefono senza spazi, e senza risultati), ordine per valore, frecce e Invio, scheda, modifica con cambio di nome, errori di nome ed email, avviso nome già usato, creazione, eliminazione fino in fondo (il preventivo resta senza cliente), preventivo collegato, scheda dall'editor, Esc. Non provati: clic destro, tendina Ordina con il mouse, Chiama / Scrivi / mappa (aprono altre app), copia, creazione di un cliente dal menu dell'editor, VoiceOver, «Riduci movimento». Screenshot `10-*.jpg` |
| 2026-12-22 | Ritocchi di Thomas. (1) **Aspetto** Automatico / Chiaro / Scuro: tasto accanto alla campanella al posto del «+», menu dell'account e Vista › Aspetto. (2) **Pulsanti tutti a capsula**, anche in fogli, tendine e barra di formattazione. (3) **Nuovo preventivo** nella pagina Preventivi. Trovati e corretti durante le prove: nella finestra stretta il pulsante nuovo spingeva fuori la pagina; le tendine non prendevano la forma tonda. Provati: cambio di aspetto da Vista (anche con un foglio aperto) e dalle voci del tasto in alto, ritorno ad Automatico, scelta che resta alla riapertura, Preventivi stretta e larga, Lavori extra, Clienti, fogli, editor, Condividi. Non provati: apertura della tendina dell'aspetto con il mouse, menu dell'account. Screenshot `11-*.jpg` |
| 2026-12-22 | «Sì, Cantieri». Fatta la pagina **Cantieri** (PROGETTO §7.7) con l'impianto di oggi: numeri, mappa, prossimi giorni, consigli ed elenco; pagina del cantiere con sei linguette (Avanzamento, SAL e fatture, Calendario, Note e consigli, Foto, Documenti), Tempi e costi, Concludi e Riapri; freccia ed elenco dei cantieri nella barra laterale (⇧⌘5). Dal preventivo il tasto «Cantiere» apre il suo cantiere. Trovati e corretti: extra illeggibili su arancio pieno, comandi in alto finiti a sinistra, legenda sopra il marchio di Mappe, riga dei SAL troppo larga nella finestra stretta, freccia del menu che faceva anche uscire dal cantiere. Provati: chiaro, scuro, stretta; clic sulla mappa, fase spuntata, fase trascinata con date ricalcolate, SAL raggiunto e fatturato, nuovo SAL con errori, tempi e costi, nuovo evento, foto grande, logistica, conclusione dei lavori, cantiere in attesa e in archivio, nota nel diario, anteprima PDF, menu laterale. Non provati: trascinamento di file dal Finder, aggiunta di foto e PDF, modifica ed eliminazione (fasi, eventi, note), Riapri ed Elimina cantiere, menu con il tasto destro, tastiera nell'elenco, VoiceOver, Riduci movimento. Rotella sulla mappa: verificato solo che l'evento arriva alla pagina. |
| 2026-12-22 | «Sì, Listino». Fatta la pagina **Listino** (PROGETTO §7.8) con l'impianto di oggi: filtri, riordino automatico, domanda all'IA, catalogo per categorie con i codici, fogli per nuova voce, modifica, importazione e resoconto; menu Strumenti; il preventivo usa lo stesso catalogo. Ritocco chiesto da Thomas alla tendina «Dal listino»: il blu avvolge tutta la riga con margini uguali, tendina più larga (anche nella scelta del cliente). Trovato e corretto: nelle due tendine del preventivo la ricerca mostrava le voci vecchie, e Invio ne avrebbe aggiunta un'altra. Provati: chiaro, scuro, stretta; modifica, nuova voce con errore e doppione, eliminazione, filtri Fissate e Mai usate, categoria chiusa, frecce e ⌫, ricerca piena e vuota, IA, riordino con resoconto, voci a rischio, importazione di un CSV italiano, contenuto dell'esportazione, voce dal listino al preventivo, segnalibro acceso. Non provati: tendine Categoria, «…» e Conserva, menu con il tasto destro, Disattiva, finestre Apri e Salva di sistema, trascinamento del file dal Finder, segnalibro spento, scorrimento misurato, VoiceOver, Riduci movimento. |
| 2026-12-22 | «Comunicazioni, Statistiche, Cestino tutto insieme». Fatte le tre pagine (PROGETTO §7.9, §7.10, §7.12) con l'impianto di oggi. Thomas: «fai i test solo della pagina di comunicazioni», il resto lo prova lui. Corretto lo sfondo della riga con il codice: la sfumatura era spezzata in due perché le colonne scorrevano separate. Provati in Comunicazioni: chiaro, scuro, stretta; scorrimento; scrittura con elenchi, livelli, numeri, titolo e citazione automatici; colore; salva; archivio, duplica, avviso delle modifiche non salvate; anteprima; scelta del cliente da tastiera; PDF di una e di quattro pagine. Non provati: il pulsante PDF con la finestra Salva, stampa, elimina dall'archivio, evidenziatore, allineamento, linea, copia e incolla da Word, menu Formato, VoiceOver. Statistiche e Cestino: solo guardati in chiaro. |
| 2026-12-22 | Thomas: «Quando clicco sulla X si chiude l'app» (Comunicazioni, togliere un destinatario). Causa: la lettera veniva riletta mentre la si modificava. Corretto; provato togliendo due destinatari di fila, il primo con il cursore in un suo campo; confermato da Thomas. Sistemato anche lo spazio tra «+» e «Aggiungi». |
| 2026-12-22 | «Sì, Amministrazione». Fatte Utenti (con Visualizza come), Sessioni attive, Audit log e Invia notifica (PROGETTO §7.14). Controllo veloce, i test veri li fa Thomas. Visti: le quattro pagine in chiaro e, a finestra stretta, in scuro; foglio di modifica e storico accessi; entrata in Visualizza come; dettaglio dell'audit con clic e frecce; una notifica finta scritta e inviata. Corretta la riga delle sessioni, che a finestra stretta allargava tutto. Non provati: salvare un utente, crearlo, eliminarlo, Genera sicura, interruttore, Torna al tuo account, Termina, filtri e ordinamento dell'audit, CSV, scelta della pagina e del destinatario, menu Amministrazione, VoiceOver. |

## 13. Esito
Progetto scritto (2026-12-21). Prototipo in corso: fatti cornice, barra laterale (con gli elenchi di preventivi e cantieri), Home, Preventivi, Lavori extra, Clienti, Cantieri, Listino, Comunicazioni, Statistiche, Cestino, Amministrazione (Utenti, Sessioni attive, Audit log, Invia notifica), editor.
