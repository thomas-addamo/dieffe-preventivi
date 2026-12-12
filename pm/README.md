# Project management — Dieffe Preventivi

> Come nasce, si prepara, si sviluppa e si pubblica ogni modifica al progetto (sito, app Mac, app iPhone, database).
> Vale per **tutte** le sessioni di Claude. Da qui partono anche le richieste dell'utente: un'idea scritta in due righe diventa una scheda completa con il **prompt pronto da incollare**, il **modello** e l'**effort** consigliati.

## Mappa dei file

| File | A cosa serve | Chi lo legge |
|---|---|---|
| `pm/BACKLOG.md` | **Indice unico**: tutte le schede aperte, in ordine di priorità, con stato e modello. Corto per scelta. | Ogni sessione, sempre |
| `pm/REGOLE.md` | Sicurezza, come si lavora una scheda, test obbligatori, analisi DB, pubblicazione | Ogni sessione di lavoro |
| `pm/IDEE.md` | Cassetta delle idee grezze dell'utente, prima dell'analisi | Sessioni PM |
| `pm/schede/DF-###-titolo.md` | Una scheda per modifica: problema, proposta, piano, criteri, **prompt** | La sessione che la lavora |
| `pm/MODELLI-CLAUDE.md` | Quale modello Claude e quale effort per quale lavoro | Sessioni PM (per scrivere il prompt) |
| `pm/DECISIONI.md` | Scelte già fatte che valgono per tutto il progetto | Sessioni PM; sessioni di lavoro se la scheda le cita |
| `pm/RILASCI.md` | Versioni pubblicate e controlli rimasti aperti | Chi pubblica |
| `pm/modelli/` | Modello della scheda | Sessioni PM |
| `pm/archivio/` | Storia chiusa (roadmap A–D di novembre 2026, schede chiuse da più di 30 giorni) | Solo se serve |
| `.claude/skills/pm/` | La skill **/pm** che fa tutto questo in automatico | Claude |

**Regola del contesto:** una sessione legge BACKLOG + REGOLE + **la sua scheda**, e basta. Tutto il resto si apre solo se la scheda lo cita. Così ogni sessione parte veloce, spende meno e non si confonde con lavori vecchi.

## Il ciclo di vita

```
 Idea dell'utente ──► 💡 Idea ──► 🔍 In analisi ──► 📝 Pronta ──► 🔧 In corso ──► 🧪 Da pubblicare ──► 🚀 Online ──► ✅ Chiusa
     (/pm idea)       IDEE.md     sessione PM:      scheda con    sessione di     test fatti,        «Sì, pubblica»   provata sul
                                  domande,          prompt,       lavoro col      in attesa          dell'utente      campo
                                  proposte,         modello,      prompt della    dell'ok
                                  analisi DB        effort        scheda
 Laterali:  ⏸️ In pausa (si riprende) · 🧊 Congelata (buona idea, non ora) · ❌ Scartata (con il motivo, non si ripropone)
```

1. **Cattura** — L'utente scrive l'idea come gli viene (anche a voce, anche vaga): `/pm idea …`. Finisce in `IDEE.md` con un numero `I-###`.
2. **Analisi (sessione PM)** — Claude non scrive codice. Legge il codice coinvolto e, in sola lettura, il database. Poi:
   - fa le **domande** che servono, a scelta multipla, con la risposta consigliata;
   - **propone miglioramenti e alternative** («si può fare meglio così», «questo esiste già in parte», «costa poco aggiungere anche…», «questo rischia di…»);
   - dice cosa **non** conviene fare e perché;
   - stima taglia, rischio e valore, e propone la priorità.
