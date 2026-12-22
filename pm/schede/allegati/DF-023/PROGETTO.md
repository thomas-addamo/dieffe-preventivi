# Dieffe per Mac — progetto della nuova app nativa (Swift · macOS 27 · Liquid Glass)

> Documento di progetto di **DF-023**. È la base di tutte le tappe DF-024 → DF-030.
> Scritto il 2026-12-21 dopo aver letto la documentazione Apple inclusa in **Xcode 27.3 / SDK macOS 27.3**
> (guide «Implementing Liquid Glass Design» SwiftUI e AppKit, «SwiftUI What's New 27», «New Toolbar Features»,
> «SwiftUI specialist», «macOS touch gestures») e le intestazioni dell'SDK. Ogni API citata qui è stata
> verificata nell'SDK; quelle che **non** esistono su macOS sono segnate (es. la transizione «zoom»).
> Le parti marcate **[prototipo]** si decidono guardando il prototipo vero (DF-023), non prima.

---

## 0. In breve (per Thomas)

- Una **vera app Mac**, scritta in Swift come quella dell'iPhone, non più il sito dentro una finestra.
- **Solo macOS 27**: possiamo usare tutto il meglio di Apple senza compromessi (i 2 Mac che usano l'app oggi hanno già macOS 27).
- **Stessa anima dell'iPhone** (colori, schede, icone, font Dieffe, sfera dell'IA), ma **impaginata da Mac**: barra laterale, più colonne, tastiera, più finestre.
- **Liquid Glass dove serve, non ovunque**: il vetro sta sui comandi che «galleggiano» (barra laterale, barra in alto, pulsanti, tendine, barre d'azione). I contenuti (preventivi, cifre, tabelle) restano su fondo pieno e leggibile. È la regola di Apple ed è ciò che rende belle le loro app nuove.
- **Animazioni Apple vere**: molle (spring) di sistema, vetro che si fonde e si divide, cifre che scorrono, icone animate, tendine e menu di sistema.
- Si lavora sul ramo **`dev`**. L'app arriva sui Mac **solo quando è tutta pronta** (versione **5.0.0**). Poi l'app Electron si ritira; da Windows si usa il sito.
- Il **server non cambia**: l'app usa le stesse API dell'iPhone.
- Prima tappa: un **prototipo vero** con dati finti, da aprire e provare, per decidere la grafica prima di costruire tutto.

## 1. Decisioni di partenza (Thomas, 2026-12-21)

| Domanda | Scelta |
|---|---|
| Come arriva sui Mac | **Solo quando è tutta pronta** (niente beta intermedie sui Mac di lavoro) |
| App Electron | **Si ritira** quando la Swift è completa; Windows usa il sito nel browser |
| Come si vede la grafica prima | **Prototipo vero in Swift**, con dati finti |
| Somiglianza con l'iPhone | **Stessa anima, impaginata da Mac** |
| Sistema | **solo macOS 27** (deployment target 27.0) |

Decisioni già prese che restano valide (`pm/DECISIONI.md`):
- font **Dieffe Sans** (Host Grotesk) e **Dieffe Serif** (Crimson Pro), serif **solo nei titoli**, cifre sempre in Sans;
  - **aggiornamento 2026-12-21 (Thomas):** sul Mac il testo passa a **SF Pro** in corpi più grandi; Dieffe Serif resta per i titoli grandi (§4.2);
- **liste a schede (card)** per preventivi, clienti, cantieri — la tabella a righe sottili è stata rifiutata;
  - **aggiornamento 2026-12-21 (Thomas):** per i **preventivi** si torna all'**elenco a righe di sempre**, con lo stile nuovo (riquadri con angoli tondi per mese, icone e colori di stato, vetro). Le schede in griglia sono state provate e scartate («voglio la disposizione in elenco come è sempre stato, mantenendo lo stesso stile»);
- **l'editor del preventivo mantiene la sua impaginazione** (sezioni, voci, totali);
- **angoli concentrici** ovunque;
- il **sopralluogo con l'IA vocale resta solo su iPhone**;
- menu, tasto destro e finestre di dialogo **nativi**.

## 2. Principi di design (le 8 regole)

1. **Due strati.** Sotto: il contenuto, su fondo pieno. Sopra: lo strato di navigazione e comando, in Liquid Glass. Mai vetro sopra vetro, mai vetro dentro una scheda di contenuto.
2. **Il sistema prima di tutto.** Barra laterale, barra degli strumenti, menu, tendine, fogli, popover, avvisi sono quelli di macOS 27: prendono il vetro, le animazioni e l'accessibilità gratis e invecchiano bene. Non si imitano a mano.
3. **Il carattere viene da Dieffe, non dai controlli.** La personalità è nel font, nei colori di stato, nelle schede, nella sfera dell'IA, nelle cifre grandi e nelle micro-animazioni: non in pulsanti disegnati a mano.
4. **Un solo colore d'accento** (blu Dieffe). Il colore serve a dire qualcosa (stato, azione principale), non a decorare.
5. **Angoli concentrici.** Ogni forma annidata usa `ConcentricRectangle` / `containerShape`: raggio interno = raggio esterno − distanza.
6. **Ogni cambiamento si muove.** Niente salti: ciò che compare, sparisce, cambia valore o posto lo fa con una molla di sistema. Ma breve: l'animazione accompagna, non fa aspettare.
7. **Densità da Mac.** Più informazioni per schermata dell'iPhone, righe compatte, puntatore preciso, scorciatoie da tastiera per tutto ciò che si fa spesso.
8. **Accessibile per costruzione.** Riduci trasparenza, Riduci movimento, Aumenta contrasto, VoiceOver e testo più grande funzionano in ogni schermata.

## 3. Anatomia della finestra

```
┌───────────────────────────────────────────────────────────────────────────────┐
│ ● ● ●                                                                          │
│ ┌──────────────┐  ‹ ›  Preventivi                 [Filtri ▾] [🔍 Cerca   ⌘K] 🔔 ＋│ ← barra degli strumenti (vetro, gruppi)
│ │  DIEFFE logo │  42 preventivi · 3 da inviare                                 │ ← sottotitolo
│ │              │ ──────────────────────────────────────────────────── (bordo sfumato, scroll edge effect)
│ │ ＋ Nuovo     │                                                    ┌─────────┐│
│ │              │   ┌────────────┐ ┌────────────┐ ┌────────────┐     │Ispettore││ ← ispettore (vetro, a scomparsa ⌥⌘I)
│ │ ⌂ Home       │   │  scheda    │ │  scheda    │ │  scheda    │     │ cliente ││
│ │ ▤ Preventivi │   │ preventivo │ │ preventivo │ │ preventivo │     │ stato   ││
│ │ ⊕ Extra      │   └────────────┘ └────────────┘ └────────────┘     │ totali  ││
│ │ ☺ Clienti    │                                                    │ azioni  ││
│ │ ⚒ Cantieri   │        contenuto su fondo pieno                    └─────────┘│
│ │ ── Strumenti │                                                               │
│ │ ☰ Listino    │                                                               │
│ │ ✉ Comunic.   │                                     ╭──────────────────────╮  │
│ │ ▥ Statistiche│                                     │ 3 selezionati  ⧉ ⇢ 🗑 │  │ ← barra d'azione galleggiante (vetro)
│ │ ── Admin     │                                     ╰──────────────────────╯  │
│ │ 👤 Thomas    │                                                               │
│ └──────────────┘                                                               │
└───────────────────────────────────────────────────────────────────────────────┘
   barra laterale in vetro (di sistema, staccata dal bordo come in macOS 26/27)
```

- **Struttura:** `NavigationSplitView` a 2 colonne (barra laterale + contenuto) con `.inspector` a destra dove serve. Niente pagine a 3 colonne.
- **Misure:** finestra predefinita 1440 × 900, minima 1080 × 700 (`.defaultSize`, `.windowResizability(.contentMinSize)`); barra laterale 236 pt (min 210, max 300); ispettore 320 pt (min 280, max 420); colonna elenco 340 pt.
- **Barra degli strumenti:** stile unificato, titolo + `navigationSubtitle` (es. «42 preventivi · 3 da inviare»). Elementi raggruppati in capsule di vetro con `ToolbarItemGroup` e `ToolbarSpacer(.fixed)`; priorità con `visibilityPriority(.high)` per ciò che non deve mai finire nel menu «»» quando la finestra è stretta. Ricerca con `.searchable` nella barra (⌘F) e ricerca globale ⌘K.
- **Accanto alla campanella: l'aspetto**, non il «+» (Thomas: il «+» ripeteva la barra laterale). Il tasto mostra l'aspetto scelto e apre la tendina Automatico · Chiaro · Scuro con la spunta; le stesse voci stanno nel menu dell'account e in Vista › Aspetto. La scelta vale per tutta l'app e resta alla riapertura (`AppearanceSettings`, con `NSApp.appearance`).
- **Bordo del contenuto:** `scrollEdgeEffectStyle` per la sfumatura morbida sotto la barra quando si scorre, invece della riga dura.
- **Contenuto sotto la barra laterale:** mappe e foto grandi usano `backgroundExtensionEffect()` per continuare sotto la barra laterale di vetro (effetto «a tutta finestra» di DF-020, ma vero).
- **Finestra a schermo intero:** barra degli strumenti che si nasconde (`windowToolbarFullScreenVisibility(.onHover)`).
- **Ripristino:** la finestra riapre l'ultima sezione e l'ultimo preventivo (`@SceneStorage`).

### 3.1 La barra laterale (rifatta il 2026-12-21, provata nel prototipo)
**Una griglia sola.** Tutto quello che sta nella barra usa le stesse colonne, misurate con lo zoom sulle righe di sistema di macOS 27 (codice: `SidebarMetrics` in `mac/DieffePrototype/Shell/Sidebar.swift`):
- colonna delle icone: centro a 26 pt dal bordo; colonna del testo: 44 pt; colonna dei numeri: 20 pt dal bordo destro;
- evidenziazione rientrata di 10 pt, raggio 8 pt, come le righe di sistema.

Ci stanno sopra il logo, il «+» di Nuovo preventivo, le icone delle voci, i pallini dei recenti e l'avatar dell'utente. «⌘N», i contatori, la freccia dei gruppi e quella del menu utente sono tutti nella colonna di destra.

- **In cima, fissi:** logo + «Dieffe» (Serif) / «Ristrutturazioni» (non «Preventivi», che ripeteva la voce sotto). Poi **Nuovo preventivo** come riga, non come pulsante pieno a tutta larghezza (troppo pesante): cerchio blu con «+» nella colonna delle icone e «⌘N» a destra. Al passaggio del puntatore si accende come una riga. Se la barra è stretta, «⌘N» sparisce e il titolo resta intero.
- **Lavoro** (senza titolo, è il gruppo principale): Home · Preventivi · Lavori extra · Clienti · Cantieri.
- **Freccia su «Preventivi» → elenco nella barra** (chiesto da Thomas il 2026-12-22, come nell'app Electron; codice: `Shell/SidebarQuotes.swift`). Il menu esce a sinistra e l'elenco entra da destra; la scheda utente resta ferma. In cima «‹ Preventivi» con il numero, poi «Cerca preventivo»; righe con pallino dello stato, titolo e «Cliente · codice»; «+1» arancione apre i lavori extra sotto la riga. Cliccare la riga «Preventivi» (non la freccia) apre la pagina, come prima.
  - Tastiera: → su «Preventivi» o ⇧⌘2 aprono; ↑↓ passano da un preventivo all'altro; Invio nella ricerca apre il primo; Esc cancella la ricerca, poi torna al menu; ← torna al menu.
  - Aprendo un preventivo il Mac sposta da solo il cursore in un campo della pagina: `KeepsFocus` lo lascia nella barra se la scelta è partita da lì.
  - I Recenti si aggiornano dopo 1 secondo su un preventivo, così scorrere l'elenco con le frecce non li riempie.
  - Nell'app Electron c'è la stessa freccia su Cantieri: da fare con la pagina Cantieri.
- **Strumenti:** Listino · Comunicazioni · Statistiche · **Cestino** (ora è una voce vera, con il suo numero, non un pulsante in fondo).
- **Recenti** (apribile): i 5 ultimi preventivi, come **righe vere**. Si selezionano, si scorrono con le frecce, li legge VoiceOver. Il pallino ha il colore dello stato (bianco sulla riga selezionata). Clic destro: Apri, Copia codice, Rimuovi dai recenti. Aperto, il preventivo mostra nel titolo il nome, il codice e il cliente.
- **Amministrazione** (solo admin, apribile, **chiusa di partenza**): Utenti · Sessioni attive · Audit log · Invia notifica.
- **In fondo, fissa:** solo la scheda utente (avatar, nome, ruolo, ⌃⌄) → menu Profilo, Impostazioni…, Aspetto, Esci.
- Icone grigie a contorno, uguali di peso; piene e bianche sulla voce selezionata, con il passaggio animato di SF Symbols. Testo in SF Pro.
- **Gruppi apribili = quelli di sistema** (`Section(isExpanded:)`), come nel Finder e in Mail: la freccia compare passando sul titolo e la tendina si apre e chiude con l'animazione di macOS. Aperto/chiuso resta salvato. Provata anche una freccia nostra sempre visibile, ma l'elenco di macOS 27 non aggiunge le righe a un gruppo che parte chiuso: scartata.
- Ogni voce ha la scorciatoia ⌘1…⌘8 (come oggi nel menu dell'app Electron).

## 4. Sistema visivo

### 4.1 Colori
| Ruolo | Chiaro | Scuro | Note |
|---|---|---|---|
| Accento (blu Dieffe) | `#1E40AF` | `#2563EB` | sul Mac il tema scuro usa un blu più deciso (`AccentColorMac`): il bianco su `#60A5FA` dell'iPhone si leggeva poco |
| Fondo finestra | `windowBackgroundColor` di sistema | idem | il vetro prende colore da qui |
| Fondo schede | bianco 100% | grigio 13% | leggero bordo 0,5 pt `separator` |
| Testo | `.primary` / `.secondary` / `.tertiary` | idem | mai grigi scritti a mano |
| Stati del preventivo | quelli di `QuoteStatus.color` dell'iPhone | idem | badge a capsula con fondo al 14% |
| Extra | arancio di sistema | idem | come sull'iPhone |
| Pericolo | rosso di sistema | idem | solo per eliminare |

Il vetro tinto (`.tint(.accentColor)`) solo sull'**azione principale** di una schermata (Nuovo preventivo, Salva, Invia). Una per schermata.

### 4.2 Tipografia (SF Pro + Dieffe Serif — decisione di Thomas del 2026-12-21)
Dieffe Sans (Host Grotesk) è stato provato nel prototipo e scartato sul Mac: «sembra troppo schiacciato, piccolo, e i grassetti rendono poco visibili i testi». Confronto in `05-font-*.jpg`. Ora tutto il testo è in **SF Pro**, 1,5–2 pt sopra i corpi di sistema; **Dieffe Serif** solo nei titoli grandi. Codice in `mac/DieffePrototype/Design/DieffeFont.swift` (i nomi `.df`/`.dfSerif` restano quelli dell'iPhone).

| Uso | Font | Corpo · peso |
|---|---|---|
| Titolo grande di pagina (Home, nome cliente/cantiere) | Dieffe Serif | 30 · Semibold |
| Titolo nella barra | SF Pro (di sistema) | 15 · Semibold |
| Titolo di un blocco (mese, «Da seguire») | SF Pro | 17,5 · Semibold |
| Titolo di una riga | SF Pro | 15 · Semibold |
| Testo | SF Pro | 15 · Regular |
| Testo secondario (cliente, date) | SF Pro | 14 · Regular `.secondary` |
| Note, etichette piccole | SF Pro | 12–13 · Regular |
| Cifre grandi (totali, KPI) | SF Pro | 30–40 · Bold, cifre tabellari |
| Importi in colonna | SF Pro | 15 · Bold, `monospacedDigit()` |
| Codice preventivo | SF Mono | 12,5 · Semibold, accento |

Con **Dynamic Type del Mac** (Impostazioni › Accessibilità › Dimensione testo) tutto scala: si usano stili relativi (`.df(.body)`), non punti fissi, dove possibile.

### 4.3 Forme e spazi
- Griglia da **4 pt**; margini di pagina 24 pt; spazio tra schede 12 pt; dentro una scheda 14 pt.
- Raggi: schede 14 → elementi interni concentrici (`ConcentricRectangle()` dentro `.containerShape(.rect(cornerRadius: 14))`); campi e pulsanti piccoli a capsula; foto 10.
- **Pulsanti sempre a capsula** (richiesta di Thomas): il Mac da solo squadra quelli di misura normale. La forma si imposta sulla finestra, le tendine si aprono con `roundPopover` (non la ereditano), i pulsanti in fondo ai fogli e nella fila dei filtri sono `.large`. Solo icona: tondi. Restano squadrati i campi, che non sono pulsanti.
- Ombre: **nessuna** sulle schede (solo bordo 0,5 pt e, al passaggio del puntatore, un leggero sollevamento); il vetro ha già la sua profondità.
- Icone: SF Symbols 7, peso Medium, nella «scala» del testo vicino; icone di stato in un quadrato concentrico tinto al 13% (come `QuoteRow` dell'iPhone).

## 5. Liquid Glass: dove sì, dove no

| Elemento | Vetro? | Come |
|---|---|---|
| Barra laterale, barra degli strumenti, ispettore | sì (di sistema) | `NavigationSplitView`, `.toolbar`, `.inspector` |
| Pulsanti nella barra | sì (di sistema) | gruppi automatici; `.sharedBackgroundVisibility(.hidden)` per elementi solo testo |
| Azione principale | sì, tinto | `.buttonStyle(.glassProminent)` |
| Azioni secondarie fuori dalla barra | sì | `.buttonStyle(.glass)` |
| **Barra d'azione galleggiante** (selezione multipla, editor) | sì, interattivo | `GlassEffectContainer` + `.glassEffect(.regular.interactive())`, capsula |
| Menu, tendine, popover, fogli, avvisi | sì (di sistema) | `Menu`, `Picker`, `.popover`, `.sheet`, `.confirmationDialog` |
| Avvisi brevi («Salvato», «Copiato») | sì | capsula di vetro in basso al centro, compare con molla e sparisce dopo 1,8 s |
| Pannelli sopra la **mappa** dei cantieri e sopra le **foto** | sì, `.clear` | il vetro chiaro serve proprio sopra immagini ricche |
| Pannello dell'**assistente IA** e sfera | sì | la sfera dell'iPhone (`SurveyOrb.swift`) dentro una capsula di vetro |
| Schede, righe, tabelle, moduli, editor | **no** | fondo pieno: si leggono cifre e testi |
| Titoli e cifre | **no** | mai testo importante appoggiato su vetro chiaro |

Regole tecniche (dalla guida Apple):
- più elementi di vetro vicini stanno sempre in un **`GlassEffectContainer`** (prestazioni e fusione);
- `.glassEffect()` si applica **per ultimo**, dopo padding e frame;
- `.interactive()` solo su ciò che si clicca;
- con **Riduci trasparenza** il sistema rende il vetro opaco; per i vetri fatti da noi si controlla `accessibilityReduceTransparency` e si passa a un fondo pieno.

## 6. Movimento (le animazioni Apple)

### 6.1 Le molle, una volta per tutte (`Motion.swift`)
| Nome | Valore SwiftUI | Per cosa |
|---|---|---|
| `snappy` | `.snappy(duration: 0.25)` | selezione, hover, pulsanti, filtri |
| `smooth` | `.smooth(duration: 0.35)` | pannelli che si aprono, ispettore, righe che entrano/escono |
| `glass` | `.bouncy(duration: 0.4, extraBounce: 0.05)` | vetro che si fonde/divide, barra d'azione che compare |
| `number` | `.smooth(duration: 0.5)` + `.contentTransition(.numericText(value:))` | totali, KPI, contatori |
| `page` | `.smooth(duration: 0.3)` + dissolvenza e 8 pt di salita | cambio di sezione |

Con **Riduci movimento** (`accessibilityReduceMotion`) ogni movimento diventa una dissolvenza di 0,15 s.

### 6.2 Dove si vedono
- **Vetro che si trasforma:** selezionando più preventivi, la barra in alto «si divide» e compare la barra d'azione galleggiante (`glassEffectID` + `glassEffectTransition(.matchedGeometry)`), che torna a fondersi quando si deseleziona.
- **Cifre che scorrono:** ogni totale (imponibile, IVA, totale, SAL, KPI della Home) cambia con `numericText` — si vede la cifra rotolare, come nell'app Borsa.
- **Icone vive:** `symbolEffect(.bounce)` quando si salva o si copia, `.replace` quando cambia lo stato (lucchetto aperto/chiuso), `.pulse` sulla campanella con notifiche nuove, `.wiggle` sul cestino quando ci finisce qualcosa.
- **Righe e schede:** entrano e escono con `.transition(.blurReplace)` e la molla `smooth`; riordino di sezioni e voci con il trascinamento nostro (§7.4), che sposta le altre voci con la molla.
- **Scorrimento a due dita** sulle schede (macOS 27 `swipeActionsContainer()`): a sinistra «Duplica», a destra «Cestino», come sull'iPhone.
- **Tirare per aggiornare** anche sul Mac (novità macOS 27, `NSRefreshController` / `.refreshable`) — **[prototipo]** da verificare che sia bello col trackpad.
- **Hover:** le schede si sollevano di 1 pt e prendono un bordo un po' più scuro (`.onHover` + `snappy`); il puntatore diventa la manina sui link.
- **Tendine:** sono `Menu` e `Picker` di sistema: in macOS 27 si aprono già in vetro con la loro animazione. Per le scelte ricche (cliente, voce del listino) si usa un **popover** con ricerca, che si apre dal campo con la molla di sistema.
- **Fogli:** `.sheet` con `presentationSizing(.form)` / `.page`: in macOS 27 scendono dalla barra in vetro.
- **Cosa NON c'è su macOS:** la transizione «zoom» da scheda a pagina dell'iPhone (`navigationTransition(.zoom)`) **non esiste su macOS** nell'SDK 27.3. Al suo posto: `matchedGeometryEffect` dentro la stessa schermata (es. scheda → anteprima grande) e la transizione `page` tra sezioni.

## 7. Le schermate

Per ognuna: cosa c'è, impaginazione, e di che API del server ha bisogno (le stesse dell'iPhone, `ios/Dieffe/Data/`).

### 7.1 Accesso e blocco (fatti il 2026-12-22, vedi DF-024)
- Finestra senza barra laterale, sfondo con il colore Dieffe molto sfumato in movimento lento (`MeshGradient` animato, 20 s per giro); al centro una **scheda di vetro** con logo, email, password (riempimento automatico dal Portachiavi / Password), «Accedi».
- Errore: la scheda fa il «no» (scuote orizzontalmente) e il campo si colora.
- **Touch ID** all'apertura e dopo 5 minuti di inattività (impostabile), come Face ID sull'iPhone (`AppLock.swift`); contenuto sfocato quando l'app è bloccata.
- API: `POST /api/auth/login`, cookie `dieffe_session` nel Portachiavi (`SessionStore.swift`).

### 7.2 Home (provata nel prototipo il 2026-12-21, rivista con Thomas)
Stessa anima dell'iPhone (`ios/Dieffe/Native/Home/`), impaginata da Mac. **Una sola scheda forte** (il mese, in blu); il resto è **aperto sulla pagina**, come un giornale: testo, numeri e un elenco divisi da linee sottili (Thomas: «non per forza tutto deve stare dentro delle card»). L'archivio e **«Aperti di recente» stanno nella pagina Preventivi**, non qui.
- **Saluto** in Dieffe Serif («Buon pomeriggio, Thomas»), con sotto una frase su cosa conta oggi («2 preventivi aspettano risposta · 1 bozza da inviare»). La data è già nella barra in alto.
- **Riquadro del mese** blu-viola come sull'iPhone: accettato nel mese senza centesimi, numero di preventivi, % accettati negli ultimi 12 mesi, colonne dei 6 mesi. **Passando con il puntatore su una colonna** si accende e il suo valore, in una riga riservata sopra le colonne, scivola da un mese all'altro. Le colonne sono disegnate da noi (`MonthBars`), non con Swift Charts: lì il valore che compariva faceva ricalcolare tutto il grafico, che saltava sotto il puntatore.
- **Il punto del giorno** accanto al mese, senza scheda: sfera che gira piano, titolo, testo dell'assistente, «Aggiorna» (la freccia gira).
- **Quattro numeri in riga**, senza schede, divisi da linee verticali: In attesa (con il valore), Bozze (con quante sono ferme), Clienti, Cantieri in corso. Simbolo piccolo nel colore dell'iPhone. Un clic apre la sezione; al passaggio si accende un fondo leggero.
- **Da seguire** come elenco aperto: titolo con il numero, una linea, le righe divise da linee rientrate. Inviati senza risposta da più di 7 giorni e bozze ferme da più di 14 (stesse regole dell'iPhone).
- Aprire un preventivo da qualsiasi punto lo porta **in cima ai recenti** (barra laterale e pagina Preventivi).
- **Entrata della pagina** (vale per tutte): si muove solo il contenuto dentro lo scorrimento (`pageEntrance`). Sfondo, scorrimento e filtri restano fermi, se no la barra in alto cambia colore durante l'animazione.
- **Movimento:** all'apertura della Home le cifre rotolano da zero (`numericText`) una volta sola, anche se poi si ridimensiona la finestra. Con «Riduci movimento» compaiono subito.
- **Sotto i 900 pt** di larghezza il punto del giorno va sotto il mese. Se il riquadro del mese si stringe, la pastiglia «% accettati» si nasconde.
- Sfondo: la sfumatura del marchio dell'iPhone, più leggera, dietro la parte alta.
- API: `/api/app/home`, `/api/ai/briefing`.

### 7.3 Preventivi (provata nel prototipo il 2026-12-21, rifatta in elenco)
**Elenco a righe, come è sempre stato** (Thomas, 2026-12-21: la griglia di schede è stata provata e scartata), con lo stile della nuova app.
- **Fila dei filtri fissa in alto** (`safeAreaBar`): capsule degli stati in vetro con il numero (Tutti, Bozze, Inviati, Accettati, Rifiutati, Archiviati; quelle a zero non compaiono). La capsula scelta prende il colore dello stato. A destra due tendine di sistema in vetro: **Cliente** e **Ordina** (Più recenti, Modificati di recente, Meno recenti, Importo più alto, Codice, Cliente A→Z, come l'iPhone; l'ordine scelto si ricorda). Con la finestra stretta le tendine mostrano solo il simbolo e le capsule non vanno mai a capo.
- **Nuovo preventivo** in fondo a destra nella fila, come «Nuovo lavoro extra» e «Nuovo cliente» nelle loro pagine. Quando manca lo spazio le tendine e poi il pulsante restano solo simbolo; se non basta ancora scorrono le capsule.
- **Foglio «Nuovo preventivo»** (⌘N, foto 22): titolo, cliente (si cerca, o si crea scrivendo il nome), indirizzo del cantiere, che si riempie con quello del cliente. Crea la bozza con il codice successivo e con IVA, note e condizioni delle Impostazioni, apre l'editor e mette il cursore nel titolo della prima sezione; Invio passa alla prima voce. Si apre anche dalla scheda di un cliente, già compilato.
- **Importa da file** (⌘O, accanto a «Nuovo preventivo»): file, lettura dell'IA, controllo, crea. Nel prototipo la lettura è finta e lo dice.
- **Duplica…** (⇧⌘D): stesso cliente o un altro, titolo della copia; apre la copia. Oggi è ⌘D, che nell'app Mac duplica la voce in cui si scrive.
- **Numerazione**: un codice già usato, anche nel cestino, si salta. **Difetto del server di oggi:** `quotes.code` è unico, ma «Reset contatore» riporta il numero a 0; dopo un azzeramento a metà anno la creazione fallisce finché non si superano i codici esistenti. Da correggere in `createQuote` e `duplicate` con l'app vera.
- **Aperti di recente** in cima (spostati qui dalla Home), nascosti mentre c'è un filtro o una ricerca.
- **Un riquadro bianco con gli angoli tondi per ogni mese** (con gli ordinamenti per data; uno solo con gli altri), titolo del mese e numero sopra. Dentro, le righe divise da linee che partono dal titolo.
- **Riga** (la `QuoteRow` dell'iPhone allargata): icona colorata per stato · codice (con 🔗 se il link pubblico è attivo, «Extra» per i lavori extra) · titolo · cliente e «+N extra ⌄». A destra, **in colonna su tutte le righe**: stato (92 pt), data (96 pt), importo (116 pt). Sotto i 704 pt la data va sotto il titolo.
- **Lavori extra**: «+1 extra ⌄» li apre sotto la riga, rientrati con la freccia ↳; si selezionano e aprono come gli altri.
- **Selezione come nel Finder**: clic seleziona, ⌘-clic aggiunge o toglie, ⇧-clic un tratto, frecce ↑↓ (con ⇧ allargano), ⌘A tutti, Esc toglie, Invio o doppio clic apre, ⌫ cestina. Riga selezionata: fondo azzurro leggero (grigio se la finestra non è in primo piano) e l'icona diventa una spunta blu; i colori degli stati restano leggibili. Al passaggio del puntatore un grigio leggero.
- Nota tecnica: l'elenco standard del Mac (`List`) è stato provato ma scartato. Con il fondo a riquadro la selezione di sistema sporge ai lati e fa diventare bianco il testo su fondo chiaro. L'elenco è disegnato a mano con la stessa logica di selezione.
- **Barra d'azione in vetro** che sale dal basso con la selezione: «N selezionati» con la somma, Apri e Duplica (solo con uno), Stato ⌄, PDF, cestino rosso. I pezzi di vetro stanno in un `GlassEffectContainer`: quando cambiano, il vetro si allunga invece di saltare.
- **Clic destro** nativo: Apri · Cambia stato ▸ · Duplica · Copia codice · Esporta PDF · Sposta nel cestino. Se la riga fa parte della selezione, vale per tutti i selezionati.
- **Cestino con conferma di sistema**: «Spostare 2 preventivi nel cestino? Si possono recuperare dal Cestino per 30 giorni.» (dice anche quanti lavori extra vanno insieme).
- **VoiceOver**: «premi» seleziona o toglie; «Apri» e «Mostra lavori extra» sono azioni a parte.
- Vuoto: «Nessun preventivo» con «Togli i filtri», oppure la schermata di ricerca di sistema.
- Da fare nella versione vera: «Apri in una nuova finestra» (⌥ doppio clic), filtro per autore.
- API: `/api/quotes`, `/api/quotes/[id]/duplicate`, `/api/quotes/[id]/status`.

### 7.4 Editor del preventivo (il cuore)
- **Decisione di Thomas (2026-12-21): l'editor si fa come è sempre stato nell'app Mac di oggi (Electron, cioè il sito), non come l'iPhone.** Stessa disposizione, rifatta in Liquid Glass e curata in ogni dettaglio. Prima di costruirlo: proporre il disegno a Thomas e aspettare il suo ok.

#### Com'è oggi (studiato il 2026-12-21 su `src/components/quote-editor/` e sull'app Electron, in sola lettura)
- **Schede dei preventivi aperti** in alto (`QuoteTabsBar`), una per preventivo, con la ×.
- **Avvisi** a tutta larghezza sotto le schede: bloccato (giallo, con «Sblocca» / «Richiedi sblocco»), lavoro extra (link al preventivo principale), elenco degli extra con «+ Nuovo»; sola lettura per chi non ha i permessi.
- **Barra**: ← Preventivi · codice con lucchetto ed «Extra» · stato del salvataggio · menu **Stato** · **Condividi** (link pubblico) · **Esporta** ▾ (PDF anteprima, PDF scarica, Excel, CSV, JSON) · **Sopralluogo** · **Cantiere** · **⋯** (nuovo lavoro extra, duplica, blocca/sblocca, elimina).
- **Intestazione** (si può comprimere): codice, stato, «Creato il … da …»; titolo grande modificabile; quattro riquadri **Cliente** (ricerca e creazione, «Scheda cliente»), **Cantiere** (indirizzo, «Apri nella mappa»), **Validità** (data, gialla se manca), **IVA**; **Note generali** stampate in fondo.
- **Sezioni**: maniglia per trascinare, lettera, titolo, freccia per chiudere; opzionali e «prezzo a corpo»; tabella **N. · Descrizione · U.M. · Qtà · Prezzo · Sc.% · Totale**; per ogni voce: foto, salva nel listino, duplica, elimina, suggerimento IA del prezzo; «Aggiungi voce», «Aggiungi sezione»; poi la **firma del cliente**.
- **Riepilogo** fisso a destra (288 px): totale per sezione, sezioni opzionali con la spunta, subtotale, sconto generale (nessuno / % / importo), imponibile, IVA, **TOTALE**, condizioni di pagamento.
- **Assistente IA** come pulsante che galleggia in basso; **Sopralluogo** come pannello che si apre di lato.
- Difetti visti: sotto i 1024 px di larghezza della riga i numeri della voce vanno su una seconda riga (**dipende dalla larghezza, non dal blocco**: correzione del 2026-12-22); l'IVA si sceglie in due posti (riquadro e riepilogo); il pulsante dell'IA copre l'ultima riga del riepilogo.

#### Proposta per il Mac (disegno mostrato a Thomas il 2026-12-21, in attesa del suo ok)
- **Stessa disposizione**: intestazione e sezioni al centro, riepilogo a destra, stessa tabella delle voci con le stesse colonne.
- **Barra della finestra in vetro**: ‹ indietro; titolo del preventivo con sotto codice e «Salvato» (nuvola → spunta con `symbolEffect`); a destra il menu **Stato** come capsula colorata, un gruppo di pulsanti in vetro (Condividi, PDF ⌘E con Excel/CSV/JSON nel menu, Sopralluogo, Cantiere, ⋯) e il pulsante del riepilogo.
- **Avvisi** (bloccato, extra) come striscia sottile sotto la barra (`safeAreaBar`), con il pulsante d'azione a destra; lucchetto animato nella barra.
- **Pannello di destra** come **ispettore** nativo (`.inspector`, ~280 pt), sempre aperto di default, si nasconde con ⌥⌘I; resta fermo mentre le voci scorrono.
- **Voci come oggi** (scelta di Thomas): descrizione sopra, a tutta larghezza; sotto, U.M., Qtà, Prezzo, Sc.% e Totale, allineati alle colonne delle intestazioni.
- **Modifica sul posto**: clic sul campo → bordo blu; **Tab / ⇧Tab** tra i campi; **Invio** voce nuova sotto; ⌘D duplica; ⌫ elimina; **Annulla/Ripeti veri** (⌘Z / ⇧⌘Z), che il sito non ha.
- **Dal listino** ⌘L: popover con ricerca. **IA**: popover accanto alla voce (testo, prezzo, correzione).
- **Trascinamento** di voci e sezioni **nostro** (`EditorDrag`, 2026-12-22): quello nativo (`.reorderable`) spostava le voci a fatica e solo dentro la propria sezione. Si prende la voce dalla colonna del numero o da un punto vuoto della riga; la riga si solleva, le altre le fanno posto, si passa da una sezione all'altra, vicino ai bordi la pagina scorre da sola, Esc annulla. Per le sezioni si solleva la testata e una linea blu mostra dove andrà. Menu col tasto destro su voci e sezioni.
- **Segnalibro della voce**: si accende e si spegne («Salva nel listino» / «Togli dal listino»); il cestino toglie la voce dal preventivo e non tocca il listino.
- **Linguette del pannello**: una capsula di vetro bassa (24 pt), solo testo, con la pillola che scivola; ⌥⌘1–3. Thomas ha scartato la versione più grande con le icone.
- **Velocità** (da tenere nell'app vera): le righe dipendono solo dalla propria voce, non da tutto il preventivo; la larghezza cambia le righe solo a scatti; altezze dei testi in memoria; le righe lontane si costruiscono una alla volta; la sfera dell'assistente la fa girare il sistema.
- **Anteprima PDF** in un foglio grande (PDFKit) con Condividi, Stampa, Mail. Mostra il **PDF fatto dal server, identico a oggi**: la generazione non si tocca (Thomas, 2026-12-22). La pagina disegnata nel prototipo è un segnaposto.
- **Scelte di Thomas (2026-12-21):**
  - preventivi aperti nelle **schede vere del Mac** (come Safari e Finder): la fila compare con due o più preventivi aperti, le schede si trascinano e si staccano in una finestra;
  - voci **come oggi**, descrizione sopra e numeri sotto;
  - **Sopralluogo e Assistente nel pannello di destra**, con tre linguette in alto: Riepilogo · Sopralluogo · Assistente; niente pulsante che galleggia;
  - il pannello **parte sempre aperto sul Riepilogo** (Thomas, 2026-12-22): aprendo un preventivo e tornando alla sua scheda del Mac. Non ricorda né l'ultima linguetta né se era chiuso; passando a un'altra app e tornando, invece, resta com'era;
  - **IVA solo nel riepilogo**; nel quarto riquadro dell'intestazione va lo **Stato**.

- Riuso: `QuoteEditorModel.swift`, `EditorForms.swift`, `ItemEditView.swift`, `RichText.swift` dell'iPhone.
- API: `/api/quotes/[id]` e tutte le sotto-rotte (sezioni, voci, riordino, immagini, foto, stato, blocco, link pubblico, firma, email, extra, export).

### 7.5 Lavori extra
Provata nel prototipo il 2026-12-22. Stessi contenuti di oggi (`LavoriExtraClient.tsx`), con le righe e i comandi della pagina Preventivi.
- **Un riquadro per ogni preventivo che ha extra**: in alto il preventivo, sotto una fascia arancio leggera con i suoi extra dal primo all'ultimo, poi «Aggiungi un altro extra» e il **Totale extra**. Stato, data e importo sono in colonna su tutta la pagina.
- **In alto**, fissi: capsule degli stati (contano gli extra), Cliente, Ordina, **Nuovo lavoro extra**. Con un filtro sullo stato si vedono solo gli extra in quello stato e il totale diventa «Totale di quelli mostrati». La ricerca trova sia il preventivo sia gli extra e mostra il gruppo intero.
- **Selezione, tastiera, clic destro, barra in vetro e cestino** sono gli stessi di Preventivi (`QuoteListParts.swift`). Non c'è «Duplica»: sul server la copia di un extra diventa un preventivo normale.
- **Nuovo lavoro extra** (pulsante, menu File, ⇧⌘N come oggi): foglio con ricerca ed elenco dei preventivi; un clic, oppure ↑↓ e Invio, crea l'extra e lo apre. Dentro un preventivo ⇧⌘N crea subito un suo extra.
- Regole del server rispettate: codice `-E1`, `-E2`… senza riusare numeri, titolo «Lavori extra — …», stesso cliente, cantiere e IVA, note vuote, mai un extra di un extra.
- API: `/api/quotes`, `/api/quotes/[id]/extras`.

### 7.6 Clienti
Provata nel prototipo il 2026-12-22. Impianto di oggi (`ClientiClient.tsx`), non le tre colonne pensate all'inizio: Thomas vuole gli elenchi «come è sempre stato».
- **Elenco a tutta larghezza**: iniziali, nome, telefono ed email; in colonna l'ultimo preventivo con il suo stato, quanti sono, valore accettato. Sotto i 960 pt l'ultimo preventivo sparisce. I numeri dei tre riquadri di oggi stanno nel sottotitolo («20 preventivi collegati · 228.740 € accettati») e nelle capsule.
- **In alto**, fissi: Tutti · Con preventivi · Senza preventivi (nuovo rispetto a oggi), Ordina (gli stessi quattro ordini), **Nuovo cliente**. La ricerca guarda nome, contatti, P.IVA, indirizzo e preventivi; il telefono si trova anche scritto senza spazi.
- **Un clic apre la scheda** in un foglio, come oggi; ↑↓ e Invio fanno lo stesso, ⌫ elimina. Nella scheda: Chiama, Scrivi, Apri nella mappa, copia al passaggio del puntatore, note, preventivi collegati (un clic li apre).
- **Modifica** cambia il contenuto dello stesso foglio e salvando torna alla scheda: mai due fogli uno sopra l'altro. Dal clic destro si va diretti alla modifica.
- **Dall'editor**, «Scheda cliente» apre la scheda sopra il preventivo: chiudendola si è ancora lì.
- **Salva non è mai spento**: se manca il nome o l'email è sbagliata lo dice accanto al campo e ci porta il cursore. Un nome già usato è solo un avviso.
- **Elimina** è definitivo, come sul server (niente cestino): la conferma lo dice e conta i preventivi che restano senza cliente.
- Nel prototipo i preventivi si agganciano ai clienti per nome; nell'app vera per `clientId`. Chi ha solo la lettura non vede Nuovo, Modifica ed Elimina (`manageClients`): da fare con l'accesso.
- API: `/api/clients`, `/api/clients/[id]`.

### 7.7 Cantieri
Disposizione di oggi, non mappa a tutta finestra (scelta di Thomas: «come è sempre stato»). Fatta nel prototipo il 2026-12-22.

**Elenco**
- Quattro numeri senza card (da fatturare adesso, lavori in corso, fatturato con barra, cantieri in ritardo), poi **mappa di Apple** con i segnaposto colorati e la percentuale; accanto «Prossimi 7 giorni» (i primi 4, poi «Tutti») e i due consigli dell'IA più urgenti.
- Filtri Attivi · In attesa · Tutti · Archivio ed elenco a tutta larghezza. Un clic mostra il cantiere sulla mappa con il suo riquadro di vetro; doppio clic, Invio o la freccia lo aprono. Mentre si cerca restano solo i risultati.
- La rotella sopra la mappa scorre la pagina; per lo zoom ci sono + e −. Il marchio di Mappe resta sempre scoperto.
- Nessun «Nuovo cantiere»: nascono da soli con il preventivo inviato.

**Barra laterale**: la freccia accanto a «Cantieri» (⇧⌘5) fa scorrere l'elenco dei cantieri, come per i preventivi: Dashboard, ricerca, attivi con percentuale e barra, puntino arancio se c'è un SAL da fatturare, «In attesa» richiudibile.

**Pagina del cantiere**: titolo serif e stato, contatti, preventivi collegati, logistica (la stessa del Sopralluogo), quattro numeri, linguette in vetro basse. Si apre sempre su Avanzamento.
- **Avanzamento**: fasi da spuntare e da trascinare (le date si ricalcolano), nota, durata e peso; finite tutte, propone di concludere.
- **SAL e fatture**: raggiunto, fatturato, incassato, numero fattura; avviso se le percentuali non fanno 100.
- **Calendario**: mese con fasi ed eventi, analisi del ritardo, «E se sforassimo di…», grafico programma e reale.
- **Note e consigli**: diario (con le note del sopralluogo), consigli e meteo se ci sono lavori all'aperto.
- **Foto** e **Documenti**: pulsante o trascinamento dal Finder, foto grande con frecce, anteprima dei PDF.
- In attesa: niente fasi né numeri. In archivio: sola lettura, con Riapri ed Elimina (solo amministratore).
- «Tempi e costi» e «Concludi lavori» (conferma nativa, avvisa dei SAL non fatturati).

- Riuso: `SiteDetailView.swift`, `SiteSections.swift`, `SitePhotos.swift`, `SiteDocuments.swift`, `SiteModels.swift`.
- API: `/api/sites/*`.

### 7.8 Listino (tolto il 2026-12-22, vedi DF-031)
> Non c'è più: al suo posto «Dai preventivi passati» (⌘L) nell'editor. Quello che segue, e gli altri cenni al listino in questo documento, valgono solo come storia.

Impianto di oggi (sito ed Electron), non a tre colonne.
- **Barra**: filtri Attive · Fissate · Mai usate · Disattivate · Tutte con i numeri; tendina Categoria; «…» con Importa, Esporta, Apri e Chiudi tutte le categorie; «Nuova voce» in alto a destra.
- **Riordino automatico**: esito dell'ultima notte, Dettagli, voci da eliminare entro un mese (con «Fissa»), mesi di conservazione, «Riordina ora», spiegazione nella «i».
- **Chiedi all'IA**: una riga; risponde con la forchetta di prezzo, le voci del listino e quelle dei preventivi passati.
- **Catalogo**: categorie richiudibili con sigla, sottocategorie, righe con codice, descrizione, uso e prezzo. Clic o Invio aprono la voce; frecce, Esc e ⌫ da tastiera; tasto destro o «…» per fissare, disattivare, eliminare. Mentre si cerca restano solo i risultati; se non c'è nulla si può chiedere all'IA.
- **Fogli**: nuova voce e modifica (categoria proposta da sola, avviso se c'è già una voce simile), importazione con anteprima, resoconto del riordino.
- **Menu**: File › Nuova voce di listino; Strumenti › Riordina il listino ora, Ricerca IA nel listino.
- **Nel preventivo**: «Dal listino» (⌘L) e il segnalibro usano lo stesso catalogo.
- Nel prototipo importa ed esporta sono solo CSV: nell'app vera restano l'Excel e le API di oggi (`/api/price-list/*`).
- Riuso: `PriceListHome.swift`, `PriceListComponents.swift`, `PriceList.swift`.

### 7.9 Comunicazioni (fatto il 2026-12-22)
Impianto di oggi (sito ed Electron): si scrive nella pagina, le lettere salvate stanno nell'archivio.
- **Barra**: codice e stato («Salvata», «Modifiche non salvate»), Archivio con il numero, «Nuova» in alto a destra.
- **A sinistra**: destinatari (cliente, condòmini, amministratore, architetto, altro; per il cliente «Scegli dai clienti» copia nome, indirizzo ed email), oggetto, foglio bianco con la barra di formattazione che resta in vista scorrendo.
- **Formattazione** come oggi: stile, carattere, dimensione, grassetto, corsivo, sottolineato, barrato, colore, evidenziatore, allineamento, elenchi, citazione, linea, pulizia. Scrivendo «- », «1. », «# », «> » si forma da sola; Tab sposta di livello.
- **A destra, fermo**: luogo, data, firmatario, timbro con anteprima, Salva (⌘S), Anteprima, PDF.
- **Archivio**: apri, PDF, duplica, elimina. Con modifiche non salvate si chiede sempre prima.
- Uno scorrimento solo per le due colonne: con due, la sfumatura sotto la barra si spezzava.
- Il PDF del prototipo è una pagina di prova: nell'app vera resta quello del server, identico.

### 7.10 Statistiche (fatto il 2026-12-22)
- Periodo (30 giorni, 3, 6, 12 mesi, tutto), cinque cifre in riga, preventivi per mese (per stato), valore accettato al mese, distribuzione degli stati, migliori clienti (un clic apre la scheda), chi ne prepara di più. Il puntatore su un mese ne mostra i valori.
- Regole di calcolo del sito. I mesi passati del prototipo sono inventati.
- «Preventivi per mese» conta i mesi interi e lascia fuori gli archiviati: il suo totale può essere più basso di quello in alto.

### 7.11 Notifiche (campanella fatta il 2026-12-22, foto 21)
- **Campanella** → tendina di vetro con le regole di oggi: ultime 30, «N nuove», «Segna tutte lette», icona e colore per tipo, pallino se da leggere, × al passaggio per eliminare. Un clic segna come letta e apre preventivo, cantiere o pagina. Clic destro: Apri, Segna come letta, Elimina.
- Numero sulla campanella e sull'icona del Dock (99+ al massimo). Con «Visualizza come» si vedono quelle dell'altro.
- Da fare nell'app vera: notifiche di sistema (UserNotifications) come `LocalNotifier.swift` dell'iPhone, e l'interruttore «Avvisi sul Mac» collegato.

### 7.12 Cestino (fatto il 2026-12-22)
- Elenco di oggi: codice, titolo, cliente, data di eliminazione, giorni che restano (in rosso sotto gli 8), Ripristina, elimina. Selezione multipla, ricerca, «Svuota il cestino…», doppio clic per ripristinare e aprire.
- Il ripristinato torna come **bozza**, come fa il server.
- **Da decidere nell'app vera:** nel prototipo preventivo e lavori extra si ripristinano o eliminano insieme; il server oggi ne tratta uno alla volta e l'eliminazione definitiva lascia gli extra senza preventivo.

### 7.13 Impostazioni (⌘,) (fatte il 2026-12-22, foto 23)
- Finestra a sé (scena `Window`, non `Settings`: si ridimensiona e ha l'elenco a lato), mai come scheda accanto ai preventivi. Testi alla misura del Mac, 13 pt (`compactText`): con i corpi delle pagine erano «troppo grossi» (Thomas).
- **Personali**: Profilo (con Cambia password, stesse regole di oggi), Notifiche, Aspetto, Assistenza alla scrittura.
- **Azienda** (solo amministratore): Dati azienda, Preventivi (IVA, condizioni, note, modello e colori del PDF), Email, Numerazione, Team e assistente. Le modifiche restano in sospeso finché non si preme «Salva impostazioni», anche cambiando pagina. Assistente spento: sparisce da pannello, voci e Aiuto.
- **App**: Aiuto, Novità, Informazioni (versione, licenza dei caratteri, firma thoadd.).
- **Aiuto** (foto 24): oggi è in fondo alla barra laterale; Thomas lo vuole nella tendina dell'account o nelle Impostazioni, quindi sta in entrambe, e nel menu Aiuto (⇧⌘/). «Chiedi all'assistente» (`/api/ai/help`, nel prototipo risposte pronte) e «Scrivi all'amministratore» (`/api/support`), con la pagina da cui si è partiti. La guida `help-guide.ts` va riscritta per l'app nuova.
- **«Dal listino» mentre si scrive** una voce, come oggi: fino a 5 voci simili sotto il campo, clic oppure ↓ e Invio; riempie testo, unità e prezzo e passa alla quantità. «Non mostrare più» si annulla dalle Impostazioni.
- Salvati ma ancora senza effetto nel prototipo: suggerimenti di prezzo, correzione automatica, avvisi sul Mac, modello e colori del PDF.
- Lasciata fuori la cartella di esportazione: oggi si salva ma non la usa nessuno. Blocco con Touch ID: nell'app vera.

### 7.14 Profilo, Amministrazione, Novità
- Profilo nel menu dell'account: apre le Impostazioni su Profilo (§7.13).
- Amministrazione (fatta nel prototipo, foto 17–20), con l'impianto di oggi:
  - **Utenti**: elenco con filtri Tutti / Attivi / Disattivati, ruolo, ultimo accesso, interruttore, storico accessi, visualizza come, modifica, elimina. Nuovo utente e modifica in un foglio, con «Genera sicura» e la robustezza della password. Chi ha creato preventivi non si elimina: si propone di disattivarlo. **Oggi il server risponde con un errore senza spiegazione** (`quotes.user_id` senza `onDelete`): nell'app vera serve un controllo in `DELETE /api/users/[id]`.
  - **Visualizza come**: tutta l'app con il nome, il ruolo e il menu dell'altro; una capsula in basso, in ogni pagina, riporta al proprio account. Nel prototipo il ruolo nasconde solo l'Amministrazione: i limiti del Visualizzatore vanno applicati pagina per pagina nell'app vera.
  - **Sessioni attive**: come oggi; a finestra stretta IP e scadenza passano nel suggerimento al passaggio del puntatore.
  - **Audit log**: `Table` nativa, colonne ordinabili, filtri per azione e utente, dettaglio in un pannello a destra che segue le frecce, CSV con le colonne di oggi. Al posto dell'ID in tabella c'è «Riguarda» (codice del preventivo, cantiere, persona): il server oggi dà solo l'ID, il codice va aggiunto alla risposta. L'ID è nel dettaglio.
  - **Invia notifica**: come oggi; la pagina da aprire si sceglie da un menu invece di scrivere l'indirizzo, e il pulsante dice a quante persone arriva. La notifica entra davvero in alto a destra.
- **Novità**: pagina delle Impostazioni, e all'avvio un foglio con le novità della versione (`WhatsNew.swift`), solo per i rilasci `important`.

### 7.15 Sopralluogo
- Resta **solo su iPhone** (decisione). Sul Mac si vedono le annotazioni, le foto e la logistica nella pagina del preventivo/cantiere.

## 8. Cose da Mac (oltre a quello che fa il sito)

| Cosa | Come | Stato |
|---|---|---|
| Barra dei menu completa | `CommandMenu` / `CommandGroup`, stesse voci e scorciatoie dell'app di oggi (`electron/menu.ts`) | deciso |
| Più finestre | un preventivo in una finestra a sé (`WindowGroup(for: Quote.ID.self)`), per confrontarne due | proposta |
| Tasto destro ovunque | `.contextMenu` con anteprima | deciso |
| Conferme native | `.confirmationDialog` / `.alert(item:)` (macOS 27) | deciso |
| Quick Look | spazio su un PDF, un documento, una foto | proposta |
| Trascina dal Finder | PDF/Word/Excel sul pulsante Importa → preventivo con l'IA; file sui Documenti del cantiere | proposta |
| Stampa | ⌘P stampa il PDF del preventivo | proposta |
| Touch ID | blocco app | proposta |
| Spotlight e Comandi rapidi | preventivi e clienti cercabili da Spotlight; «Nuovo preventivo per…» (App Intents) | proposta |
| Icona nella barra dei menu | numero di notifiche e accesso rapido agli ultimi preventivi | proposta |
| Widget sulla scrivania | gli stessi dell'iPhone (`DieffeWidgets`) sul desktop del Mac | proposta, dopo la 5.0 |
| Handoff | apri sul Mac il preventivo che hai sull'iPhone | proposta, dopo la 5.0 |
| Aggiornamenti automatici | da GitHub Releases come oggi | da decidere (DF-030) |

## 9. Architettura tecnica

- **SwiftUI** per tutto; **AppKit** solo dove SwiftUI non basta (editor di testo ricco, eventuale `NSRefreshController`), dentro `NSViewRepresentable`.
- **Swift 6**, concorrenza stretta per il codice nuovo; `@Observable` per i modelli; `async/await` per la rete.
- **Cartelle:**
  ```
  apple/
    DieffeKit/          ← pacchetto Swift condiviso iPhone + Mac (modelli, APIClient, SessionStore, Format, RichText, LetterDoc…)
  mac/
    project.yml         ← XcodeGen, come ios/project.yml
    Dieffe/             ← l'app Mac (App, Design, Screens, Components, Commands)
    DieffePrototype/    ← il prototipo con dati finti (DF-023), poi si cancella
  ios/                  ← l'app iPhone, che passa a usare DieffeKit (DF-024)
  ```
- **Codice condiviso con l'iPhone:** i ~2.300 righe di `ios/Dieffe/Data/` (modelli e chiamate) non dipendono da UIKit: diventano il pacchetto **DieffeKit**, usato da entrambe le app. Così una correzione vale per tutti e due. L'iPhone va ricompilato e provato in quella tappa (rischio medio, ma una volta sola).
- **Design system Mac** in `mac/Dieffe/Design/`: `Motion.swift` (molle), `Theme.swift` (colori, spazi, raggi), `DieffeFont` (dall'iPhone), componenti (`QuoteCard`, `StatusBadge`, `KPIView`, `GlassActionBar`, `Toast`, `EmptyState`, `OrbView`).
- **Server:** solo piccole aggiunte compatibili (DF-024 §3). Stesse API `/api/app/*`, `/api/quotes`, `/api/clients`, `/api/price-list`, `/api/sites` ecc. La nuova app si presenta con lo User-Agent `DieffeMac/x.y` (per le statistiche delle sessioni).
- **Versione:** la stessa di `src/lib/version.ts` (script come quello dell'iPhone). Uscita prevista: **5.0.0**, `important: true`.
- **Dati veri (2026-12-22):** `mac/DieffePrototype/Data/Server/`; DieffeKit rimandato (DF-024 §2).
- **Aggiornamenti:** Sparkle, canale separato da Electron (DF-024 §5).
- **Senza rete:** schermata nativa «Sei offline» come sull'iPhone; le modifiche dell'editor restano in coda e ripartono.
- **Firma e distribuzione:** da decidere in DF-030. Per installarla su più Mac senza avvisi di Gatekeeper serve l'**Apple Developer Program** (99 €/anno, firma «Developer ID» + notarizzazione). Il flusso dell'app Electron è già pronto a notarizzare se ci sono le credenziali: da controllare. Senza, l'app si apre col tasto destro › Apri la prima volta.

## 10. Le tappe (tutte sul ramo `dev`, uscita unica alla fine)

| Tappa | Cosa | Taglia | Modello · effort | Dipende da |
|---|---|---|---|---|
| **DF-023** | Progetto (questo documento) + **prototipo vero** con dati finti: finestra, barra laterale, Home, Preventivi, Editor, tendine, barra d'azione, animazioni | L | Opus 5.5 · high | — |
| DF-024 | Fondamenta: pacchetto **DieffeKit** (iPhone compreso), progetto Mac, accesso, Touch ID, finestra e barra laterale vere, menu, offline | L | Opus 5.5 · xhigh | DF-023 |
| DF-025 | Home, Preventivi, Lavori extra, Clienti, ricerca ⌘K, notifiche | L | Opus 5.5 · high | DF-024 |
| DF-026 | **Editor del preventivo** completo (totali, IVA, blocco, PDF, email, link, firma, IA, annulla) | L | Opus 5.5 · xhigh (soldi) | DF-025 |
| DF-027 | Cantieri: mappa, pagina, fasi, SAL, calendario, diario, documenti, foto | L | Opus 5.5 · xhigh (SAL) | DF-024 |
| DF-028 | Listino, Comunicazioni, Statistiche, Cestino | L | Opus 5.5 · high | DF-024 |
| DF-029 | Impostazioni, Profilo, Amministrazione, Novità | M | Opus 5.5 · high | DF-024 |
| DF-030 | Cose da Mac (finestre, Spotlight, Quick Look, stampa, trascina), firma e aggiornamenti, ritiro di Electron, **uscita 5.0.0** | L | Opus 5.5 · xhigh | tutte |

DF-027, DF-028 e DF-029 si possono fare **in parallelo** dopo DF-024 (cartelle diverse). Ogni tappa finisce con un commit su `dev`, la PR `dev → main` resta in bozza fino a DF-030.

## 11. Rischi

| Rischio | Come lo evitiamo |
|---|---|
| Un'app «bella ma lenta» (vetro ovunque) | vetro solo sullo strato di comando, `GlassEffectContainer`, misure con Instruments in ogni tappa |
| Effetto «app Mac basica» | personalità da font, colori, schede, cifre animate, sfera IA; prototipo approvato prima di costruire |
| Rompere l'iPhone con DieffeKit | una sola tappa (DF-024), build e prova completa sul simulatore e sull'iPhone vero prima di continuare |
| Calcoli dei soldi diversi dal sito | i totali li calcola il server come oggi; l'editor mostra quelli restituiti; prove su ramo Neon con preventivi di prova |
| Lavoro lungo senza uscite | il ramo `dev` resta allineato a `main` (merge di `main` in `dev` a ogni tappa); Electron resta online fino alla 5.0 |
| Funzioni del sito non ancora native | elenco completo delle pagine qui sopra (§7): la 5.0 esce solo quando sono tutte native |
| macOS 27 cambia | si usa l'SDK 27.3; con Xcode nuovi si rilegge la guida «What's New» prima di toccare il codice |

## 12. Proposte di Claude da approvare (dopo il prototipo)

1. **Preventivo in una finestra a sé** per confrontarne due (⌥ doppio clic).
2. **Annulla/Ripeti veri** nell'editor.
3. **Touch ID** per sbloccare l'app.
4. **Spotlight**: cercare un preventivo o un cliente dalla lente di macOS.
5. **Trascina un PDF del fornitore** sull'icona dell'app → nuovo preventivo con l'IA.
6. **Icona nella barra dei menu** con notifiche e ultimi preventivi.
7. Dopo la 5.0: **widget** sulla scrivania e **Handoff** dall'iPhone.
