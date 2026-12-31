#!/bin/bash
# Cases for plugin/scripts/scripted-edits.py. Sourced by test/run.sh.

scripted_event() {
    jq -n --arg event "$1" --arg cmd "$2" --arg cwd "$3" \
        '{hook_event_name: $event, tool_name: "Bash", tool_use_id: "toolu_test", cwd: $cwd, tool_input: {command: $cmd}}' |
        python3 -I "$ROOT/plugin/scripts/scripted-edits.py"
}

scripted_case() {
    local want=$1 cmd=$2 cwd=$3 out got=allow
    out=$(scripted_event PreToolUse "$cmd" "$cwd" 2>&1)
    [ -n "$out" ] && got=deny
    if [ "$got" = "$want" ]; then ok "scripted $want: $cmd"; else bad "scripted: $cmd" "want $want, got $got: $out"; fi
    scripted_event PostToolUse "$cmd" "$cwd" > /dev/null 2>&1
}

# Runs the command between the two hook events, as Claude Code does, and prints the report.
scripted_run() {
    scripted_event PreToolUse "$1" "$2"
    (cd "$2" && bash -c "$1") > /dev/null 2>&1
    scripted_event "${3:-PostToolUse}" "$1" "$2" | jq -r '.hookSpecificOutput.additionalContext'
}

run_scripted_edit_cases() {
    local repo="$WORK/scripted" home="$WORK/home" scratch="$WORK/scratchpad/scripted"
    new_repo "$repo"
    mkdir -p "$home" "$scratch" "$repo/sub"
    printf 'alpha\n' > "$repo/a.txt"
    printf 'alpha\n' > "$repo/sub/b.txt"
    printf '.env\nbuild/\n' > "$repo/.gitignore"
    git -C "$repo" add -A && git -C "$repo" commit -qm init
    printf 'KEY=test\n' > "$repo/.env"
    mkdir -p "$repo/build" && printf 'log\n' > "$repo/build/out.log"
    printf 'uncommitted\n' >> "$repo/a.txt"
    printf 'export A=1\n' > "$home/.zshrc"
    printf 'x\n' > "$scratch/note.txt"
    ln -s "$home/.zshrc" "$repo/link-out"

    local HOME="$home"
    export HOME
    run_scripted_verdict_cases "$repo" "$home" "$scratch"
    run_scripted_report_cases "$repo" "$scratch"
}

run_scripted_verdict_cases() {
    local repo=$1 home=$2 scratch=$3
    scripted_case allow "sed -i.bak 's/alpha/beta/' a.txt" "$repo"
    scripted_case allow "printf x > a.txt" "$repo"
    scripted_case allow "cd sub && echo x > new.txt" "$repo"
    scripted_case allow "sed -i '' 's/a/b/' $scratch/note.txt" "/"
    scripted_case allow "awk '/sed -i/' ~/.zshrc" "$repo"
    scripted_case allow "grep '>' ~/.zshrc" "$repo"
    scripted_case allow "echo x >> ~/.zshrc" "$repo"
    scripted_case allow "echo x | tee /dev/stderr > /dev/null" "$repo"
    scripted_case allow "ls build > build/out.log" "$repo"
    scripted_case allow "git commit -m 'drop the sed -i step for ~/.zshrc'" "$repo"
    scripted_case allow "cat ~/.zshrc > a.txt" "$repo"
    scripted_case allow "S=$scratch; cd \"\$S\" && echo x > note.txt" "$repo"

    scripted_case deny "sed -i '' 's/a/b/' ~/.zshrc" "$repo"
    scripted_case deny "/usr/bin/sed --in-place 's/a/b/' \$HOME/.zshrc" "$repo"
    scripted_case deny "perl -0pi -e 's/a/b/' $home/.zshrc" "$repo"
    scripted_case deny "bash -c \"sed -i 's/a/b/' ~/.zshrc\"" "$repo"
    scripted_case deny "sed -i 's/a/b/' a.txt link-out" "$repo"
    scripted_case deny "sed -i 's/a/b/' .env" "$repo"
    scripted_case deny "echo KEY=new > .env" "$repo"
    scripted_case deny "cd ~ && cat > .zshrc <<'EOF'
export A=2
EOF" "$repo"
    scripted_case deny "sort ~/.zshrc > ~/.zshrc" "$repo"
    scripted_case deny "echo x | tee ~/.zshrc" "$repo"
    scripted_case deny "python3 -c \"open('$home/.zshrc','w').write('x')\"" "$repo"
    scripted_case deny "python3 - <<'EOF'
import os
p = os.path.expanduser('~/.zshrc')
open(p, 'w').write('x')
EOF" "$repo"
}

run_scripted_report_cases() {
    local repo=$1 scratch=$2 out tree index
    index=$(git -C "$repo" diff --cached | cksum)
    out=$(scripted_run "perl -pi -e 's/alpha/beta/' a.txt sub/b.txt" "$repo")
    assert_has "scripted report counts files" "$out" "2 files changed: M a.txt, M sub/b.txt"
    assert_eq "scripted snapshot leaves the index alone" "$index" "$(git -C "$repo" diff --cached | cksum)"
    tree=$(printf '%s' "$out" | sed -nE 's/.*--source=([0-9a-f]+).*/\1/p')
    git -C "$repo" restore --source="$tree" -- a.txt
    assert_eq "scripted undo brings back uncommitted text" "alpha uncommitted" "$(tr '\n' ' ' < "$repo/a.txt" | sed 's/ $//')"

    out=$(scripted_run "perl -pi -e 's/missing/beta/' a.txt" "$repo")
    assert_has "scripted report names a silent no-op" "$out" "0 files changed"

    out=$(scripted_run "printf '' > a.txt; false" "$repo" PostToolUseFailure)
    assert_has "scripted report covers a failed command" "$out" "1 file changed: M a.txt"
    assert_has "scripted report flags an emptied file" "$out" "Now empty: a.txt"

    printf 'draft\n' > "$repo/новая заметка.txt"
    out=$(scripted_run "find . -name '*.txt' -not -path './.git/*' -print0 | xargs -0 perl -pi -e 's/draft/final/'" "$repo")
    assert_has "scripted report covers xargs and an untracked file" "$out" "1 file changed: M новая заметка.txt"

    cat > "$scratch/fix.py" <<'EOF'
from pathlib import Path
for path in Path('.').glob('sub/*.txt'):
    path.write_text('gamma\n')
EOF
    out=$(scripted_run "python3 $scratch/fix.py" "$repo")
    assert_has "scripted report covers a scratch script file" "$out" "1 file changed: M sub/b.txt"

    out=$(scripted_run "python3 -c \"open('$scratch/x.txt','w').write('x')\"" "$repo")
    assert_eq "scripted write to scratch reports nothing" "" "$out"
    out=$(scripted_run "ls" "$repo")
    assert_eq "a read-only command reports nothing" "" "$out"
}
