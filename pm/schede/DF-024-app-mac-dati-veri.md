# DF-024 · App Mac nativa: accesso e dati veri

| | |
|---|---|
| **Stato** | 🔧 In corso (dal 2026-12-22): installata sul Mac di Thomas con i dati veri, da usare |
| **Tipo** | ⚙️ Tecnico |
| **Priorità** | P1 |
| **Taglia · Rischio** | XL · alto (scrive su preventivi, SAL, utenti) |
| **Piattaforme** | app Mac nuova · piccole aggiunte al server |
| **Dipende da / sblocca** | DF-023 / DF-030 |
| **Origine** | I-003 |
| **Branch · versione** | `claude/df-023-prototipo` → `dev` · nessuna uscita |

## 1. L'idea, con le parole dell'utente
> Hai fatto la pagina di login? E inoltre, la logica per le richieste di Aiuto dall'app Mac corrispondono? Se io farò domande all'IA l'IA saprà come funzionerà la nuova app Mac? E saprà allo stesso modo quella dell'iPhone? Inoltre come funziona la logica di auto aggiornamento dell'app al rilascio di una versione da ora in avanti? Trova la soluzione più efficace. Comunque cominciamo a collegare i dati veri. Tutto insieme, nella maniera corretta e senza rompere nulla!!!

## 2. Cosa è cambiato rispetto al progetto
Thomas ha chiesto tutto insieme: questa scheda collega **tutte** le pagine (anche la parte «dati» di DF-025 → DF-029), nel progetto `mac/DieffePrototype`. Il pacchetto condiviso con l'iPhone (DieffeKit) **non** è stato fatto: l'app iPhone non è stata toccata. Resta una proposta, da decidere più avanti.

## 3. Com'è fatta
- **App installata (Release)**: solo dati veri, in scrittura, collegata al server online (decisione di Thomas del 2026-12-22). **Versioni di prova (Debug)**: tre origini scelte all'accesso: *Copia di prova* (`localhost:3847`, si modifica tutto), *Dati veri* (produzione, **sola lettura**: ogni scrittura si ferma dentro l'app, `Server.respond`), *Dimostrazione* (dati inventati).
- **Accesso**: email e password, password nuova obbligatoria, attesa e «server non risponde». La sessione sta nel Portachiavi, una per origine.
- **Blocco con Touch ID** (o password del Mac), all'apertura e dopo 5 minuti: spento in partenza, si accende in Impostazioni › Profilo. Copre tutte le finestre, barra compresa.
- **Scrivere**: la modifica si vede subito, poi parte, una alla volta e in ordine. Se il server la rifiuta un avviso lo dice e si rilegge tutto. L'editor manda solo le differenze (`QuoteSync`); senza rete tiene tutto e riprova da solo; chiudendo l'app si aspetta il salvataggio.
- **Aggiornarsi**: tornando sull'app, con Vista › Aggiorna i dati (⌘R); notifiche ogni 2 minuti.
- **Documenti**: PDF, Excel, CSV, JSON, lettere ed email li fa il server di sempre: nessun modello toccato.
- **Aiuto**: segnalazioni alla stessa `/api/support` di sito e iPhone. L'IA riceve la guida della piattaforma da cui si scrive (`help-platform.ts`, `help-guide-native.ts`): Mac nuovo, iPhone, oppure sito ed Electron.
- **Firma locale**: come per l'iPhone, il Team ID sta in `mac/Config/Signing.xcconfig`, fuori dal repository.

### Aggiunte al server (compatibili con sito, iPhone ed Electron)
- Nuove, solo per amministratori: `GET /api/admin/sessions`, `GET /api/admin/audit-log`.
- `/api/ai/help`: guida per piattaforma. `/api/quotes/trash`: dice anche se è un extra e di quale preventivo.
- `upsertItem` salva anche la sezione: una voce spostata non resta in quella vecchia.
- `generateQuoteCode` salta i numeri già usati.

**Online dalla 4.17.0 (22/12)**: Sessioni attive, Audit log e guida dell'IA per la nuova app Mac hanno il server che serve.

