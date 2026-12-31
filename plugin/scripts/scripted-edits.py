#!/usr/bin/env python3
"""Bash hook for scripted file edits: snapshot before, changed-file report after, deny what git cannot restore.

Runs on PreToolUse, PostToolUse and PostToolUseFailure. Why, and what it misses: docs/gates.md.
"""

import glob
import json
import os
import re
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field

UNKNOWN = "\0"
QUOTED_DOLLAR = "\1"
OPERATORS = ("<<<", "<<-", "&>>", "<<", ">>", ">|", "&>", ">&", "<&", "&&", "||", ";;", ";", "|", "&", "(", ")", "<", ">", "\n")
OVERWRITES = {">", ">|", "&>"}
REDIRECTS = OVERWRITES | {">>", "&>>", ">&", "<&", "<", "<<<"}
PREFIXES = {"sudo", "env", "command", "time", "nohup", "exec", "then", "do", "else", "!", "{"}
SHELLS = {"bash", "sh", "zsh"}
WRITERS = {"cat", "echo", "printf", "tee"}
INTERPRETER = re.compile(r"(?:python[\d.]*|ruby|node|deno|php)$")
SCRIPT_WRITE = re.compile(
    r"\.write(?:_text|_bytes|lines)?\(|writeFile|File\.write|file_put_contents|open\([^)]*['\"][wa]b?\+?['\"]"
)
STRING = r"[rbfRBF]{0,2}(?P<quote>['\"])(?P<path>[^'\"\n]+)(?P=quote)"
LITERAL_WRITES = (
    re.compile(r"\bopen\(\s*" + STRING + r"\s*,\s*(?:mode\s*=\s*)?['\"]w"),
    re.compile(r"\bPath\(\s*" + STRING + r"\s*\)\.write_"),
    re.compile(r"\bwriteFileSync\(\s*" + STRING),
)
ASSIGNMENT = re.compile(
    r"(?:^|[;\n])\s*(?P<name>\w+)\s*=\s*(?:[\w.]*(?:Path|expanduser)\(\s*)?" + STRING + r"\s*\)?[^\n;]*"
)
MAX_LISTED = 20
GIT_TIMEOUT_SECONDS = 15


@dataclass
class Command:
    directory: str
    words: list = field(default_factory=list)
    overwritten: list = field(default_factory=list)
    heredocs: list = field(default_factory=list)


@dataclass
class Edit:
    """What a command may write: paths it surely overwrites, and directories whose repository it may touch."""

    targets: set = field(default_factory=set)
    directories: set = field(default_factory=set)
    in_place: bool = False


def tokens(text):
    """Shell tokens as (kind, text); kind is word, op or heredoc. Quotes are removed, `$(...)` stays one word."""
    position, word, pending = 0, None, []
    while position < len(text):
        char = text[position]
        operator = next((op for op in OPERATORS if text.startswith(op, position)), None)
        if operator:
            if word is not None and not (operator[0] in "<>" and word.isdigit()):
                yield "word", word
            word = None
            position += len(operator)
            if operator in ("<<", "<<-"):
                match = re.compile(r"[ \t]*(['\"]?)([^\s'\";|&<>()]+)\1").match(text, position)
                if match:
                    pending.append((match.group(2), bool(match.group(1))))
                    position = match.end()
                continue
            yield "op", operator
            if operator == "\n":
                for delimiter, quoted in pending:
                    end = re.compile(r"^[ \t]*" + re.escape(delimiter) + r"[ \t]*$", re.M).search(text, position)
                    body = text[position : end.start() if end else len(text)]
                    yield "heredoc", body.replace("$", QUOTED_DOLLAR) if quoted else body
                    position = end.end() if end else len(text)
                pending = []
        elif char in " \t\r":
            if word is not None:
                yield "word", word
            word = None
            position += 1
        elif char == "#" and word is None:
            end = text.find("\n", position)
            position = len(text) if end < 0 else end
        elif char == "'":
            end = text.find("'", position + 1)
            end = len(text) if end < 0 else end
            word = (word or "") + text[position + 1 : end].replace("$", QUOTED_DOLLAR)
            position = end + 1
        elif char == '"':
            position += 1
            word = word or ""
            while position < len(text) and text[position] != '"':
                if text[position] == "\\" and text[position + 1 : position + 2] in ('"', "\\", "$", "`"):
                    position += 1
                    word += QUOTED_DOLLAR if text[position] == "$" else text[position]
                else:
                    word += text[position]
                position += 1
            position += 1
        elif char == "\\":
            word = (word or "") + text[position + 1 : position + 2].replace("\n", "")
            position += 2
        elif text.startswith("$(", position):
            depth, end = 0, position + 1
            while end < len(text):
                depth += {"(": 1, ")": -1}.get(text[end], 0)
                end += 1
                if depth == 0:
                    break
            word = (word or "") + UNKNOWN
            position = end
        else:
            word = (word or "") + char
            position += 1
    if word is not None:
        yield "word", word


