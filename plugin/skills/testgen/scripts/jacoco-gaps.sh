#!/usr/bin/env bash
# Rank classes by measured coverage gaps from the JaCoCo CSV report.
# The plan mode's anchor: gaps are read from real data, never guessed.
#
# Usage:
#   scripts/jacoco-gaps.sh [filter] [sort]
#     filter  substring matched against PACKAGE.CLASS (e.g. "service.order", "OrderService"); empty = all
#     sort    branch (default) | line | method  — which missed-count to rank by
#
# Prints a ranked table: BRANCH_COV% | LINE_COV% | METHODS_MISSED | branch-missed | fq-class
# Run `mvn test` first so target/site/jacoco/jacoco.csv is fresh.
set -euo pipefail

ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
CSV="$ROOT_DIR/target/site/jacoco/jacoco.csv"
FILTER="${1:-}"
SORT="${2:-branch}"

if [[ ! -f "$CSV" ]]; then
    echo "no jacoco.csv at $CSV — run 'mvn test' first" >&2
    exit 1
fi

case "$SORT" in
    branch) SORT_COL=6 ;;   # BRANCH_MISSED
    line)   SORT_COL=8 ;;   # LINE_MISSED
    method) SORT_COL=12 ;;  # METHOD_MISSED
    *) echo "sort must be branch|line|method" >&2; exit 1 ;;
esac

# Columns: 2=PKG 3=CLASS 6=BR_MISS 7=BR_COV 8=LN_MISS 9=LN_COV 12=METH_MISS 13=METH_COV
awk -F, -v filt="$FILTER" -v sc="$SORT_COL" '
NR == 1 { next }
{
    fq = $2 "." $3
    if (filt != "" && index(fq, filt) == 0) next
    br_tot = $6 + $7; ln_tot = $8 + $9
    br_pct = br_tot > 0 ? 100 * $7 / br_tot : 100
    ln_pct = ln_tot > 0 ? 100 * $9 / ln_tot : 100
    printf "%6.1f | %6.1f | %3d | %4d | %s\n", br_pct, ln_pct, $12, $(sc), fq
}
' "$CSV" | sort -t'|' -k4 -rn | \
    awk 'BEGIN { print "BR_COV% | LN_COV% | M_MISS | miss | class"; print "--------|--------|-------|------|------" } { print }'
