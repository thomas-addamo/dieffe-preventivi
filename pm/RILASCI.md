# Rilasci e cose da verificare

## Rilasci
| Versione | Data | Cosa | Schede |
|---|---|---|---|
| 4.19.0 | 2026-12-23 | Annuncio di Dieffe 5 a ogni apertura (sito, Electron), Dashboard con sfondo spaziale fino all'uscita, countdown su iPhone; `Dieffe-mac.zip` di `mac-v5.0.0` sostituito (introduzione alla prima apertura). Electron non ripubblicata. Da verificare: iPhone di Thomas build 215 installata; l'altro iPhone si aggiorna da solo quando è raggiungibile; animazioni da guardare sul telefono vero | DF-032 |
| 4.18.0 | 2026-12-22 | Annuncio di Dieffe 5 con countdown; app Electron 4.18.0 con il passaggio automatico; Dieffe 5.0.0 per Mac su GitHub (`mac-v5.0.0`). Electron di Thomas già aggiornata alla 4.18.0. Da verificare: prima autorizzazione di Dieffe 5 | DF-032 |
| 4.17.1 | 2026-12-22 | iPhone: Impostazioni nella barra in basso, al posto del Listino (iPhone di Thomas build 213; l'altro iPhone si aggiorna da solo quando è raggiungibile) | DF-024 (parte iPhone) |
| 4.17.0 | 2026-12-22 | Via il Listino, al suo posto le voci dei preventivi passati (sito, iPhone); voci spostate di sezione salvate bene; guida dell'IA per piattaforma | DF-031, DF-024 (solo server) |
| 4.16.1 | 2026-12-22 | Testi in SF Pro al posto di Dieffe Sans su sito, Mac e iPhone; Dieffe Serif resta nei titoli | DF-021 |
| 4.16.0 | 2026-12-12 | App Mac: pagine a tutta finestra, tasto destro e conferme di sistema (Release `v4.16.0` con app Mac e Windows, build GitHub ok; iPhone di Thomas build 207) | DF-022 |
| 4.15.3 | 2026-12-12 | iPhone: titolo del preventivo a sinistra, menu a tendina in Dieffe Sans | DF-021 |
| 4.15.2 | 2026-12-12 | Editor iPhone: tendine in Dieffe Sans, voci leggibili, prezzi facili da scrivere, voci bloccate leggibili e sbloccabili | DF-021 |
| 4.15.1 | 2026-12-12 | Dieffe Sans più largo, testi piccoli ed editor più grandi, Home iPhone senza saluto | DF-021 |
| 4.15.0 | 2026-12-12 | Font Dieffe Sans e Dieffe Serif su sito, Mac e iPhone | DF-021 |
| 4.14.1 | 2026-12-04 | Firma thoadd. in Impostazioni (sito, Mac, iPhone) | D5 |
| 4.14.0 | 2026-11-24 | Sopralluogo: annotazioni, foto preliminari, logistica di cantiere | D3 |
| 4.13.0 | 2026-11-22 | L'IA gestisce il cliente; numerino sul menu; Novità (important) | D1 |
| 4.12.0 | 2026-11-22 | IA più intelligente, comando vocale sul preventivo | D1c |
| 4.11.0 | 2026-11-22 | Voci create dall'IA nel sopralluogo | D1b |
| 4.10.0 | 2026-11-22 | Sopralluogo con IA vocale (iPhone) | D1a |
| 4.9.1 | 2026-11-22 | iPhone: menu laterale | D2 |
| 4.9.0 | 2026-11-22 | Restyling sito e Mac | C1–C3 |
| 4.6.1 → 4.8.3 | 2026-11-21/22 | Correzioni e funzioni delle fasi A e B | A1–A9, B1–B3 |

Dettagli delle versioni fino alla 4.14.1: `pm/archivio/2026-11-roadmap-A-D.md`.

## Rami Neon di prova attivi
- `prova-app-mac-swift` (`br-billowing-bonus-al52ijjq`), DF-024: si elimina solo quando lo chiede Thomas.

## Da verificare (controlli rimasti aperti)
> Cose pubblicate ma non ancora provate fino in fondo. Si tolgono da qui quando sono provate.

- **D1 / D3 su iPhone vero:** qualità dell'IA nel sopralluogo (in locale manca la chiave Groq), trascrizione col microfono, caricamento foto (in locale manca Cloudinary), salvataggio di un sopralluogo vero con annotazioni.
- **DF-031, 4.17.0:** tendina «Dai preventivi passati» sul sito vero dopo l'accesso, nell'app Mac Electron e sugli iPhone veri (vista solo sulla copia di prova e nel simulatore).
- **DF-021, 4.16.1:** testi in SF Pro nelle pagine del sito dopo l'accesso, nell'app Mac vera e sull'iPhone 17 pro (non raggiungibile il 22/12).
- **DF-021 (fino alla 4.15.3; Dieffe Sans tolto con la 4.16.1):** titoli in Serif e testi in Dieffe Sans sul sito vero e nell'app Mac vera (in locale visti solo su pagina di prova); iPhone 17 pro non raggiungibile il 12/12. 4.15.1 (757ec2a): leggibilità da vedere nell'editor vero del sito, del Mac e dell'iPhone (in locale visto solo su ramo di prova). Ramo Neon `prova-df021-font` cancellato il 12/12. 4.15.2: editor iPhone da provare sull'iPhone vero (preventivo inviato: scorrere, sbloccare, cambiare un prezzo).
- **D5:** firma vista nelle Impostazioni vere (dopo l'accesso) su sito, Mac e iPhone 17 pro (non era raggiungibile il 04/12).
- **Account non admin:** serve per provare il rifiuto 423 via API (B1) e A3 da utente normale.
- **Primo tocco dopo l'avvio dell'app iPhone** a volte non preso (notato in D1a, da indagare).

### Note storiche (fasi A–D)
- **4.13.0 (22/11):** l'IA agisce anche sul cliente (`set_client`: usa quello in rubrica con lo stesso nome o lo crea; `update_client`: telefono, email, indirizzo, P.IVA/CF, nome), nel sopralluogo (al salvataggio cerca/crea/aggiorna il cliente) e nel comando vocale (annullabile: il cliente creato si toglie se nessun preventivo lo usa). Tasto ☰ con il numero del cestino (stesso numero della riga Cestino). Provato sul ramo Neon `prova-cliente-ia` (cliente nuovo, modificato, già in rubrica, annulla → rubrica identica) e sul simulatore (badge «2»). Pannello «Novità» aggiornato: 4.13.0 è `important` e riassume le novità dalla 4.8.0 (su richiesta dell'utente). Ramo di prova eliminato dopo la pubblicazione.
- **D1c + IA più intelligente (22/11, 4.12.0, pubblicata):** nell'editor iPhone un solo tasto IA (✦) con menu «Modifica a voce» / «Scrivi all'assistente» (due tasti grandi schiacciavano il totale: corretto su richiesta dell'utente). Versione iPhone allineata: era ferma a 4.6.0 perché lo script che copia la versione girava prima che Xcode scrivesse Info.plist; ora è `postBuildScripts` e `MARKETING_VERSION` 4.12.0. nuovo agente unico `src/lib/ai/quote-agent.ts` (sopralluogo e comando vocale): preventivo mandato all'IA con codici S1…/V1… (modifiche sulla voce giusta, niente più ricerca per testo), modello più capace (gpt-oss-120b, ragionamento basso), prezzi detti anche a parole («quarantacinque») riconosciuti, sezioni opzionali, IVA/sconto/pagamenti/validità; descrizioni accorciate nel prompt per spendere meno token; attesa dopo la pausa 1,2 s (era 2 s). Comando vocale nell'editor iPhone (tasto onda) → `POST /api/quotes/[id]/voice`, annulla con `DELETE ?undo=` (stato precedente nel registro attività). Provato sul ramo Neon `prova-d1c-comando-vocale`: applica + annulla su PREV-2026-027 **solo sulla copia**, preventivo identico a prima; pannello visto sul simulatore (senza microfono si scrive). **In locale non c'è la chiave Groq:** la qualità delle risposte dell'IA va provata dopo la pubblicazione, su iPhone vero.
- **D1a (22/11):** online in 4.10.0, migrazione `0020` applicata in produzione; ramo di prova eliminato. Era stata provata sul ramo Neon `prova-d1a-sopralluogo` con il server locale e il simulatore: migrazione `0020_quote_photos`, creazione del preventivo dal sopralluogo (PREV-2026-065 solo sulla copia), lavoro extra, foto che passano al cantiere (SQL). **Da provare su iPhone vero:** trascrizione (sul simulatore il riconoscimento vocale non c'è; l'app lo dice e si può comunque salvare) e caricamento delle foto (in locale manca Cloudinary). Notato: a volte il primo tocco dopo l'avvio dell'app non viene preso (da indagare).
- **4.9.0 online (22/11):** deploy pronto, migrazione applicata (14 accettati su 14 con `accepted_at`), nessun preventivo modificato, nessun errore del server. La pagina vera dopo l'accesso va guardata dall'utente (Claude non inserisce password). La versione dell'app Mac installata riceve il nuovo menu «Cerca… ⌘K» solo col prossimo aggiornamento dell'app.
- **Fase C (4.9.0), 22/11:** provata in locale su un ramo Neon di prova (`prova-fase-c-accepted-at`): migrazione `0019_accepted_at` ok (14 accettati con data; novembre 5, ottobre 6), dashboard, filtri «scaduti/da sollecitare», ricerca ⌘K, intestazione e tendina cliente. Durante la prova il preventivo PREV-2026-038 è stato sbloccato **solo sulla copia**; produzione verificata intatta. Ramo di prova eliminato il 22/11 su richiesta dell'utente.
- **iPhone in rete (22/11, 12:49):** la 4.9.1 con il menu laterale (D2) è su main; iPhone di Thomas e iPhone 17 Pro non erano raggiungibili, `agent.sh` riprova da solo. L'iPhone 17 Pro si era aggiornato alle 04:26 (build 150, firma valida fino al 28/11).
- **Account non admin:** serve ancora per il rifiuto 423 via API (B1) e per A3 da utente normale. «Richiedi sblocco» è già stato provato da Riccardo.
- **Notifiche di prova** «PREV-2026-006 sbloccato/bloccato» arrivate a Riccardo Addamo il 21/11 (13:54 dai test, 13:57–13:58 da un'altra prova dell'admin) prima della correzione della 4.8.1.
- **DF-022 (4.16.0):** app Mac compilata vera (provata solo la copia di sviluppo): tutta finestra, tasto destro su preventivi/clienti/cantieri, conferme di sistema; macOS precedente a 26 (`data-os-legacy`); app Windows (tasto destro e conferme restano quelli di prima, da controllare che non diano errori).
