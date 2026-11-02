# Manuell testen

Schnelltests gegen die installierte App (`/Applications/Agentic.app`), ohne echten Agent.

## Anfrage

```sh
BRIDGE=/Applications/Agentic.app/Contents/MacOS/agentic-bridge
"$BRIDGE" request --agent claude --session test --cwd "$PWD" \
  --title Bash --detail "git push origin feat/test"
echo "exit=$?"
```

Unter der Notch erscheint das Anfrage-Menü. Die Bridge gibt die Antwort als JSON aus:
`{"type":"allow"}` bei Ja, `{"type":"deny"}` bei Nein. Exit-Code 0 heißt beantwortet, 3 heißt
Zeit abgelaufen. Mit `--agent codex` testet man den Codex-Tab.

## Merge-Meldung

Einen PR mergen, an dem man beteiligt ist: Innerhalb etwa einer Minute erscheint die
Merge-Meldung unter der Notch. Merges von vor dem App-Start bleiben still.
