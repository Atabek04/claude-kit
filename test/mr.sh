#!/bin/bash
# shellcheck disable=SC2154
# Cases for plugin/scripts/mr.sh against a stub curl (GitLab) and a stub gh (GitHub). Sourced by run.sh, which
# provides ROOT, WORK, new_repo and the assert helpers.

MR_SCRIPT="$ROOT/plugin/scripts/mr.sh"

mr_stub_curl() {
    cat > "$1/bin/curl" << 'STUB'
#!/bin/bash
method=GET out="" data="" url=""
while [ $# -gt 0 ]; do
    case $1 in
        -X) method=$2; shift ;;
        -o) out=$2; shift ;;
        --data) data=${2#@}; shift ;;
        -H | -w) shift ;;
        -*) ;;
        *) url=$1 ;;
    esac
    shift
done
{ printf '%s %s\n' "$method" "$url"; [ -n "$data" ] && cat "$data" && echo; } >> "$STUB_LOG"
status=200 body='{}'
case "$method $url" in
    "GET "*/merge_requests/7) body='{"iid":7,"title":"t","state":"opened","web_url":"u","source_branch":"s","target_branch":"d","detailed_merge_status":"'"${STUB_MERGE_STATUS:-mergeable}"'","head_pipeline":null,"diff_refs":{"base_sha":"b1","start_sha":"s1","head_sha":"h1"}}' ;;
    "PUT "*/merge_requests/7/merge) body='{"iid":7,"merge_commit_sha":"0123456789abcdef"}' ;;
    "GET "*/discussions\?per_page=100) body='[{"id":"d1","notes":[{"id":11,"system":false,"resolved":false,"body":"issue (blocking): x\nmore","position":{"new_path":"a/B.kt","new_line":5}}]},{"id":"d2","notes":[{"id":12,"system":true,"body":"merged"}]}]' ;;
    "POST "*/merge_requests/7/discussions)
        if [ "${STUB_POSITION_FAIL:-}" = 1 ] && grep -q '"position"' "$data"; then
            status=400 body='{"message":"line_code can'"'"'t be blank"}'
        else
            status=201 body='{"id":"abc123"}'
        fi ;;
    "POST "*/discussions/*/notes) status=201 body='{"id":56}' ;;
    "POST "*/merge_requests/7/notes) status=201 body='{"id":55}' ;;
    "PUT "*/discussions/*) body='{"id":"d1"}' ;;
    "GET "*/merge_requests\?state=opened*)
        if [ "${STUB_EXISTING:-}" = 1 ]; then body='[{"iid":5,"web_url":"u5"}]'; else body='[]'; fi ;;
    "POST "*/merge_requests) status=201 body='{"iid":8,"web_url":"u8"}' ;;
    "PUT "*/merge_requests/7) body='{"iid":7,"web_url":"u7"}' ;;
esac
[ -n "${STUB_STATUS:-}" ] && status=$STUB_STATUS
printf '%s' "$body" > "$out"
printf '%s' "$status"
STUB
    chmod +x "$1/bin/curl"
}

mr_stub_gh() {
    cat > "$1/bin/gh" << 'STUB'
#!/bin/bash
shift
method=GET path="" data="" graphql="" qargs=""
if [ "$1" = graphql ]; then
    graphql=1
    shift
    qargs="$*"
else
    while [ $# -gt 0 ]; do
        case $1 in
            -X) method=$2; shift ;;
            --input) data=$2; shift ;;
            *) path=$1 ;;
        esac
        shift
    done
fi
{ if [ -n "$graphql" ]; then printf 'GRAPHQL %s\n' "$qargs"; else printf '%s %s\n' "$method" "$path"; fi; [ -n "$data" ] && cat "$data" && echo; } >> "$STUB_LOG"
if [ -n "$graphql" ]; then
    case $qargs in
        *resolveReviewThread*) echo '{"data":{"resolveReviewThread":{"thread":{"isResolved":true}}}}' ;;
        *"nodes{id comments"*) echo '{"data":{"repository":{"pullRequest":{"reviewThreads":{"nodes":[{"id":"PRRT_x","comments":{"nodes":[{"databaseId":901}]}}]}}}}}' ;;
        *) echo '{"data":{"repository":{"pullRequest":{"reviewThreads":{"nodes":[{"isResolved":false,"comments":{"nodes":[{"databaseId":901,"body":"issue (blocking): x\nmore","path":"a/B.kt","line":5}]}}]}}}}}' ;;
    esac
    exit 0
