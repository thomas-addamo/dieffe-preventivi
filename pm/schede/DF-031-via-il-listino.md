# DF-031 · Via il Listino, al suo posto i preventivi passati

| | |
|---|---|
| **Stato** | 🧪 Fatta su `dev`: manca la pubblicazione e la cancellazione delle voci |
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
- [ ] Editor del sito e iPhone dopo l'accesso: da guardare.
