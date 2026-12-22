# Idee — cassetta d'ingresso

> Qui finisce ogni idea dell'utente **così come l'ha detta**, prima di qualsiasi analisi. Non si cancella niente: un'idea si sposta in una scheda, si congela o si scarta, sempre con una riga che dice dove è andata.
> Si aggiunge con `/pm idea …`. Il prossimo numero libero è in fondo a `pm/BACKLOG.md`.

Formato:
```
### I-### · AAAA-MM-GG · <titolo breve dato da Claude>
> parole dell'utente, senza riassumerle
- Stato: 💡 da analizzare | 🔍 in analisi → DF-### | 📝 → DF-### | 🧊 congelata (perché) | ❌ scartata (perché)
- Note di Claude: prime impressioni, collegamenti con altre idee o schede, domande da fare
```

---

### I-001 · 2026-12-12 · Redesign dell'app per macOS, più nativa ma bella
> allora, ho intenzione di apportare due grandi modifiche che naturalmente devono essere bene prima progettate. La prima è un redesign dell'app per macOS. L'idea generale è quella di rendere l'app un po' più nativa, con tasti nativi ecc, ma ho paura di fare una schifezza, che venga fuori uno schifo, anche perché le app native di apple per macos non sono bellissime. Inoltre desidero migliorare anche l'attuale impaginazione. ad esempio (naturalmente non prendendo alla lettera) l'app di claude è davvero molto bella.
> […] anche perché ora tasti e tendine mi piacciono, ma certe cose mi piacerebbe renderle native ma ho paura venga fuori una schifezza.
- Stato: 📝 → DF-020 (mockup) + DF-022 (redesign)
- Note di Claude: l'app Mac è Electron e mostra il sito; ha già finestra con barra integrata, vibrancy «sidebar», semafori spostati, font di sistema (SF Pro), cursore e selezione da app (`electron/main.ts`, `src/app/globals.css` sezione `[data-shell="desktop"]`). Quindi non si parte da zero: si tratta di decidere *quali* elementi diventano nativi e rifare l'impaginazione. Rischio principale: due stili mescolati. Proposta: prototipo visivo prima di toccare il codice.

### I-002 · 2026-12-12 · Font nuovi, magari un font proprio «Dieffe Sans / Dieffe Serif»
> voglio anche modificare i font (naturalmente lasciando intoccabili quelli dei pdf generati). sarebbe molto figo creare un nostro font tipo Dieffe Sans e Dieffe Serif, che assomigli molto a quello attualmente utilizzato da Antropich Sans. Non so come si creano i font e non credo nemmeno si possa fare. Comunque ho queste idee, vanno ragionate ed elaborate meglio per non fare pasticci.
- Stato: 📝 → DF-020 (scelta font) + DF-021 (font)
- Note di Claude: oggi il sito usa Inter, l'app Mac SF Pro (font di sistema), l'iPhone il font di sistema; i PDF hanno font propri in `src/components/pdf-templates/` (separati, quindi intoccabili è facile). Un font proprio si può fare partendo da un font open source (licenza OFL) modificato e rinominato; copiare Anthropic Sans no (è un font proprietario). Legata a I-001: conviene decidere i font insieme al redesign.

### I-003 · 2026-12-12 · Un po' di Liquid Glass, e in futuro app Mac nativa in Swift
> Comunque qualche cosa di liquid glass la metterei anche, ma non voglio che vada troppo in contrasto. Se le cose mi piacciono piano piano renderemo tutto nativo apple in swift, ma prima devo comprendere bene se gli stili mi piacciono. Naturalmente sono idee non da sviluppare ora
> **2026-12-21:** allora claude sento la necessità di convertire completamente l'app in swift utilizzando il liquid glass ecc, quindi a macos 27. Naturalmente essendo un progetto di grande portata dovrai creare un branch dev per la costruzione del nuovo programma che naturalmente farà sempre riferimento al server. Voglio però qualcosa di studiato nei mini dettagli, che appaia bello e non come i soliti programmi per mac che sono realizzati non tanto visivamente belli. Io non so minimamente niente ma naturalmente dovrai aggiungere il progetto alla PR e iniziare a progettare tutto da ora. Dovrà essere progettato nei minimi dettagli e avere un interfaccia che si avvicini anche leggermente a quella per iPhone. Dato che alcuni software per mac usando apple kit risultano troppo basici, ti chiedo di leggerti bene tutta la documentazione di macOS 27 per lo sviluppo delle app, e fare qualcosa di modernissimo, che utilizza le migliori strumentazioni per un concreto stile liquid glass, naturalmente inserendo tutte le animazioni vere e proprie di apple, anche per le tendine. Iniziamo a progettare concretamente. Proponimi tutto ciò che desideri
- Stato: 📝 → DF-023 (progetto + prototipo), poi DF-024 → DF-030 sul ramo `dev` (2026-12-21)
- Note di Claude: il tocco di Liquid Glass leggero è già entrato nei mockup di DF-020 (opzione da provare negli stili B e C), così Thomas lo vede prima di decidere. L'app Mac nativa in Swift è un progetto grande (XL): oggi il Mac mostra il sito con Electron, mentre l'iPhone è già SwiftUI nativo (`ios/`), quindi molto codice Swift si potrebbe riusare per un'app Mac (SwiftUI multipiattaforma). Da riprendere solo dopo DF-022, quando lo stile è deciso. Domande da fare allora: tutta l'app o solo alcune schermate? L'app Electron resta per Windows?

