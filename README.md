# Agentic

Dynamic Island für macOS, die Agents im Terminal (Claude, Codex, eigene) mit der Notch verbindet. Plan und Regeln: [AGENTS.md](AGENTS.md).

## Bauen

Voraussetzung: macOS 26, Xcode mit Swift 6.2 oder neuer.

```sh
swift build && swift test     # bauen und testen
./scripts/build-app.sh        # build/Agentic.app erzeugen (release)
open build/Agentic.app
```
