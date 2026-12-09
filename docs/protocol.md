# Bridge-Protokoll

Agents sprechen mit Agentic über einen lokalen Unix-Socket. Normalerweise übernimmt das
das CLI `agentic-bridge`; eigene Agents können den Socket auch direkt nutzen.

- **Socket:** `~/Library/Application Support/Agentic/bridge.sock` (nur für den eigenen
  Benutzer lesbar). Die Umgebungsvariable `AGENTIC_SOCKET` überschreibt den Pfad.
- **Format:** pro Verbindung genau eine Nachricht als JSON-Objekt in einer Zeile,
  abgeschlossen mit `\n`. Datumswerte im Format ISO 8601.
- **Grenzen:** Eine Nachrichtenzeile darf höchstens 1 MiB groß sein. Die App akzeptiert
  gleichzeitig höchstens 64 Verbindungen und 32 wartende Anfragen. Eine neue Verbindung
  hat 5 Sekunden für ihre erste vollständige Zeile; eine unbeantwortete Anfrage wird
  serverseitig spätestens 630 Sekunden nach Eingang geschlossen. Zu große, unvollständige
  oder überzählige Verbindungen werden ohne Verarbeitung geschlossen.
- **Läuft die App nicht,** existiert der Socket nicht oder verweigert die Verbindung.
  Der Agent fällt dann auf seinen normalen Terminal-Prompt zurück.

## Session-Ereignisse

Fire-and-forget: senden, Verbindung schließen.

```json
{"type":"event","event":{"session":{"agent":"claude","sessionID":"abc","cwd":"/Users/me/Developer/Agentic"},"kind":"toolStarted","detail":"Bash","date":"2026-10-31T18:00:00Z"}}
```

| Feld | Bedeutung |
|---|---|
| `session.agent` | `claude`, `codex` oder der Name eines eigenen Agents |
| `session.sessionID` | eindeutig pro laufender Session |
| `session.cwd` | Arbeitsverzeichnis |
| `session.tty` | optional, Terminal-Gerät wie `/dev/ttys003`; damit holt ein Klick das Fenster nach vorne |
| `session.label` | optional, Name der Session in der Island, z. B. `Agentic · main`. Bridge und Hooks setzen ihn automatisch auf „Repo · Branch“, wenn `cwd` in einem Git-Checkout liegt (Worktrees heißen wie ihr Haupt-Repo); sonst zeigt die Island den letzten Ordner von `cwd`. Eigene Agents können ihn mit `--label` selbst setzen |
| `kind` | `started`, `promptSubmitted`, `toolStarted`, `stopped`, `ended` |
| `detail` | optional, z. B. der Tool-Name bei `toolStarted` |

## Anfragen

Der Agent sendet eine Anfrage und hält die Verbindung offen, bis die App antwortet.

```json
{"type":"request","request":{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","session":{"agent":"claude","sessionID":"abc","cwd":"/Users/me/Developer/Agentic"},"title":"Bash","detail":"git push origin main","options":[],"date":"2026-10-31T18:00:00Z"}}
```

- `id` ist eine UUID, die der Agent selbst erzeugt.
- `options` ist leer bei einer Berechtigungsanfrage. Bei einer Auswahlfrage stehen dort
  die Antwortmöglichkeiten, die die Island als Buttons zeigt.
- `alwaysAllowScope` (optional) beschreibt, was „Immer erlauben“ dauerhaft speichern würde,
  z. B. `Bash(npm test:*) · dieses Projekt (lokal)`. Fehlt das Feld, bietet die Island
  „Immer“ nicht an, und `allowAlways` wirkt wie `allow`.

Die App antwortet mit genau einer Zeile:

```json
{"requestID":"6F9619FF-8B86-D011-B42D-00C04FC964FF","decision":{"type":"allow"}}
```

| `decision` | Bedeutung |
|---|---|
| `{"type":"allow"}` | Ja |
| `{"type":"deny"}` | Nein |
| `{"type":"allowAlways"}` | Immer erlauben |
| `{"type":"denyWithReason","reason":"…"}` | Nein mit Begründung, der Text geht an den Agent |
| `{"type":"choose","index":0}` | gewählte Option einer Auswahlfrage |

