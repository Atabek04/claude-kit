#!/bin/bash
# Stop hook: a final message that links a desktop session must rest on a read of it made in this turn.
# Needs jq and python3, else allows. Blocks once per stop; docs/gates.md § "The session-state gate".

EVENT=$(cat)
case $EVENT in *'(#local_'*) ;; *) exit 0 ;; esac
[ "$(jq -r '.stop_hook_active // false' <<< "$EVENT")" = true ] && exit 0
command -v python3 > /dev/null 2>&1 || exit 0

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
UNREAD=$(printf '%s' "$EVENT" | python3 -I "$SCRIPT_DIR/session-state-gate.py" 2> /dev/null) || exit 0
[ -z "$UNREAD" ] && exit 0

jq -n --arg ids "$UNREAD" '{
    decision: "block",
    reason: ("Your message links sessions whose state you did not read in this turn: " + $ids + ". " +
        "Call list_sessions for their state. Before you say that one is empty, finished or safe to remove, " +
        "also read its transcript with list_events: git shows files, not findings that exist only in its chat. " +
        "Then send the message again, corrected where the read differs. A status from an earlier turn is stale.")
}'
