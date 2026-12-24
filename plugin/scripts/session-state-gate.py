"""Reads a Stop event on stdin and prints the linked session ids that no tool call or prompt of this turn covers."""

import json
import os
import re
import sys

SESSION_ID = r"local_[0-9a-fA-F-]{36}"
COVERS_ALL = ("__list_sessions", "__start_session")
COVERS_ONE = ("__list_events", "__get_session")


def content_of(row):
    content = (row.get("message") or {}).get("content")
    return [{"type": "text", "text": content}] if isinstance(content, str) else content or []


def starts_turn(row, blocks):
    if row.get("type") != "user" or any(b.get("type") == "tool_result" for b in blocks):
        return False
    return "promptSource" in row or not (row.get("isMeta") or row.get("isCompactSummary"))


def current_turn(path):
    """Tool calls and the prompt text of the last turn; no turn start found means None."""
    calls, prompt = [], None
    with open(os.path.expanduser(path), encoding="utf-8") as transcript:
        for line in transcript:
            try:
                row = json.loads(line)
            except ValueError:
                continue
            if row.get("isSidechain"):
                continue
            blocks = content_of(row)
            if starts_turn(row, blocks):
                calls, prompt = [], " ".join(b.get("text", "") for b in blocks)
            elif row.get("type") == "assistant":
                calls += [b for b in blocks if b.get("type") == "tool_use"]
    return None if prompt is None else (calls, prompt)


def main():
    event = json.load(sys.stdin)
    linked = set(re.findall(r"\]\(#(" + SESSION_ID + r")\)", event.get("last_assistant_message") or ""))
    turn = current_turn(event["transcript_path"]) if linked else None
    if turn is None:
        return
    calls, prompt = turn
    covered = set(re.findall(r'(?:\(|from=")(' + SESSION_ID + r')[)"]', prompt))
    for call in calls:
        name = call.get("name", "")
        if name.endswith(COVERS_ALL):
            return
        if name.endswith(COVERS_ONE):
            covered.add((call.get("input") or {}).get("session_id"))
    print(", ".join(sorted(linked - covered)))


main()