def expand(text, variables):
    text = re.sub(
        r"\$(?:\{(\w+)\}|([A-Za-z_]\w*))",
        lambda match: variables.get(match.group(1) or match.group(2), UNKNOWN),
        text,
    )
    return text.replace(QUOTED_DOLLAR, "$")


def resolve(path, directory):
    """Real path, or None when a part of it is known only at run time."""
    if UNKNOWN in path or directory is None:
        return None
    return os.path.realpath(os.path.join(directory, os.path.expanduser(path)))


def commands(text, directory):
    """The simple commands of a shell text, each with the directory it runs in."""
    variables = {"HOME": os.path.expanduser("~"), "PWD": directory, "TMPDIR": tempfile.gettempdir()}
    outer_directories, current, redirect = [], Command(directory), None
    last = current
    for kind, raw in [*tokens(text), ("op", "\n")]:
        value = expand(raw, variables) if kind != "op" else raw
        if kind == "heredoc":
            last.heredocs.append(value)
        elif kind == "op" and value in REDIRECTS:
            redirect = value
        elif kind == "op":
            if current.words or current.overwritten:
                last = current
                yield current
                if current.words[:1] == ["cd"]:
                    destination = next((word for word in current.words[1:] if not word.startswith("-")), "~")
                    directory = resolve(destination, directory)
            if value == "(":
                outer_directories.append(directory)
            elif value == ")" and outer_directories:
                directory = outer_directories.pop()
            current, redirect = Command(directory), None
        elif redirect:
            if redirect in OVERWRITES:
                current.overwritten.append(value)
            redirect = None
        elif not current.words and re.match(r"\w+=", raw):
            name, _, assigned = value.partition("=")
            variables[name] = os.path.expanduser(assigned)
        elif current.words or value not in PREFIXES:
            current.words.append(value)


def is_scratch(path):
    roots = {os.path.realpath(root) for root in ("/dev", "/tmp", "/var/tmp", "/var/folders", tempfile.gettempdir())}
    return "/scratchpad/" in f"{path}/" or any(path == root or path.startswith(root + os.sep) for root in roots)


def existing_files(words, directory):
    found = set()
    for word in words:
        path = resolve(word, directory)
        if not path:
            continue
        matches = glob.glob(path) if re.search(r"[*?\[]", word) else [path]
        found.update(os.path.realpath(match) for match in matches if os.path.isfile(match))
    return found


def in_place_operands(words):
    """Words after an in-place sed or perl, also behind xargs or find -exec; None when there is no such edit."""
    for index, word in enumerate(words):
        program = os.path.basename(word)
        starts = index == 0 or words[0] == "xargs" or words[index - 1] in ("-exec", "-execdir")
        if not starts or program not in ("sed", "gsed", "perl"):
            continue
        flag = r"-[a-df-zA-Z0-9]*i" if program == "perl" else r"-[nErsuz]*i|--in-place"
        operands = words[index + 1 :]
        if any(re.match(flag, operand) for operand in operands):
            return operands
    return None


