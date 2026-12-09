# Design der Island

Verbindliche Gestaltung für alle Views. Verhalten und Produktentscheidungen stehen in
`AGENTS.md`; diese Datei regelt, wie es aussieht. Vorbild ist ein ähnliches Notch-Tool
(Demo des Product Owners): reines Schwarz, ruhige Typografie, wenig Rahmen, Farbe nur
für Status und Akzente.

## Grundsätze

- **Reines Schwarz** (`#000`) als Fläche, damit die Island mit der Hardware-Notch
  verschmilzt. Keine Rahmen, keine Schatten, kein Glas-Effekt.
- **Farbe bedeutet etwas:** Weiß und Grautöne für Inhalt, Blau als einziger Akzent,
  Grün/Gelb/Rot nur für Status.
- **Kompakt und ruhig:** eine Information pro Zeile, Sekundäres grau und rechtsbündig.
- Alle Werte unten als Konstanten in einer gemeinsamen Datei
  (`Sources/Agentic/Design/Theme.swift`), nicht verstreut in den Views.

## Farben

| Token | Wert | Verwendung |
|---|---|---|
| `background` | `#000000` | Island-Fläche |
| `textPrimary` | Weiß | Titel, Projektnamen, Termintitel |
| `textSecondary` | Weiß 55 % | Interpret, Uhrzeit, Status-Text, Befehle |
| `textTertiary` | Weiß 35 % | inaktive Tabs, vergangene Tage |
| `fill` | Weiß 12 % | aktiver Tab, „Nein“-Button, Cover-Platzhalter |
| `accent` | Systemblau | „Ja“-Button, heutiger Tag, „Heute“-Button, Zähler im Home-Tab |
| `statusGreen` | `#34C759` | Agent arbeitet |
| `statusYellow` | `#FFCC00` | Anfrage wartet |
| `statusRed` | `#FF453A` | Timeout |
| `statusGray` | `#8E8E93` | kein Agent aktiv / fertig |

## Typografie

SF Pro (Systemschrift), Monospace = SF Mono.

| Stil | Größe / Gewicht | Verwendung |
|---|---|---|
| `title` | 13 pt, semibold | Projektname, Anfrage-Titel, Songtitel, Termintitel |
| `body` | 12 pt, regular | Status-Text, Interpret, Uhrzeit |
| `mono` | 12 pt, SF Mono | Befehle und Dateipfade in Anfragen |
| `tab` | 13 pt, semibold | Tab-Beschriftung |
| `month` | 24 pt, bold | Monatskürzel (Nov, Okt) links neben der Tagesleiste |
| `caption` | 10 pt, semibold, Großbuchstaben | Wochentage über den Tageszahlen |

## Formen und Abstände