**Timeout:** Der Agent wartet höchstens das eingestellte Timeout (Standard 180 s, einstellbar 30–600 s unter Einstellungen → Allgemein; Key `requestTimeout` in der Domain `io.github.lucasseckk.Agentic`) und schließt dann die Verbindung. Die App
zieht die Anfrage daraufhin zurück. Wie der Agent den Abbruch umsetzt (wie ESC im
Terminal), regeln die Hook-Adapter (#6, #7).

## agentic-bridge

```sh
agentic-bridge event   --agent A --session S --cwd DIR --kind KIND [--detail TEXT] [--label NAME]
agentic-bridge request --agent A --session S --cwd DIR --title TEXT [--detail TEXT] [--label NAME] \
                       [--option TEXT]... [--timeout SECONDS]
agentic-bridge send    [--timeout SECONDS] < nachricht.json
agentic-bridge claude-hook | codex-hook        # Hook-Adapter, JSON des Agents auf stdin
```

Die Hook-Adapter richtet die App in den Einstellungen ein (Claude: `~/.claude/settings.json`,
Codex: `~/.codex/hooks.json`, danach in Codex `/hooks` vertrauen). Unterschiede: Claude
bricht beim Timeout wie ESC ab (`interrupt`) und speichert „Immer erlauben“ als Regel;
Codex kennt beides nicht – dort lehnt Agentic beim Timeout mit der Bitte ab, anzuhalten.
Auswahlfragen beantwortet die Island nur für Claude.

„Immer erlauben“ bei Codex (#91): Codex-Hooks können keine Freigaben speichern
(`updatedPermissions` schlägt fehl). Agentic speichert die Regeln deshalb selbst in
`~/Library/Application Support/Agentic/codex-allow-rules.json`. Die Bridge erlaubt passende
Anfragen sofort, ohne die Island. Eine Regel gilt für einen Projektordner (und alles darunter)
und ist eines von beiden:

- **Befehlspräfix:** Programm plus Unterbefehl, z. B. `git push` oder `swift build`. Gilt nur
  für Befehle aus einfachen Wörtern und Anführungszeichen. Jede Shell-Syntax außerhalb von
  Anführungszeichen (`;`, `&&`, `|`, `$`, Backticks, Umleitungen, Globs, `~`, Zeilenumbrüche),
  `$`/Backticks in `"…"` und führende `VAR=wert` verhindern Regel und Treffer. `bash -lc "…"`
  wird ausgepackt.
- **Dateiänderungen:** `apply_patch`, bei dem alle Pfade im Projektordner liegen.

Befehle, die beliebigen Code ausführen, löschen oder Rechte ändern (`sh`, `sudo`, `rm`,
`python`, `curl`, `env`, `find`, `git reset`, `gh api`, `npm run` …), sowie Pfade als Programm
werden immer gefragt. Bei jedem Treffer prüft die Bridge die Anfrage erneut, auch wenn die
Datei von Hand bearbeitet wurde. Die Liste steht unter Einstellungen › Agents und lässt sich
dort löschen.

„Immer erlauben“ bei Claude (#78): Der Hook prüft Claudes `permission_suggestions` und
übernimmt nur `addRules` mit `behavior: allow` für genau das angefragte Werkzeug und ein
bekanntes Ziel (`session`, `localSettings`, `projectSettings`, `userSettings`). Dauerhafte
Regeln brauchen einen konkreten Inhalt (nicht nur `*`); ein ganzes Werkzeug gibt es nur für
die Sitzung. Alles andere (`setMode`, `addDirectories`, fremde Werkzeuge) wird verworfen.
Ohne gültigen Vorschlag gilt für lesende Werkzeuge (Read, Grep, WebFetch …) das Werkzeug für
die Sitzung, sonst wird „Immer“ nicht angeboten. Die Island zeigt die Regel vor dem Klick.

`request` und `send` geben die Entscheidung als JSON auf stdout aus, z. B.
`{"type":"allow"}`.

| Exit-Code | Bedeutung |
|---|---|
| 0 | gesendet bzw. beantwortet |
| 2 | App läuft nicht → normalen Terminal-Prompt nutzen |
| 3 | Timeout → Anfrage abbrechen |
| 64 | falscher Aufruf |
| 1 | sonstiger Fehler |

### Eigene Agents

1. In Agentic unter **Einstellungen → Agents → Agent hinzufügen** Name, Kennung und Farbe
   festlegen. Die Kennung (Kleinbuchstaben, Ziffern, `-`, `_`) ist das Feld `agent` aller
   Nachrichten; der Dialog zeigt die passenden Aufrufe zum Kopieren.
2. Den Agent einem Tab zuweisen oder nicht: Agents ohne eigenen Tab erscheinen in Agent 1.
3. In der Island steht statt einer Pixel-Figur ein Ausrufezeichen in der Farbe des Agents,
   das wie die Figuren mit der Wartezeit ungeduldiger (und röter) wird.

Anbindung entweder über `agentic-bridge` (empfohlen, kümmert sich um Timeout und
Exit-Codes) oder direkt über den Socket: eine JSON-Zeile wie oben schreiben und bei einer
Anfrage eine Zeile Antwort lesen.

Vollständiges Beispiel: [`scripts/example-agent.sh`](../scripts/example-agent.sh)

```sh
BRIDGE=/Applications/Agentic.app/Contents/MacOS/agentic-bridge
SESSION=$$

$BRIDGE event --agent deploy-bot --session $SESSION --cwd "$PWD" --kind started
answer=$($BRIDGE request --agent deploy-bot --session $SESSION --cwd "$PWD" \
  --title "Deploy" --detail "Produktion aktualisieren?")
case $? in
  0) echo "Antwort: $answer" ;;
  2) read -p "Deploy? [y/N] " answer ;;   # App läuft nicht
  3) echo "Keine Antwort, Abbruch"; exit 1 ;;
esac
```
