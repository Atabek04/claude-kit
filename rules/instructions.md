---
paths:
  - "**/CLAUDE.md"
  - "**/CLAUDE.local.md"
  - "**/AGENTS.md"
  - "**/.claude/**/*.md"
  - "**/SKILL.md"
  - "**/claude-kit/rules/**"
  - "**/claude-kit/README.md"
---

# Writing instructions (CLAUDE.md, rules, skills, agents, briefs)

Loaded instructions cost attention on every turn, and models get less accurate as context grows, even on simple
tasks (Chroma, "Context rot", 2025). Write the smallest set of lines that changes behaviour.

- **Each line prevents a mistake.** Two tests: would removing it cause an error, and would the agent miss it by reading
  the code? Two yeses, or cut it.
- **Write facts and rules, never a lecture.** One rule per bullet: `<do X>` or `<X is Y>`, plus a reason of one clause
  only when the rule looks wrong without it. Cut persuasion, incident stories, dates, praise, role-play ("act as a
  senior designer"), "learned the hard way", and a closing recap or checklist that repeats the rules above it.
- **Principles and pointers, never tutorials.** The model knows languages, frameworks and conventions: name the choice
  ("Conventional Commits", "Kotlin coding conventions") and the exceptions, not the content.
- **Put it where it loads only when needed:**
  - true for every project and turn: the kit `CLAUDE.md`;
  - true for one stack or topic: `rules/<topic>.md` with `paths:` globs;
  - a procedure: a skill (only its description is always loaded; `SKILL.md` under 500 lines);
  - must hold every time and a script can check it: a hook, linter or CI gate, with one line of prose naming it;
  - true for one project: that project's `CLAUDE.md` or its `.claude/rules/`.
- **Every `CLAUDE.md` and rules file stays under 200 lines.** Over it, cut or move before adding.
- **One owner per fact.** Every other file points to it; a copied rule drifts silently, and between two that disagree
  the agent picks one at random. Before adding a rule, grep for it and edit the existing line.
- **Concrete and checkable:** numbers, names, paths, commands. "Be careful" is not a rule.
- **No stacked emphasis** (CRITICAL, NON-NEGOTIABLE, ALL CAPS). A rule that is still missed needs a shorter file or a
  gate.
- **State the rule as it is now.** No history, no "we changed", at most one example per rule.

Sources: Anthropic, Claude Code best practices (code.claude.com/docs/en/best-practices); Anthropic, "Effective context
engineering for AI agents"; Chroma, "Context rot" (trychroma.com/research/context-rot).
