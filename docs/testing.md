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

## PR-Meldung

Einen PR öffnen, an dem man beteiligt ist (nach dem App-Start): Innerhalb etwa einer Minute
erscheint er im Menü unter der Notch. Hovern darf die Island nicht aufklappen. ✕ blendet aus,
„Anzeigen“ öffnet den PR im Browser, „Mergen“ fragt erst nach und macht dann einen Squash-Merge
samt Löschen des Branches.
