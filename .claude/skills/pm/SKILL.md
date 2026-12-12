---
name: pm
description: Project management di Dieffe Preventivi. Usala quando Thomas propone un'idea o una modifica futura al progetto («ho un'idea», «vorrei che», «sarebbe bello se», «in futuro»), quando chiede cosa fare adesso, lo stato dei lavori, il prompt di una scheda, o scrive /pm. Trasforma un'idea grezza in una scheda pronta con domande, proposte di miglioramento, analisi del codice e del DB, e un prompt da incollare con modello ed effort consigliati. Non scrive codice dell'app.
---

# /pm — project management di Dieffe Preventivi

Tutto il sistema è descritto in `pm/README.md`. Leggilo prima di qualsiasi comando, insieme a `pm/BACKLOG.md`. Se nel tuo worktree mancano, prendi le versioni su `origin/main`.

Questa skill **non scrive codice dell'app** e **non pubblica**. Scrive solo nei file di `pm/`. Lavora sul database **solo in lettura** (SELECT, EXPLAIN sulla produzione, Neon `fragrant-pond-91347468`).

Comando ricevuto: guarda la prima parola dopo `/pm` (o capisci dalla frase di Thomas quale comando intende). Senza comando riconoscibile e con un'idea nel messaggio → `idea`.

---

## idea <testo>  (e: idee <più righe>)

Obiettivo: dall'idea grezza a una scheda `📝 Pronta`, con Thomas che decide e Claude che propone.

1. **Registra subito** l'idea in `pm/IDEE.md` con il numero `I-###` libero (in fondo a `pm/BACKLOG.md`; poi aggiornalo), la data e **le parole esatte** di Thomas. Stato `💡 da analizzare`. Con più idee: registrale tutte, poi proponi l'ordine in cui analizzarle e parti dalla prima.
2. **Capisci il contesto**, senza leggere l'archivio se non serve:
   - `pm/DECISIONI.md`: l'idea contraddice una decisione? C'è già qualcosa di simile in backlog o nell'archivio (cerca con grep)?
   - il codice coinvolto: usa un subagente Explore per le ricerche ampie; leggi tu solo i file chiave. Su quali piattaforme ricade (sito Next.js, app Mac Electron che mostra il sito, app iPhone SwiftUI nativa in `ios/`)?
   - il DB, in sola lettura: tabelle e righe coinvolte, se servono colonne o tabelle nuove (formato di `pm/REGOLE.md` §2, in versione breve).
3. **Pensa come un product manager**, poi scrivi a Thomas in modo breve:
   - cosa hai capito, in due righe;
   - cosa esiste già nel progetto che aiuta (o che va in conflitto);
   - **proposte di miglioramento**: 2–4 idee concrete per renderla più utile, più semplice o più economica (es. «la stessa cosa servirebbe anche su iPhone», «si può riusare X», «conviene partire da una versione più piccola», «aggiungendo Y eviti di dover tornare a modificarla»);
   - rischi o motivi per non farla, se ci sono. Dillo chiaramente anche se l'idea è di Thomas.
4. **Fai le domande** con lo strumento delle domande a scelta: al massimo 4 per volta, tutte insieme, ognuna con la risposta consigliata per prima e con il perché nelle descrizioni. Chiedi solo ciò che cambia il lavoro (comportamento, piattaforme, chi la vede, priorità), non ciò che puoi decidere tu con buon senso. Includi le tue proposte di miglioramento come opzioni da accettare o rifiutare. Se serve, fai un secondo giro.
5. **Se l'idea è solo un'idea** (Thomas dice che è per il futuro, o è troppo vaga): lascia `💡` in `IDEE.md` con le tue note e le domande da fare, e non creare la scheda. Se Thomas la vuole, ma non ora: `🧊` con il motivo.
6. **Scrivi la scheda** copiando `pm/modelli/scheda.md` in `pm/schede/DF-###-<slug-breve>.md`, compilata del tutto: proposta decisa, miglioramenti accettati e rifiutati, ambito, analisi DB, dove, piano, criteri di accettazione verificabili, rischi, registro.
   - Classifica tipo, priorità, taglia e rischio come in `pm/README.md`.
   - Taglia **XL** → spezzala in schede più piccole, ognuna pubblicabile da sola, con le dipendenze scritte; la prima è quella che dà valore prima.
   - Scegli modello, effort e modalità con `pm/MODELLI-CLAUDE.md` e scrivi il **prompt** (§11 del modello), specifico: obiettivo, file di partenza, vincoli e punti in cui fermarsi devono essere quelli di questa scheda, non frasi generiche.
7. **Aggiorna** `pm/IDEE.md` (stato → `📝 → DF-###`), `pm/BACKLOG.md` (riga nella sezione giusta, nell'ordine giusto, prossimo numero libero) e, se sono nate decisioni generali, `pm/DECISIONI.md`.
8. **Rispondi** con: la scheda in breve (5–8 righe), dove si colloca nel backlog e perché, e il prompt in un blocco di codice pronto da copiare, preceduto da una riga «Apri una sessione nuova con **<modello>**, effort **<effort>**».
9. **Salva le modifiche a `pm/`** con un commit sul branch della sessione. Proponi di portarle su `main`: per i soli file di `pm/` basta l'ok di Thomas, ma ricorda che un push su `main` fa partire un deploy Vercel.

## analizza DF-###
Riprendi una scheda `💡`/`🔍` dal passo 2 di `idea`, tenendo ciò che c'è già. Fine: `📝 Pronta` con il prompt.

## prompt DF-###
Mostra il prompt della scheda in un blocco di codice, con modello ed effort. Se la scheda è cambiata dopo che il prompt è stato scritto, o il prompt è generico, riscrivilo prima.

## prossima
Leggi il backlog. Se c'è una scheda `🔧` ferma da tempo, segnalala prima. Poi proponi la prossima scheda da fare (priorità → valore/taglia → schede che ne sbloccano altre), spiega in due righe perché, e mostra il suo prompt. Se due schede si possono fare in parallelo (file diversi, nessuna dipendenza), dillo.

## stato
Riassunto breve: in corso, da pubblicare, online da verificare (`pm/RILASCI.md`), pronte (prime 5), idee in attesa. Segnala incoerenze (stati diversi tra scheda e backlog, schede `🔧` vecchie, rami Neon di prova dimenticati) e proponi come sistemarle.

## chiudi DF-###
Controlla che la scheda abbia l'esito e i criteri spuntati; se manca qualcosa, dillo. Poi: `✅ Chiusa` nella scheda e nel backlog (sezione «Chiuse di recente», massimo 10 righe: le più vecchie escono), `pm/RILASCI.md` aggiornato. Le schede chiuse da più di 30 giorni vanno in `pm/archivio/schede/`.

## riordina
Rivedi priorità e ordine del backlog alla luce di ciò che è cambiato. Proponi i cambi a Thomas (tabella prima → dopo, con il motivo) e applicali solo dopo il suo ok.

---

## Stile con Thomas
- Italiano semplice, frasi corte, niente gergo non spiegato.
- Proponi sempre, non limitarti a eseguire: Thomas vuole che Claude dica come fare meglio.
- Una raccomandazione chiara, non un elenco di opzioni equivalenti.
- Non inventare: se una cosa non l'hai verificata nel codice o nel DB, dillo.
