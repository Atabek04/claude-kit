#!/usr/bin/env bash
# Fails when a batch removes or changes a line of a test older than its base, disables one, or ships code other than
# SQL with no test; --tree checks the whole tree. Usage: check-test-integrity.sh <batch-base-sha> [unlocked-test-path ...] | --tree
# Paths override in the project's .claude/spec.env (TEST_PATH, CODE_PATH, DISABLING, SOURCE_REF).
set -uo pipefail

cd "$(git rev-parse --show-toplevel)" || exit 1
TEST_PATH='((^|/)src/test/|(^|/)__tests__/|\.test\.[jt]sx?$|\.spec\.[jt]sx?$)'
CODE_PATH='(^|/)src/main/'
DISABLING='@Disabled|@Ignore|\b(it|test|describe)\.(skip|only|todo)\(|\bx(it|describe|test)\('
READS_FILE='readText|readLines|readBytes|readFileSync|readFile\(|Files\.read|File\('
SOURCE_REF="src/main/|\\.(kt|java|tsx?)[\"'\`]"
[ -f .claude/spec.env ] && . .claude/spec.env

if [ "${1:-}" = "--tree" ]; then
  tree_tests=$( { git ls-files; git ls-files --others --exclude-standard; } | grep -E "$TEST_PATH")
  # shellcheck disable=SC2086
  disabled=$(grep -nE "$DISABLING" $tree_tests 2>/dev/null || true)
  # shellcheck disable=SC2086
  reads_source=$(grep -nE "$READS_FILE" $tree_tests 2>/dev/null | grep -E "$SOURCE_REF" || true)
  [ -n "$disabled" ] && printf 'FAIL disabled test (fix the code or the test, never skip it):\n%s\n' "$disabled"
  [ -n "$reads_source" ] && printf 'FAIL test reads production source (run the code, never read it):\n%s\n' "$reads_source"
  [ -n "$disabled$reads_source" ] && exit 1
  echo "PASS: no disabled test and no test reading production source in the tree."
  exit 0
fi

BASE=${1:?usage: check-test-integrity.sh <batch-base-sha> [unlocked-test-path ...] | --tree}
shift
UNLOCKED=("$@")
FAILED=0

is_unlocked() {
  local path=$1 unlocked
  for unlocked in "${UNLOCKED[@]}"; do [ "$path" = "$unlocked" ] && return 0; done
  return 1
}

loses_a_line() {
  { git diff --numstat "$BASE" -- "$1"; git diff --numstat "$BASE" HEAD -- "$1"; } \
    | awk '$2 != 0 { lost = 1 } END { exit !lost }'
}

changed_tests=$( { git diff --name-only --diff-filter=MDR "$BASE"; git diff --name-only --diff-filter=MDR "$BASE" HEAD; } \
  | sort -u | grep -E "$TEST_PATH" || true)
for path in $changed_tests; do
  if git cat-file -e "$BASE:$path" 2>/dev/null && ! is_unlocked "$path" && loses_a_line "$path"; then
    echo "FAIL locked test changed: $path predates the batch and lost or changed a line. Report it if a task needs that."
    FAILED=1
  fi
done

disabled=""
untracked_tests=$(git ls-files --others --exclude-standard | grep -E "$TEST_PATH" || true)
batch_tests=$( { git diff --name-only "$BASE"; printf '%s\n' "$untracked_tests"; } | grep -E "$TEST_PATH" || true)
if [ -n "$batch_tests" ]; then
  # shellcheck disable=SC2086
  disabled=$( { git diff "$BASE" -- $batch_tests | grep -E '^\+'; [ -n "$untracked_tests" ] && cat $untracked_tests; } \
    | grep -E "$DISABLING" || true)
fi
if [ -n "$disabled" ]; then
  echo "FAIL test disabled in this batch:"
  echo "$disabled"
  FAILED=1
fi

batch_files=$( { git diff --name-only "$BASE"; git ls-files --others --exclude-standard; } )
if grep -E "$CODE_PATH" <<< "$batch_files" | grep -vE '\.sql$' | grep -qvE "$TEST_PATH" && [ -z "$batch_tests" ]; then
  echo "FAIL code without tests: the batch changes production code and adds or changes no test."
  FAILED=1
fi

[ "$FAILED" -eq 0 ] && echo "PASS: no locked test lost a line, none disabled, code ships with tests."
exit $FAILED
