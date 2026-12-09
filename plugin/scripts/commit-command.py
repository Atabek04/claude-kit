# Run by commit-command.sh with: <command> <max subject> <out dir>. Prints why the command's commits are refused, or
# writes each commit's subject to <out dir>/<n>.msg. Its own file because bash 3.2 (macOS /bin/bash) misparses a
# heredoc inside $( ) that holds a lone backtick.
import os
import re
import shlex
import sys

cmd, max_subject, out_dir = sys.argv[1], int(sys.argv[2] or 0), sys.argv[3]
ATTRIBUTION = re.compile(r"co-authored-by|generated with|\U0001F916", re.IGNORECASE)
ACTION = re.compile(r"Action: \S[^\n]*")
SEPARATORS = set("&|;\n")
MESSAGE_FLAG = re.compile(r"-[A-Za-z]*m|--message")
SUBSTITUTION = re.compile(r"\$\(|`")
GIT_COMMIT = re.compile(r"\bgit\b.*\bcommit\b", re.DOTALL)
SUBSTITUTED = "Commit message built by command substitution cannot be checked. Pass it as one literal -m \"...\"."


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
        takes_message = MESSAGE_FLAG.fullmatch(t)
        if (takes_message or t in ("-F", "--file")) and i + 1 < len(segment):
            if takes_message:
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
else:
    lexer = shlex.shlex(cmd.replace("\\\n", " "), posix=True, punctuation_chars="&|;\n")
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    try:
        tokens = list(lexer)
    except ValueError:
        if SUBSTITUTION.search(cmd):
            print(SUBSTITUTED)
        sys.exit()
    segment = []
    for t in tokens + ["\n"]:
        if set(t) <= SEPARATORS:
            text = " ".join(segment)
            if SUBSTITUTION.search(text) and GIT_COMMIT.search(text):
                print(SUBSTITUTED)
                sys.exit()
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
