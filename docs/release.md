# Veröffentlichung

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
