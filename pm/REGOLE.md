# Regole di lavoro — Dieffe Preventivi

> Valgono per **ogni** sessione di Claude che tocca il progetto. Le richiama ogni prompt delle schede.
> Il funzionamento del project management (idee, schede, stati) è in `pm/README.md`.

## 0. Sicurezza (non si discute)

1. **NON MODIFICARE I PREVENTIVI REALI.** Il DB di produzione (Neon `fragrant-pond-91347468`) è **solo lettura** (SELECT, EXPLAIN). Ogni prova che scrive si fa su un **ramo Neon di prova**, e anche lì solo su preventivi di prova creati apposta.
2. I rami Neon di prova si eliminano **solo quando l'utente lo chiede**. Annotali nella scheda.
3. **Si pubblica solo dopo un «Sì, pubblica» esplicito dell'utente**, dato nella sessione. Un push su `main` è una pubblicazione: Vercel mette online il sito.
4. Claude non inserisce mai password. Le pagine dopo l'accesso, se servono, le guarda l'utente.
5. Nessun lavoro su una scheda `🔧 In corso` in un'altra sessione senza chiedere all'utente.
6. Se l'utente dice di togliere una modifica, si toglie tutta (codice, push, deploy) e non la si ripropone finché non la richiede.

## 1. Come si lavora una scheda

1. Leggi `pm/BACKLOG.md`, la scheda indicata nel prompt e questo file. **Non** leggere l'archivio, salvo che la scheda lo citi.
2. Segna la scheda `🔧 In corso` (in BACKLOG e nella scheda), con branch e data.
3. Fai l'**analisi del database** del §2 prima di progettare, e scrivila nella scheda.
4. Studia i file indicati in «Dove». Se restano scelte di prodotto o di design aperte, **proponile all'utente prima di scrivere codice**: domande a scelta, una proposta consigliata.
5. Implementa sulle piattaforme indicate nella scheda (di solito sito, app Mac e iPhone).
6. Esegui i test del §3 e i **criteri di accettazione** della scheda. Scrivi l'esito nella scheda, compreso ciò che non hai potuto provare.
7. Porta la scheda a `🧪 Da pubblicare` e chiedi all'utente se pubblicare.
8. Dopo il «Sì, pubblica», segui il §4. Porta la scheda a `🚀 Online`, poi a `✅ Chiusa` quando l'utente o le prove sul campo la confermano.

## 3. Definizione di «fatto»: test obbligatori
Nessuna voce è chiusa senza questi controlli, con l'esito scritto nella voce.

**Funzionali**
- [ ] Il caso principale funziona dall'inizio alla fine con dati reali o di seed.
- [ ] Casi limite: dati vuoti, valori molto lunghi, permessi diversi (admin / utente normale), utente offline o rete lenta.
- [ ] Nessuna regressione nelle schermate vicine: dashboard, editor preventivo, cantieri, PDF.
- [ ] `pnpm lint` e build (`next build`) senza errori; per iPhone, build Xcode senza errori.

**Grafici**
- [ ] Screenshot **prima / dopo** nel browser integrato, a larghezza desktop (≥1280px), tablet (768px) e telefono (375px).
- [ ] Tema chiaro e scuro.
- [ ] App desktop (Electron): stessa schermata controllata.
- [ ] iPhone nel Simulatore: screenshot della schermata, scorrimento, tab bar, tastiera aperta.
- [ ] Niente testi tagliati, sovrapposti, scorrimenti bloccati o scorrimento orizzontale indesiderato.

**Efficienza**
- [ ] La pagina non diventa più lenta: niente richieste in più inutili, niente ricaricamenti in loop (controllare la scheda Rete e la console).
- [ ] Le funzioni IA hanno un limite di frequenza (debounce) e non partono a ogni tasto.

**Database (dopo l'implementazione)**
- [ ] Rifare le misure del §2 e confrontarle con quelle "prima": tempi delle query, numero di query per pagina, dimensione delle tabelle.
- [ ] Nessuna nuova query lenta e nessuna scansione completa su tabelle grandi dove serve un indice.
- [ ] Le migrazioni Drizzle sono reversibili o hanno un piano di rientro, e non perdono dati esistenti.

**Rilascio**
- [ ] Versione aggiornata e voce nel changelog. `important: true` solo per i rilasci grandi (vedi memoria "Novità solo se importanti").

## 2. Analisi del database prima di progettare
Prima di progettare una funzionalità si misura sui dati reali quanto pesa sul DB e come renderla più efficiente. L'esito va nel campo **"Analisi DB"** della voce e viene mostrato all'utente insieme alla proposta.

**Strumenti:** connettore Neon (statistiche e query in sola lettura), `pnpm db:studio`, schema in `src/lib/db/schema.ts`.
**Sicurezza:** sul DB di produzione si fanno solo letture (SELECT, EXPLAIN). Le prove di scrittura o migrazione si fanno su un **branch Neon** separato, mai sulla produzione.

**1. Statistiche di partenza**
- Tabelle coinvolte: numero di righe, dimensione (dati e indici), crescita stimata (righe al mese).
- Indici esistenti sulle tabelle coinvolte e quanto vengono usati; indici mai usati o duplicati.
- Query lente esistenti che toccano quelle tabelle.

**2. Impatto della nuova funzionalità**
- Quali query nuove o modificate servono, per quale schermata, e quante volte vengono eseguite (per apertura pagina, per utente, al giorno).
- `EXPLAIN ANALYZE` delle query previste sui dati reali: tempo, righe lette, uso degli indici.
- Nuove colonne o tabelle: spazio stimato e crescita (es. allegati, audio, log IA).
- Rischi: query N+1, conteggi pesanti in dashboard, blocchi in scrittura, file pesanti salvati nel DB invece che nello storage.

**3. Ottimizzazioni proposte**
- Indici da aggiungere o rimuovere, query da unire, dati da precalcolare o tenere in cache, paginazione, colonne da non caricare.
- Pulizia di dati inutili o vecchi collegati alla funzionalità.

**4. Risultato da scrivere nella voce**
```
Analisi DB (data):
- Tabelle: <nome> <righe> / <dimensione>
- Query previste: <n> per <schermata>, tempo stimato <ms>
- Impatto: basso / medio / alto, perché
- Ottimizzazioni: <elenco>
- Dopo il rilascio: <misure di confronto>
```

## 4. Pubblicazione (dopo «Sì, pubblica»)

1. Versione: `src/lib/version.ts`, `package.json`, `ios/project.yml` (`MARKETING_VERSION`) tutti uguali. Patch per ritocchi, minor per funzioni nuove.
2. Voce in testa a `src/lib/changelog.ts`. `important: true` **solo per i rilasci grandi**: fa comparire la schermata Novità su sito, Mac e iPhone.
3. Commit che finisce con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
4. `git push origin HEAD:main`, poi controlla che il deploy Vercel sia `READY` e che il sito mostri la versione nuova.
5. Allinea la copia principale: `cd /Users/thomasaddamo/Developer/dieffe-preventivi && git fetch && git merge --ff-only origin/main`.
6. iPhone: `zsh ~/Library/Application\ Support/DieffeiOS/agent.sh` (se un iPhone non è raggiungibile, il servizio riprova da solo).
7. Aggiorna scheda, `pm/BACKLOG.md` e `pm/RILASCI.md`.
8. Se una migrazione tocca il DB: applicata in produzione solo con la pubblicazione, con piano di rientro scritto nella scheda.
