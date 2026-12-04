# Worktrees and cloud sessions

- `isolation: "worktree"` branches from the default branch: for feature-branch work, create each worktree from the
  branch HEAD yourself (`git worktree add -b <branch> <path> <sha>`) and name it in the brief.
- A new worktree has no gitignored files: copy `.env*`, point every origin at a reachable stage (the main checkout's
  may name local services that are not running) and install dependencies in it, never a symlink. Before handing over
  a running app, prove one authenticated call through it; the project's `CLAUDE.md` names the stage values.
- A change spread across many repos (rule cleanup, config sync) is committed from a fresh worktree of each repo off
  its integration branch, never in the repo's main checkout: that checkout holds the owner's uncommitted work and
  branch. Remove the worktree and its local branch after the push. Gitignored files have no branch and are edited in
  place.
- Heavy builds that would exhaust the device go to a cloud session, one file-disjoint task each, branch pushed
  first; what a project must commit for that: [cloud-sessions.md](cloud-sessions.md).
