# Veröffentlichung

## Zwei Wege zum App-Bundle

| | Entwicklung | Release |
| --- | --- | --- |
| Befehl | `./scripts/build-app.sh` bzw. `install-app.sh` | `./scripts/release.sh` |
| Zertifikat | keins nötig; „Agentic Local Signing“ (`setup-signing.sh`) oder ad hoc | Developer ID Application (Apple Developer Program) |
| Hardened Runtime | nein | ja, mit `Resources/Agentic.entitlements` |
| Notarisierung | nein | ja, Ticket angeheftet |
| Ergebnis | `build/Agentic.app` | `build/Agentic-<Version>.zip` + SHA-256 |

Die Entitlements erlauben unter der Hardened Runtime nur, was die App braucht:
Apple Events (Terminal-Fenster nach vorne holen, Musik steuern) und den Kalender.
Eine Sandbox gibt es bewusst nicht.

Gehärteten Build lokal ausprobieren, ohne Zertifikat:

```sh
AGENTIC_SIGN_IDENTITY=- ./scripts/build-app.sh
```

## Release-Build

Einmalig einrichten:

1. Im Apple Developer Program ein Zertifikat „Developer ID Application“ erzeugen und
   in den Anmelde-Schlüsselbund laden. Prüfen mit
   `security find-identity -v -p codesigning`.
2. Zugangsdaten für die Notarisierung im Schlüsselbund ablegen (App-spezifisches
   Passwort von appleid.apple.com):

   ```sh
   xcrun notarytool store-credentials agentic-notary \
       --apple-id <Apple-ID> --team-id <TEAMID>
   ```

Release bauen:

```sh
export AGENTIC_SIGN_IDENTITY="Developer ID Application: <Name> (<TEAMID>)"
export AGENTIC_NOTARY_PROFILE=agentic-notary
./scripts/release.sh
```

Das Skript baut im Release-Modus, signiert Bridge und App mit Hardened Runtime und
Zeitstempel, prüft beides, reicht das Bundle bei Apple ein und wartet auf das Ergebnis
(bei Ablehnung gibt es das Notarisierungs-Log aus). Danach heftet es das Ticket an,
prüft es mit `stapler validate` und `spctl --assess` und packt das ZIP neu. Die
SHA-256-Prüfsumme gehört in die Release-Notizen.

Vorher `CFBundleShortVersionString` und `CFBundleVersion` in `Resources/Info.plist`
erhöhen. Zugangsdaten liegen nur im Schlüsselbund, nie im Repository.

## CI

`.github/workflows/ci.yml` läuft bei jedem Pull Request und bei jedem Push auf `main`
auf einem macOS-26-Runner:

- `swift build -Xswiftc -warnings-as-errors`: eine Warnung lässt die Prüfung scheitern.
- `swift test`

Der Workflow hat nur Lesezugriff (`permissions: contents: read`) und nutzt keine
Secrets. Pull Requests aus Forks laufen damit ohne Zugriff auf Repository-Geheimnisse.

## Schutz für `main`

### Einrichtungsstand

| Punkt | Stand |
| --- | --- |
| CI-Workflow | eingerichtet |
| PR und grüne CI vor Merge nach `main` | offen: für private Repositories erst mit GitHub Pro verfügbar |
| Force-Push und Löschen von `main` gesperrt | offen: wie oben |
| Secret Scanning | offen: nach der öffentlichen Freigabe aktivieren |
| Code Scanning | offen: nach der öffentlichen Freigabe aktivieren (CodeQL, Swift) |

### Nach der öffentlichen Freigabe

Ruleset für `main` anlegen (PR verpflichtend, CI-Job `build-and-test` muss grün sein,
kein Force-Push, kein Löschen):

```sh
gh api -X POST repos/lucasseckk/Agentic/rulesets --input - <<'JSON'
{
  "name": "main",
  "target": "branch",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
  "rules": [
    { "type": "deletion" },
    { "type": "non_fast_forward" },
    { "type": "pull_request", "parameters": {
        "required_approving_review_count": 0,
        "dismiss_stale_reviews_on_push": false,
        "require_code_owner_review": false,
        "require_last_push_approval": false,
        "required_review_thread_resolution": false } },
    { "type": "required_status_checks", "parameters": {
        "strict_required_status_checks_policy": false,
        "required_status_checks": [{ "context": "build-and-test" }] } }
  ]
}
JSON
```

Secret Scanning mit Push-Schutz einschalten:

```sh
gh api -X PATCH repos/lucasseckk/Agentic --input - <<'JSON'
{ "security_and_analysis": {
    "secret_scanning": { "status": "enabled" },
    "secret_scanning_push_protection": { "status": "enabled" } } }
JSON
```

Code Scanning: unter *Settings → Code security → Code scanning* „CodeQL analysis“
mit der Standardkonfiguration aktivieren.

Danach die Tabelle oben aktualisieren.
