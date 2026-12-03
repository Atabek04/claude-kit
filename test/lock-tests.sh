#!/bin/bash
# shellcheck disable=SC2154
# Cases for plugin/scripts/lock-tests.sh. Sourced by run.sh, which provides ROOT, WORK, new_repo and the assert helpers.

LOCK_SCRIPT="$ROOT/plugin/scripts/lock-tests.sh"

run_lock() {
    LOCK_OUT=$(jq -nc --arg path "$1" '{tool_name: "Edit", tool_input: {file_path: $path}}' | "$LOCK_SCRIPT" 2>&1)
    LOCK_STATUS=$?
}

run_lock_tests_cases() {
    local r="$WORK/lock" base
    new_repo "$r"
    mkdir -p "$r/src/test" "$r/src/main" "$r/.claude"
    printf 'old\n' > "$r/src/test/OldTest.kt"
    printf 'code\n' > "$r/src/main/App.kt"
    git -C "$r" add -A
    git -C "$r" commit -q -m "test: seed"
    base=$(git -C "$r" rev-parse HEAD)
    printf 'new\n' > "$r/src/test/NewTest.kt"

    run_lock "$r/src/test/OldTest.kt"
    assert_eq "lock-tests allow: no marker, old test editable" "0|" "$LOCK_STATUS|$LOCK_OUT"

    printf 'base=%s\n' "$base" > "$r/.claude/spec-loop.local"
    run_lock "$r/src/test/OldTest.kt"
    assert_eq "lock-tests deny: old test during the loop exits 2" "2" "$LOCK_STATUS"
    assert_has "lock-tests deny: old test gets a deny decision" "$LOCK_OUT" '"permissionDecision": "deny"'
    ln -s "$r" "$WORK/lock-link"
    run_lock "$WORK/lock-link/src/test/OldTest.kt"
    assert_eq "lock-tests deny: old test reached through a symlinked checkout" "2" "$LOCK_STATUS"
    run_lock "$r/src/test/NewTest.kt"
    assert_eq "lock-tests allow: test newer than base" "0|" "$LOCK_STATUS|$LOCK_OUT"
    run_lock "$r/src/main/App.kt"
    assert_eq "lock-tests allow: production code" "0|" "$LOCK_STATUS|$LOCK_OUT"

    printf 'unlock=src/test/OldTest.kt\n' >> "$r/.claude/spec-loop.local"
    run_lock "$r/src/test/OldTest.kt"
    assert_eq "lock-tests allow: unlocked old test" "0|" "$LOCK_STATUS|$LOCK_OUT"
}
