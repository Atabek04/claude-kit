#!/usr/bin/env python3
"""Drill into a class's uncovered methods from JaCoCo's XML report.

The .sh script ranks *classes* by branch-missed; this ranks the *methods* inside
one class, with line numbers — the actionable unit a plan row needs. Without it
every plan session re-implements this XML parse by hand.

Usage:
    scripts/jacoco-methods.py <class-filter> [--min-branch N]
      class-filter  substring matched against the fully-qualified class name
                    (e.g. "OrderService", "service.order")
      --min-branch  only show methods with at least N missed branches (default 1;
                    pass 0 to include branch-complete-but-line-missed methods too)

Prints, per matching class, its methods that still have gaps, ranked by missed
branches: LINE | BR miss/total | CX miss | method
Run `mvn test` first so target/site/jacoco/jacoco.xml is fresh.
"""
import sys
import os
import xml.etree.ElementTree as ET
import subprocess

def repo_root():
    try:
        return subprocess.check_output(
            ["git", "rev-parse", "--show-toplevel"],
            text=True, stderr=subprocess.DEVNULL).strip()
    except Exception:
        return os.getcwd()

def counter(el, ctype):
    for c in el.findall("counter"):
        if c.get("type") == ctype:
            return int(c.get("missed")), int(c.get("covered"))
    return 0, 0

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    class_filter = args[0] if args else ""
    min_branch = 1
    if "--min-branch" in sys.argv:
        min_branch = int(sys.argv[sys.argv.index("--min-branch") + 1])

    root = repo_root()
    xml = os.path.join(root, "target", "site", "jacoco", "jacoco.xml")
    if not os.path.isfile(xml):
        sys.exit(f"no jacoco.xml at {xml} — run 'mvn test' first")

    tree = ET.parse(xml)
    found = False
    for pkg in tree.getroot().iter("package"):
        pkg_name = pkg.get("name").replace("/", ".")
        for cls in pkg.iter("class"):
            fq = pkg_name + "." + cls.get("name").split("/")[-1]
            if class_filter and class_filter not in fq and class_filter not in pkg_name:
                continue
            rows = []
            for m in cls.iter("method"):
                bm, bc = counter(m, "BRANCH")
                lm, lc = counter(m, "LINE")
                cm, cc = counter(m, "COMPLEXITY")
                if bm >= min_branch or (min_branch == 0 and lm > 0):
                    rows.append((bm, int(m.get("line", 0)), bc, cm, m.get("name")))
            if not rows:
                continue
            found = True
            rows.sort(key=lambda r: r[0], reverse=True)
            print(f"\n## {fq}")
            print("LINE | BR_miss/tot | CX_miss | method")
            print("-----|-------------|---------|-------")
            for bm, line, bc, cm, name in rows:
                print(f"{line:>4} | {bm:>4}/{bm + bc:<6} | {cm:>7} | {name}")
    if not found:
        print(f"no methods with gaps matched '{class_filter}'", file=sys.stderr)

if __name__ == "__main__":
    main()
