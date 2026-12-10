#!/bin/bash
# shellcheck disable=SC2154
# Cases for plugin/scripts/lock-tests.sh and check-test-integrity.sh. Sourced by run.sh, which provides ROOT, WORK,
# new_repo and the assert helpers.

LOCK_SCRIPT="$ROOT/plugin/scripts/lock-tests.sh"
INTEGRITY_SCRIPT="$ROOT/plugin/scripts/check-test-integrity.sh"

run_lock_event() {
    LOCK_OUT=$(printf '%s' "$1" | "$LOCK_SCRIPT" 2>&1)
    LOCK_STATUS=$?
}

run_lock() {
    run_lock_event "$(jq -nc --arg path "$1" '{tool_name: "Edit", tool_input: {file_path: $path}}')"
}

lock_edit() {
    run_lock_event "$(jq -nc --arg path "$1" --arg old "$2" --arg new "$3" \
        '{tool_name: "Edit", tool_input: {file_path: $path, old_string: $old, new_string: $new}}')"
}

lock_write() {
    run_lock_event "$(jq -nc --arg path "$1" --arg content "$2" \
        '{tool_name: "Write", tool_input: {file_path: $path, content: $content}}')"
}

lock_multi_edit() {
    run_lock_event "$(jq -nc --arg path "$1" --arg second "$2" '{tool_name: "MultiEdit", tool_input: {file_path: $path,
        edits: [{old_string: "old", new_string: "old\nadded"}, {old_string: "second", new_string: $second}]}}')"
}

run_lock_addition_cases() {
    local test_file="$1"
    lock_edit "$test_file" $'old\nsecond' $'old\nadded\nsecond'
    assert_eq "lock-tests allow: edit only adds lines" "0|" "$LOCK_STATUS|$LOCK_OUT"
    lock_edit "$test_file" $'old\nsecond' $'old\nchanged\nadded'
    assert_eq "lock-tests deny: edit changes a line" "2" "$LOCK_STATUS"
    lock_edit "$test_file" $'old\nsecond' "old"
    assert_eq "lock-tests deny: edit removes a line" "2" "$LOCK_STATUS"
    lock_edit "$test_file" "old" "old || true"
    assert_eq "lock-tests deny: edit weakens a line in place" "2" "$LOCK_STATUS"
    lock_write "$test_file" $'old\nsecond\nadded\n'
    assert_eq "lock-tests allow: write keeps every old line" "0|" "$LOCK_STATUS|$LOCK_OUT"
    lock_write "$test_file" $'old\nadded\n'
    assert_eq "lock-tests deny: write drops an old line" "2" "$LOCK_STATUS"
    lock_multi_edit "$test_file" $'second\nadded'
    assert_eq "lock-tests allow: multi-edit only adds lines" "0|" "$LOCK_STATUS|$LOCK_OUT"
    lock_multi_edit "$test_file" "changed"
    assert_eq "lock-tests deny: one edit of a multi-edit changes a line" "2" "$LOCK_STATUS"
}

run_integrity() {
    INTEGRITY_OUT=$(cd "$1" && bash "$INTEGRITY_SCRIPT" "$2" 2>&1)
    INTEGRITY_STATUS=$?
}

run_test_integrity_cases() {
    local r="$WORK/integrity" base
    new_repo "$r"
    mkdir -p "$r/src/test" "$r/src/main/db"
    printf 'old\nsecond\n' > "$r/src/test/OldTest.kt"
    printf 'code\n' > "$r/src/main/App.kt"
    git -C "$r" add -A
    git -C "$r" commit -q -m "test: seed"
    base=$(git -C "$r" rev-parse HEAD)

    printf 'alter\n' > "$r/src/main/db/V2__x.sql"
    run_integrity "$r" "$base"
    assert_eq "test-integrity allow: SQL alone needs no test" "0" "$INTEGRITY_STATUS"
    printf 'changed\n' > "$r/src/main/App.kt"
    run_integrity "$r" "$base"
    assert_has "test-integrity deny: code beside SQL needs a test" "$INTEGRITY_OUT" "FAIL code without tests"

    printf 'old\nadded\nsecond\n' > "$r/src/test/OldTest.kt"
    run_integrity "$r" "$base"
    assert_eq "test-integrity allow: an old test that gained lines" "0" "$INTEGRITY_STATUS"
    printf 'old\nchanged\n' > "$r/src/test/OldTest.kt"
    run_integrity "$r" "$base"
    assert_has "test-integrity deny: an old test with a changed line" "$INTEGRITY_OUT" "FAIL locked test changed"
    git -C "$r" commit -q -am "test: change"
    printf 'old\nsecond\n' > "$r/src/test/OldTest.kt"
    run_integrity "$r" "$base"
    assert_has "test-integrity deny: a committed change undone only on disk" "$INTEGRITY_OUT" "FAIL locked test changed"
}

run_lock_tests_cases() {
    local r="$WORK/lock" base
    new_repo "$r"
    mkdir -p "$r/src/test" "$r/src/main" "$r/.claude"
    printf 'old\nsecond\n' > "$r/src/test/OldTest.kt"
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

    run_lock_addition_cases "$r/src/test/OldTest.kt"

    printf 'unlock=src/test/OldTest.kt\n' >> "$r/.claude/spec-loop.local"
    run_lock "$r/src/test/OldTest.kt"
    assert_eq "lock-tests allow: unlocked old test" "0|" "$LOCK_STATUS|$LOCK_OUT"
}
