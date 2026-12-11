# Agentic

Dynamic Island für macOS, um Agents und Github einfacher zu steuern.

[English version](README.md)

<p align="center">
  <img src="docs/images/island.png" alt="Agentic-Island mit einer Claude-Berechtigungsanfrage für git push" width="640">
</p>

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

## Sicherheit und Datenschutz

Agentic läuft nur lokal. Es gibt **keine Telemetrie**, keine Analyse und keinen eigenen
Server. Netzwerkverbindungen entstehen nur in den zwei unten genannten Fällen.

### Keine App-Sandbox

Agentic läuft bewusst ohne App-Sandbox und wird nicht über den App Store verteilt. Die
Sandbox würde verhindern, was die App ausmacht: Hook-Dateien in `~/.claude` und `~/.codex`
schreiben, `gh` starten, Terminal und Musik-Apps per AppleScript steuern und einen Socket
anbieten, den Agents aus dem Terminal erreichen. Die App hat damit die Rechte deines
Benutzerkontos; die einzelnen Datenzugriffe sind unten aufgeführt.

### Berechtigungen

| Berechtigung | Wofür | Ohne Freigabe |
| --- | --- | --- |
| Kalender (voller Zugriff) | Termine im Home-Tab, Erinnerung an Meetings | kein Kalender |
| Automation: Terminal | Fenster einer Session nach vorne holen | Klick auf Session ohne Wirkung |
| Automation: Spotify / Music | Titel lesen, Play/Pause/Vor/Zurück | keine Musiksteuerung |

Nicht benötigt: Bedienungshilfen, Eingabeüberwachung, Bildschirmaufnahme. Die globalen
Kürzel nutzen `RegisterEventHotKey`; für den aktiven Bildschirm liest die App nur
Fensterpositionen (`CGWindowListCopyWindowInfo`), keine Inhalte oder Titel. Die
Helligkeit für das adaptive Aussehen kommt aus der privaten DisplayServices-Funktion.

### Daten und wo sie bleiben

| Bereich | Was | Wo | Wie lange |
| --- | --- | --- | --- |
| Berechtigungsanfragen | Agent, Session-ID, Projektordner, Tool und dessen Eingaben (z. B. Befehl, Dateipfad), deine Antwort samt Begründungstext | nur im Arbeitsspeicher; die Antwort geht über den Socket an den Agent | bis zur Antwort bzw. bis die Session endet; nichts auf der Platte |
| Lokaler Socket | Verbindung Bridge ↔ App | `~/Library/Application Support/Agentic/bridge.sock`, Ordner `0700`, Socket `0600` | solange die App läuft; andere Benutzer haben keinen Zugriff. Grenzen: [docs/protocol.md](docs/protocol.md) |
| Hook-Settings | Einträge für `agentic-bridge` | `~/.claude/settings.json`, `~/.codex/hooks.json`; vorher je ein Backup `*.agentic-backup-<Zeit>` daneben | dauerhaft; Backups bleiben, bis du sie löschst. Fremde Hooks bleiben unangetastet |
| „Immer erlauben“ (Codex) | erlaubte Befehle | `~/Library/Application Support/Agentic/codex-allow-rules.json` | bis du die Regel in den Einstellungen entfernst |
| Zwischenablage | die letzten 10 Einträge (Text, Link, Bild) | nur im Arbeitsspeicher | bis zum Beenden der App. Als vertraulich oder flüchtig markierte Inhalte (z. B. aus Passwortmanagern) werden übersprungen |
| Ablage (Shelf) | hineingezogene Dateien bis 500 MB | `~/Library/Caches/io.github.lucasseckk.Agentic/Shelf` | 15 Minuten, dann gelöscht |
| Kalender | Termine der ausgewählten Kalender | gelesen über EventKit, nicht gespeichert | — |
| Musik | aktueller Titel und Status | gelesen per AppleScript und Systembenachrichtigungen | — |
| GitHub | Token von `gh auth token`, Benachrichtigungen, PRs, Issues | Token nur im Arbeitsspeicher | bis zum Beenden oder bis GitHub es ablehnt |
| Einstellungen | Agent-Zuweisung, Kürzel, ausgeblendete Kalender, Musikquelle, Aussehen | `UserDefaults` (`io.github.lucasseckk.Agentic`) | dauerhaft |
| Fehlermeldungen | kurze Meldungen, z. B. wenn der Socket fehlt | macOS-Systemprotokoll (`NSLog`) | nach Systemvorgaben |

### Netzwerk

- **`api.github.com`** für den GitHub-Tab und Hinweise auf neue Pull Requests, mit dem
  Token deines lokal angemeldeten `gh`. `gh` wird nur aus `/opt/homebrew/bin` bzw.
  `/usr/local/bin` gestartet, nie über `PATH`. Gemergt wird nur auf Klick.
- **Links, die du in die Ablage ziehst** (`http`/`https`), lädt die App einmalig ohne
  Cookies herunter (flüchtige Sitzung, Abbruch über 500 MB).

Meeting-, PR- und Issue-Links öffnet die App nur auf Klick im Standardbrowser.

Sicherheitslücken bitte nach [SECURITY.md](SECURITY.md) melden.

## Lizenz

[MIT](LICENSE). Das gilt für den gesamten Inhalt des Repositorys, auch für die
Pixel-Figuren, die als eigener Code in `Sources/Agentic/Figures/` gezeichnet werden.
Agentic nutzt keine fremden Bild- oder Marken-Assets.
