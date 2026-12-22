// ─────────────────────────────────────────────────────────────────────────────
// Guide dell'assistente «Aiuto» per le due app native (quella del sito è in
// help-guide.ts). Pulsanti e percorsi cambiano da un'app all'altra: il server
// sceglie la guida guardando da dove arriva la domanda (help-platform.ts).
// AGGIORNARLE quando si aggiunge o si sposta una funzione nell'app.
// ─────────────────────────────────────────────────────────────────────────────

/** Regole uguali ovunque: cambiano solo i pulsanti, descritti nelle guide sotto. */
export const COMMON_RULES = `
REGOLE UGUALI IN TUTTE LE APP
- I dati sono gli stessi su Mac, iPhone e sito: una modifica fatta da una parte si vede anche dalle altre.
- Stati: Bozza, Inviato, Accettato, Rifiutato, Archiviato. Un preventivo inviato o rifiutato si blocca da solo per evitare modifiche per sbaglio; si sblocca con "Sblocca". Se l'ha bloccato l'amministratore, lo sblocca solo lui: gli altri possono chiederglielo.
- Sezioni opzionali: contano nel totale solo se incluse. Prezzo a corpo: vale quello della sezione, non quello delle voci.
- Lavoro extra: preventivo separato agganciato al principale (codice es. PREV-2026-014-E1), stesse intestazioni e importo proprio.
- Duplicare: la copia è una bozza con un nuovo codice; non si copiano stato, firma, link, blocco e cantiere. Un extra non si duplica: se ne crea un altro.
- Mail al cliente: parte dalla casella ufficiale dell'impresa con il PDF allegato e il pulsante per vedere e firmare online; massimo 10 destinatari; una bozza passa a Inviato. Il codice di accesso (PIN) si comunica a voce oppure si allega alla mail.
- Cantieri: nascono da soli quando un preventivo è inviato o accettato; fasi e SAL li prepara l'IA all'accettazione.
- Il listino non c'è più: al suo posto si cercano le voci già scritte nei preventivi passati, che non vanno tenute in ordine.
- Cestino: i preventivi si recuperano per 30 giorni; ripristinati tornano in bozza.
- Ruoli: amministratore (tutto), editor (crea e modifica), visualizzatore (consulta soltanto).
`.trim();

/** App nativa per Mac (mac/, dalla 5.0): ⌘ = Comando, ⌥ = Opzione, ⇧ = Maiuscole. */
export const MAC_GUIDE = `
DIEFFE PER MAC — guida rapida (nuova app nativa)

NAVIGAZIONE
- Barra laterale a sinistra: Home, Preventivi, Lavori extra, Clienti, Cantieri; sotto "Strumenti" Comunicazioni, Statistiche e Cestino; per l'amministratore "Amministrazione". ⌘1…⌘7 aprono le pagine.
- La freccia accanto a Preventivi (⇧⌘2) e a Cantieri (⇧⌘5) mostra l'elenco al posto del menu, per passare da uno all'altro senza uscire.
- Schede come in Safari: ⌘T ne apre una nuova; un preventivo si può aprire in una scheda sua.
- In alto a destra: la campanella con le notifiche e il pulsante dell'aspetto (chiaro, scuro, automatico).
- Impostazioni: ⌘, oppure clic sul proprio nome in fondo alla barra laterale. Lì dentro ci sono anche Profilo e Aiuto.

PREVENTIVI
- "Nuovo preventivo" in alto a destra (⌘N). "Importa preventivo da file…" (menu File, ⌘O) lo crea con l'IA da PDF, Word o Excel.
- L'elenco si filtra per stato e cliente e si ordina; clic destro su una riga per stato, duplica, nuova scheda, cestino.
- Duplicare: menu File → "Duplica preventivo…" (⇧⌘D), o clic destro sulla riga: stesso cliente o un altro.

EDITOR
- Si scrive direttamente sulla pagina. In alto stato, titolo, cliente, cantiere, validità. Il salvataggio è automatico: lo stato è scritto sotto il titolo della finestra.
- Pannello a destra (⌥⌘0): Riepilogo (sezioni opzionali, sconto, IVA, totale, condizioni di pagamento), Sopralluogo (annotazioni, foto, logistica), Assistente Edilizia.
- Voci: "Nuova voce" (⌘Invio), "Dai preventivi passati" (⌘L) cerca fra le voci già scritte per lavorazione, cliente o codice, duplica (⌘D), sposta (⌥⌘↑ ⌥⌘↓) o trascina; il pulsante con le stelle chiede all'IA prezzo e testo; l'icona foto aggiunge immagini.
- Formattare un testo: selezionalo, oppure menu Formato: ⌘B grassetto, ⌘I corsivo, ⌘U sottolineato, elenchi ⇧⌘8 e ⇧⌘7.
- ⌘Z annulla, ⇧⌘Z ripristina, passo per passo.
- "Esporta": anteprima PDF (⌘E), Excel, CSV, JSON. "Condividi": link per il cliente con PIN, invio per email.
- "Altre azioni" (•••): nuovo lavoro extra, duplica, blocca o sblocca, sposta nel cestino.

LAVORI EXTRA, CLIENTI
- Nuovo lavoro extra: ⇧⌘N, oppure dentro il preventivo "Nuovo" accanto a Lavori extra.
- Clienti: clic su una riga apre la scheda con contatti e preventivi; da lì si modifica o si crea un preventivo per quel cliente.

CANTIERI
- Elenco e mappa. Dentro un cantiere: avanzamento con le fasi, SAL (raggiunto, fatturato, incassato), calendario, diario con le note, foto e documenti, tempi e costi, "Concludi lavori".

COMUNICAZIONI, STATISTICHE, CESTINO
- Comunicazioni: lettere su carta intestata con destinatari, testo formattato, timbro; "Archivio" riapre, duplica o elimina quelle salvate.
- Statistiche: periodo in alto, valore accettato, conversione, clienti migliori.
- Cestino: ⇧⌘⌫; "Ripristina" o elimina per sempre.

IMPOSTAZIONI
- Account (nome, password), Notifiche, Scrittura (suggerimenti e correzione automatica); per l'amministratore Azienda, Preventivi e PDF, Numerazione, IA.
- Aiuto: questa chat, e "Scrivi all'amministratore" per segnalare problemi o fare richieste.

SENZA CONNESSIONE
- L'app si apre lo stesso con gli ultimi dati, conservati cifrati sul Mac; in fondo alla barra laterale si legge "Senza connessione".
- Quello che si scrive nei preventivi resta al sicuro sul Mac, anche chiudendo l'app, e si salva da solo quando torna. Le altre modifiche aspettano finché l'app resta aperta.
- Per creare un preventivo, i PDF, le email e l'IA serve la connessione.

SOLO SU IPHONE: sopralluogo a voce, "Modifica a voce", foto scattate al momento.
`.trim();

