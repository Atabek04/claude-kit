"""Exit 0 only when every write of a command's inline Python provably lands in scratch.

Called by block-inplace-edits.sh: stdin is the command, argv is the session directory and the scratch path regex.
Anything it cannot follow counts as a project write.
"""

import ast
import os
import re
import shlex
import sys

UNKNOWN = "\0"
HEREDOC = re.compile(r"<<-?[ \t]*(['\"]?)(\w+)\1([^\n]*)\n(.*?)(?:\n|(?<=\n))[ \t]*\2(?=\n|$)", re.S)
PYTHON = re.compile(r"(?:.*/)?python3?(?:\.\d+)?$")
OTHER_INTERPRETER = re.compile(r"(?:.*/)?(?:ruby|node|deno|php|perl)$")
OPEN_MODULES = {"io", "codecs", "gzip", "bz2", "lzma"}
OS_CHANGES = {"rename", "replace", "remove", "unlink", "open", "symlink", "link", "truncate"}


class Unproven(Exception):
    pass


def expand(text, variables):
    def value(match):
        name = match.group(1) or match.group(2)
        return variables.get(name) or UNKNOWN

    text = re.sub(r"^~(?=/|$)", lambda _: os.path.expanduser("~"), text)
    text = re.sub(r"\$\(.*\)|`.*`", UNKNOWN, text, flags=re.S)
    return re.sub(r"\$(?:\{(\w+)\}|([A-Za-z_]\w*))", value, text)


def is_punctuation(token):
    return bool(token) and all(char in ";&|()<>\n" for char in token)


def statements(shell):
    """Words of each simple command, with its redirect targets."""
    lexer = shlex.shlex(shell, posix=True, punctuation_chars=";&|()<>\n")
    lexer.whitespace = " \t"
    lexer.whitespace_split = True
    lexer.commenters = ""
    words, redirects, pending = [], [], None
    for token in lexer:
        if pending is not None:
            if not (pending.endswith("&") and token.isdigit()):
                redirects.append(token)
            pending = None
        elif is_punctuation(token):
            if ">" in token:
                pending = token
            elif "<" not in token:
                yield words, redirects
                words, redirects = [], []
        else:
            words.append(token)
    yield words, redirects


