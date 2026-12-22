# DF-031 · Via il Listino, al suo posto i preventivi passati

| | |
|---|---|
| **Stato** | 🚀 Pubblicata con la 4.17.0 (2026-12-22) |
| **Tipo** | ✨ Miglioria |
| **Priorità** | P1 |
| **Taglia · Rischio** | M · medio (cancella dati, tocca editor web e iPhone) |
| **Piattaforme** | sito · server · app Mac nuova · Electron (menu) · iPhone |
| **Origine** | I-004 |
| **Branch** | `claude/df-023-prototipo` → `dev` |

## 1. L'idea, con le parole dell'utente
> Per il listino sono d'accordo con tutto quello che hai detto quindi procedi, ma voglio proprio cancellare subito tutte le voci.

## 2. Cosa cambia
- Via la pagina Listino, il segnalibro «Salva nel listino», il riempimento automatico (`/api/ai/learn-items`) e il riordino notturno (cron).
- Mentre si scrive una voce compaiono quelle simili **dai preventivi passati**, con cliente, codice, data e prezzo. Sito: `src/lib/past-items.ts` e `GET /api/quotes/past-items`. iPhone: `PastItemPicker`. Mac: `PastItems.swift` (dalla copia locale, funziona anche senza connessione).
- I prezzi suggeriti dall'IA si basano su preventivi passati e mercato.
- iPhone: la barra in basso diventa Home, Clienti, Cantieri.
- `/listino` rimanda a Preventivi. `GET /api/price-list` risponde un elenco vuoto per gli iPhone non aggiornati: si toglie quando lo sono tutti.

## 3. Database
Nessuna migrazione: la tabella `price_list_items` resta, vuota e non usata. Il 2026-12-22 (copia) aveva 1172 voci, tutte automatiche.

## 4. Pubblicazione (serve il «Sì, pubblica» di Thomas), in quest'ordine
1. Sito e server: finché è online la 4.16.1, salvando dal sito il listino si riempie di nuovo.
2. Conferma e cancellazione di tutte le voci di `price_list_items` in produzione. Non si torna indietro.
3. App iPhone nuova: ha bisogno del server già aggiornato.

## 5. Prove
- [x] `tsc` pulito, 32 test su 32; iPhone e Mac compilano.
- [x] App Mac sulla copia: ricerca per testo, cliente e codice.
- [x] Sulla copia di prova: editor del sito (tendina, scelta di una voce), menu da computer e da telefono, `/listino` che rimanda a Preventivi; iPhone nel simulatore (elenco dei preventivi passati). Corretto: la tendina non compariva se l'elenco arrivava mentre si stava già scrivendo.
- [x] Query: 0,6 ms in produzione su 657 voci.

## 6. Pubblicazione della 4.17.0
Su `main` sono andati sito, server, iPhone, menu Electron e `pm/`. Il progetto della nuova app Mac (`mac/`) resta solo su `dev`: per gli altri non esce ancora. Nessuna nuova Release di Electron: nel menu dell'app installata «Listino» resta fino al prossimo aggiornamento e porta a Preventivi.

- **Sito e server:** `a8dd876` su `main`, online il 22/12; `/listino` porta a Preventivi.
- **Voci cancellate il 22/12, dopo la pubblicazione e con l'ok esplicito di Thomas:** 1.172 su 1.172 in `price_list_items` (nessuna tabella dipendeva da loro). Prima e dopo identici: 44 preventivi, 176 sezioni, 657 voci, 38 clienti, stessa somma degli importi. La tabella vuota resta.
