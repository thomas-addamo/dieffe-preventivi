# Idee — cassetta d'ingresso

> Qui finisce ogni idea dell'utente **così come l'ha detta**, prima di qualsiasi analisi. Non si cancella niente: un'idea si sposta in una scheda, si congela o si scarta, sempre con una riga che dice dove è andata.
> Si aggiunge con `/pm idea …`. Il prossimo numero libero è in fondo a `pm/BACKLOG.md`.

Formato:
```
### I-### · AAAA-MM-GG · <titolo breve dato da Claude>
> parole dell'utente, senza riassumerle
- Stato: 💡 da analizzare | 🔍 in analisi → DF-### | 📝 → DF-### | 🧊 congelata (perché) | ❌ scartata (perché)
- Note di Claude: prime impressioni, collegamenti con altre idee o schede, domande da fare
```

---

### I-001 · 2026-12-12 · Redesign dell'app per macOS, più nativa ma bella
> allora, ho intenzione di apportare due grandi modifiche che naturalmente devono essere bene prima progettate. La prima è un redesign dell'app per macOS. L'idea generale è quella di rendere l'app un po' più nativa, con tasti nativi ecc, ma ho paura di fare una schifezza, che venga fuori uno schifo, anche perché le app native di apple per macos non sono bellissime. Inoltre desidero migliorare anche l'attuale impaginazione. ad esempio (naturalmente non prendendo alla lettera) l'app di claude è davvero molto bella.
> […] anche perché ora tasti e tendine mi piacciono, ma certe cose mi piacerebbe renderle native ma ho paura venga fuori una schifezza.
- Stato: 📝 → DF-020 (mockup) + DF-022 (redesign)
- Note di Claude: l'app Mac è Electron e mostra il sito; ha già finestra con barra integrata, vibrancy «sidebar», semafori spostati, font di sistema (SF Pro), cursore e selezione da app (`electron/main.ts`, `src/app/globals.css` sezione `[data-shell="desktop"]`). Quindi non si parte da zero: si tratta di decidere *quali* elementi diventano nativi e rifare l'impaginazione. Rischio principale: due stili mescolati. Proposta: prototipo visivo prima di toccare il codice.

### I-002 · 2026-12-12 · Font nuovi, magari un font proprio «Dieffe Sans / Dieffe Serif»
> voglio anche modificare i font (naturalmente lasciando intoccabili quelli dei pdf generati). sarebbe molto figo creare un nostro font tipo Dieffe Sans e Dieffe Serif, che assomigli molto a quello attualmente utilizzato da Antropich Sans. Non so come si creano i font e non credo nemmeno si possa fare. Comunque ho queste idee, vanno ragionate ed elaborate meglio per non fare pasticci.
- Stato: 📝 → DF-020 (scelta font) + DF-021 (font)
- Note di Claude: oggi il sito usa Inter, l'app Mac SF Pro (font di sistema), l'iPhone il font di sistema; i PDF hanno font propri in `src/components/pdf-templates/` (separati, quindi intoccabili è facile). Un font proprio si può fare partendo da un font open source (licenza OFL) modificato e rinominato; copiare Anthropic Sans no (è un font proprietario). Legata a I-001: conviene decidere i font insieme al redesign.

### I-003 · 2026-12-12 · Un po' di Liquid Glass, e in futuro app Mac nativa in Swift
> Comunque qualche cosa di liquid glass la metterei anche, ma non voglio che vada troppo in contrasto. Se le cose mi piacciono piano piano renderemo tutto nativo apple in swift, ma prima devo comprendere bene se gli stili mi piacciono. Naturalmente sono idee non da sviluppare ora
- Stato: 💡 da analizzare (per il futuro, non ora)
- Note di Claude: il tocco di Liquid Glass leggero è già entrato nei mockup di DF-020 (opzione da provare negli stili B e C), così Thomas lo vede prima di decidere. L'app Mac nativa in Swift è un progetto grande (XL): oggi il Mac mostra il sito con Electron, mentre l'iPhone è già SwiftUI nativo (`ios/`), quindi molto codice Swift si potrebbe riusare per un'app Mac (SwiftUI multipiattaforma). Da riprendere solo dopo DF-022, quando lo stile è deciso. Domande da fare allora: tutta l'app o solo alcune schermate? L'app Electron resta per Windows?
