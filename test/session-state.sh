#!/bin/bash
# shellcheck disable=SC2154
# Cases for plugin/scripts/session-state-gate.sh. Sourced by run.sh, which provides ROOT, WORK and the assert helpers.

LANE_A=local_00000000-0000-4000-8000-00000000000a
LANE_B=local_00000000-0000-4000-8000-00000000000b

prompt_row() {
    jq -cn --arg t "$1" '{type: "user", promptSource: "typed", message: {content: $t}}'
}

call_row() {
    jq -cn --arg n "$1" --arg id "$2" \
        '{type: "assistant", message: {content: [{type: "tool_use", name: $n, input: {session_id: $id}}]}}'
}

result_row() {
    jq -cn --arg t "$1" '{type: "user", message: {content: [{type: "tool_result", content: $t}]}}'
}

session_state_case() {
    local want=$1 name=$2 message=$3 active=${4:-false} out got
    out=$(jq -n --arg m "$message" --arg p "$WORK/turn.jsonl" --argjson a "$active" \
        '{hook_event_name: "Stop", stop_hook_active: $a, last_assistant_message: $m, transcript_path: $p}' |
        "$ROOT/plugin/scripts/session-state-gate.sh")
    got=allow
    [ "$(jq -r '.decision // empty' <<< "$out")" = block ] && got=deny
    if [ "$got" = "$want" ]; then ok "session-state $want: $name"; else bad "session-state: $name" "want $want, got $got"; fi
    STATE_OUT=$out
}

run_session_state_cases() {
    local list=mcp__ccd_session_mgmt__list_sessions events=mcp__ccd_session_mgmt__list_events
    local one="[Lane A](#$LANE_A) is safe to remove." both="[Lane A](#$LANE_A) and [Lane B](#$LANE_B) are done."

    { prompt_row "status?"; call_row "$list" ""; prompt_row "can I remove it?"; call_row Bash ""; result_row clean; } > "$WORK/turn.jsonl"
    session_state_case deny "only git was read, the list is from an earlier turn" "$one"
    assert_has "session-state: names the unread session" "$STATE_OUT" "$LANE_A"
    session_state_case allow "no session is linked" "Lane A is done."
    session_state_case allow "already continued by a stop hook" "$one" true

    { prompt_row "status?"; call_row "$list" ""; result_row "[]"; } > "$WORK/turn.jsonl"
    session_state_case allow "all sessions listed in this turn" "$both"

    { prompt_row "status?"; call_row "$events" "$LANE_A"; result_row x; } > "$WORK/turn.jsonl"
    session_state_case allow "the linked session was read" "$one"
    session_state_case deny "one of two linked sessions was read" "$both"
    assert_lacks "session-state: leaves out the session that was read" "$STATE_OUT" "$LANE_A"

    prompt_row "The session \"Lane A\" you started ($LANE_A) finished a turn." > "$WORK/turn.jsonl"
    session_state_case allow "the prompt is that session's own report" "$one"
    prompt_row "Linked sessions now: lane-a = $LANE_A (idle)" > "$WORK/turn.jsonl"
    session_state_case deny "the prompt only lists the session" "$one"

    rm -f "$WORK/turn.jsonl"
    session_state_case allow "no transcript to judge" "$one"
}