### I-004 · 2026-12-22 · Il Listino non serve
> Comunque claude, stavo pensando che il Listino non serve proprio a nulla. Non viene mai usato da nessuno e occupa solo spazio. In più ci sono mille e passa voci inutili, che mi fanno solo laggare il mac nella pagina del listino. Cosa si può fare secondo te
> **2026-12-22:** Per il listino sono d'accordo con tutto quello che hai detto quindi procedi, ma voglio proprio cancellare subito tutte le voci.
- Stato: 📝 → DF-031 (le voci si cancellano, non si nascondono)
- Note di Claude: controllato sulla copia del 2026-12-22. 1172 voci, **tutte** entrate da sole salvando i preventivi dal sito (`/api/ai/learn-items`), nessuna fissata; 655 mai usate, solo 24 usate più di una volta. Nei preventivi ci sono 663 voci, 29 descrizioni ripetute in più preventivi. L'IA dei prezzi cerca già anche nelle voci dei preventivi passati (`src/lib/ai/rag.ts`). Proposta: via la pagina Listino, stop al riempimento automatico, e nell'editor «Dal listino» diventa «Dai preventivi passati» (voce, prezzo, cliente, data). Le 1172 voci si conservano nascoste per un periodo, poi si decide. Prima l'app Mac nuova, poi sito e iPhone. Il riempimento automatico è nel sito: per fermarlo serve una pubblicazione.

### I-005 · 2026-12-22 · Annuncio della nuova app Mac
> Ti dico già che l'app in Electron verrà ritirata anche tempo dopo il rilascio della nuova app per Mac. Inoltre ti dico già che per la nuova app per Mac ci dovrà essere un importante pubblicità rilasciata anche sul sito e sulla recente app Electron. Dovrà essere annunciata in maniera pazzesca ma questo lo vedremo poi.
> **2026-12-22:** Inoltre è il momento di annunciare con un grosso annuncio e pazzesco il programma che a breve uscirà. Segnamolo in rollout per il 24 dicembre alle 12:00. Devi fare pubblicità sul sito e sull'app electron. Se puoi crea una grafica animata che si riempie a schermo intero (intendo a pagina intera visibile) per 10 secondi all'apertura. Non si può togliere. Dopo i 10 secondi sparisce, e si riduce a icona in alto con un countdown. Sarà quella la versione 5 di tutto il programma (compreso per iPhone). E da quel momento l'app electron scaricherà l'app nuova vera e proprio e l'app electron si autocancellerà dal mac (ma tranquillamente scaricabile da github). […] Prima concentriamoci sull'app mac e iPhone il resto viene dopo
- Stato: 💡 prossimo lavoro, dopo i ritocchi di Mac e iPhone (DF-030). Uscita: **24 dicembre 2026, ore 12:00**, versione 5 per tutti.
- Note di Claude: due posti (sito e app Electron), con il tasto per scaricarla. Da mostrare solo a chi ha un Mac con macOS 27.
- Da decidere prima di costruire (2026-12-22):
  - l'annuncio è una pubblicazione: serve il «Sì, pubblica» e, per avere un senso, va online prima del 24;
  - ogni quanto si rivedono i 10 secondi: a ogni apertura o una volta al giorno per persona. Mai sulle pagine dei clienti (link pubblico, PDF);
  - chi non ha macOS 27, e chi usa Windows: l'app Electron non deve cancellarsi lì;
  - Electron: prima scarica e controlla la nuova app, la apre, e solo dopo si sposta nel Cestino (non si cancella del tutto);
  - senza Apple Developer Program il Mac degli altri blocca la nuova app alla prima apertura: è il punto che può fermare il 24;
  - le modifiche non ancora salvate nell'app Electron devono essere partite prima di chiuderla.
