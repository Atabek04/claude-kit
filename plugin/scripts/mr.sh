#!/bin/bash
# GitLab merge requests and GitHub pull requests: open, describe, refs, threads, post, reply, resolve, note, status,
# retarget, merge.
# Provider from origin (github.com is GitHub, else GitLab; REVIEW_PROVIDER overrides). Needs jq and curl or gh.
# GitLab: GITLAB_TOKEN, optional GITLAB_URL and GITLAB_PROJECT. GitHub: gh login, optional GITHUB_REPOSITORY.
set -u

die() {
    printf 'mr: %s\n' "$1" >&2
    exit 1
}

command -v jq > /dev/null || die "jq is required"

REMOTE_HOST="" REMOTE_PATH=""
if URL=$(git remote get-url origin 2> /dev/null); then
    case $URL in
        git@*:*) REMOTE_HOST=${URL#git@}; REMOTE_HOST=${REMOTE_HOST%%:*}; REMOTE_PATH=${URL#*:} ;;
        ssh://*) REMOTE_HOST=${URL#ssh://}; REMOTE_HOST=${REMOTE_HOST#*@}; REMOTE_PATH=${REMOTE_HOST#*/}; REMOTE_HOST=${REMOTE_HOST%%/*} ;;
        http*://*) REMOTE_HOST=${URL#*://}; REMOTE_HOST=${REMOTE_HOST#*@}; REMOTE_PATH=${REMOTE_HOST#*/}; REMOTE_HOST=${REMOTE_HOST%%/*} ;;
    esac
    REMOTE_PATH=${REMOTE_PATH%.git}
fi

PROVIDER=${REVIEW_PROVIDER:-}
if [ -z "$PROVIDER" ]; then
    case $REMOTE_HOST in github.com) PROVIDER=github ;; *) PROVIDER=gitlab ;; esac
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
STATUS=0

if [ "$PROVIDER" = github ]; then
    command -v gh > /dev/null || die "gh is required for GitHub"
    SLUG=${GITHUB_REPOSITORY:-$REMOTE_PATH}
    [ -n "$SLUG" ] || die "no origin remote and no GITHUB_REPOSITORY"
else
    [ -n "${GITLAB_TOKEN:-}" ] || die "GITLAB_TOKEN is not set: export it in the shell profile"
    PROJECT=${GITLAB_PROJECT:-$REMOTE_PATH}
    HOST=${GITLAB_URL:-${REMOTE_HOST:+https://$REMOTE_HOST}}
    [ -n "$PROJECT" ] && [ -n "$HOST" ] || die "no origin remote and no GITLAB_URL/GITLAB_PROJECT"
    BASE="$HOST/api/v4/projects/$(printf '%s' "$PROJECT" | sed 's|/|%2F|g')"
fi

# api METHOD PATH [JSON-FILE]: body lands in $TMP/out, the HTTP status in $STATUS; never prints a token.
api() {
    local method=$1 path=$2 data=${3:-}
    if [ "$PROVIDER" = github ]; then
        local args=(api -X "$method" "repos/$SLUG$path")
        [ -n "$data" ] && args+=(--input "$data")
        if gh "${args[@]}" > "$TMP/out" 2> "$TMP/err"; then
            STATUS=200
        else
            STATUS=$(grep -oE 'HTTP [0-9]{3}' "$TMP/err" | head -1 | cut -d' ' -f2)
            STATUS=${STATUS:-500}
        fi
        return
    fi
    local cargs=(-sS -X "$method" -H "PRIVATE-TOKEN: $GITLAB_TOKEN" -o "$TMP/out" -w '%{http_code}')
    [ -n "$data" ] && cargs+=(-H 'Content-Type: application/json' --data "@$data")
    STATUS=$(curl "${cargs[@]}" "$BASE$path") || die "request failed: $method $path"
}

# graphql QUERY [gh -f/-F args...]: GitHub only; response in $TMP/out.
graphql() {
    local query=$1
    shift
    if gh api graphql -f "query=$query" "$@" > "$TMP/out" 2> "$TMP/err"; then STATUS=200; else STATUS=500; fi
}

need_ok() {
    case $STATUS in
        2??) ;;
        401 | 403)
            if [ "$PROVIDER" = github ]; then
                die "$1 was refused (HTTP $STATUS): run gh auth status and log in with repo scope"
            fi
            die "$1 was refused (HTTP $STATUS): GITLAB_TOKEN is set but rejected; it needs a valid token with api scope"
            ;;
        *) die "$1 failed with HTTP $STATUS: $( (jq -r '.message // .error // .' "$TMP/out" 2> /dev/null; cat "$TMP/err" 2> /dev/null) | head -c 300)" ;;
    esac
}

