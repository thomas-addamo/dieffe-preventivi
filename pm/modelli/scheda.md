# DF-### · <Titolo breve, dal punto di vista di chi usa l'app>

| | |
|---|---|
| **Stato** | 💡 Idea · 🔍 In analisi · 📝 Pronta · 🔧 In corso · 🧪 Da pubblicare · 🚀 Online · ✅ Chiusa · ⏸️ · 🧊 · ❌ |
| **Tipo** | 🐞 Bug · ✨ Funzione · 🎨 Grafica · ⚙️ Tecnico · 🔬 Studio |
| **Priorità** | P0 · P1 · P2 · P3 |
| **Taglia · Rischio** | S/M/L/XL · basso/medio/alto |
| **Piattaforme** | sito · app Mac · iPhone · DB |
| **Modello · effort** | es. Opus 5.5 · high (vedi `pm/MODELLI-CLAUDE.md`) |
| **Dipende da / sblocca** | DF-### / DF-### |
| **Origine** | I-### del AAAA-MM-GG |
| **Branch · versione** | — |

## 1. L'idea, con le parole dell'utente
> citazione esatta da `pm/IDEE.md`

## 2. Problema e valore
Che problema risolve, per chi (titolare, operai in cantiere, cliente finale), quante volte capita, cosa succede oggi senza questa modifica.

## 3. Proposta decisa
Cosa si fa, descritto in modo che si possa provare. Scelte fatte con l'utente (data) e le alternative scartate, con il motivo.

**Miglioramenti proposti da Claude e accettati:** …
**Proposti e rifiutati (non riproporre):** …

## 4. Ambito
- **Dentro:** …
- **Fuori (non fare):** …
- **Piattaforme:** cosa cambia su sito, app Mac, iPhone.

## 5. Analisi del database
Formato di `pm/REGOLE.md` §2. Tabelle, righe, query nuove, indici, migrazione e piano di rientro. «Nessun impatto» va scritto con il motivo.

## 6. Dove
File e cartelle da cui partire (percorsi esatti), codice simile già esistente da riusare.

## 7. Piano
Passi in ordine. Per L/XL: tappe pubblicabili separatamente (DF-###a, b, …).

## 8. Criteri di accettazione
- [ ] comportamento atteso, verificabile (caso principale)
- [ ] casi limite: …
- [ ] permessi: admin / utente normale
- [ ] piattaforme: sito 1440 e 375 px, tema scuro, app Mac, simulatore iPhone
- [ ] test di `pm/REGOLE.md` §3

## 9. Rischi
Cosa può rompersi, come ce ne accorgiamo, come si torna indietro.

## 10. Domande aperte
Solo quelle che restano dopo l'analisi. Una scheda `📝 Pronta` non ne ha.

## 11. Prompt
````
Modello: <…> · Effort: <…> · Modalità: <normale | Piano> · Worktree: sì

Lavora la scheda DF-### «<titolo>» del project management di Dieffe Preventivi.

1. Leggi, in quest'ordine: pm/REGOLE.md, pm/BACKLOG.md, pm/schede/DF-###-<slug>.md. Non leggere l'archivio.
2. Segna la scheda 🔧 In corso (scheda e backlog), con branch e data.
3. Obiettivo: <una frase>.
4. Parti da: <file principali>.
5. Vincoli in più per questa scheda: <…>.
6. Fermati e chiedimi prima di: <scelte di prodotto ancora libere, scritture sul DB, costi>.
7. È fatta quando sono veri tutti i criteri del §8 della scheda e i test di pm/REGOLE.md §3. Scrivi l'esito nella scheda, compreso ciò che non hai potuto provare.
8. Non pubblicare: porta la scheda a 🧪 Da pubblicare e chiedimi se pubblicare.
````

## 12. Registro
| Data | Cosa |
|---|---|
| AAAA-MM-GG | Idea registrata (I-###) |

## 13. Esito
Cosa è stato fatto, prove superate, cosa non è stato provato, versione e deploy.
