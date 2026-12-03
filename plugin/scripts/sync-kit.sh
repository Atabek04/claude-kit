#!/bin/bash
# SessionStart(startup): fast-forwards the kit clone, then reports only what needs attention as one context line.
# Always exits 0. The network step is bounded by KIT_SYNC_TIMEOUT seconds (default 10).

KIT="${CLAUDE_KIT:-$HOME/claude-kit}"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
LIMIT_SECONDS="${KIT_SYNC_TIMEOUT:-10}"

NOTES=""
note() {
    NOTES="${NOTES:+$NOTES; }$1"
}

# macOS has no timeout(1), so the child is polled and killed with its own children (ssh) at the limit.
run_bounded() {
    local limit_ticks=$(($1 * 5)) ticks=0 pid
    shift
    "$@" > /dev/null 2>&1 &
    pid=$!
    while kill -0 "$pid" 2> /dev/null; do
        if [ "$ticks" -ge "$limit_ticks" ]; then
            pkill -P "$pid" 2> /dev/null
            kill "$pid" 2> /dev/null
            break
        fi
        sleep 0.2
        ticks=$((ticks + 1))
    done
    wait "$pid" 2> /dev/null
}

check_clone() {
    local before after behind ahead dirty
    if ! git -C "$KIT" rev-parse --git-dir > /dev/null 2>&1; then
        note "the kit clone is missing at $KIT; clone Atabek04/claude-kit there and run its install.sh"
        return
    fi

    before=$(git -C "$KIT" rev-parse --short HEAD 2> /dev/null)
    GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh} -o BatchMode=yes -o ConnectTimeout=8" \
        run_bounded "$LIMIT_SECONDS" git -C "$KIT" pull --ff-only --quiet
    after=$(git -C "$KIT" rev-parse --short HEAD 2> /dev/null)

    read -r ahead behind < <(git -C "$KIT" rev-list --left-right --count 'HEAD...@{u}' 2> /dev/null || echo "0 0")
    dirty=$(git -C "$KIT" status --porcelain 2> /dev/null | wc -l | tr -d ' ')

    if [ "${ahead:-0}" -gt 0 ] && [ "${behind:-0}" -gt 0 ]; then
        note "$KIT has diverged from origin ($ahead local, $behind remote commits); it needs a rebase before it can sync"
    elif [ "${behind:-0}" -gt 0 ]; then
        note "$KIT is $behind commits behind origin and could not fast-forward (local changes in the way?)"
    elif [ "${ahead:-0}" -gt 0 ]; then
        note "$KIT has $ahead unpushed commits; offer to push them"
    fi
    if [ "$dirty" -gt 0 ]; then
        note "$KIT has $dirty files with uncommitted changes; offer to commit and push them"
    fi
    if [ -n "$before" ] && [ "$before" != "$after" ]; then
        note "$KIT pulled to $after; rule changes take effect next session"
    fi
}

check_checkpoint() {
    local seen_file="$CLAUDE_DIR/kit-seen" seen head count actions action_lines
    git -C "$KIT" rev-parse --git-dir > /dev/null 2>&1 || return
    head=$(git -C "$KIT" rev-parse HEAD 2> /dev/null)
    if [ ! -f "$seen_file" ]; then
        mkdir -p "$CLAUDE_DIR" && printf '%s\n' "$head" > "$seen_file"
        return
    fi
    seen=$(head -n1 "$seen_file")
    [ "$seen" = "$head" ] && return

    if ! git -C "$KIT" merge-base --is-ancestor "$seen" "$head" 2> /dev/null; then
        note "the kit checkpoint ${seen:0:7} is not an ancestor of ${head:0:7} (history rewritten?); review the kit, then run $KIT/plugin/scripts/kit-ack.sh"
        return
    fi
    count=$(git -C "$KIT" rev-list --count "$seen..$head")
    action_lines=$(git -C "$KIT" log --format=%B "$seen..$head" | grep '^Action: ' | cut -c9-)
    actions=0
    [ -n "$action_lines" ] && actions=$(printf '%s\n' "$action_lines" | wc -l | tr -d ' ')
    note "kit moved ${seen:0:7}..${head:0:7}, $count commits, $actions Action; summarise git log and git diff --stat for the range (Action first), apply nothing silently, run $KIT/plugin/scripts/kit-ack.sh only after the user accepts"
    if [ "$actions" -gt 0 ]; then
        note "Action: $(printf '%s\n' "$action_lines" | head -3 | paste -sd'|' -)"
    fi
}

check_wiring() {
    local import_line="@$KIT/CLAUDE.md" tilde_line="@~/claude-kit/CLAUDE.md"
    if ! grep -qxF -e "$tilde_line" -e "$import_line" "$CLAUDE_DIR/CLAUDE.md" 2> /dev/null; then
        note "$CLAUDE_DIR/CLAUDE.md lacks the $tilde_line import; run $KIT/install.sh"
    fi
    if [ ! -L "$CLAUDE_DIR/rules/kit" ] || [ ! -d "$CLAUDE_DIR/rules/kit" ]; then
        note "the $CLAUDE_DIR/rules/kit symlink to $KIT/rules is missing; run $KIT/install.sh"
    fi
}

# The plugin runs from Claude Code's cache, not the clone: a pull does not install new skills, hooks or scripts.
check_plugin() {
    local installed head
    command -v jq > /dev/null 2>&1 || return
    installed=$(jq -r '.plugins["kit@claude-kit"][0].gitCommitSha // empty' \
        "$CLAUDE_DIR/plugins/installed_plugins.json" 2> /dev/null)
    head=$(git -C "$KIT" rev-parse HEAD 2> /dev/null)
    if [ -z "$installed" ] || [ -z "$head" ] || [ "$installed" = "$head" ]; then
        return
    fi
    git -C "$KIT" diff --quiet "$installed" "$head" -- plugin 2> /dev/null && return
    note "the installed kit plugin is ${installed:0:7}, the clone's plugin/ differs at ${head:0:7}; run 'claude plugin update kit@claude-kit' and restart, or new skills stay unavailable"
}

check_shadowed() {
    local skill names=""
    for skill in "$KIT"/plugin/skills/*/; do
        [ -e "$CLAUDE_DIR/skills/$(basename "$skill")" ] && names="$names $(basename "$skill")"
    done
    [ -n "$names" ] && note "personal skills shadow kit skills:$names; run $KIT/install.sh to move them aside"
}

emit() {
    [ -z "$NOTES" ] && return
    if command -v jq > /dev/null 2>&1; then
        jq -nc --arg context "claude-kit: $NOTES" \
            '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $context}}'
    else
        printf 'claude-kit: %s\n' "$NOTES"
    fi
}

check_clone
check_checkpoint
check_wiring
check_plugin
check_shadowed
emit
exit 0