fi
case "$method $path" in
    "GET repos/"*/pulls/7) echo '{"number":7,"title":"t","state":"open","html_url":"u","head":{"ref":"s","sha":"h1"},"base":{"ref":"d","sha":"b1"}}' ;;
    "POST repos/"*/pulls/7/comments)
        if [ "${STUB_INLINE_FAIL:-}" = 1 ]; then echo 'gh: Validation Failed (HTTP 422)' >&2; echo '{"message":"Validation Failed"}'; exit 1; fi
        echo '{"id":901}' ;;
    "POST repos/"*/pulls/7/comments/901/replies) echo '{"id":903}' ;;
    "POST repos/"*/issues/7/comments) echo '{"id":902}' ;;
    "GET repos/"*/pulls\?state=open*)
        if [ "${STUB_EXISTING:-}" = 1 ]; then echo '[{"number":5,"html_url":"u5"}]'; else echo '[]'; fi ;;
    "POST repos/"*/pulls) echo '{"number":8,"html_url":"u8"}' ;;
    "PATCH repos/"*/pulls/7) echo '{"number":7,"html_url":"u7"}' ;;
    *) echo '{}' ;;
esac
STUB
    chmod +x "$1/bin/gh"
}

mr_fixture() {
    local d="$WORK/mr"
    rm -rf "$d"
    mkdir -p "$d/bin"
    mr_stub_curl "$d"
    mr_stub_gh "$d"
    new_repo "$d/repo"
    git -C "$d/repo" remote add origin https://git.example.com/team/sub/proj.git
    printf '[{"path":"src/A.kt","line":12,"body":"issue (blocking): boom"}]\n' > "$d/findings.json"
    printf 'Fixed in abc.\n' > "$d/body.md"
}

mr_run() {
    local d="$WORK/mr"
    : > "$d/log"
    # GitHub Actions sets GITHUB_REPOSITORY, which outranks the origin remote these cases stub.
    (cd "$d/repo" && env -u GITHUB_REPOSITORY -u GITLAB_PROJECT -u GITLAB_URL PATH="$d/bin:$PATH" \
        STUB_LOG="$d/log" GITLAB_TOKEN="${TOKEN-secret}" bash "$MR_SCRIPT" "$@" 2>&1)
}

run_mr_review_cases() {
    mr_fixture
    local d="$WORK/mr" out

    out=$(mr_run refs 7)
    assert_has "mr-review refs shows diff_refs" "$out" '"head_sha": "h1"'
    assert_has "mr-review encodes project path and uses origin host" "$(cat "$d/log")" \
        'GET https://git.example.com/api/v4/projects/team%2Fsub%2Fproj/merge_requests/7'

    out=$(mr_run post 7 "$d/findings.json")
    assert_has "mr-review post inline reports the discussion" "$out" "abc123	src/A.kt:12	inline"
    assert_has "mr-review post sends the position on the new side" "$(cat "$d/log")" '"new_line": 12'
    assert_has "mr-review post sends the three shas" "$(cat "$d/log")" '"start_sha": "s1"'

    out=$(STUB_POSITION_FAIL=1 mr_run post 7 "$d/findings.json")
    assert_has "mr-review post falls back to a plain thread" "$out" "plain"
    assert_has "mr-review fallback body names path:line" "$(tail -n 3 "$d/log")" 'src/A.kt:12'
    assert_lacks "mr-review fallback body has no position" "$(tail -n 2 "$d/log")" '"position"'

    out=$(mr_run reply 7 d1 "$d/body.md")
    assert_has "mr-review reply posts into the thread" "$out" "reply 56"
    assert_has "mr-review reply uses the discussion notes path" "$(cat "$d/log")" 'POST https://git.example.com/api/v4/projects/team%2Fsub%2Fproj/merge_requests/7/discussions/d1/notes'
    assert_has "mr-review reply sends the file text" "$(cat "$d/log")" 'Fixed in abc.'

    out=$(mr_run reply 7 'd1;rm' "$d/body.md")
    assert_has "mr-review rejects a non-hex thread id" "$out" "thread id must be hex or digits"

    out=$(mr_run note 7 "$d/body.md")
    assert_has "mr-review note posts the overview" "$out" "note 55"

    out=$(mr_run resolve 7 d1)
    assert_has "mr-review resolve marks the thread" "$out" "resolved d1"

    out=$(mr_run threads 7)
    assert_has "mr-review threads lists id, path and first line" "$out" "d1	11	false	a/B.kt:5	issue (blocking): x"
    assert_lacks "mr-review threads skips system notes" "$out" "d2"

    out=$(mr_run refs 7x)
    assert_has "mr-review rejects a non-numeric merge request" "$out" "merge request number must be digits"

    out=$(TOKEN="" mr_run refs 7)
    assert_has "mr-review needs a token" "$out" "GITLAB_TOKEN is not set"
    assert_lacks "mr-review never prints the token" "$(mr_run refs 7)" "secret"

    out=$(mr_run open feature/x develop "Add x" "$d/body.md")
    assert_has "mr open creates when none is open" "$out" "created 8 u8"
    assert_has "mr open looks up the source branch first" "$(cat "$d/log")" 'merge_requests?state=opened&per_page=100&source_branch=feature%2Fx'
    assert_has "mr open sends the body file as description" "$(cat "$d/log")" '"description": "Fixed in abc.\n"'

    out=$(STUB_EXISTING=1 mr_run open feature/x develop "Add x" "$d/body.md")
    assert_has "mr open returns the open one" "$out" "exists 5 u5"
    assert_lacks "mr open does not create a second one" "$(cat "$d/log")" 'POST'

    out=$(mr_run open 'x;rm' develop "Add x" "$d/body.md")
    assert_has "mr open rejects an odd branch name" "$out" "branch name must be"

    out=$(mr_run describe 7 "$d/body.md")
    assert_has "mr describe replaces the description" "$out" "described 7 u7"
    assert_lacks "mr describe keeps the title when none is given" "$(cat "$d/log")" '"title"'

    mr_run describe 7 "$d/body.md" "New title" > /dev/null
    assert_has "mr describe sends a given title" "$(cat "$d/log")" '"title": "New title"'

    out=$(mr_run status 7)
    assert_has "mr status prints state, target, merge status and pipeline" "$out" "7 opened d mergeable -"

    out=$(mr_run merge 7)
    assert_has "mr merge reports the merge commit" "$out" "merged 7 01234567"
    assert_has "mr merge keeps the source branch" "$(cat "$d/log")" '"should_remove_source_branch": false'

    out=$(STUB_MERGE_STATUS=checking mr_run merge 7)
    assert_has "mr merge refuses a request that is not mergeable" "$out" "not merged, status: 7 opened d checking -"
    assert_lacks "mr merge sends no merge call when blocked" "$(cat "$d/log")" 'PUT'

    out=$(mr_run retarget 7 develop)
    assert_has "mr retarget reports the new target" "$out" "retargeted 7"
    assert_has "mr retarget sends the target branch" "$(cat "$d/log")" '"target_branch": "develop"'

    out=$(STUB_STATUS=401 mr_run refs 7)
    assert_has "mr names a rejected token" "$out" "GITLAB_TOKEN is set but rejected"
    assert_lacks "mr never prints a rejected token" "$out" "secret"

    git -C "$d/repo" remote set-url origin ssh://gitlab.example.org/team/proj.git
    mr_run refs 7 > /dev/null
    assert_has "mr-review parses an ssh remote" "$(cat "$d/log")" 'GET https://gitlab.example.org/api/v4/projects/team%2Fproj/merge_requests/7'

    run_mr_review_github_cases
}