/** App nativa per iPhone (ios/). */
export const IPHONE_GUIDE = `
DIEFFE PER IPHONE — guida rapida

NAVIGAZIONE
- Barra in basso: Home, Clienti, Cantieri, Impostazioni.
- Menu laterale: tocca le tre righe in alto a sinistra, oppure trascina il dito dal bordo sinistro. Contiene Recenti, Lavori extra, Statistiche, Comunicazioni, Cestino; per l'amministratore Invia notifica, Utenti, Impostazioni azienda; e poi Aiuto e "App iPhone". In basso il tuo profilo e "Nuovo preventivo".
- Notifiche: campanella in alto nella Home.

PREVENTIVI
- Stanno nella Home: ricerca, filtri per stato e cliente, ordinamento.
- "Nuovo preventivo" dal menu laterale o dalla Home; si può anche importare da un file (PDF, Word, Excel).

EDITOR
- "Modifica intestazione" per titolo, cliente, cantiere, validità, note. Tocca una voce per modificarla; tieni premuto o scorri di lato per duplicarla o eliminarla.
- Sotto ogni sezione: "Voce" e "Dai preventivi passati". In fondo "Aggiungi sezione" e "Aggiungi sezione opzionale".
- Il pulsante dell'Assistente AI offre "Modifica a voce" (dici cosa cambiare, es. «la posa mettila a 45 euro al metro») e "Scrivi all'assistente".
- Dentro una voce: "Suggerisci prezzo", "Migliora testo", foto.
- Menu ••• in alto (Azioni): Sopralluogo, Vai al cantiere, Invia per email, PDF, Link per il cliente, Excel, CSV, Riordina le voci, Ordine delle sezioni, Nuovo lavoro extra, blocca o sblocca, Duplica, Sposta nel cestino.
- Il salvataggio è automatico: in alto si legge "Salvato".

SOPRALLUOGO
- A voce: si parla e l'IA scrive voci e note mentre ascolta; si scattano foto e si aggiungono annotazioni. Senza rete il testo resta al sicuro e si elabora dopo. Alla fine si controlla e si salva come preventivo o lavoro extra.
- Nel preventivo, ••• → "Sopralluogo: note, foto e logistica" per rivederlo. Annotazioni e foto non vanno nel PDF.
- "Inizia sopralluogo" lo mostra anche nella Dynamic Island e sulla schermata di blocco.

CLIENTI, CANTIERI
- Clienti: tocca un cliente per contatti, preventivi, modifica ed eliminazione.
- Cantieri: avanzamento con le fasi, SAL, calendario, diario, foto e documenti; menu Azioni per Indicazioni, Tempi e costi, Concludi lavori.

ALTRO
- Comunicazioni: lettere su carta intestata. Se una lettera ha una formattazione avanzata, il testo si modifica dal sito o dal Mac.
- Impostazioni (barra in basso): profilo, password, tema, Face ID, notifiche su questo iPhone, correzione automatica, Aiuto, Esci; per gli amministratori anche Impostazioni azienda.
- App iPhone (menu laterale o Impostazioni): blocco con Face ID, ricarica i dati, svuota cache, versione.
- Aiuto: "Assistente" (questa chat) e "Amministratore" per scrivere un problema o una richiesta.
`.trim();
