#!/bin/bash
# PreToolUse Bash hook: checks the message of every `git commit` in the command before it runs: one line, only an
# `Action:` line may follow, no AI attribution, no command substitution; type and scope come from commit-msg.sh.
# Subject cap: commit_max_subject in <repo>/.claude/comment-rules (default 72, 0 = none). Needs python3, else allows.

EVENT=$(cat)
CMD=$(jq -r '.tool_input.command // empty' <<< "$EVENT")
grep -qE '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+commit([[:space:]]|$)' <<< "$CMD" || exit 0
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

REASON=$(cd "${CWD:-.}" 2> /dev/null; python3 -I - "$CMD" "$MAX" "$MSG_DIR" << 'PY'
import os
import re
import shlex
import sys

cmd, max_subject, out_dir = sys.argv[1], int(sys.argv[2] or 0), sys.argv[3]
ATTRIBUTION = re.compile(r"co-authored-by|generated with|\U0001F916", re.IGNORECASE)
ACTION = re.compile(r"Action: \S[^\n]*")
SEPARATORS = set("&|;\n")


def without_action(messages):
    if len(messages) == 2 and ACTION.fullmatch(messages[1].strip("\n")):
        return messages[:1]
    if len(messages) == 1:
        subject, sep, body = messages[0].strip("\n").partition("\n\n")
        if sep and ACTION.fullmatch(body):
            return [subject]
    return messages


def commit_messages(segment):
    start = next((i for i, t in enumerate(segment) if t == "commit" and "git" in segment[max(0, i - 3):i]), None)
    if start is None:
        return None
    messages = []
    i = start + 1
    while i < len(segment):
        t = segment[i]
        if t in ("-m", "--message", "-F", "--file") and i + 1 < len(segment):
            if t in ("-m", "--message"):
                messages.append(segment[i + 1])
            else:
                try:
                    messages.append(open(segment[i + 1], encoding="utf-8").read())
                except OSError:
                    pass
            i += 2
            continue
        if t.startswith("--message="):
            messages.append(t.split("=", 1)[1])
        elif t.startswith("-m") and len(t) > 2:
            messages.append(t[2:])
        i += 1
    return messages


def violation(messages):
    text = "\n".join(messages).strip("\n")
    if ATTRIBUTION.search(text):
        return "AI attribution in the commit message. Remove the Co-Authored-By / Generated-with trailer."
    messages = without_action(messages)
    text = "\n".join(messages).strip("\n")
    if len(messages) > 1 or "\n" in text:
        return "Commit messages are a single line: one -m, no body, no trailers (only an `Action:` line may follow)."
    if max_subject and len(text) > max_subject:
        return f"Subject is {len(text)} characters; the limit is {max_subject}: `{text}`"
    return None


commits = []
heredoc = re.search(r"\$\(cat <<-?\s*'?(\w+)'?\n(.*?)\n\s*\1\s*\n?\s*\)", cmd, re.DOTALL)
if heredoc:
    commits.append([heredoc.group(2)])
elif "$(" in cmd or "`" in cmd:
    print("Commit message built by command substitution cannot be checked. Pass it as one literal -m \"...\".")
    sys.exit()
else:
    lexer = shlex.shlex(cmd.replace("\\\n", " "), posix=True, punctuation_chars="&|;\n")
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    try:
        tokens = list(lexer)
    except ValueError:
        sys.exit()
    segment = []
    for t in tokens + ["\n"]:
        if set(t) <= SEPARATORS:
            messages = commit_messages(segment)
            if messages:
                commits.append(messages)
            segment = []
        else:
            segment.append(t)

for n, messages in enumerate(commits):
    reason = violation(messages)
    if reason:
        print(reason)
        sys.exit()
    with open(os.path.join(out_dir, f"{n}.msg"), "w", encoding="utf-8") as f:
        f.write(without_action(messages)[0])
PY
)

if [ -z "$REASON" ]; then
    for msg in "$MSG_DIR"/*.msg; do
        [ -f "$msg" ] || continue
        REASON=$("$(dirname "$0")/commit-msg.sh" "$msg" 2>&1) && REASON=""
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