def literal_script_writes(code):
    paths = [match.group("path") for pattern in LITERAL_WRITES for match in pattern.finditer(code)]
    for match in ASSIGNMENT.finditer(code):
        name = re.escape(match.group("name"))
        if re.search(rf"\bopen\(\s*{name}\s*,\s*(?:mode\s*=\s*)?['\"]w|\b{name}\.write_", code):
            paths.append(match.group("path"))
    return paths


def script_text(words, directory):
    """Code of a scratch script the command runs: the agent wrote it, so it edits files as inline code would."""
    for path in existing_files(words[1:3], directory):
        if is_scratch(path) and os.path.getsize(path) < 200_000:
            with open(path, encoding="utf-8", errors="replace") as script:
                return script.read()
    return ""


def find_edit(text, directory):
    edit = Edit()
    inline_code = ""
    for command in list(commands(text, directory)):  # a heredoc body arrives after its command is yielded
        words, where = command.words, command.directory
        program = os.path.basename(words[0]) if words else ""
        if program in SHELLS and "-c" in words[:-1]:
            nested = find_edit(words[words.index("-c") + 1], where)
            edit.targets |= nested.targets
            edit.directories |= nested.directories
            edit.in_place |= nested.in_place
            continue

        operands = in_place_operands(words)
        if operands is not None:
            targets = existing_files([word for word in operands if not word.startswith("-")], where)
            edit.in_place = True
            edit.targets |= targets
            if not targets:
                edit.directories.add(where)

        overwritten = existing_files(command.overwritten, where)
        if program == "tee" and not {"-a", "--append"} & set(words):
            overwritten |= existing_files(words[1:], where)
        # A log or build output rewritten by its own tool is regenerable; typed text and a file read by its own
        # command are not.
        if program in WRITERS:
            edit.targets |= overwritten
        else:
            edit.targets |= overwritten & existing_files(words[1:], where)
            edit.directories |= {os.path.dirname(path) for path in overwritten}

        inline_code += "\n".join(command.heredocs)
        if INTERPRETER.match(program):
            code = "\n".join([*words[1:], *command.heredocs, script_text(words, where)])
            if SCRIPT_WRITE.search(code) or SCRIPT_WRITE.search(inline_code):
                literal = literal_script_writes(code)
                edit.targets |= existing_files(literal, where)
                resolved = [resolve(path, where) for path in literal]
                if not resolved or not all(path and is_scratch(path) for path in resolved):
                    edit.directories.add(where)
    edit.targets = {path for path in edit.targets if not is_scratch(path)}
    edit.directories = {path or directory for path in edit.directories}
    edit.directories = {path for path in edit.directories if not is_scratch(path)}
    return edit


def git(directory, *arguments, index=None):
    environment = {**os.environ, "GIT_OPTIONAL_LOCKS": "0"}
    if index:
        environment["GIT_INDEX_FILE"] = index
    return subprocess.run(
        ["git", "-C", directory, *arguments],
        capture_output=True,
        text=True,
        env=environment,
        timeout=GIT_TIMEOUT_SECONDS,
    )


def repository_of(directory):
    while not os.path.isdir(directory):
        directory = os.path.dirname(directory)
    result = git(directory, "rev-parse", "--show-toplevel")
    return result.stdout.strip() if result.returncode == 0 else None


def is_restorable(path):
    directory = os.path.dirname(path)
    if not repository_of(directory):
        return False
    return git(directory, "check-ignore", "-q", "--", path).returncode != 0


