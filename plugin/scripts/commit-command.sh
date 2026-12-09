#!/bin/bash
# PreToolUse Bash hook: checks the message of every `git commit` in the command before it runs: one line, only an
# `Action:` line may follow, no AI attribution, no command substitution; type and scope come from commit-msg.sh.
# Subject cap: commit_max_subject in <repo>/.claude/comment-rules (default 72, 0 = none). Needs python3, else allows.

EVENT=$(cat)
CMD=$(jq -r '.tool_input.command // empty' <<< "$EVENT")
grep -qE '(^|[;&|(`[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+commit([[:space:]]|$)' <<< "$CMD" || exit 0
command -v python3 > /dev/null 2>&1 || exit 0

CWD=$(jq -r '.cwd // empty' <<< "$EVENT")
ROOT=$(git -C "${CWD:-.}" rev-parse --show-toplevel 2> /dev/null || true)
MAX=72
if [ -n "$ROOT" ] && [ -f "$ROOT/.claude/comment-rules" ]; then
    CFG=$(sed -n 's/^[[:space:]]*commit_max_subject=\([0-9][0-9]*\)[[:space:]]*$/\1/p' "$ROOT/.claude/comment-rules" | head -n 1)
    [ -n "$CFG" ] && MAX=$CFG
fi

MSG_DIR=$(mktemp -d)
trap 'rm -rf "$MSG_DIR"' EXIT

SCRIPTS=$(cd "$(dirname "$0")" && pwd)
REASON=$(cd "${CWD:-.}" 2> /dev/null || true; python3 -I "$SCRIPTS/commit-command.py" "$CMD" "$MAX" "$MSG_DIR")

if [ -z "$REASON" ]; then
    for msg in "$MSG_DIR"/*.msg; do
        [ -f "$msg" ] || continue
        REASON=$("$SCRIPTS/commit-msg.sh" "$msg" 2>&1) && REASON=""
        [ -n "$REASON" ] && break
    done
fi

[ -z "$REASON" ] && exit 0
jq -n --arg reason "$REASON" '{
    hookSpecificOutput: {
        hookEventName: "PreToolUse",
        permissionDecision: "deny",
        permissionDecisionReason: $reason
    }
}'
exit 0
