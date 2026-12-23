# Dieffe per Mac (SwiftUI · macOS 27)

Nuova app Mac nativa, in costruzione sul ramo `dev`. Sostituirà l'app Electron (`electron/`) con la versione 5.0.0.

- Progetto completo: [`pm/schede/allegati/DF-023/PROGETTO.md`](../pm/schede/allegati/DF-023/PROGETTO.md)
- Tappe: DF-023 (prototipo) → DF-030 (uscita), vedi `pm/BACKLOG.md`

```
mac/
  project.yml        progetto Xcode generato con XcodeGen: `cd mac && xcodegen`
  Config/            firma locale (Signing.example.xcconfig → Signing.xcconfig)
  DieffePrototype/   l'app; i dati del server sono in Data/Server/
```

Dati:
- **Release** («Dieffe», `it.dieffe.preventivi.mac`): solo i dati veri, in scrittura. È quella installata sul Mac di Thomas (non pubblicata):
  `cd mac && xcodegen && xcodebuild -project DieffeMac.xcodeproj -scheme DieffePrototype -configuration Release -derivedDataPath build build`,
  poi si copia `build/Build/Products/Release/Dieffe.app` in Applicazioni. Non sostituisce «Dieffe Preventivi» (Electron).
- **Debug**: all'accesso si sceglie tra copia di prova, dati veri (sola lettura) e dimostrazione. La copia di prova è il server di
  questo repository sulla porta 3847, con un `.env.local` che punta al ramo Neon di prova (mai alla produzione).

Senza connessione (`Data/Server/Connection.swift`, `Shelf.swift`): copia cifrata dei dati sul Mac, vedi `pm/schede/DF-024-app-mac-dati-veri.md`.

Requisiti: Xcode 27.3 o successivo, macOS 27. L'app usa le stesse API del server dell'app iPhone.
