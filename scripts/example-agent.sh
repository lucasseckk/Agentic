#!/usr/bin/env bash
# Beispiel für einen eigenen Agent: meldet eine Session an, fragt in der Island um
# Erlaubnis und fällt auf die Konsole zurück, wenn Agentic nicht läuft.
# Vorher in Agentic unter Einstellungen → Agents einen Agent mit derselben Kennung anlegen.
set -u

AGENT="${AGENT:-deploy-bot}"
BRIDGE="${BRIDGE:-/Applications/Agentic.app/Contents/MacOS/agentic-bridge}"
SESSION="$$"

event() { "$BRIDGE" event --agent "$AGENT" --session "$SESSION" --cwd "$PWD" --kind "$1" ${2:+--detail "$2"} || true; }

event started
event toolStarted "deploy"

answer=$("$BRIDGE" request --agent "$AGENT" --session "$SESSION" --cwd "$PWD" \
  --title "Deploy" --detail "Produktion aktualisieren?")
case $? in
  0) ;;
  2) read -r -p "Agentic läuft nicht. Deploy? [y/N] " reply
     [[ "$reply" == y ]] && answer='{"type":"allow"}' || answer='{"type":"deny"}' ;;
  3) echo "Keine Antwort in Agentic, Abbruch."; event ended; exit 1 ;;
  *) echo "agentic-bridge fehlgeschlagen."; event ended; exit 1 ;;
esac

case "$answer" in
  *'"allow"'*|*'"allowAlways"'*) echo "Erlaubt – deploye …" ;;
  *'"denyWithReason"'*) echo "Abgelehnt: $answer" ;;
  *) echo "Abgelehnt." ;;
esac

event stopped
event ended