iid_arg() {
    case ${1:-} in
        '' | *[!0-9]*) die "merge request number must be digits" ;;
    esac
}

hex_arg() {
    case ${1:-} in
        '' | *[!0-9a-f]*) die "thread id must be hex or digits" ;;
    esac
}

cmd_refs() {
    if [ "$PROVIDER" = github ]; then
        api GET "/pulls/$1"
        need_ok "read pull request"
        jq '{iid: .number, title, state, web_url: .html_url, source: .head.ref, target: .base.ref,
             diff_refs: {base_sha: .base.sha, start_sha: .base.sha, head_sha: .head.sha}}' "$TMP/out"
        return
    fi
    api GET "/merge_requests/$1"
    need_ok "read merge request"
    jq '{iid, title, state, web_url, source: .source_branch, target: .target_branch, diff_refs}' "$TMP/out"
}

cmd_threads() {
    if [ "$PROVIDER" = github ]; then
        graphql 'query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){pullRequest(number:$n){reviewThreads(first:100){nodes{isResolved comments(first:1){nodes{databaseId body path line}}}}}}}' \
            -f "o=${SLUG%%/*}" -f "r=${SLUG#*/}" -F "n=$1"
        need_ok "list review threads"
        jq -r '.data.repository.pullRequest.reviewThreads.nodes[] | .comments.nodes[0] as $c
            | [($c.databaseId | tostring), ($c.databaseId | tostring), (if .isResolved then "true" else "false" end),
               (($c.path // "-") + ":" + (($c.line // "-") | tostring)), ($c.body | split("\n")[0] | .[0:100])] | @tsv' "$TMP/out"
        return
    fi
    api GET "/merge_requests/$1/discussions?per_page=100"
    need_ok "list discussions"
    jq -r '.[] | select(.notes[0].system == false)
        | [.id, .notes[0].id, (.notes[0].resolved // false | tostring),
           ((.notes[0].position.new_path // "-") + ":" + ((.notes[0].position.new_line // "-") | tostring)),
           (.notes[0].body | split("\n")[0] | .[0:100])] | @tsv' "$TMP/out"
}

plain_payload() {
    jq ".[$2] | {body: (\"\`\" + .path + \":\" + (.line | tostring) + \"\`\\n\\n\" + .body)}" "$1" > "$TMP/payload.json"
}

# post NUMBER FINDINGS.json: [{"path","line","body"}], line on the new side of the diff. A line outside the diff is
# posted as a plain comment with path:line in the body, so no finding is lost.
cmd_post() {
    local findings=${2:-} refs head n i path line
    [ -f "$findings" ] || die "findings file not found"
    cmd_refs "$1" > "$TMP/refs.json"
    refs=$(jq -c '.diff_refs' "$TMP/refs.json")
    [ "$refs" != null ] || die "the change has no diff_refs yet"
    head=$(jq -r '.head_sha' <<< "$refs")
    n=$(jq 'length' "$findings")
    for ((i = 0; i < n; i++)); do
        path=$(jq -r ".[$i].path" "$findings")
        line=$(jq -r ".[$i].line" "$findings")
        if [ "$PROVIDER" = github ]; then
            jq --arg head "$head" ".[$i] | {body, commit_id: \$head, path, line, side: \"RIGHT\"}" "$findings" > "$TMP/payload.json"
            api POST "/pulls/$1/comments" "$TMP/payload.json"
            case $STATUS in
                2??) printf '%s\t%s:%s\tinline\n' "$(jq -r .id "$TMP/out")" "$path" "$line" ;;
                422)
                    plain_payload "$findings" "$i"
                    api POST "/issues/$1/comments" "$TMP/payload.json"
                    need_ok "post finding $path:$line"
                    printf '%s\t%s:%s\tplain\n' "$(jq -r .id "$TMP/out")" "$path" "$line"
                    ;;
                *) need_ok "post finding $path:$line" ;;
            esac
            continue
        fi
        jq --argjson refs "$refs" ".[$i] | {body, position: {position_type: \"text\", base_sha: \$refs.base_sha,
            start_sha: \$refs.start_sha, head_sha: \$refs.head_sha, old_path: .path, new_path: .path, new_line: .line}}" \
            "$findings" > "$TMP/payload.json"
        api POST "/merge_requests/$1/discussions" "$TMP/payload.json"
        case $STATUS in
            2??) printf '%s\t%s:%s\tinline\n' "$(jq -r .id "$TMP/out")" "$path" "$line" ;;
            400)
                plain_payload "$findings" "$i"
                api POST "/merge_requests/$1/discussions" "$TMP/payload.json"
                need_ok "post finding $path:$line"
                printf '%s\t%s:%s\tplain\n' "$(jq -r .id "$TMP/out")" "$path" "$line"
                ;;
            *) need_ok "post finding $path:$line" ;;
        esac
    done
}