class Unit:
    """One Python program: its source, the arguments it runs with and where it runs."""

    def __init__(self, source, argv, path, cwd):
        self.tree = ast.parse(source)
        self.argv, self.path, self.cwd = argv, path, cwd
        self.bindings = {}
        self.resolving = set()
        for node in ast.walk(self.tree):
            self.bind(node)

    def bind(self, node):
        if isinstance(node, ast.Assign):
            for target in node.targets:
                self.bind_target(target, node.value)
        elif isinstance(node, (ast.AnnAssign, ast.NamedExpr)):
            self.bind_target(node.target, node.value)
        elif isinstance(node, (ast.For, ast.AsyncFor, ast.comprehension, ast.AugAssign)):
            self.bind_target(node.target, None)
        elif isinstance(node, ast.withitem) and node.optional_vars is not None:
            self.bind_target(node.optional_vars, None)
        elif isinstance(node, ast.arg):
            self.bindings.setdefault(node.arg, []).append(None)

    def bind_target(self, target, value):
        if isinstance(target, ast.Name):
            self.bindings.setdefault(target.id, []).append(value)
        elif isinstance(target, (ast.Tuple, ast.List)):
            paired = isinstance(value, (ast.Tuple, ast.List)) and len(value.elts) == len(target.elts)
            for index, element in enumerate(target.elts):
                self.bind_target(element, value.elts[index] if paired else None)

    def paths(self, node):
        """Every path an expression can hold; UNKNOWN stands for a part that is not known."""
        if isinstance(node, ast.Constant):
            return [str(node.value)]
        if isinstance(node, ast.JoinedStr):
            found = [""]
            for part in node.values:
                values = self.paths(part.value if isinstance(part, ast.FormattedValue) else part)
                found = [head + tail for head in found for tail in values]
            return found
        if isinstance(node, ast.BinOp) and isinstance(node.op, (ast.Add, ast.Div)):
            join = self.joined if isinstance(node.op, ast.Div) else str.__add__
            return [join(head, tail) for head in self.paths(node.left) for tail in self.paths(node.right)]
        if isinstance(node, ast.Name):
            return self.named(node.id)
        if isinstance(node, ast.Attribute) and node.attr == "parent":
            return [self.parent(path) for path in self.paths(node.value)]
        if isinstance(node, ast.Subscript) and ast.unparse(node.value) == "sys.argv":
            return [self.argument(node.slice)]
        if isinstance(node, ast.Call):
            return self.called(node)
        return [UNKNOWN]

    @staticmethod
    def joined(head, tail):
        # An absolute right operand replaces the left one, and an unknown one may be absolute.
        return tail if tail.startswith(("/", UNKNOWN)) else f"{head}/{tail}"

    @staticmethod
    def parent(path):
        return os.path.dirname(path.rstrip("/")) or UNKNOWN

    def named(self, name):
        if name == "__file__":
            return [self.path or UNKNOWN]
        if name in self.resolving or name not in self.bindings:
            return [UNKNOWN]
        self.resolving.add(name)
        try:
            return [
                path
                for value in self.bindings[name]
                for path in (self.paths(value) if value is not None else [UNKNOWN])
            ]
        finally:
            self.resolving.discard(name)

    def argument(self, index):
        if isinstance(index, ast.Constant) and isinstance(index.value, int) and self.argv:
            if 0 <= index.value < len(self.argv):
                return self.argv[index.value]
        return UNKNOWN

    def called(self, node):
        name = ast.unparse(node.func)
        if name in ("tempfile.mkdtemp", "mkdtemp", "tempfile.gettempdir") and not node.args and not node.keywords:
            return [f"/tmp/{UNKNOWN}"]
        if name.endswith("Path.cwd") or name == "os.getcwd":
            return [self.cwd or UNKNOWN]
        if name == "Path" or name.endswith(".Path") or name in ("os.path.join", "str"):
            found = [""]
            for index, part in enumerate(node.args):
                values = self.paths(part)
                found = values if index == 0 else [self.joined(head, tail) for head in found for tail in values]
            return found
        if name == "os.path.dirname" and node.args:
            return [self.parent(path) for path in self.paths(node.args[0])]
        if isinstance(node.func, ast.Attribute) and node.func.attr in ("resolve", "absolute"):
            return self.paths(node.func.value)
        return [UNKNOWN]

    def written(self):
        """Each expression the program writes to; None is a write whose target cannot be named."""
        for node in ast.walk(self.tree):
            if not isinstance(node, ast.Call):
                continue
            if isinstance(node.func, ast.Name):
                if node.func.id == "open" and self.opens_for_writing(node, 1):
                    yield node.args[0] if node.args else None
                elif node.func.id in ("exec", "eval"):
                    yield None
            elif isinstance(node.func, ast.Attribute):
                yield from self.written_by_method(node)

    def written_by_method(self, node):
        owner, method = ast.unparse(node.func.value), node.func.attr
        if owner == "os" and method == "chdir":
            yield None
        elif owner == "shutil" or (owner == "os" and method in OS_CHANGES):
            yield from node.args or [None]
        elif method in ("write_text", "write_bytes"):
            yield node.func.value
        elif method == "save":
            yield node.args[0] if node.args else None
        elif method == "open" and owner in OPEN_MODULES:
            if self.opens_for_writing(node, 1):
                yield node.args[0] if node.args else None
        elif method == "open" and self.opens_for_writing(node, 0):
            yield node.func.value

    @staticmethod
    def opens_for_writing(node, position):
        mode = next((word.value for word in node.keywords if word.arg == "mode"), None)
        if mode is None and len(node.args) > position:
            mode = node.args[position]
        if mode is None:
            return False
        if isinstance(mode, ast.Constant) and isinstance(mode.value, str):
            return bool(re.fullmatch(r"[rwaxbtU+]+", mode.value)) and bool(set(mode.value) & set("wax+"))
        return position == 1


