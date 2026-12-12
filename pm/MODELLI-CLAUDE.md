# Quale modello Claude, con quale effort

> Serve a scrivere l'intestazione del prompt di ogni scheda. Aggiornato al 2026-12-12.
> Il modello si sceglie nel selettore della sessione dell'app Claude; l'effort dal selettore dell'effort della sessione.

## I modelli

| Modello | Costo relativo* | Velocità | Punto di forza | Da usare per |
|---|---|---|---|---|
| **Claude Fable 5.2** | ●●●●● (2× Opus) | la più lenta, turni lunghi | il più capace: ragionamento profondo, lavori lunghi e autonomi | progetti XL da progettare, bug difficili che attraversano sito + iPhone + DB, migrazioni di dati delicate, quando Opus ha già fallito |
| **Claude Opus 5.5** | ●●●○○ | media | ottimo equilibrio: ragiona bene, scrive bene, giudizio visivo | **predefinito**: funzioni multi-piattaforma, analisi delle idee (sessioni PM), grafica, bug con causa ignota |
| **Claude Sonnet 5.5** | ●●○○○ (½ Opus) | veloce | lavoro quotidiano ben definito | modifiche S chiare, bug con causa già trovata, ritocchi di interfaccia su una piattaforma |
| **Claude Haiku 5.5** | ●○○○○ (1/40 di Opus) | velocissima | compiti meccanici | testi, changelog, versioni, aggiornare il backlog, cercare nel codice, riassunti |

\* Prezzi di listino delle API per milione di token (ingresso / uscita): Fable 5.2 $8 / $40 · Opus 5.5 $4 / $20 · Sonnet 5.5 $2 / $10 · Haiku 5.5 $0,10 / $0,50. Con l'abbonamento non si paga a token, ma il rapporto vale lo stesso per i limiti d'uso: Fable consuma il doppio di Opus, e Sonnet la metà.

## L'effort

È quanto il modello «pensa» prima di agire. Più alto = più accurato, più lento, più consumo.

| Effort | Quando |
|---|---|
| **low** | compiti meccanici e brevi; con Haiku quasi sempre |
| **medium** | modifiche chiare e circoscritte. **È il predefinito di Opus 5.5**: va alzato a mano per il lavoro serio |
| **high** | il punto giusto per quasi tutto il lavoro vero: funzioni, bug, analisi. Su Fable 5.2 si parte da qui |
| **xhigh** | logica delicata: soldi (totali, IVA, SAL), blocchi, sincronizzazione preventivo ↔ cantiere, migrazioni |
| **max** | solo se un tentativo a `xhigh` ha fallito e la correttezza conta più del tempo |

## Tabella di scelta per tipo di lavoro

| Lavoro | Taglia / rischio | Modello · effort | Modalità |
|---|---|---|---|
| 🔬 **Sessione PM** (analizzare un'idea, scrivere la scheda) | — | **Opus 5.5 · high** | normale; Explore per cercare nel codice |
| 🔬 Studio grande (architettura, «conviene…?», progetto XL da spezzare) | XL | **Fable 5.2 · high** | Piano |
| ✨ Funzione su sito + Mac + iPhone | M | **Opus 5.5 · high** | Piano se tocca il DB |
| ✨ Funzione con tabelle nuove, IA o sincronizzazioni | L | **Opus 5.5 · xhigh** (Fable 5.2 · high se il rischio è alto) | **Piano** obbligatorio |
| ✨ Funzione piccola, una piattaforma, già tutta decisa | S | **Sonnet 5.5 · medium** | normale |
| 🐞 Bug con causa ignota | qualsiasi | **Opus 5.5 · high** | normale |
| 🐞 Bug intermittente o tra più sistemi (sync, cache, iPhone offline) | rischio alto | **Fable 5.2 · high** | normale |
| 🐞 Bug con causa già nota e correzione ovvia | S | **Sonnet 5.5 · medium** | normale |
| 🎨 Grafica, restyling, animazioni SwiftUI | M/L | **Opus 5.5 · high** | mockup prima del codice |
| ⚙️ Prestazioni e query lente | M | **Opus 5.5 · high** | Piano |
| ⚙️ Migrazione di dati esistenti in produzione | rischio alto | **Fable 5.2 · high** o **Opus 5.5 · xhigh** | **Piano** + ramo Neon |
| Testi, changelog, versioni, documentazione | S | **Haiku 5.5 · low** (Sonnet 5.5 · low se serve giudizio) | normale |
| Revisione del codice prima di pubblicare | L/XL | `/code-review high` | — |

## Regole pratiche

1. **Una scheda = una sessione nuova.** Una sessione nuova parte con il contesto pulito: costa meno e sbaglia meno di una lunghissima che si porta dietro lavori vecchi.
2. **Si sale di livello, non si parte alti.** Se Sonnet sbaglia o gira a vuoto, si rifà con Opus · high. Se Opus non basta, Fable · high. Annotalo nella scheda: la prossima volta si parte dal livello giusto.
3. **Lo stesso modello con effort più basso** spesso basta: prima di passare a un modello più grande, prova ad alzare l'effort.
4. **Il lavoro di sola lettura** (cercare dove sta una cosa, riassumere file) va ai subagenti Explore o a Haiku: non consuma il contesto della sessione principale.
5. **Per L e XL prima il piano**: modalità Piano, l'utente approva, poi si scrive codice. Un piano sbagliato costa molto meno di codice sbagliato.
6. **Rivedi questa tabella** quando escono modelli nuovi o quando l'esperienza dice che una scelta era sbagliata (annotarlo in `DECISIONI.md`).
