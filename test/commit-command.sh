#!/bin/bash
# shellcheck disable=SC2154
# Cases for plugin/scripts/commit-command.sh. Sourced by run.sh, which provides ROOT, WORK, new_repo, asserts.

COMMIT_GATE="$ROOT/plugin/scripts/commit-command.sh"

run_commit_gate() {
    COMMIT_OUT=$(jq -nc --arg cmd "$2" --arg cwd "$1" '{tool_name: "Bash", cwd: $cwd, tool_input: {command: $cmd}}' \
        | "$COMMIT_GATE" 2>&1)
}

commit_allow() {
    run_commit_gate "$1" "$3"
    assert_eq "commit-command allow: $2" "" "$COMMIT_OUT"
}

commit_deny() {
    run_commit_gate "$1" "$3"
    assert_has "commit-command deny: $2" "$COMMIT_OUT" "$4"
}

run_commit_command_cases() {
    local r="$WORK/commitgate" long
    new_repo "$r"
    long="feat: $(printf 'x%.0s' $(seq 1 70))"

    commit_allow "$r" "not a commit" 'git status'
    commit_allow "$r" "one line" 'git commit -m "fix(api): reject a second hold"'
    commit_allow "$r" "Action line as a second -m" 'git commit -m "feat: x" -m "Action: run install.sh"'
    commit_allow "$r" "kit type perf" 'git commit -m "perf: cache the slot list"'
    commit_allow "$r" "git -C chain" 'git -C /tmp/x add a && git -C /tmp/x commit -q -m "docs: y"'
    commit_deny "$r" "no type" 'git commit -m "update stuff"' "subject must be"
    commit_deny "$r" "body" 'git commit -m "feat: x" -m "more words"' "single line"
    commit_deny "$r" "attribution" 'git commit -m "feat: x" -m "Co-Authored-By: Claude"' "AI attribution"
    commit_deny "$r" "command substitution" 'git commit -m "$(cat msg)x"' "command substitution"
    commit_allow "$r" "substitution after the commit" 'git commit -m "feat: x" && sha=$(git rev-parse HEAD); echo "`date`"'
    commit_allow "$r" "substitution before the commit" 'd="$(mktemp -d)"
git add a && git commit -qam "docs: y"'
    commit_deny "$r" "substitution in a later commit" 'echo "$(date)" && git commit -qam "feat: $(cat msg)"' "command substitution"
    commit_deny "$r" "backtick in the message" 'git commit -m "feat: `cat msg`"' "command substitution"
    commit_deny "$r" "commit inside a substitution" 'out="$(git commit -m oops)"' "command substitution"
    commit_deny "$r" "substitution that cannot be parsed" "git commit -m \"feat: \$(cat msg)" "command substitution"
    commit_deny "$r" "bad message beside a substitution" 'git commit -m "oops" && sha=$(git rev-parse HEAD)' "subject must be"
    commit_deny "$r" "message after combined flags" 'git commit -qam "oops"' "subject must be"
    commit_deny "$r" "second commit in a chain" 'git commit -m "feat: a" && git commit -m "oops"' "subject must be"
    commit_deny "$r" "subject over 72" "git commit -m \"$long\"" "the limit is 72"

    mkdir -p "$r/.claude"
    printf 'commit_max_subject=0\n' > "$r/.claude/comment-rules"
    commit_allow "$r" "project lifts the cap" "git commit -m \"$long\""
    rm -f "$r/.claude/comment-rules"
}