def snapshot(repository):
    """Tree id of the work tree, tracked and untracked, built in a copy of the index; None when git fails."""
    with tempfile.TemporaryDirectory() as folder:
        index = os.path.join(folder, "index")
        try:
            real = git(repository, "rev-parse", "--path-format=absolute", "--git-path", "index").stdout.strip()
            if os.path.isfile(real):
                with open(real, "rb") as source, open(index, "wb") as copy:
                    copy.write(source.read())
            if git(repository, "add", "-A", index=index).returncode != 0:
                return None
            return git(repository, "write-tree", index=index).stdout.strip() or None
        except subprocess.TimeoutExpired:
            return None


def state_path(event):
    folder = os.path.join(tempfile.gettempdir(), f"kit-scripted-edits-{os.getuid()}")
    os.makedirs(folder, mode=0o700, exist_ok=True)
    return os.path.join(folder, re.sub(r"\W", "_", event.get("tool_use_id") or event.get("session_id") or "none"))


def before(event):
    text = event["tool_input"].get("command") or ""
    edit = find_edit(text, os.path.realpath(event.get("cwd") or os.getcwd()))
    lost = sorted(path for path in edit.targets if not is_restorable(path))
    if lost:
        reason = (
            f"Scripted overwrite of {', '.join(lost)}: git cannot restore it (outside a repository, or ignored). "
            "Use Read and Edit or Write for it. Nothing in this command ran."
        )
        decision = {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": reason}
        print(json.dumps({"hookSpecificOutput": decision}))
        return
    repositories = {repository_of(path) for path in edit.directories | {os.path.dirname(t) for t in edit.targets}}
    repositories.discard(None)
    if not repositories:
        return
    state = {
        "snapshots": {repository: snapshot(repository) for repository in sorted(repositories)},
        "expects_change": edit.in_place or bool(edit.targets) or not re.search(r"scratchpad|/tmp|mktemp|tempfile", text),
    }
    with open(state_path(event), "w", encoding="utf-8") as file:
        json.dump(state, file)


def report(repository, tree, expects_change):
    if not tree:
        return f"{repository}: no snapshot, git add failed or timed out. Check the edit with git diff."
    now = snapshot(repository)
    if not now:
        return f"{repository}: could not list the changes. State before the command: tree {tree}."
    rows = git(repository, "-c", "core.quotePath=false", "diff-tree", "-r", "--no-renames", "--name-status", tree, now)
    changes = [row.split("\t", 1) for row in rows.stdout.splitlines()]
    if not changes:
        return f"{repository}: 0 files changed. An edit meant for it did not happen." if expects_change else None
    listed = ", ".join(f"{status} {path}" for status, path in changes[:MAX_LISTED])
    more = f" and {len(changes) - MAX_LISTED} more" if len(changes) > MAX_LISTED else ""
    emptied = [
        path
        for status, path in changes
        if status == "M" and os.path.getsize(os.path.join(repository, path)) == 0
    ]
    warning = f" Now empty: {', '.join(emptied)}." if emptied else ""
    noun = "file" if len(changes) == 1 else "files"
    return (
        f"{repository}: {len(changes)} {noun} changed: {listed}{more}.{warning} "
        f"Undo one: git -C '{repository}' restore --source={tree} -- <path>"
    )


def after(event):
    path = state_path(event)
    if not os.path.isfile(path):
        return
    with open(path, encoding="utf-8") as file:
        state = json.load(file)
    os.remove(path)
    if event["tool_input"].get("run_in_background"):
        lines = [f"{repo}: runs in the background. State before it: tree {tree}." for repo, tree in state["snapshots"].items()]
    else:
        lines = [report(repo, tree, state["expects_change"]) for repo, tree in state["snapshots"].items()]
    lines = [line for line in lines if line]
    if lines:
        context = "Scripted edit. " + " ".join(lines)
        output = {"hookEventName": event["hook_event_name"], "additionalContext": context}
        print(json.dumps({"hookSpecificOutput": output}, ensure_ascii=False))


def main():
    event = json.load(sys.stdin)
    if event.get("tool_name") != "Bash":
        return
    if event.get("hook_event_name") == "PreToolUse":
        before(event)
    else:
        after(event)


if __name__ == "__main__":
    main()
