# Agentic

Eine Dynamic Island für macOS, die direkt mit den Agents verbunden ist, die im Terminal
laufen (Claude, Codex oder eigene Agents). Berechtigungsanfragen der Agents erscheinen
an der Notch und lassen sich dort beantworten, ohne den laufenden Workspace zu verlassen.

## Arbeitsweise

- Vor jeder Repository-Arbeit `/Users/lucasseck/AGENT-COLLABORATION.md` lesen und
  befolgen (Issue-Reservierung, eigener Worktree, Statuskommentare).
- **Nie direkt auf `main` arbeiten.** Jedes Issue, jeder Review-Fix und jeder Merge
  läuft über einen eigenen Branch (`claude/<issue>-<thema>`, `codex/<issue>-<thema>`)
  und einen PR. Erst wenn dort alles gebaut und geprüft ist, wird nach `main` gemergt.
- Merges nach `main` nur mit Freigabe durch den Nutzer.
- Es läuft immer nur **eine** Agentic-Instanz (sonst überlagern sich die Islands; eine
  zweite beendet sich selbst). Vor dem Start eines eigenen Test-Builds also prüfen, ob
  schon einer läuft (`pgrep -lf Agentic.app`), und ihn nur beenden, wenn er dir gehört
  oder nicht mehr gebraucht wird. Für Screenshots: `open --env AGENTIC_PIN_OPEN=1
  --env AGENTIC_TAB=agent1 build/Agentic.app` hält die Island offen.
- Sprache in Issues, PRs und Doku: Deutsch. Code und Bezeichner: Englisch.

## Technik

- Swift 6 + SwiftUI (AppKit wo nötig, z. B. `NSPanel`), Mindestversion **macOS 26**.
- Nur für den eigenen Gebrauch, ggf. GitHub-Release, **nie App Store**, keine Sandbox.
- Swift Package mit App-Bundle-Skript statt Xcode-Projekt (siehe `README.md`, sobald vorhanden).
- App läuft als Menüleisten-App ohne Dock-Icon.

## Design

Farben, Typografie, Maße und Aufbau aller Views: [docs/design.md](docs/design.md).
Neue Views halten sich daran und nutzen die gemeinsamen Theme-Konstanten.

## Verhalten der Island

### Eingeklappt (Größe der Notch)

- **Links: Status-Pille** — zeigt den dringendsten Zustand aller Sessions
  (Rot > Gelb > Grün > Grau):
  - Grau: kein Agent arbeitet
  - Grün: mindestens ein Agent arbeitet
  - Gelb: mindestens eine Anfrage wartet
  - Rot: eine Anfrage ist abgelaufen; bleibt rot, bis der Nutzer die Island öffnet
    oder im Terminal weitermacht
- **Rechts: Musik-Welle**, solange Musik läuft. Bei einer offenen Anfrage verdrängt
  die Figur des fragenden Agents die Welle; bei mehreren Anfragen zusätzlich eine Zahl.
- Die Island klappt **nie automatisch** auf, nur bei Hover. Sie nimmt dem Terminal
  nie den Tastaturfokus (nicht aktivierendes Panel).
- Bildschirm in den Einstellungen wählbar (Standard: eingebautes Display). Ohne Notch schwebt die Island als Pille oben mittig; nicht verbundene Bildschirme fallen auf das eingebaute Display zurück.

### Tabs (aufgeklappt)

- **Agent 1 / Agent 2**: je ein Agent-Typ (Claude, Codex oder eigener Agent, in den
  Einstellungen wählbar). Listet alle Sessions des Typs: Projektname, Status
  (arbeitet / wartet / fertig / Timeout), aktuelle Aktion, Laufzeit. Offene Anfragen
  oben, einzeln beantwortbar. Klick auf eine Session holt das Fenster in Apple Terminal
  nach vorne.
- **Home**: Musik (Spotify und Apple Music, Quelle „Automatisch“ / nur Spotify / nur
  Apple Music) mit Play/Pause/Vor/Zurück; Kalender über EventKit mit wischbarer
  Tagesleiste (Termine des gewählten Tags, „Heute“-Button), Kalender auswählbar.
  Oben rechts ein Zahnrad, das die Einstellungen öffnet.

## Berechtigungsanfragen

- Weg: Agent-Hook → `agentic-bridge` (CLI) → lokaler Unix-Socket → App → Antwort zurück.
  Ein dokumentiertes JSON-Protokoll für alle Agents; eigene Agents nutzen Bridge oder Socket direkt.
- Antworten: **Ja**, **Nein**, **Immer erlauben**, **Nein mit Begründung** (Text geht an
  den Agent). Auswahlfragen des Agents erscheinen als Buttons.
- Globale Kürzel (änderbar) beantworten die älteste Anfrage: ⌥⌘Y Ja, ⌥⌘N Nein,
  ⌥⌘A Immer erlauben.
- Warteschlange: jede Anfrage hat ihr eigenes Timeout von **180 s**. Beim Timeout wird
  die Anfrage wie mit ESC abgebrochen: Tool wird nicht ausgeführt, der Agent wartet im
  Terminal.
- Läuft die App nicht, greift der normale Terminal-Prompt.
- Hooks werden per Knopfdruck in den Einstellungen eingetragen (Vorschau + Backup);
  bestehende fremde Hooks bleiben unangetastet.

## Figuren

- Eigene Pixel-Art im Stil des Claude-Maskottchens im Terminal, **keine**
  markengeschützten Motive. Je eine Figur für Claude und Codex, als Sprite-Frames.
- Eskalation: 0–60 s springt fröhlich · 60–120 s tippt ungeduldig mit dem Fuß ·
  120–180 s stampft genervt · bei 180 s läuft sie weg.
- Eigene Agents: Ausrufezeichen, das pro Stufe schneller pulsiert und rötlicher wird.

## Einstellungen

Nur über das Menüleisten-Icon und das Zahnrad im Home-Tab erreichbar: Agent-Zuweisung,
eigene Agents (Name, Farbe, Anbindung), Timeout, Kürzel, Kalender, Musikquelle,
Hook-Einrichtung.