class Command:
    def __init__(self, text, cwd, scratch):
        self.scratch = re.compile(scratch)
        self.bodies = []
        self.shell = HEREDOC.sub(self.take_heredoc, text)
        if "<<" in self.shell.replace("<<<", ""):
            raise Unproven("heredoc")
        self.commands = [found for found in statements(self.shell) if found[0] or found[1]]
        self.variables = self.assigned()
        self.directories = list(self.visited(cwd))

    def take_heredoc(self, match):
        self.bodies.append((match.group(4), bool(match.group(1))))
        return f" @heredoc{len(self.bodies) - 1}@{match.group(3)}\n"

    def assigned(self):
        variables = {}
        for words, _ in self.commands:
            for word in words:
                name, equals, value = word.partition("=")
                if not equals or not re.fullmatch(r"[A-Za-z_]\w*", name):
                    break
                value = expand(value, variables)
                variables[name] = value if variables.get(name, value) == value else UNKNOWN
            if words and words[0] in ("for", "read", "export", "local", "declare"):
                for word in words[1:]:
                    variables[word.partition("=")[0]] = UNKNOWN
        return variables

    def visited(self, cwd):
        """The directory each command runs in; None once it cannot be followed."""
        in_subshell = re.search(r"(?:^|[;&|\n])\s*\(", self.shell)
        for words, _ in self.commands:
            yield cwd
            if not any(word in ("cd", "pushd", "popd") for word in words):
                continue
            target = expand(words[1], self.variables) if len(words) == 2 and words[0] == "cd" else UNKNOWN
            if in_subshell or UNKNOWN in target or not (cwd or target.startswith("/")):
                cwd = None
            else:
                cwd = os.path.join(cwd or "/", target)

    def in_scratch(self, path, cwd):
        known = path.partition(UNKNOWN)[0]
        if not known or (not known.startswith("/") and not cwd):
            return False
        if ".." in path.split("/"):
            path = os.path.normpath(path)
            known = path.partition(UNKNOWN)[0]
        # A symlink in scratch can lead back into a project, so the physical path decides.
        physical = os.path.realpath(os.path.join(cwd or "/", known))
        return bool(self.scratch.search(physical + "/"))

    def units(self):
        scripts, runs = {}, []
        for (words, redirects), cwd in zip(self.commands, self.directories):
            bodies = [self.bodies[int(word[8:-1])] for word in words if re.fullmatch(r"@heredoc\d+@", word)]
            words = [word for word in words if not re.fullmatch(r"@heredoc\d+@", word)]
            while words and re.match(r"[A-Za-z_]\w*=", words[0]):
                words = words[1:]
            program = words[0] if words else ""
            if any(OTHER_INTERPRETER.match(word) for word in words):
                raise Unproven("another interpreter")
            if PYTHON.match(program):
                runs.append((words[1:], bodies, cwd))
            elif any(PYTHON.match(word) for word in words):
                runs.append((words[[bool(PYTHON.match(word)) for word in words].index(True) + 1:], bodies, cwd))
            elif bodies:
                if program != "cat" or len(redirects) != 1 or len(bodies) != 1:
                    raise Unproven("heredoc reader")
                scripts[expand(redirects[0], self.variables)] = self.source(bodies[0])
        ran = set()
        for arguments, bodies, cwd in runs:
            yield from self.run(arguments, bodies, cwd, scripts, ran)
        for path, source in scripts.items():
            if path not in ran and path.endswith(".py"):
                yield Unit(source, None, path, None)

    def source(self, body):
        text, quoted = body
        return text if quoted else expand(text, self.variables)

    def run(self, arguments, bodies, cwd, scripts, ran):
        while arguments and re.fullmatch(r"-[A-Za-z]+", arguments[0]) and not arguments[0].endswith("c"):
            arguments = arguments[1:]
        argv = [expand(word, self.variables) for word in arguments]
        if arguments and re.fullmatch(r"-[A-Za-z]*c", arguments[0]):
            yield Unit(expand(arguments[1], self.variables), argv[1:], None, cwd)
        elif bodies:
            if len(bodies) != 1 or (argv and argv[0] != "-"):
                raise Unproven("heredoc beside a script")
            yield Unit(self.source(bodies[0]), argv or ["-"], None, cwd)
        elif argv and argv[0] in scripts:
            ran.add(argv[0])
            yield Unit(scripts[argv[0]], argv, argv[0], cwd)

    def writes_only_scratch(self):
        for (_, redirects), cwd in zip(self.commands, self.directories):
            for target in redirects:
                path = expand(target, self.variables)
                if not path.startswith("/dev/") and not self.in_scratch(path, cwd):
                    return False
        checked = False
        for unit in self.units():
            for target in unit.written():
                checked = True
                if target is None or not all(self.in_scratch(path, unit.cwd) for path in unit.paths(target)):
                    return False
        return checked


def main():
    try:
        proved = Command(sys.stdin.read(), sys.argv[1], sys.argv[2]).writes_only_scratch()
    except (Unproven, SyntaxError, ValueError, IndexError, RecursionError):
        proved = False
    sys.exit(0 if proved else 1)


main()
