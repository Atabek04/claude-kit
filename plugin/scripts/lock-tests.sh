#!/bin/bash
# Refuses a Write/Edit that removes or changes a line of a test older than the running loop batch; adding is free.
# Inert unless .claude/spec-loop.local exists.
# Marker lines: base=<sha>, unlock=<repo-relative path>. check-test-integrity.sh enforces the same after the batch.
# Test paths come from the project's .claude/spec.env (TEST_PATH); the default fits JVM and JS layouts.

EVENT=$(cat)
FILE=$(printf '%s' "$EVENT" | jq -r '.tool_input.file_path // empty')
[ -z "$FILE" ] && exit 0

DIR=$(dirname "$FILE")
while [ ! -d "$DIR" ] && [ "$DIR" != "/" ]; do DIR=$(dirname "$DIR"); done
ROOT=$(git -C "$DIR" rev-parse --show-toplevel 2> /dev/null) || exit 0
# git resolves symlinks in ROOT, so the repo-relative path is built from git's prefix, never by stripping ROOT.
REL="$(git -C "$DIR" rev-parse --show-prefix)${FILE#"$DIR"/}"
MARKER="$ROOT/.claude/spec-loop.local"
[ -f "$MARKER" ] || exit 0

TEST_PATH='((^|/)src/test/|(^|/)__tests__/|\.test\.[jt]sx?$|\.spec\.[jt]sx?$)'
# shellcheck disable=SC1091
[ -f "$ROOT/.claude/spec.env" ] && . "$ROOT/.claude/spec.env"

printf '%s' "$REL" | grep -qE "$TEST_PATH" || exit 0
grep -qxF "unlock=$REL" "$MARKER" && exit 0

BASE=$(sed -n 's/^base=//p' "$MARKER")
git -C "$ROOT" cat-file -e "$BASE:$REL" 2> /dev/null || exit 0

field() { printf '%s' "$EVENT" | jq -r "$1"; }

keeps_every_line() { ! diff <(printf '%s\n' "$1") <(printf '%s\n' "$2") | grep -q '^<'; }

only_adds_lines() {
    local i count
    case $(field '.tool_name') in
        Write) keeps_every_line "$(cat "$FILE")" "$(field '.tool_input.content // ""')" ;;
        Edit)
            [ -n "$(field '.tool_input.old_string // ""')" ] || return 1
            keeps_every_line "$(field '.tool_input.old_string')" "$(field '.tool_input.new_string // ""')"
            ;;
        MultiEdit)
            count=$(field '.tool_input.edits | length')
            [ "$count" -gt 0 ] || return 1
            for ((i = 0; i < count; i++)); do
                keeps_every_line "$(field ".tool_input.edits[$i].old_string")" \
                    "$(field ".tool_input.edits[$i].new_string")" || return 1
            done
            ;;
        *) return 1 ;;
    esac
}
only_adds_lines && exit 0

jq -n --arg reason "$REL predates this batch: adding lines is free, but this edit removes or changes one. A failing old test means the code is wrong or the spec contradicts it: fix the code, or stop and report RESULT: STOP. Never edit the test to pass." '{
    hookSpecificOutput: {
        hookEventName: "PreToolUse",
        permissionDecision: "deny",
        permissionDecisionReason: $reason
    }
}'
exit 2
