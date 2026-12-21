# Dieffe per Mac (SwiftUI · macOS 27)

Nuova app Mac nativa, in costruzione sul ramo `dev`. Sostituirà l'app Electron (`electron/`) con la versione 5.0.0.

- Progetto completo: [`pm/schede/allegati/DF-023/PROGETTO.md`](../pm/schede/allegati/DF-023/PROGETTO.md)
- Tappe: DF-023 (prototipo) → DF-030 (uscita), vedi `pm/BACKLOG.md`

Struttura prevista:

```
mac/
  project.yml        progetto Xcode generato con XcodeGen (come ios/project.yml)
  Dieffe/            l'app Mac
  DieffePrototype/   il prototipo con dati finti (DF-023), da cancellare dopo
apple/DieffeKit/     codice dei dati condiviso con l'app iPhone (DF-024)
```

Requisiti: Xcode 27.3 o successivo, macOS 27. L'app usa le stesse API del server dell'app iPhone.