3. **Scheda pronta** — Con le risposte, Claude scrive la scheda `DF-###` dal modello: proposta decisa, ambito, piano, criteri di accettazione, rischi, e il **prompt** con modello ed effort. Se la modifica è grande (XL) la **spezza** in schede più piccole, ognuna pubblicabile da sola.
4. **Lavoro** — L'utente apre una **sessione nuova**, sceglie modello ed effort indicati e incolla il prompt. La sessione segue `REGOLE.md` e aggiorna la scheda man mano.
5. **Pubblicazione** — Solo dopo «Sì, pubblica». Poi `🚀 Online`, e `✅ Chiusa` quando è provata davvero (spesso serve l'iPhone vero o un utente non admin).

Un'idea può fermarsi a ogni passo: restare 💡 per mesi, diventare 🧊, o essere ❌ scartata. **Non tutte le idee devono diventare codice**: anche capire che una cosa non conviene è un risultato.

## Classificazione

**Numero:** `DF-###`, progressivo, mai riusato (il prossimo libero è scritto in fondo a `BACKLOG.md`). Le voci di novembre 2026 (A1–D5) restano con il loro nome nell'archivio.

**Tipo**
| | Tipo | Esempio |
|---|---|---|
| 🐞 | Bug | qualcosa che non funziona come dovrebbe |
| ✨ | Funzione | qualcosa di nuovo per chi usa l'app |
| 🎨 | Grafica | aspetto, ergonomia, animazioni, restyling |
| ⚙️ | Tecnico | prestazioni, sicurezza, pulizia del codice, aggiornamenti di librerie, costi |
| 🔬 | Studio | si risponde a una domanda con un documento, senza codice (es. «conviene…?», «come si potrebbe…?») |

**Priorità**
| | Quando |
|---|---|
| **P0** | Blocca il lavoro dell'impresa o mette a rischio i dati. Si fa subito, prima di tutto. |
| **P1** | La prossima da fare: valore alto, chiesta dall'utente per prima. |
| **P2** | Utile, quando c'è spazio. |
| **P3** | Un giorno, forse. Spesso resta 🧊. |

**Taglia** (stima di Claude, con le domande già risolte)
| | Quanto | Di solito |
|---|---|---|
| **S** | meno di una sessione | una piattaforma, nessun cambio al DB |
| **M** | una sessione | sito + Mac + iPhone, al massimo colonne nuove |
| **L** | 2–3 sessioni | tabelle nuove, migrazioni, IA, sincronizzazioni |
| **XL** | non si fa in un colpo | **va spezzata** in schede S/M/L, ognuna pubblicabile da sola |

**Rischio:** basso / medio / alto. Alto = tocca dati esistenti, calcoli di soldi (totali, IVA, SAL), blocchi dei preventivi, sincronizzazione preventivo ↔ cantiere, o un rilascio sugli iPhone.

**Ordine di lavoro:** priorità, poi a parità il rapporto valore/taglia più alto, poi le schede che sbloccano altre schede. L'utente può sempre scavalcare l'ordine.

## Il prompt di una scheda

Ogni scheda finisce con un prompt **corto e autosufficiente**, scritto da Claude, che l'utente incolla in una sessione nuova. Il prompt non ripete la scheda: le dà la direzione e la manda a leggere. In questo modo, se la scheda cambia, il prompt resta valido.

Contiene sempre:
- **intestazione**: modello, effort, se usare la modalità Piano, se lavorare in un worktree;
- **cosa leggere**, in ordine: `pm/REGOLE.md` → `pm/BACKLOG.md` → la scheda;
- **obiettivo** in una frase, e da quali file partire;
- **vincoli** specifici della scheda, oltre alle regole generali;
- **quando fermarsi e chiedere** (scelte di prodotto, dati reali, costi);
- **quando è fatta**: criteri di accettazione + test di `REGOLE.md` §3;
- **non pubblicare**: alla fine porta la scheda a `🧪 Da pubblicare` e chiedi.

Modello ed effort si scelgono con `pm/MODELLI-CLAUDE.md`. Per le schede L e XL il primo passo è un **piano** approvato dall'utente.

## Comandi rapidi (skill /pm)

| Scrivi | Cosa fa Claude |
|---|---|
| `/pm idea <testo>` | Registra l'idea, la analizza, fa domande e proposte, scrive la scheda con il prompt |
| `/pm idee` | Registra più idee insieme (una per riga) e propone in che ordine analizzarle |
| `/pm analizza DF-###` | Riprende una scheda `🔍` o `💡` e la porta a `📝 Pronta` |
| `/pm prompt DF-###` | Mostra (o riscrive) il prompt della scheda, pronto da copiare |
| `/pm prossima` | Dice quale scheda fare adesso e perché, con il prompt |
| `/pm stato` | Riassunto: in corso, pronte, da pubblicare, da verificare |
| `/pm chiudi DF-###` | Chiude la scheda dopo le prove e aggiorna backlog e rilasci |
| `/pm riordina` | Rivede priorità e ordine del backlog e propone cambi |

Funziona anche senza il comando: se l'utente scrive «ho un'idea…», «vorrei che…», «sarebbe bello se…», Claude usa la skill.

## Manutenzione

- Le schede `✅ Chiuse` da più di 30 giorni si spostano in `pm/archivio/schede/`. In `BACKLOG.md` restano solo le ultime 10 chiuse.
- `BACKLOG.md` deve restare corto: niente descrizioni lunghe, solo una riga per scheda.
- Se due sessioni lavorano insieme, ognuna tocca solo la riga della sua scheda in `BACKLOG.md`.