body_payload() {
    [ -f "${1:-}" ] || die "body file not found"
    jq -n --rawfile body "$1" '{body: $body}' > "$TMP/payload.json"
}

cmd_reply() {
    hex_arg "${2:-}"
    body_payload "${3:-}"
    if [ "$PROVIDER" = github ]; then
        api POST "/pulls/$1/comments/$2/replies" "$TMP/payload.json"
    else
        api POST "/merge_requests/$1/discussions/$2/notes" "$TMP/payload.json"
    fi
    need_ok "reply"
    jq -r '"reply " + (.id | tostring)' "$TMP/out"
}

cmd_resolve() {
    hex_arg "${2:-}"
    if [ "$PROVIDER" = github ]; then
        local node
        graphql 'query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){pullRequest(number:$n){reviewThreads(first:100){nodes{id comments(first:1){nodes{databaseId}}}}}}}' \
            -f "o=${SLUG%%/*}" -f "r=${SLUG#*/}" -F "n=$1"
        need_ok "list review threads"
        node=$(jq -r --argjson c "$2" '.data.repository.pullRequest.reviewThreads.nodes[]
            | select(.comments.nodes[0].databaseId == $c) | .id' "$TMP/out")
        [ -n "$node" ] || die "no review thread with root comment $2"
        graphql 'mutation($t:ID!){resolveReviewThread(input:{threadId:$t}){thread{isResolved}}}' -f "t=$node"
        need_ok "resolve"
        printf 'resolved %s\n' "$2"
        return
    fi
    printf '{"resolved":true}' > "$TMP/payload.json"
    api PUT "/merge_requests/$1/discussions/$2" "$TMP/payload.json"
    need_ok "resolve"
    printf 'resolved %s\n' "$2"
}

cmd_note() {
    body_payload "${2:-}"
    if [ "$PROVIDER" = github ]; then
        api POST "/issues/$1/comments" "$TMP/payload.json"
    else
        api POST "/merge_requests/$1/notes" "$TMP/payload.json"
    fi
    need_ok "note"
    jq -r '"note " + (.id | tostring)' "$TMP/out"
}

branch_arg() {
    case ${1:-} in
        '' | -* | *[!A-Za-z0-9._/-]*) die "branch name must be letters, digits, . _ / -" ;;
    esac
}

# describe-payload BODY-FILE TITLE BODY-KEY: the title is sent only when given.
describe_payload() {
    [ -f "${1:-}" ] || die "body file not found"
    jq -n --rawfile body "$1" --arg title "${2:-}" --arg key "$3" \
        '{($key): $body} + (if $title == "" then {} else {title: $title} end)' > "$TMP/payload.json"
}

