# Decisioni prese

> Scelte che valgono per tutto il progetto. Una riga per decisione, con data e scheda di origine.
> Prima di proporre qualcosa, controlla che non contraddica una decisione: se serve cambiarla, chiedilo all'utente e aggiungi la decisione nuova (non cancellare la vecchia: barrala con ~~…~~ e scrivi da quando non vale più).

## Dal 2026-12-12 (project management)
- 2026-12-22 — DF-021, decisione di Thomas: **via Dieffe Sans, i testi tornano in SF Pro** (font di sistema) su sito, app Mac e iPhone, cifre comprese. **Dieffe Serif resta com'è**, solo nei titoli. Sostituisce le decisioni su Dieffe Sans qui sotto: non riproporlo.
- 2026-12-22 — DF-023, Thomas: **la generazione dei documenti non si tocca.** PDF del preventivo, Excel, CSV, email, pagina del cliente e lettere restano quelli di oggi, stessa impaginazione: li fa il server (`src/lib/exporters/`, `src/components/pdf-templates/`). L'app Mac li chiede e li mostra, non li ridisegna. La pagina PDF del prototipo (`mac/DieffePrototype/Screens/Editor/QuotePDF.swift`) è solo un segnaposto e non va portata nell'app vera.
- 2026-12-21 — DF-023: **nuova app Mac nativa in SwiftUI, solo macOS 27**, con Liquid Glass sullo strato di comando (barre, pulsanti, tendine, barre d'azione) e contenuti su fondo pieno. Progetto: `pm/schede/allegati/DF-023/PROGETTO.md`.
- 2026-12-21 — DF-023: si costruisce sul ramo **`dev`** ed esce **tutta insieme** (5.0.0), niente beta sui Mac di lavoro. Fino ad allora resta l'app Electron.
- 2026-12-21 — DF-023: a fine progetto **l'app Electron si ritira** (anche Windows); da Windows si usa il sito.
- 2026-12-21 — DF-023: grafica decisa con un **prototipo vero in Swift** con dati finti, prima di costruire le schermate vere.
- 2026-12-21 — DF-023: **stessa anima dell'app iPhone, impaginata da Mac** (barra laterale, più colonne, tastiera); codice dei dati condiviso con l'iPhone (pacchetto DieffeKit).
- 2026-12-21 — DF-023, Thomas: **nell'app Mac tutto il testo è in SF Pro** (il carattere del Mac), in corpi 1,5–2 pt sopra quelli di sistema (testo 15, note 13, piccolo 12–12,5). Dieffe Sans sembrava schiacciato e piccolo, e il grassetto rendeva i testi poco leggibili. **Dieffe Serif resta solo per i titoli grandi.** ~~Vale per l'app Mac; sito e iPhone restano in Dieffe Sans~~ (dal 2026-12-22, con la 4.16.1, SF Pro è anche su sito e iPhone).
- 2026-12-21 — DF-023, Thomas: **i preventivi in elenco a righe come sempre** (con lo stile nuovo), non in griglia di schede.
- 2026-12-21 — DF-023, Thomas: **l'editor del preventivo sul Mac si fa come nell'app Mac di oggi (Electron/sito)**, non come sull'iPhone, rifatto in Liquid Glass.
- 2026-12-21 — DF-023, Thomas, sull'editor Mac: preventivi aperti nelle **schede vere del Mac**; voci **come oggi** (descrizione sopra, numeri sotto); **Sopralluogo e Assistente IA nel pannello di destra** insieme al Riepilogo; **IVA scelta solo nel riepilogo**.
- 2026-12-12 — DF-021, correzione di Thomas: **Dieffe Serif solo nei titoli** (titoli delle pagine, titoli grandi delle barre su iPhone, nome del cantiere/cliente nella scheda). **Le cifre restano in Dieffe Sans**, anche quelle grandi. Sostituisce la parte «cifre grandi isolate» della decisione DF-020 qui sotto.
- 2026-12-12 — DF-020: app Mac in **stile B · Ibrido**, con **pagine a tutta finestra** come nell'app di Claude (niente pannello staccato col trasparente intorno); barra laterale trasparente come nel mockup, con il **logo Dieffe** in cima sotto i semafori. Mockup: `pm/schede/allegati/DF-020/mockup.html` (DF-022).
- 2026-12-12 — DF-020: **l'editor del preventivo e la sua impaginazione restano come oggi**; le tabelle dei preventivi non si stravolgono (cambia al massimo il font) (DF-022).
- 2026-12-12 — DF-020: angoli sempre **concentrici** (raggio esterno = raggio interno + distanza): finestra 17 − margine 7 → voci della barra laterale 10; su macOS precedenti (`data-os-legacy`) si ricalcola dal raggio della finestra (DF-022).
- 2026-12-12 — DF-020: **Dieffe Sans = Host Grotesk**, **Dieffe Serif = Crimson Pro** (entrambi SIL OFL 1.1, senza nome riservato). Serif solo per titoli delle pagine e cifre grandi isolate; importi in colonna in Dieffe Sans con cifre tabellari. Nessun ritocco ai glifi deciso: solo nuovo nome (DF-021).
- 2026-12-12 — Grafica: prima di un redesign si guardano dei mockup, poi si scrive il codice (DF-020).
- 2026-12-12 — App Mac: nativi la cornice, la barra laterale, i menu (anche tasto destro) e le finestre di dialogo; tasti e tendine restano quelli dell'app (DF-022).
- 2026-12-12 — Font: un solo font dell'app su sito, Mac e iPhone, «Dieffe Sans / Dieffe Serif» ricavati da font open source (OFL) e rinominati; niente copie di font proprietari; i font dei PDF non si toccano (DF-021).
- 2026-12-12 — Il project management sta in `pm/`. Le idee passano da `pm/IDEE.md`, diventano schede in `pm/schede/`, e ogni scheda ha un prompt pronto con modello ed effort consigliati (`pm/MODELLI-CLAUDE.md`).
- 2026-12-12 — L'ordine di lavoro lo dà la **priorità** (P0 → P3), non più le fasi A → D.
- 2026-12-04 — D5: firma thoadd. («riga», colori del sito) solo in Impostazioni, su sito, Mac e iPhone (4.14.1).
- 2026-12-04 — La «stampa solo elenco, senza note» è stata tolta su richiesta dell'utente: non riproporla se non la richiede.

## Fasi A–D (21–24/11/2026)

- 2026-11-21 — Ordine di lavoro: Fase A → B → C → D. Dentro ogni fase, nell'ordine scritto.
- 2026-11-21 — Ogni voce va chiusa solo dopo i test funzionali, grafici, di efficienza e del database del §0.2.
- 2026-11-21 — Ogni voce parte con l'analisi del database del §0.3, fatta prima della progettazione e mostrata all'utente.
- 2026-11-21 — "Lavori conclusi" (B1) = cantiere chiuso con «Concludi lavori» (`quotes.works_completed_at`).
- 2026-11-21 — Il blocco dei preventivi si calcola (stato + lavori conclusi + sblocco manuale), non si salva per riga. Bloccato = sola lettura per tutti; l'admin sblocca con un tocco.
- 2026-11-21 — Notifiche di blocco/sblocco al titolare solo per le decisioni dell'admin, non per lo sblocco di routine di un «inviato».
- 2026-11-21 — Inizio lavori automatico (A8): se non è impostato a mano, è il giorno della prima fase completata.
- 2026-11-21 — I PDF del cantiere si aprono solo con link firmati e a tempo (l'account Cloudinary blocca la consegna pubblica dei PDF: non cambiarla).
- 2026-11-21 — La 4.8.0 è segnata `important: true`: il blocco automatico cambia il comportamento per tutti.
- 2026-11-21 — Le notifiche restano 30 giorni dalla creazione, lette o no (A9).
- 2026-11-21 — **Fase C solo su sito e app Mac: l'iPhone non si tocca.**
- 2026-11-21 — C1 approvato. La dashboard non contiene più l'elenco dei preventivi: l'elenco (ricerca, filtri, aperti di recente) sta solo nella pagina **Preventivi**.
- 2026-11-21 — C2 approvato **senza** il tasto «+ Nuovo»: restano notifiche, tema e menu utente; a sinistra il percorso, al centro la ricerca ⌘K.
- 2026-11-21 — C3 approvato con una scelta del cliente migliore (tendina con ricerca) e tutti i campi dell'intestazione modificabili.
- 2026-11-22 — **Le prove non modificano mai i preventivi reali**: si fanno su un ramo Neon di prova (copia del DB) e, anche lì, senza modificare preventivi.
- 2026-11-22 — 4.9.0 **non** segnata `important`: la schermata Novità comparirebbe anche sull'iPhone, che in fase C non si tocca.
- 2026-11-22 — **Cartellini delle novità** (`src/components/shared/FeatureTips.tsx`): fumetto accanto al tasto nuovo («Da adesso l'elenco completo dei preventivi lo trovi qui!»), uno alla volta, solo nei 5 giorni dopo il rilascio e solo finché l'utente non lo chiude (memoria del browser, per utente). Da usare per tutte le novità importanti: `data-tip="…"` sul tasto + una voce in `TIPS`.
- 2026-11-22 — Su richiesta dell'utente tutte le voci A, B e C sono segnate **Fatte**; i controlli ancora aperti restano in «5b. In sospeso».
- 2026-11-22 — D1: avvio da Nuovo/cliente (bozza) e da cantiere (lavoro extra); voci subito nella bozza e annullabili; **prezzi solo se detti a voce**, altrimenti li mette l'utente nell'editor; foto al preventivo e poi al cantiere; **testo trascritto cancellato a fine revisione**; comando vocale sul preventivo anche dopo (D1c); si parte con D1a.
- 2026-11-22 — **Il sopralluogo (D1) è solo per iPhone**: sito e Mac non hanno la registrazione. Schermata disegnata su misura (sfera dell'IA animata con la voce, bozza che si costruisce con animazioni); stile scelto da Claude su richiesta dell'utente. Prova sul simulatore: avvio con `-DieffeSurveyDemo YES`.
- 2026-11-22 — D1b: l'IA riceve solo il testo nuovo + la bozza e risponde con operazioni (aggiungi/modifica/togli voce, nota, titolo); **il prezzo passa solo se il numero è stato detto** (controllo sul server, `src/lib/ai/survey.ts`); voci annullabili con la ✕; senza rete il testo resta in coda e si riprova ogni 8 s; al salvataggio sezioni e voci diventano reali, le note dell'IA vanno nelle note del preventivo.
- 2026-11-22 — Dashboard corretta a pagina stretta (le colonne uscivano dallo schermo).
- 2026-11-24 — D3: annotazioni e foto del sopralluogo nelle tabelle del cantiere legate al preventivo (nessuna copia); logistica sul preventivo principale (1–4); le annotazioni si scrivono anche a preventivo bloccato (non sono parte del preventivo e non vanno nel PDF). 4.14.0 **non** `important`.
- 2026-12-12 — DF-022: **le liste restano a schede (card) anche sul Mac**. La tabella a righe sottili del mockup B, provata sull'elenco preventivi, è stata rifiutata da Thomas («mi piacevano com'erano prima»): non riproporla per preventivi, clienti, cantieri.
- 2026-12-22 — **La nuova app Mac non esce ancora**, e l'app Electron si ritira solo **tempo dopo** la sua uscita: per un periodo convivono, con aggiornamenti separati (DF-024 §5).
- 2026-12-22 — App Mac nuova: finché si prova, i dati veri sono in **sola lettura**; si scrive solo sulla copia di prova.
- 2026-12-22 — **Il Listino si toglie ovunque** e le sue voci si **cancellano subito** (non si nascondono); al suo posto le voci dei preventivi passati (DF-031).
- 2026-12-22 — La nuova app Mac («Dieffe») è installata **solo sul Mac di Thomas**, collegata al server vero, **in scrittura** e senza versioni di prova. Supera la regola della sola lettura, che resta per le build di prova. Per gli altri non esce ancora.
- 2026-12-22 — **Dieffe 5 esce il 24/12/2026 alle 12:00** (DF-032). Alla stessa ora l'app Electron passa alla nuova e va nel Cestino, ma solo dopo che la nuova si è aperta e si è entrati. Supera «Electron si ritira tempo dopo». Su Windows e sui Mac senza macOS 27 Electron resta.
- 2026-12-22 — **Niente Apple Developer Program**: la nuova app si autorizza la prima volta, poi si aggiorna da sola come faceva Electron. Firma ad hoc, mai il certificato di sviluppo nei file pubblici (contiene un'email).
- 2026-12-22 — Thomas ha fatto **togliere Dieffe 5 dal suo Mac**: la riceve il 24 dalla vecchia app, come tutti. Non reinstallarla prima.
- 2026-12-23 — **L'annuncio di Dieffe 5 si vede a ogni apertura** di sito ed Electron (supera le 3 ore); sull'iPhone una volta sola, poi un conto alla rovescia al centro che sparisce 1 giorno dopo l'uscita. Dashboard con sfondo spaziale fino all'uscita. La nuova app Mac ha un'introduzione solo alla prima apertura (DF-032).
