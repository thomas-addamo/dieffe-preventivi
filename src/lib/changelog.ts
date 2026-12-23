// ─────────────────────────────────────────────────────────────────────────────
// Novità di ogni versione (changelog). Ad OGNI rilascio con modifiche visibili
// agli utenti aggiungere in TESTA una voce con la stessa `version` di
// APP_VERSION (src/lib/version.ts).
//
// La schermata "Novità" compare SOLO per le voci con `important: true`, e in
// quel caso ovunque: sito, app Mac/Windows (WhatsNewBanner) e app iPhone
// (WhatsNewView, via /api/app/whats-new). Ritocchi, correzioni e piccole
// aggiunte restano qui senza `important`: nessuno viene disturbato.
// Chi salta una versione importante la vede comunque una volta (getWhatsNew).
// ─────────────────────────────────────────────────────────────────────────────

export type ChangelogIcon =
  | "format"
  | "pdf"
  | "layout"
  | "settings"
  | "sparkles"
  | "shield"
  | "zap"
  | "desktop"
  | "keyboard"
  | "site";

export interface ChangelogHighlight {
  icon: ChangelogIcon;
  title: string;
  description: string;
}

export interface ChangelogEntry {
  version: string;
  /** Data di rilascio ISO (YYYY-MM-DD). */
  date: string;
  /** Frase di lancio, breve. */
  headline: string;
  highlights: ChangelogHighlight[];
  /** Aggiornamento importante: mostra la schermata "Novità" su tutte le piattaforme. */
  important?: boolean;
  /** Pulsante principale della schermata Novità (es. apri la nuova sezione). */
  cta?: { label: string; href: string };
}

