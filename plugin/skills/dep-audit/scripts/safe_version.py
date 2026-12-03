#!/usr/bin/env python3
"""Find newest stable, advisory-free versions of a package via deps.dev.

Usage:
  safe_version.py maven org.springframework.boot:spring-boot 4.0.3
  safe_version.py npm axios 1.13.5
  safe_version.py pypi fastapi 0.115.0

Prints current version advisories, then newest stable versions (no pre-release,
not deprecated) with their advisory count, so the caller can pick the lowest
clean upgrade on the same major line and the newest clean one overall.
"""
import json
import re
import sys
import urllib.parse
import urllib.request

API = "https://api.deps.dev/v3/systems/{sys}/packages/{name}"
PRERELEASE = re.compile(r"(alpha|beta|rc|cr|m\d|milestone|snapshot|preview|next|canary|dev|-\w*\d*$)", re.I)


def get(url):
    with urllib.request.urlopen(url, timeout=20) as r:
        return json.load(r)


def key(v):
    return [int(p) if p.isdigit() else p for p in re.split(r"[.\-]", v)]


def is_stable(v):
    core = v.split("+")[0]
    if re.fullmatch(r"\d+(\.\d+)*(\.RELEASE|\.Final)?", core):
        return True
    return not PRERELEASE.search(core)


def advisories(system, name, version):
    url = API.format(sys=system, name=urllib.parse.quote(name, safe="")) + "/versions/" + urllib.parse.quote(version, safe="")
    try:
        d = get(url)
    except Exception as e:
        return None, str(e)
    return [a["id"] for a in d.get("advisoryKeys", [])], d.get("isDeprecated", False)


def main():
    system, name, current = sys.argv[1].lower(), sys.argv[2], sys.argv[3]
    pkg = get(API.format(sys=system, name=urllib.parse.quote(name, safe="")))
    versions = [v["versionKey"]["version"] for v in pkg["versions"]
                if not v.get("isDeprecated") and is_stable(v["versionKey"]["version"])]
    try:
        versions.sort(key=key)
    except TypeError:
        pass
    cur_adv, _ = advisories(system, name, current)
    print(f"{name} {current}: advisories={cur_adv}")
    try:
        newer = [v for v in versions if key(v) > key(current)]
    except TypeError:
        newer = versions
    major = current.split(".")[0]
    same_major = [v for v in newer if v.split(".")[0] == major]
    picks = same_major[:5] + same_major[-3:] + newer[-5:]
    seen = []
    for v in picks:
        if v in seen:
            continue
        seen.append(v)
        adv, _ = advisories(system, name, v)
        tag = "CLEAN" if adv == [] else f"{len(adv) if adv is not None else '?'} adv"
        print(f"  {v:20} {tag} {'' if not adv else adv}")


if __name__ == "__main__":
    main()