### Senza connessione (2026-12-22)
- Una copia cifrata dei dati (elenchi, tutti i preventivi, cantieri) sta sul Mac: chiave nel Portachiavi, si cancella uscendo dall'account; niente si conserva con «Visualizza come».
- L'app si apre lo stesso e lo dice in fondo alla barra laterale. I preventivi si salvano sul Mac anche chiudendo l'app; le altre modifiche aspettano in coda finché l'app è aperta. Al ritorno parte tutto da solo.
- Servono per forza il server: creare un preventivo, PDF, email, IA.
- Due persone sullo stesso preventivo: chi torna in linea manda solo ciò che ha cambiato; sullo stesso campo vince l'ultimo che salva.

### Con il server online di oggi (4.16.1)
- Una voce spostata in un'altra sezione lì resterebbe in quella vecchia: l'app se ne accorge e la rimette al posto giusto (`QuoteSync.checkSections`). Se ha foto non si può ancora spostare, e lo dice.

## 4. Analisi del database
Nessuna colonna, tabella o migrazione. Produzione: solo letture.
**Ramo Neon di prova: `prova-app-mac-swift` (`br-billowing-bonus-al52ijjq`)**, copia della produzione del 2026-12-22. Si elimina solo quando lo chiede Thomas. Contiene due utenti inventati (`prova-admin`, `prova-editor`, @esempio.it) e le loro sessioni, che scadono da sole.

## 5. Aggiornamenti dell'app (deciso il 2026-12-22, da fare in DF-030)
- App nuova ed Electron **convivono**: nome, identificativo e canale di aggiornamento separati.
- **Sparkle**: controlla da sola, scarica in sottofondo un pacchetto firmato dalle GitHub Releases, si aggiorna alla chiusura; anche «Controlla aggiornamenti…» a mano.
- Attenzione: Electron legge `releases/latest`. Le uscite della nuova app **non devono** diventare «latest», o l'app vecchia non troverebbe più il suo file.
- Servono: una chiave di firma degli aggiornamenti, la libreria Sparkle (chiedere prima di scaricarla) e, consigliato, l'Apple Developer Program.

## 6. Prove (2026-12-22, solo sulla copia, con preventivi creati apposta e poi eliminati)
- [x] I preventivi si leggono tutti; aprirli non cambia niente; i totali coincidono con l'elenco.
- [x] Editor, riletto dal server e confrontato dopo ogni gruppo di modifiche: creazione, voci, sezioni, spostamenti, eliminazioni, annulla/ripristina, stati, blocchi, link, sopralluogo, 4 esportazioni.
- [x] Clienti, importazione, cantiere (fasi, SAL, calendario, note), listino, lettere e PDF, utenti, azienda, cestino.
- [x] Server spento mentre si scrive: niente perso, si salva da solo quando torna.
- [x] «Dati veri»: la scrittura si ferma prima di partire.
- [x] Accesso (funzione), password sbagliata, password nuova, uscita, «Visualizza come» e ritorno. Touch ID: provato da Thomas.
- [x] Server: `tsc` pulito, 30 test su 30.

- [x] Senza connessione: caduta mentre si scrive, coda, chiusura forzata, riapertura senza server, ritorno. Prova di scrittura completa ripetuta con il comportamento del server online.
- [x] Versione installata: si avvia, firma valida, raggiunge il server vero. La pagina di accesso la vede Thomas.

Trovati e corretti: una rilettura già in corso poteva coprire una modifica appena fatta; ribloccare un preventivo chiudeva l'app; il blocco restava sotto la pagina; le ultime parole scritte si perdevano mandando subito il preventivo nel cestino.

**Non provati**: scrivere la password nel campo (la inserisce una persona); IA, invio di foto, documenti ed email (la copia non ha le chiavi, apposta); due persone sullo stesso preventivo; lettura dei dati di produzione dall'app.

## 7. Limiti noti
- Una voce eliminata e poi ripresa con Annulla perde le sue foto.
- Eliminare un utente che ha creato preventivi: il server risponde con un errore poco chiaro.

## 8. Registro
| Data | Cosa |
|---|---|
| 2026-12-22 | Presa in carico, costruita e provata sulla copia |
| 2026-12-22 | Senza connessione; «Dieffe» 5.0.0 installata solo sul Mac di Thomas, dati veri in scrittura |
| 2026-12-22 | Ritocchi chiesti da Thomas: IA sulle voci, avviso IVA nelle note, correzione automatica, prezzo suggerito mentre si scrive, dettagli della firma con «Annulla accettazione», vista come altro utente, scorrimento dei preventivi lunghi (da circa 40 a 8 ms per passo), copyright. iPhone: Impostazioni nella barra in basso, online con la 4.17.1 |