export const CHANGELOG: ChangelogEntry[] = [
  {
    version: "4.19.0",
    date: "2026-12-23",
    headline: "Ci si prepara a Dieffe 5.",
    highlights: [
      {
        icon: "sparkles",
        title: "L'annuncio a ogni apertura",
        description: "Sul sito e nell'app per computer si rivede ogni volta che si apre. Sull'iPhone una volta sola, poi in cima alla Home resta il conto alla rovescia.",
      },
      {
        icon: "layout",
        title: "Dashboard nello spazio",
        description: "Fino al 24 dicembre a mezzogiorno la Dashboard ha lo sfondo dell'annuncio. Poi torna com'era, da sola.",
      },
    ],
  },
  {
    version: "4.18.0",
    date: "2026-12-22",
    headline: "Il 24 dicembre arriva Dieffe 5.",
    highlights: [
      {
        icon: "sparkles",
        title: "Dieffe 5, conto alla rovescia",
        description: "All'apertura c'è l'annuncio della nuova app per Mac. Poi resta un'icona in alto con il tempo che manca: toccala per rivederlo.",
      },
      {
        icon: "desktop",
        title: "Il passaggio lo fa l'app",
        description: "Sui Mac con macOS 27 la nuova app si scarica da sola. Quella di oggi va nel Cestino solo dopo che sei entrato nella nuova.",
      },
    ],
  },
  {
    version: "4.17.1",
    date: "2026-12-22",
    headline: "Impostazioni a portata di dito su iPhone",
    highlights: [
      {
        icon: "settings",
        title: "Impostazioni nella barra in basso",
        description: "Su iPhone il tasto Impostazioni prende il posto del Listino: profilo, aspetto, sicurezza, notifiche, azienda e aiuto in una pagina sola.",
      },
    ],
  },
  {
    version: "4.17.0",
    date: "2026-12-22",
    headline: "Le voci già scritte, al posto del Listino",
    highlights: [
      {
        icon: "sparkles",
        title: "Dai preventivi passati",
        description: "Mentre scrivi una voce compaiono quelle simili dei preventivi già fatti, con cliente, data e prezzo: un clic e la riusi.",
      },
      {
        icon: "layout",
        title: "Via il Listino",
        description: "La pagina Listino non c'è più, su sito, app desktop e iPhone. I prezzi suggeriti dall'IA partono dai tuoi preventivi.",
      },
      {
        icon: "zap",
        title: "Voci spostate al posto giusto",
        description: "Una voce spostata in un'altra sezione resta lì anche dopo aver riaperto il preventivo.",
      },
    ],
  },
  {
    version: "4.16.1",
    date: "2026-12-22",
    headline: "Torna SF Pro",
    highlights: [
      {
        icon: "format",
        title: "Testi in SF Pro",
        description: "Testi, menu e cifre tornano nel carattere di sistema su sito, app Mac e iPhone. I titoli restano in Dieffe Serif e i PDF non cambiano.",
      },
    ],
  },
  {
    version: "4.16.0",
    date: "2026-12-12",
    headline: "App Mac più nativa",
    highlights: [
      {
        icon: "desktop",
        title: "Pagine a tutta finestra",
        description: "Sul Mac il contenuto arriva ai bordi, con indietro/avanti e la ricerca in alto a destra.",
      },
      {
        icon: "keyboard",
        title: "Tasto destro del Mac",
        description: "Su preventivi, clienti e cantieri il tasto destro apre il menu di sistema: apri, copia, duplica, elimina.",
      },
      {
        icon: "shield",
        title: "Conferme del Mac",
        description: "Prima di eliminare o spostare nel cestino compare la finestra di sistema, con il nome dell'azione sul pulsante.",
      },
    ],
  },
  {
    version: "4.15.3",
    date: "2026-12-12",
    headline: "Titoli e menu iPhone in ordine",
    highlights: [
      {
        icon: "layout",
        title: "Titolo del preventivo a sinistra",
        description: "Codice e titolo stanno accanto alla freccia, allineati.",
      },
      {
        icon: "format",
        title: "Menu a tendina in Dieffe Sans",
        description: "Filtri, stato e menu «…» usano il font dell'app.",
      },
    ],
  },
  {
    version: "4.15.2",
    date: "2026-12-12",
    headline: "Editor iPhone più comodo",
    highlights: [
      {
        icon: "format",
        title: "Voci più leggibili",
        description:
          "Su iPhone titoli delle sezioni senza spazi strani, prezzi più grandi e tendine con il nuovo font.",
      },
      {
        icon: "keyboard",
        title: "Prezzi facili da scrivere",
        description:
          "Prezzo, quantità e sconto si cancellano e si riscrivono senza intoppi.",
      },
      {
        icon: "shield",
        title: "Preventivi inviati e rifiutati",
        description:
          "Le voci si leggono e scorrono bene; con «Sblocca e modifica» si cambiano subito.",
      },
    ],
  },
  {
    version: "4.15.1",
    date: "2026-12-12",
    headline: "Scritte più leggibili",
    highlights: [
      {
        icon: "format",
        title: "Dieffe Sans più arioso",
        description: "Lettere un po' più distanziate e testi piccoli più grandi su sito, app Mac e iPhone. Nell'editor del preventivo descrizioni, quantità e prezzi sono più grandi.",
      },
      {
        icon: "layout",
        title: "Home dell'iPhone più pulita",
        description: "Niente più saluto sotto il titolo e un po' di spazio in più tra i tasti e i titoli grandi delle pagine.",
      },
    ],
  },
  {
    version: "4.15.0",
    date: "2026-12-12",
    headline: "Il carattere di Dieffe",
    highlights: [
      {
        icon: "format",
        title: "Dieffe Sans e Dieffe Serif",
        description: "Un carattere tutto nostro su sito, app Mac e iPhone: Dieffe Sans per i testi e le cifre, Dieffe Serif per i titoli delle pagine. I PDF dei preventivi non cambiano.",
      },
    ],
  },
  {
    version: "4.14.1",
    date: "2026-12-04",
    headline: "La firma di chi ha fatto l'app",
    highlights: [
      {
        icon: "settings",
        title: "Firma thoadd. in Impostazioni",
        description: "In fondo alle Impostazioni, su sito, app Mac e iPhone, c'è la firma di thoadd., che ha progettato e sviluppato l'app.",
      },
    ],
  },
  {
    version: "4.14.0",
    date: "2026-11-24",
    headline: "Note, foto e logistica del sopralluogo, già dalla bozza.",
    highlights: [
      {
        icon: "site",
        title: "Pannello Sopralluogo",
        description:
          "Nel preventivo, il tasto «Sopralluogo» apre un pannello laterale con annotazioni e foto preliminari. Quando il preventivo diventa cantiere le ritrovi nelle Note e Foto del cantiere.",
      },
      {
        icon: "layout",
        title: "Logistica di cantiere",
        description:
          "Quattro livelli da spuntare dopo il sopralluogo: semplice, intermedia, difficile, accesso impossibile (suolo pubblico). Si vede anche nella pagina del cantiere.",
      },
      {
        icon: "sparkles",
        title: "Annotazioni durante il sopralluogo su iPhone",
        description: "Nel sopralluogo vocale il tasto ✎ mette in pausa l'ascolto e ti fa scrivere (o dettare) un'annotazione sul cantiere.",
      },
    ],
  },
  {
    version: "4.13.0",
    date: "2026-11-22",
    headline: "Sopralluogo con l'IA, preventivi modificati a voce e una dashboard nuova.",
    important: true,
    highlights: [
      { icon: "sparkles", title: "Sopralluogo con l'IA (iPhone)", description: "Da Nuovo preventivo parli mentre giri il cantiere e scatti le foto: l'IA crea sezioni e voci (anche opzionali), mette i prezzi solo se li dici e riconosce il cliente." },
      { icon: "zap", title: "Modifiche a voce (iPhone)", description: "Nel preventivo tocca ✦ › Modifica a voce: «la posa a 45 euro», «aggiungi in opzione il box doccia», «IVA al 10», «il telefono del cliente è…». Tutto si annulla con un tocco." },
      { icon: "layout", title: "Menu laterale su iPhone", description: "Tocca ☰ o scorri dal bordo: recenti, lavori extra, statistiche, cestino e profilo. Il numerino sul tasto ti dice quanti preventivi ci sono nel cestino." },
      { icon: "keyboard", title: "Dashboard e ricerca ⌘K", description: "Sul sito e sul Mac la dashboard mostra cosa fare adesso; l'elenco completo è in Preventivi. Cerchi preventivi, clienti e cantieri da ogni pagina con ⌘K." },
    ],
  },
  {
    version: "4.12.0",
    date: "2026-11-22",
    headline: "iPhone: l'IA capisce meglio e modifica il preventivo a voce.",
    highlights: [
      { icon: "sparkles", title: "Comando vocale nel preventivo (iPhone)", description: "Tocca l'onda nell'editor e di' cosa cambiare: prezzi, quantità, voci, sezioni opzionali, IVA, sconto. Le modifiche si applicano subito e si annullano con un tocco." },
      { icon: "zap", title: "Sopralluogo più intelligente", description: "L'IA riconosce la voce giusta da modificare, mette i prezzi detti anche a parole, crea sezioni opzionali e risponde più in fretta." },
    ],
  },
  {
    version: "4.11.0",
    date: "2026-11-22",
    headline: "iPhone: nel sopralluogo l'IA scrive le voci mentre parli.",
    highlights: [
      { icon: "sparkles", title: "Voci create dall'IA (iPhone)", description: "Durante il sopralluogo le lavorazioni dette diventano voci con sezione e quantità; i prezzi solo se li dici. Ogni voce si toglie con la ✕." },
    ],
  },
  {
    version: "4.10.0",
    date: "2026-11-22",
    headline: "iPhone: sopralluogo con l'IA.",
    highlights: [
      { icon: "sparkles", title: "Sopralluogo con l'IA (iPhone)", description: "Da Nuovo preventivo: parli mentre giri il cantiere, l'iPhone trascrive e scatti le foto; alla fine rivedi il testo e il preventivo si crea con note e foto." },
    ],
  },
  {
    version: "4.9.1",
    date: "2026-11-22",
    headline: "iPhone: il menu laterale prende il posto della scheda Altro.",
    highlights: [
      { icon: "layout", title: "Menu laterale su iPhone", description: "Scorri dal bordo sinistro o tocca ☰: la pagina si sposta e trovi recenti, lavori extra, statistiche, comunicazioni, cestino, profilo e Nuovo preventivo." },
    ],
  },
  {
    version: "4.9.0",
    date: "2026-11-22",
    headline: "Dashboard nuova, ricerca ⌘K e intestazione del preventivo ridisegnata.",
    highlights: [
      { icon: "layout", title: "Dashboard più utile", description: "Cosa fare adesso: preventivi scaduti, clienti da richiamare, SAL da fatturare. L'elenco dei preventivi ora è nella pagina Preventivi." },
      { icon: "keyboard", title: "Ricerca ovunque con ⌘K", description: "Preventivi, clienti e cantieri dalla barra in alto, che ora mostra anche il percorso della pagina." },
      { icon: "format", title: "Intestazione del preventivo", description: "Titolo in evidenza, cliente da una tendina con ricerca, validità con scelte rapide e avviso se le note citano un'IVA diversa." },
      { icon: "sparkles", title: "Cartellini delle novità", description: "Nei primi giorni un piccolo fumetto accanto ai tasti nuovi spiega cosa è cambiato." },
    ],
  },
  {
    version: "4.8.3",
    date: "2026-11-21",
    headline: "Notifiche più ordinate.",
    highlights: [
      {
        icon: "settings",
        title: "Notifiche per 30 giorni",
        description: "Le notifiche si cancellano da sole dopo 30 giorni, lette o no: la campanella resta leggera su tutti i dispositivi.",
      },
    ],
  },
  {
    version: "4.8.2",
    date: "2026-11-21",
    headline: "Documenti del cantiere apribili anche su iPhone.",
    highlights: [
      {
        icon: "site",
        title: "PDF su iPhone",
        description: "Su iPhone i documenti del cantiere si aprono in anteprima e si possono aggiungere dalla scheda Documenti.",
      },
    ],
  },
  {
    version: "4.8.1",
    date: "2026-11-21",
    headline: "Lo stato del cantiere si aggiorna da solo.",
    highlights: [
      {
        icon: "site",
        title: "Cantieri avviati in automatico",
        description: "Quando completi la prima fase il cantiere prende da solo la data di inizio e passa da «Da avviare» a «In corso», con il programma delle fasi.",
      },
      {
        icon: "zap",
        title: "Documenti sempre apribili",
        description: "I PDF del cantiere si aprono con un link sicuro e a tempo, su sito e iPhone.",
      },
    ],
  },
  {
    version: "4.8.0",
    date: "2026-11-21",
    headline: "Preventivi protetti, testi corretti da soli e documenti nel cantiere.",
    important: true,
    highlights: [
      {
        icon: "shield",
        title: "Blocco automatico dei preventivi",
        description: "Inviati, rifiutati e accettati con i lavori conclusi diventano di sola lettura. Un inviato lo sblocchi tu con un tocco; gli altri li sblocca l'amministratore, a cui puoi chiedere lo sblocco.",
      },
      {
        icon: "sparkles",
        title: "Correzione automatica",
        description: "Quando smetti di scrivere, titolo, descrizioni e note vengono sistemati (maiuscole, punteggiatura, refusi) senza toccare cifre e significato. Si annulla con un tocco; attesa e campi si scelgono in Impostazioni.",
      },
      {
        icon: "site",
        title: "Documenti del cantiere",
        description: "Nuova scheda Documenti: carica permessi, progetti e contratti in PDF (fino a 25 MB) e aprili in anteprima, anche su iPhone e senza rete dopo la prima apertura.",
      },
      {
        icon: "zap",
        title: "SAL dei lavori extra",
        description: "Aggiungendo un SAL scegli su quale preventivo calcolarlo, il principale o un lavoro extra (anche su iPhone).",
      },
    ],
  },
  {
    version: "4.7.1",
    date: "2026-11-21",
    headline: "SAL fatturati sempre segnati come raggiunti.",
    highlights: [
      {
        icon: "zap",
        title: "SAL coerenti",
        description: "I SAL già fatturati o incassati risultano raggiunti anche nei cantieri creati prima della 4.7.0.",
      },
    ],
  },
  {
    version: "4.7.0",
    date: "2026-11-21",
    headline: "Dal preventivo al cantiere con un tocco, SAL più chiari.",
    highlights: [
      {
        icon: "site",
        title: "Vai al cantiere",
        description: "Ogni preventivo ha il tasto Cantiere (sito, app desktop e iPhone). Se il cantiere non esiste ancora spiega come nasce.",
      },
      {
        icon: "layout",
        title: "Barra del preventivo compatta",
        description: "Le azioni secondarie stanno nel menu ⋯ e, quando lo spazio manca, i tasti restano solo icone: la barra non esce più dalla pagina.",
      },
      {
        icon: "zap",
        title: "SAL e fasi collegati",
        description: "Segnare raggiunto un SAL «a fine fase» completa la fase e viceversa; «Da fatturare» e «Da incassare» si distinguono da «Fatturato» e «Incassato»; i totali si aggiornano subito.",
      },
      {
        icon: "site",
        title: "Archivio cantieri su iPhone",
        description: "Tasto Archivio sempre visibile in alto nella sezione Cantieri; il filtro scelto resta anche dopo il riavvio.",
      },
    ],
  },
  {
    version: "4.6.2",
    date: "2026-11-21",
    headline: "Barra del preventivo più snella.",
    highlights: [
      {
        icon: "layout",
        title: "Tolto il tasto Riassegna",
        description: "Il tasto Riassegna non c'è più, né nella barra del preventivo né nel menu. L'editor si apre anche un po' più in fretta.",
      },
    ],
  },
  {
    version: "4.6.1",
    date: "2026-11-21",
    headline: "Il riepilogo del preventivo si scorre fino in fondo.",
    highlights: [
      {
        icon: "layout",
        title: "Riepilogo sempre raggiungibile",
        description: "Nei preventivi con molte sezioni il riepilogo a destra arriva fino alle Condizioni di pagamento, e il pulsante della chat non copre più l'ultima riga.",
      },
    ],
  },
  {
    version: "4.6.0",
    date: "2026-11-10",
    headline: "Torna la Gestione Cantieri, per tutti e su ogni dispositivo.",
    important: true,
    cta: { label: "Apri Gestione Cantieri", href: "/cantieri" },
    highlights: [
      {
        icon: "site",
        title: "Cantieri su sito, Mac, Windows e iPhone",
        description: "Ogni preventivo inviato o accettato diventa un cantiere: mappa, fasi da spuntare, SAL con Fatturato e Incassato, calendario con analisi del ritardo, diario e consigli dell'IA.",
      },
      {
        icon: "shield",
        title: "Niente va perso: c'è l'Archivio",
        description: "Concludere i lavori o riportare il preventivo in bozza non cancella nulla: il cantiere va in Archivio con tutto il suo contenuto e si può riaprire.",
      },
      {
        icon: "sparkles",
        title: "Foto, diario e fasi più comodi",
        description: "Foto di cantiere dal telefono o dal computer, con didascalia e fase; note del diario modificabili; fasi da riordinare trascinandole.",
      },
      {
        icon: "zap",
        title: "Più veloce, con le festività",
        description: "Le pagine si aprono subito e i cantieri si preparano in background; le date delle fasi saltano weekend e festività nazionali.",
      },
    ],
  },
  {
    version: "4.5.0",
    date: "2026-11-10",
    headline: "Gestione Cantieri rinnovata, in prova per gli amministratori.",
    highlights: [
      {
        icon: "shield",
        title: "Niente più cantieri persi",
        description: "Concludere i lavori o riportare il preventivo in bozza non cancella più nulla: il cantiere va in Archivio con fasi, SAL, calendario, diario e foto, e si può riaprire.",
      },
      {
        icon: "site",
        title: "Foto di cantiere e diario modificabile",
        description: "Nuova scheda Foto (anche trascinandole dal computer), con didascalia e fase. Le note del diario si correggono; le fasi si riordinano trascinandole.",
      },
      {
        icon: "zap",
        title: "Più veloce e calendario con le festività",
        description: "La dashboard si apre subito e prepara i cantieri in background; le date delle fasi saltano weekend e festività nazionali.",
      },
    ],
  },
  {
    version: "4.4.0",
    date: "2026-11-06",
    headline: "Una Home tutta nuova sull'iPhone.",
    highlights: [
      {
        icon: "layout",
        title: "Il mese a colpo d'occhio",
        description: "Valore accettato nel mese, percentuale di accettazione e andamento degli ultimi 6 mesi, su sfondo a colori.",
      },
      {
        icon: "zap",
        title: "Da seguire",
        description: "Preventivi inviati senza risposta da più di 7 giorni e bozze ferme, con i giorni di attesa.",
      },
      {
        icon: "sparkles",
        title: "Archivio con filtri rapidi",
        description: "Bozze, Inviati, Accettati con un tocco; i riquadri In attesa e Bozze portano dritti all'elenco filtrato.",
      },
    ],
  },
  {
    version: "4.3.0",
    date: "2026-10-16",
    headline: "Invia il preventivo per email, già pronto.",
    important: true,
    highlights: [
      {
        icon: "pdf",
        title: "Mail pronta con PDF e link",
        description: "Da Condividi → \"Invia per email\": parte da impresa.dieffe@gmail.com con il PDF allegato e il link per aprire e firmare il preventivo. La trovi anche in \"Inviati\" su Gmail.",
      },
      {
        icon: "shield",
        title: "Codice di accesso e più destinatari",
        description: "Il codice lo comunichi tu di persona oppure lo alleghi alla mail. Aggiungi altri destinatari in copia (CC) o copia nascosta (CCN).",
      },
      {
        icon: "sparkles",
        title: "Note controllate dall'IA",
        description: "Aggiungi note per il cliente: l'IA corregge ortografia e grammatica e ti mostra le correzioni prima di applicarle. Anteprima della mail prima dell'invio.",
      },
      {
        icon: "keyboard",
        title: "Su tutti i dispositivi",
        description: "Sito, iPhone e app Mac/Windows (File → Invia per email…, ⌥⌘E / Ctrl+Alt+E).",
      },
    ],
  },
  {
    version: "4.2.2",
    date: "2026-10-15",
    headline: "Gestione Cantieri in manutenzione.",
    highlights: [
      {
        icon: "settings",
        title: "Gestione Cantieri sospesa",
        description: "La funzione è momentaneamente disabilitata per manutenzione su sito, Mac, Windows e iPhone: tornerà disponibile a breve. I dati restano conservati.",
      },
    ],
  },
  {
    version: "4.2.1",
    date: "2026-10-15",
    headline: "PDF più ordinati, riepilogo sempre a vista.",
    highlights: [
      {
        icon: "pdf",
        title: "Voci lunghe nel PDF",
        description: "Una voce che non sta a fine pagina passa intera alla pagina successiva: niente più testo tagliato oltre il margine.",
      },
      {
        icon: "layout",
        title: "Riepilogo fisso nell'editor",
        description: "Il riepilogo a destra resta in alto mentre scorri le sezioni del preventivo.",
      },
    ],
  },
  {
    version: "4.2.0",
    date: "2026-10-15",
    headline: "Duplica un preventivo in un clic.",
    important: true,
    highlights: [
      {
        icon: "layout",
        title: "Duplica preventivo",
        description: "Dall'editor o dall'elenco in dashboard: una copia completa di sezioni, voci, prezzi, condizioni e foto, come bozza con un nuovo codice.",
      },
      {
        icon: "settings",
        title: "Stesso cliente o un altro",
        description: "Scegli se tenere il cliente o assegnarne uno dall'anagrafica: l'indirizzo del cantiere si aggiorna da solo ed è modificabile.",
      },
      {
        icon: "keyboard",
        title: "⌘D nell'app desktop",
        description: "Su Mac e Windows: File › Duplica preventivo, anche con ⌘D / Ctrl+D.",
      },
    ],
  },
  {
    version: "4.1.0",
    date: "2026-10-14",
    headline: "Gestione Cantieri anche su iPhone.",
    highlights: [
      {
        icon: "site",
        title: "Cantieri nativi su iPhone",
        description: "Da Altro › Gestione Cantieri: mappa di Apple con indicazioni stradali, fasi da spuntare, SAL con Fatturato e Incassato, calendario con analisi del ritardo, diario e consigli dell'IA.",
      },
      {
        icon: "zap",
        title: "Dalle notifiche al cantiere",
        description: "\"SAL da fatturare\" e i promemoria degli eventi aprono direttamente la scheda giusta del cantiere.",
      },
    ],
  },
  {
    version: "4.0.0",
    date: "2026-10-14",
    headline: "Arriva la Gestione Cantieri.",
    important: true,
    cta: { label: "Apri Gestione Cantieri", href: "/cantieri" },
    highlights: [
      {
        icon: "site",
        title: "I cantieri si creano da soli",
        description: "Ogni preventivo inviato o accettato diventa un cantiere sulla mappa, con indicazioni stradali e le informazioni essenziali a portata di clic.",
      },
      {
        icon: "sparkles",
        title: "Fasi e SAL preparati dall'IA",
        description: "Dalle sezioni e dalle condizioni di pagamento del preventivo: avanzamento pesato sugli importi, SAL da fatturare con le spunte Fatturato e Incassato.",
      },
      {
        icon: "zap",
        title: "Calendario e costo del ritardo",
        description: "Scadenze ed eventi (suolo pubblico, interventi di altre ditte), ritardo stimato e quanto costa ogni giorno in più, con i consigli dell'IA per ogni cantiere.",
      },
    ],
  },
  {
    version: "3.19.1",
    date: "2026-10-14",
    headline: "Database più leggero.",
    highlights: [
      {
        icon: "shield",
        title: "Firme dei clienti su Cloudinary",
        description: "L'immagine della firma non occupa più spazio nel database: resta solo il link, come per le foto delle voci.",
      },
      {
        icon: "zap",
        title: "Pulizia automatica notturna",
        description: "Ogni notte vengono rimosse le sessioni scadute, gli accessi più vecchi di 12 mesi e le notifiche lette da oltre 90 giorni.",
      },
      {
        icon: "settings",
        title: "Rimossa la vecchia tabella dei template",
        description: "Non era più usata dall'app: il database resta più ordinato.",
      },
    ],
  },
  {
    version: "3.19.0",
    date: "2026-10-13",
    headline: "Dieffe nella Dynamic Island.",
    important: true,
    highlights: [
      {
        icon: "layout",
        title: "Preventivo sempre a portata",
        description: "Sull'iPhone, uscendo dall'editor la Dynamic Island mostra codice abbreviato e totale; un tocco e si torna al preventivo.",
      },
      {
        icon: "sparkles",
        title: "Importazione e assistente AI",
        description: "Mentre l'AI analizza un file o risponde si può usare altro: l'isola avvisa quando è pronto.",
      },
      {
        icon: "zap",
        title: "Sopralluogo in cantiere",
        description: "Dal menu del preventivo: cronometro, cliente e indirizzo nell'isola e sulla schermata di blocco, con Aggiungi voce e Termina.",
      },
    ],
  },
  {
    version: "3.18.3",
    date: "2026-10-13",
    headline: "Novità solo quando contano.",
    highlights: [
      {
        icon: "sparkles",
        title: "Novità solo per gli aggiornamenti importanti",
        description: "La schermata Novità compare solo per le versioni importanti, su sito, Mac, Windows e iPhone.",
      },
      {
        icon: "layout",
        title: "Novità anche sull'iPhone",
        description: "Dopo un aggiornamento importante l'app iPhone mostra le novità in una schermata in stile Apple.",
      },
    ],
  },
  {
    version: "3.18.2",
    date: "2026-10-11",
    headline: "Ritocchi all'app per iPhone.",
    highlights: [
      {
        icon: "shield",
        title: "Firma del cliente sull'iPhone",
        description: "Nei preventivi accettati si vedono la firma disegnata dal cliente, data, email e consensi; l'admin può annullare l'accettazione.",
      },
      {
        icon: "layout",
        title: "Barra in alto più ordinata",
        description: "Nella Home dell'app iPhone il ＋ blu per un nuovo preventivo è a parte, e il profilo è un tasto rotondo come gli altri.",
      },
      {
        icon: "sparkles",
        title: "Nuova pagina di accesso",
        description: "Più ordinata e leggera, con la password visibile a richiesta.",
      },
    ],
  },
  {
    version: "3.18.1",
    date: "2026-10-07",
    headline: "Tutto a portata di menu, su Mac e Windows.",
    highlights: [
      {
        icon: "keyboard",
        title: "Nuove scorciatoie",
        description: "⇧⌘N lavoro extra, ⌥⌘N comunicazione, ⌘O importa, ⌘E PDF, ⌘K cerca un preventivo, ⌘1…9 per ogni sezione.",
      },
      {
        icon: "desktop",
        title: "Menu più ricchi",
        description: "Nuovo cliente o voce di listino dal menu File, aspetto chiaro/scuro e barra laterale da Vista, Amministrazione da Vai.",
      },
      {
        icon: "sparkles",
        title: "Strumenti e Aiuto",
        description: "Riordina il listino, chiedi all'assistente o scrivi all'amministratore direttamente dalla barra dei menu.",
      },
    ],
  },
  {
    version: "3.18.0",
    date: "2026-10-07",
    headline: "Lavori extra, una dashboard tutta tua e l'Aiuto sempre a portata.",
    highlights: [
      {
        icon: "layout",
        title: "Lavori extra",
        description: "Lavorazioni aggiuntive in un preventivo separato, legato all'originale, con prezzo isolato e PDF marcato EXTRA.",
      },
      {
        icon: "sparkles",
        title: "Dashboard personale",
        description: "Saluto, cosa hai lasciato in sospeso e consigli dell'AI in base all'ora e al tuo lavoro.",
      },
      {
        icon: "zap",
        title: "Aiuto",
        description: "Chiedi all'assistente come si fa, oppure scrivi all'amministratore: riceve la tua richiesta come notifica.",
      },
      {
        icon: "desktop",
        title: "Icona Mac più grande",
        description: "Il logo Liquid Glass ora riempie meglio l'icona nel Dock.",
      },
    ],
  },
  {
    version: "3.17.1",
    date: "2026-10-07",
    headline: "Icona Liquid Glass su Mac.",
    highlights: [
      {
        icon: "desktop",
        title: "Nuova icona per macOS",
        description: "Il logo Dieffe in vetro, a strati, come le app di sistema di macOS 26, anche in versione scura e trasparente.",
      },
    ],
  },
  {
    version: "3.17.0",
    date: "2026-10-06",
    headline: "Un listino che si mette in ordine da solo.",
    highlights: [
      {
        icon: "sparkles",
        title: "Riordino automatico",
        description: "Ogni notte l'AI unisce i doppioni ed elimina le voci che non usi più da mesi. Le voci fissate restano.",
      },
      {
        icon: "layout",
        title: "Catalogo a categorie",
        description: "Categoria › sottocategoria › voce, con codici gerarchici (PAV.02.05) e quante volte ogni voce è stata usata.",
      },
      {
        icon: "zap",
        title: "Nuovo archivio preventivi",
        description: "In dashboard un elenco a tasti larghi con cliente, data, stato e importo, uguale su computer e telefono.",
      },
    ],
  },
  {
    version: "3.16.0",
    date: "2026-10-06",
    headline: "Comunicazioni su carta intestata, e un'app più coerente.",
    highlights: [
      {
        icon: "pdf",
        title: "Crea comunicazione",
        description: "Lettere a clienti, condòmini o architetti con testo formattato, timbro Dieffe e PDF intestato.",
      },
      {
        icon: "layout",
        title: "Clienti più compatti",
        description: "Un elenco unico e leggero, uguale su computer e telefono, con la scheda cliente a portata di tocco.",
      },
      {
        icon: "desktop",
        title: "Angoli concentrici ovunque",
        description: "Finestre, card e pulsanti seguono la stessa regola di raggi, in stile Apple.",
      },
      {
        icon: "sparkles",
        title: "Pagine uniformi",
        description: "Stessi margini, titoli e spaziature in tutte le sezioni dell'app.",
      },
    ],
  },
  {
    version: "3.15.3",
    date: "2026-10-04",
    headline: "Barra laterale al millimetro.",
    highlights: [
      {
        icon: "layout",
        title: "Tutto allineato",
        description: "Margini uguali a destra e a sinistra, pulsante in alto sulla stessa colonna della freccia.",
      },
      {
        icon: "desktop",
        title: "Raggi annidati",
        description: "Voci, freccia e pulsanti seguono gli angoli della finestra e delle voci che li contengono.",
      },
    ],
  },
  {
    version: "3.15.2",
    date: "2026-10-04",
    headline: "Barra laterale rifinita.",
    highlights: [
      {
        icon: "desktop",
        title: "Barra flottante su Mac",
        description: "Aperta col mouse diventa una card gemella del pannello, con angoli concentrici alla finestra.",
      },
      {
        icon: "layout",
        title: "Semafori centrati",
        description: "Da chiusa la barra è larga quanto i pulsanti della finestra: icone e logo sullo stesso asse.",
      },
      {
        icon: "zap",
        title: "Pulsante sempre raggiungibile",
        description: "Il pulsante per fissare la barra si raggiunge col mouse senza che si richiuda.",
      },
    ],
  },
  {
    version: "3.15.1",
    date: "2026-10-04",
    headline: "Ogni angolo al suo posto.",
    highlights: [
      {
        icon: "layout",
        title: "Raggi annidati ovunque",
        description: "Anche dentro la barra laterale ogni angolo segue quello che lo contiene.",
      },
    ],
  },
  {
    version: "3.15.0",
    date: "2026-10-04",
    headline: "Più fluida, più precisa.",
    highlights: [
      {
        icon: "layout",
        title: "Barra laterale fluida",
        description: "Apertura in sequenza senza salti, pulsanti quadrati e ben distanziati da chiusa.",
      },
      {
        icon: "sparkles",
        title: "Finestre in stile Apple",
        description: "Le finestre si aprono con una transizione morbida; su telefono salgono dal basso.",
      },
      {
        icon: "desktop",
        title: "Angoli perfetti su Mac",
        description: "Il pannello segue la curva degli angoli della finestra, su ogni versione di macOS.",
      },
    ],
  },
  {
    version: "3.14.1",
    date: "2026-10-02",
    headline: "Aggiornamenti ancora più affidabili.",
    highlights: [
      {
        icon: "zap",
        title: "Aggiornamento automatico",
        description: "Da questa versione l'app scarica e installa da sola le novità: basta «Riavvia per aggiornare».",
      },
      {
        icon: "desktop",
        title: "Finestra sempre disponibile",
        description: "Se chiudi la finestra, riaprendo l'app dal Dock o dal Launchpad torna subito.",
      },
    ],
  },
  {
    version: "3.14.0",
    date: "2026-10-02",
    headline: "L'app si aggiorna da sola.",
    highlights: [
      {
        icon: "zap",
        title: "Aggiornamento automatico",
        description: "Le nuove versioni si scaricano in background: un clic su «Riavvia» e l'app si aggiorna da sola.",
      },
      {
        icon: "shield",
        title: "Download verificato",
        description: "Ogni aggiornamento è controllato con impronta digitale e firma prima dell'installazione.",
      },
      {
        icon: "desktop",
        title: "Nessuna reinstallazione",
        description: "Niente più file da scaricare e trascinare: se chiudi l'app, l'aggiornamento si installa da solo.",
      },
    ],
  },
  {
    version: "3.13.1",
    date: "2026-10-02",
    headline: "Rifiniture e correzioni.",
    highlights: [
      {
        icon: "sparkles",
        title: "Notifiche ridisegnate",
        description: "Nuova card per le notifiche in arrivo, con contorni puliti su computer e telefono.",
      },
      {
        icon: "desktop",
        title: "Tema sempre allineato",
        description: "Con il tema «Sistema» l'app passa da chiaro a scuro insieme al computer, senza ricaricare.",
      },
      {
        icon: "layout",
        title: "Impostazioni stabili",
        description: "Corretto lo scorrimento che portava la pagina troppo in basso.",
      },
    ],
  },
  {
    version: "3.13.0",
    date: "2026-10-02",
    headline: "La nuova app per Mac e Windows.",
    highlights: [
      {
        icon: "desktop",
        title: "Design nativo per Mac",
        description: "Sidebar traslucida, barra integrata e font di sistema: sembra un'app Apple.",
      },
      {
        icon: "shield",
        title: "Installazione sicura",
        description: "Risolto l'avviso «malware» di macOS: l'app ora ha una firma propria.",
      },
      {
        icon: "keyboard",
        title: "Menu e scorciatoie",
        description: "⌘N nuovo preventivo, ⌘1–7 per le sezioni, menu contestuale e badge nel Dock.",
      },
      {
        icon: "zap",
        title: "Più leggera",
        description: "Pacchetto ridotto di un terzo e avviso chiaro quando esce una nuova versione.",
      },
    ],
  },
  {
    version: "3.12.0",
    date: "2026-10-02",
    headline: "Scrivi meglio, condividi ovunque.",
    highlights: [
      {
        icon: "format",
        title: "Descrizioni formattate",
        description: "Grassetto, corsivo, sottolineato ed elenchi direttamente nelle voci. Anche nel PDF.",
      },
      {
        icon: "layout",
        title: "Più spazio al testo",
        description: "La descrizione ora usa tutta la larghezza della riga: niente più colonne strette.",
      },
      {
        icon: "pdf",
        title: "PDF da iPhone",
        description: "Salva su File, invia su WhatsApp o via mail con un tocco.",
      },
      {
        icon: "settings",
        title: "Scrittura libera",
        description: "Listino e suggerimenti di prezzo si possono spegnere da Impostazioni.",
      },
    ],
  },
];

export function getChangelogFor(version: string): ChangelogEntry | undefined {
  return CHANGELOG.find((e) => e.version === version);
}

/** Confronto semantico "3.18.10" > "3.18.9": negativo, zero o positivo. */
export function compareVersions(a: string, b: string): number {
  const pa = a.split(".").map((n) => Number.parseInt(n, 10) || 0);
  const pb = b.split(".").map((n) => Number.parseInt(n, 10) || 0);
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    const diff = (pa[i] ?? 0) - (pb[i] ?? 0);
    if (diff !== 0) return diff;
  }
  return 0;
}

/**
 * La "Novità" da mostrare a chi usa la versione `current` e ha già visto le
 * novità fino a `seen` (null: mai viste). È l'ultima voce importante non più
 * recente di `current`, se non l'ha ancora vista.
 */
export function getWhatsNew(current: string, seen: string | null): ChangelogEntry | undefined {
  const entry = CHANGELOG.find((e) => e.important && compareVersions(e.version, current) <= 0);
  if (!entry) return undefined;
  if (seen && compareVersions(seen, entry.version) >= 0) return undefined;
  return entry;
}
