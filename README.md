# Agentic

Dynamic Island für macOS, um Agents und Github einfacher zu steuern.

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

## Lizenz

[MIT](LICENSE). Das gilt für den gesamten Inhalt des Repositorys, auch für die
Pixel-Figuren, die als eigener Code in `Sources/Agentic/Figures/` gezeichnet werden.
Agentic nutzt keine fremden Bild- oder Marken-Assets.
