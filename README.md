# Agentic

Dynamic Island für macOS, die Agents im Terminal (Claude, Codex, eigene) mit der Notch verbindet. Plan und Regeln: [AGENTS.md](AGENTS.md).

## Bauen

Voraussetzung: macOS 26, Xcode mit Swift 6.2 oder neuer.

Das Repo liegt in einem von iCloud synchronisierten Ordner. iCloud setzt dort Finder-Attribute,
an denen die Code-Signatur scheitert. Deshalb immer außerhalb des Repos bauen:

```sh
S=~/Library/Caches/Agentic-build/$(basename "$PWD")
swift build --scratch-path "$S" && swift test --scratch-path "$S"
open "$(./scripts/build-app.sh | tail -1)"     # baut und startet Agentic.app (release)
```