# open SOURCE TARGET TITLE BODY-FILE: prints the open one for SOURCE if it exists, else creates it.
cmd_open() {
    local source=$1 target=${2:-} title=${3:-} body=${4:-}
    branch_arg "$target"
    [ -n "$title" ] || die "title is required"
    if [ "$PROVIDER" = github ]; then
        api GET "/pulls?state=open&head=$(jq -rn --arg h "${SLUG%%/*}:$source" '$h | @uri')"
        need_ok "find pull request"
        if [ "$(jq 'length' "$TMP/out")" -gt 0 ]; then
            jq -r '.[0] | "exists \(.number) \(.html_url)"' "$TMP/out"
            return
        fi
        describe_payload "$body" "$title" body
        jq --arg head "$source" --arg base "$target" '. + {head: $head, base: $base}' "$TMP/payload.json" > "$TMP/create.json"
        api POST "/pulls" "$TMP/create.json"
        need_ok "create pull request"
        jq -r '"created \(.number) \(.html_url)"' "$TMP/out"
        return
    fi
    api GET "/merge_requests?state=opened&per_page=100&source_branch=$(jq -rn --arg s "$source" '$s | @uri')"
    need_ok "find merge request"
    if [ "$(jq 'length' "$TMP/out")" -gt 0 ]; then
        jq -r '.[0] | "exists \(.iid) \(.web_url)"' "$TMP/out"
        return
    fi
    describe_payload "$body" "$title" description
    jq --arg s "$source" --arg t "$target" '. + {source_branch: $s, target_branch: $t}' "$TMP/payload.json" > "$TMP/create.json"
    api POST "/merge_requests" "$TMP/create.json"
    need_ok "create merge request"
    jq -r '"created \(.iid) \(.web_url)"' "$TMP/out"
}

# describe NUMBER BODY-FILE [TITLE]: replaces the description, and the title when given.
cmd_describe() {
    if [ "$PROVIDER" = github ]; then
        describe_payload "${2:-}" "${3:-}" body
        api PATCH "/pulls/$1" "$TMP/payload.json"
        need_ok "describe pull request"
        jq -r '"described \(.number) \(.html_url)"' "$TMP/out"
        return
    fi
    describe_payload "${2:-}" "${3:-}" description
    api PUT "/merge_requests/$1" "$TMP/payload.json"
    need_ok "describe merge request"
    jq -r '"described \(.iid) \(.web_url)"' "$TMP/out"
}

# status NUMBER: "<number> <state> <target> <merge status> <pipeline>"; merge status is mergeable or the blocker.
cmd_status() {
    if [ "$PROVIDER" = github ]; then
        api GET "/pulls/$1"
        need_ok "read pull request"
        jq -r '"\(.number) \(.state) \(.base.ref) \(.mergeable_state // "unknown") -"' "$TMP/out"
        return
    fi
    api GET "/merge_requests/$1"
    need_ok "read merge request"
    jq -r '"\(.iid) \(.state) \(.target_branch) \(.detailed_merge_status) \(.head_pipeline.status // "-")"' "$TMP/out"
}

# retarget NUMBER BRANCH: changes the target branch, for a stacked request after its base merged.
cmd_retarget() {
    local target=${2:-}
    branch_arg "$target"
    if [ "$PROVIDER" = github ]; then
        jq -n --arg b "$target" '{base: $b}' > "$TMP/payload.json"
        api PATCH "/pulls/$1" "$TMP/payload.json"
        need_ok "retarget pull request"
        jq -r '"retargeted \(.number) \(.base.ref)"' "$TMP/out"
        return
    fi
    jq -n --arg b "$target" '{target_branch: $b}' > "$TMP/payload.json"
    api PUT "/merge_requests/$1" "$TMP/payload.json"
    need_ok "retarget merge request"
    jq -r '"retargeted \(.iid) \(.target_branch)"' "$TMP/out"
}

# merge NUMBER: merges only when the request reports mergeable; the source branch is kept.
cmd_merge() {
    local state
    state=$(cmd_status "$1") || exit 1
    case $state in
        *" mergeable "* | *" clean "*) ;;
        *) die "not merged, status: $state" ;;
    esac
    if [ "$PROVIDER" = github ]; then
        api PUT "/pulls/$1/merge"
        need_ok "merge pull request"
        printf 'merged %s\n' "$1"
        return
    fi
    jq -n '{should_remove_source_branch: false}' > "$TMP/payload.json"
    api PUT "/merge_requests/$1/merge" "$TMP/payload.json"
    need_ok "merge merge request"
    jq -r '"merged \(.iid) \(.merge_commit_sha[0:8])"' "$TMP/out"
}

CMD=${1:-}
if [ "$CMD" = open ]; then
    branch_arg "${2:-}"
    cmd_open "$2" "${3:-}" "${4:-}" "${5:-}"
    exit
fi
iid_arg "${2:-}"
case $CMD in
    describe) cmd_describe "$2" "${3:-}" "${4:-}" ;;
    refs) cmd_refs "$2" ;;
    threads) cmd_threads "$2" ;;
    post) cmd_post "$2" "${3:-}" ;;
    reply) cmd_reply "$2" "${3:-}" "${4:-}" ;;
    resolve) cmd_resolve "$2" "${3:-}" ;;
    note) cmd_note "$2" "${3:-}" ;;
    status) cmd_status "$2" ;;
    retarget) cmd_retarget "$2" "${3:-}" ;;
    merge) cmd_merge "$2" ;;
    *) die "usage: mr.sh open <source> <target> <title> <body-file> | <describe|refs|threads|post|reply|resolve|note|status|retarget|merge> <number> [args]" ;;
esac