run_mr_review_github_cases() {
    local d="$WORK/mr" out
    git -C "$d/repo" remote set-url origin git@github.com:team/proj.git

    out=$(mr_run refs 7)
    assert_has "mr-review github refs maps the pull request" "$out" '"head_sha": "h1"'
    assert_has "mr-review github picks gh from the origin host" "$(cat "$d/log")" 'GET repos/team/proj/pulls/7'

    out=$(mr_run post 7 "$d/findings.json")
    assert_has "mr-review github post is inline" "$out" "901	src/A.kt:12	inline"
    assert_has "mr-review github post pins the head commit and side" "$(cat "$d/log")" '"commit_id": "h1"'
    assert_has "mr-review github post uses the right side" "$(cat "$d/log")" '"side": "RIGHT"'

    out=$(STUB_INLINE_FAIL=1 mr_run post 7 "$d/findings.json")
    assert_has "mr-review github falls back to a plain comment" "$out" "902	src/A.kt:12	plain"

    out=$(mr_run threads 7)
    assert_has "mr-review github threads lists the root comment" "$out" "901	901	false	a/B.kt:5	issue (blocking): x"

    out=$(mr_run reply 7 901 "$d/body.md")
    assert_has "mr-review github reply" "$out" "reply 903"
    assert_has "mr-review github reply uses the replies path" "$(cat "$d/log")" 'POST repos/team/proj/pulls/7/comments/901/replies'

    out=$(mr_run resolve 7 901)
    assert_has "mr-review github resolve finds the thread" "$out" "resolved 901"
    assert_has "mr-review github resolve runs the mutation" "$(cat "$d/log")" 'resolveReviewThread'

    out=$(mr_run note 7 "$d/body.md")
    assert_has "mr-review github note posts an issue comment" "$out" "note 902"

    out=$(mr_run open feature/x main "Add x" "$d/body.md")
    assert_has "mr github open creates a pull request" "$out" "created 8 u8"
    assert_has "mr github open looks up owner:branch" "$(cat "$d/log")" 'pulls?state=open&head=team%3Afeature%2Fx'
    assert_has "mr github open sends head and base" "$(cat "$d/log")" '"base": "main"'

    out=$(STUB_EXISTING=1 mr_run open feature/x main "Add x" "$d/body.md")
    assert_has "mr github open returns the open one" "$out" "exists 5 u5"

    out=$(mr_run describe 7 "$d/body.md")
    assert_has "mr github describe patches the body" "$out" "described 7 u7"
    assert_has "mr github describe uses PATCH" "$(cat "$d/log")" 'PATCH repos/team/proj/pulls/7'

    out=$(REVIEW_PROVIDER=gitlab TOKEN="" mr_run refs 7)
    assert_has "mr-review provider override reaches the gitlab branch" "$out" "GITLAB_TOKEN is not set"
}
