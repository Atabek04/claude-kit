---
name: dep-audit
description: Audits Maven (pom.xml), npm (package.json, lockfile) and Python (uv) dependencies for known vulnerabilities, transitive ones included, and picks the safe upgrade, the lowest fixed version and the newest stable, from live advisory data. Use for "/kit:dep-audit", "check dependencies for CVEs", "are our libs vulnerable", "upgrade X safely", "what version of X is safe", a Dependabot, Snyk or Trivy finding, or before bumping any library version.
---

# Dependency audit and safe versions

List the vulnerable dependencies, transitive ones included, then give each the **lowest version that fixes every known
advisory** and the **newest stable**. Versions come from live data, never from memory.

Device extras, if the file exists: `~/.claude/dep-audit.md` (the stack inventory, org-internal group ids to skip).

## 0. Data sources (free, no auth)

| Need | Source |
|---|---|
| Advisories for one version | OSV `POST https://api.osv.dev/v1/query` `{"package":{"name":"<n>","ecosystem":"Maven\|npm\|PyPI"},"version":"<v>"}`; `vulns[].affected[].ranges[].events` holds the `fixed` versions |
| Every version and its advisories | deps.dev `GET https://api.deps.dev/v3/systems/{maven,npm,pypi}/packages/<urlenc name>` and `.../versions/<v>` (`advisoryKeys`, `isDeprecated`, `publishedAt`); Maven name `group:artifact`, `:` as `%3A` |
| Support line, EOL | `https://endoflife.date/api/<product>.json` (`spring-boot`, `quarkus-framework`, `nodejs`, `react`, `nextjs`, `python`, `postgresql`) |
| npm stable tag | `https://registry.npmjs.org/<pkg>` → `dist-tags.latest` |
| Maven latest | `https://search.maven.org/solrsearch/select?q=g:<g>+AND+a:<a>&core=gav&rows=20&wt=json` |
| Advisory detail | `https://api.osv.dev/v1/vulns/<GHSA or CVE id>` |

Helper, in this skill's `scripts/`: `python3 -I safe_version.py <maven|npm|pypi> <name> <current>` prints the current
advisories and the newer stable versions marked CLEAN or `N adv`.

These APIs receive package names and versions only. Never send code, configs or org-internal artifact names: skip the
internal group ids.

## 1. Inventory: resolved versions, not declared ones

A parent BOM (Spring Boot, Quarkus) manages most versions, and transitive dependencies carry most CVEs.
- **Maven:** `mvn -q dependency:list -DincludeScope=runtime -DoutputFile=<scratch>/deps.txt` (`./mvnw` if present);
  the parent is `<parent>`, overrides are `<properties>` such as `<jackson-bom.version>`.
- **npm:** `package-lock.json` is the resolved tree; `npm ls <pkg>` shows who pulls a transitive.
- **uv:** `uv.lock`, `uv tree`.

## 2. Scan

1. `osv-scanner scan source -r <repo>` when installed (pom.xml via deps.dev, package-lock.json, uv.lock).
2. npm: `npm audit --omit=dev --json` is the prod surface; dev findings are reported apart, lower priority.
3. No scanner: OSV `POST https://api.osv.dev/v1/querybatch` with `{"queries":[...]}` built from step 1.

Scanner gaps, always covered:
- **osv-scanner can miss direct npm dependencies.** Cross-check with `npm audit --json` and an OSV querybatch over
  every `node_modules/*` entry of `package-lock.json`.
- **Internal Maven artifacts or SNAPSHOT parents** make osv-scanner fail with `failed resolution ... not found` and
  report nothing. Fall back to `dependency:list` (the local `~/.m2` holds the internal ones), parse `g:a:type:v:scope`,
  drop the internal group ids, OSV querybatch.
- **A parent bump is not clean by itself.** The newest Boot or Quarkus patch can still manage a vulnerable Tomcat or
  Jackson: read the managed versions from the BOM pom, OSV-check them, override only the ones still vulnerable.
- zsh does not word-split `$x`: in loops use `${=x}` or pass arguments separately.

## 3. Triage each finding

- Severity from OSV `severity` or `database_specific.severity`: CRITICAL > HIGH > MODERATE > LOW.
- Reachability: is the vulnerable feature used (axios `config.proxy`, Tomcat HTTP/2 with HTTP/2 off, SnakeYAML on
  untrusted YAML)? Say reachable, not reachable or unknown, with the grep as evidence; never assume unreachable.
- Scope: `test` and dev-only dependencies are low priority.
- One root dependency often fixes many CVEs: a parent bump fixes Tomcat, Jackson, Netty and Spring Security at once.

## 4. Pick the version

1. **Fix at the root.** A transitive under a BOM gets the parent's patch bump first; only without a fixed parent, one
   property override (`<tomcat.version>`) or npm `overrides`, removed at the next parent bump.
2. **Stable only.** No alpha, beta, RC, M, SNAPSHOT, canary or `next`; nothing `isDeprecated`; nothing published less
   than 7 days ago, so a malicious release has time to be caught.
3. **Same line first.** The lowest version whose OSV `fixed` covers every advisory and whose own `advisoryKeys` is
   empty; a patch bump is a drop-in.
4. **The line must be supported** (endoflife `eol`). An EOL line with no fixed patch is a migration, not a bump.
5. **Compatibility:** Java version, Spring Boot 2 → 3 (`javax` → `jakarta`), 3 → 4 (Jackson 3, Jakarta EE 11), React
   and Next majors. Read the migration guide before recommending a major (`CLAUDE.md` § Libraries).
6. Verify after the change: the build green and `dependency:tree` showing the new version, or `npm ci && npm run build
   && npm audit`; rescan, the finding is gone.

## 5. Output

Per repo, most severe first:

| Dep (direct, or transitive via X) | Current | Advisories (sev) | Reachable? | Safe min | Latest stable | Change |

Change = patch, minor, major migration or override. Then one line per repo: the single bump that fixes most (usually
the parent), and one line per major bump on its contract or behaviour risk. Edit a pom or package file only when
asked, one repo per commit.