- Eingeklappt: Notch-Höhe, untere Ecken 10 pt, Schultern 6 pt (`NotchShape`), Ohren je 32 pt.
  Darstellung „An Helligkeit anpassen“ (Einstellungen › Allgemein): ab 40 % Helligkeit des
  eingebauten Displays werden die Ohren in Zehntelschritten schmaler (bis 24 pt) und die Ränder
  weich (bis 5 pt), weil die beleuchtete Menüleiste neben dem Schwarz heller wird. Das ist der
  Standard (PO-Entscheidung, #51); „Klassisch“ bleibt wählbar.
- Aufgeklappt: 630 × 248 pt, untere Ecken 30 pt, Schultern 14 pt, Innenabstand 20 pt seitlich
  und unten, 14 pt zwischen Tab-Leiste und Inhalt.
- Buttons und Tab-Pillen: Kapselform, Höhe 26 pt, Innenabstand 11 pt horizontal.
- Cover: 72 × 72 pt, Ecken 12 pt.
- Listenzeilen: 28 pt hoch, 9 pt Abstand.
- Symbole (Zahnrad, Steuerung): 14 pt bzw. 20 pt.
- Animationen: Feder `spring(duration: 0.35, bounce: 0.2)` für Auf- und Zuklappen,
  sonst `easeInOut(0.2)`.

## Anfrage-Menü

Wartet eine Anfrage und ist die Island zu, hängt statt der ganzen Island ein kleines Menü unter
der Notch (580 pt breit, 64 pt unter der Notch, untere Ecken 24 pt): links die Figur des Agents
in einem Ring, der mit der Antwortzeit abläuft und mit der Figur die Farbe wechselt (bei 180 s je
eine Minute grün, gelb, rot), daneben Titel
und Befehl, darunter klein „Immer: <Regel>“, rechts Nein / Immer / Ja bzw. bis zu drei Optionen einer
Frage. „Immer“ erscheint nur mit geprüfter Regel (Claude #78, Codex #91). Ein Klick auf den
Text öffnet die ganze Island im Tab des Agents (z. B. für eine Begründung); „+n“ zählt weitere
wartende Anfragen. Hovern öffnet bei wartender Anfrage nicht die ganze Island.

Fällige Termine erscheinen dort ebenfalls (Einstellung Home › Termine: aus, bei Beginn, 1 oder
5 Minuten vorher): Symbol in Kalenderfarbe (Video bei Online-Meeting), Titel, „Jetzt“ bzw. „In n
Min.“ mit Uhrzeit, rechts ✕ und **Beitreten** (Teams, Zoom, Meet, Webex u. a.) oder **Öffnen**.
Die Meldung bleibt 60 s und ist nicht animiert. Reihenfolge im Menü: Agent-Anfrage, Termin, PR.

Im selben Menü wartet ein neuer PR, an dem ich beteiligt bin (grünes PR-Symbol, „#Nr Titel“,
„Neuer PR in <Repo>“), bis ich reagiere: ✕ blendet aus, **Anzeigen** öffnet ihn im Browser,
**Mergen** fragt erst „wirklich mergen?“ (Abbrechen / Ja, mergen) und macht dann einen
Squash-Merge samt Löschen des Branches. Fehler stehen rot in der zweiten Zeile. Agent-Anfragen
haben Vorrang; PRs von vor dem App-Start bleiben still.

## Eingeklappt

```
  ●  [ Notch ]  ≋≋≋
pill            Welle bzw. Figur
```

- **Links:** Status-Pille, 8 × 8 pt Kreis in der Statusfarbe, immer sichtbar (auch grau).
- **Rechts:** Musik-Welle (4–5 weiße Balken, 2 pt breit, animiert), solange Musik läuft.
  Bei offener Anfrage stattdessen die Pixel-Figur des Agents, ggf. mit kleiner Zahl.
- Die Island klappt **nie von selbst** auf, nur bei Hover.
- **Ohne Notch** (externer Bildschirm): dieselbe Island als schwebende Pille 6 pt unter der
  Menüleiste, oben mittig, ohne Schultern; aufgeklappt mit 38 pt Radius an allen Ecken.

## Aufgeklappt: Rahmen

```
┌───────────────────── [ Notch ] ──────────────────── ⚙ ┐
│  ( Claude 2 )  Codex 1  GitHub 3  Ablage  Home          │
│                                                         │
│  Inhalt des Tabs                                        │
└─────────────────────────────────────────────────────────┘
```

- **Tab-Leiste** oben links unter der Notch-Zeile: Text-Pillen. Aktiver Tab mit
  `fill`-Hintergrund und `textPrimary`, inaktive Tabs ohne Hintergrund in `textTertiary`.
  Reihenfolge und Sichtbarkeit stellt Einstellungen › Tabs ein; ein ausgeblendeter Agent-Tab
  erscheint, solange sein Agent wartet. Ist Home ausgeblendet, sitzt das Zahnrad in GitHub und Ablage.
- Hinter dem Tab-Namen ein **Zähler**: bei Agent-Tabs die Zahl der Sessions, gelb wenn
  eine Anfrage wartet; beim GitHub-Tab die ungelesenen Einträge in `accent`. Ablage und
  Home haben keinen Zähler.
- Agent-Tabs heißen wie der zugewiesene Agent („Claude“, „Codex“, eigener Name).
- **Zahnrad** oben rechts auf Höhe der Notch-Zeile (17 pt, `textSecondary`), öffnet die
  Einstellungen. Nur sichtbar im Home-Tab.

## Agent-Tab

```
╭──────────────────────────────────────────────────────────╮
│ ●  👾  Agentic  ( Arbeitet )                       4 Min │
│         git push origin main                             │
╰──────────────────────────────────────────────────────────╯
╭──────────────────────────────────────────────────────────╮
│ ●  👾  portfolio  ( Fertig )                       1 Std │  ← gedimmt
│         Zuletzt: swift test                              │
╰──────────────────────────────────────────────────────────╯
```

- Jede Session ist eine Kachel: Fläche `cardFill` (Weiß 6 %), Ecken 12 pt, Innenabstand
  10 pt seitlich und 7 pt oben/unten, 6 pt Abstand zwischen Kacheln. Keine Rahmen, keine Schatten.
- Links der Statuspunkt (7 pt, Statusfarbe), daneben die Pixel-Figur des Agents (2 pt je
  Pixel): läuft seitwärts, solange er arbeitet; hüpft, wenn er wartet; stampft rot nach
  einem Timeout; steht still, wenn er fertig ist. Eigene Agents: Initiale auf einem
  abgerundeten Quadrat in der Agent-Farbe.
- Zeile 1: Projektname (`title`) · Status-Kapsel (`caption`, Statusfarbe auf Statusfarbe
  15 %, 16 pt hoch: „Arbeitet“, „Wartet auf dich“, „Timeout“, „Fertig“) · rechtsbündig
  die Laufzeit in `textTertiary`.
- Zeile 2: aktuelle Aktion in `mono`, `textSecondary`, einzeilig am Ende gekürzt; bei
  fertigen Sessions „Zuletzt: …“.
- Reihenfolge: wartet → Timeout → arbeitet → fertig; fertige Kacheln mit 60 % Deckkraft.
- Offene Anfragen stehen über den Sessions als Anfrage-Karten.

## Anfrage-Karte

```
  ◉   Agentic möchte Bash verwenden            ( Nein )  ( Ja )
      git push origin feat/day-slider
                                    Immer erlauben · Begründung …
```

- Links ein runder Status-Ring (44 pt, `fill`) mit gelbem Punkt bzw. der Pixel-Figur.
- Titel: „<Projekt> möchte <Tool> verwenden“ (`title`); darunter Befehl/Datei in `mono`,
  `textSecondary`, max. 2 Zeilen.
- Rechts **Nein** (`fill`, `textPrimary`) und **Ja** (`accent`, Weiß) als Kapseln.
- Darunter klein als Text-Buttons: **Immer erlauben** · **Begründung …** (öffnet ein
  einzeiliges Textfeld mit „Senden“).
- Auswahlfragen: Frage als Titel, Optionen als Kapseln nebeneinander (`fill`), die
  empfohlene bzw. erste Option in `accent`.

## Home-Tab

```
 ┌──────┐  Apollo Eighteen        │  Okt   S  S  M [DI] M  D  F    ↶ Heute
 │Cover │  Khamari                │        17 18 19 [20] 21 22 23
 └──────┘  ⏮   ⏯   ⏭              │  ▍ 10:00   Portfolio launch
                                   │  ▍ 14:30   Coffee with Alex
```

- Zwei Spalten, getrennt durch eine 1-pt-Linie (`fill`).
- **Musik (links):** Cover, Titel (`title`), Interpret (`body`, `textSecondary`),
  darunter ⏮ ⏯ ⏭ als SF Symbols in Weiß (20 pt), ohne Hintergrund.
- **Kalender (rechts):**
  - Kopf: Monat (`month`) links, daneben die **Tagesleiste**: Wochentag (`caption`) über
    Tageszahl (`title`). Horizontal wischbar bzw. scrollbar, ca. 7 Tage sichtbar.
  - Heute in `accent`; ausgewählter Tag in `textPrimary`, übrige in `textTertiary`.
  - Ist ein anderer Tag als heute gewählt, erscheint rechts der Button **„↶ Heute“**
    (`accent`-Text auf `accent` 15 %).
  - Termine des gewählten Tags: 3 × 16 pt Balken in Kalenderfarbe · Uhrzeit (`body`,
    `textSecondary`, feste Breite) · Titel (`title`). Ganztägige Termine zuerst mit
    „ganztägig“.
  - Leerer Tag: „Keine Termine“ in `textTertiary`.
