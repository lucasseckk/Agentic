# Agentic

Dynamic Island für macOS, die Agents im Terminal mit der Notch verbindet.

## Bauen

Voraussetzung: macOS 26, Xcode mit Swift 6.2 oder neuer.

```sh
swift build && swift test     # bauen und testen
./scripts/build-app.sh        # build/Agentic.app samt agentic-bridge erzeugen (release)
open build/Agentic.app
./scripts/install-app.sh      # nach /Applications installieren bzw. aktualisieren und starten
```

## Agents anbinden

Agents melden sich über `agentic-bridge` (liegt in `Agentic.app/Contents/MacOS/`) beim
lokalen Socket der App. Protokoll und Beispiele: [docs/protocol.md](docs/protocol.md).
Manuelle Tests ohne echten Agent: [docs/testing.md](docs/testing.md).
Signierte, notarisierte Release-Builds, CI und Schutz für `main`:
[docs/release.md](docs/release.md).
