---
paths:
  - "**/.github/workflows/**"
  - "**/.gitlab-ci.yml"
  - "**/.gitlab/ci/**"
---

# CI jobs

- A test job with a time cap prints every test process's thread stacks and the database's lock waits once its output
  stalls for a few minutes, well before the cap: a cancelled run keeps no clue, and a hang seen only on the runner
  cannot be reproduced locally.
