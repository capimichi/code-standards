# Automated checks

Each folder is a starting-point configuration to copy into a project. They are
templates: adjust package/module names to the repo.

| Folder | Stack | Verifies (constitution rule) |
|---|---|---|
| `importlinter/` | Python | layer direction, mapper purity, client/repository independence (rules 3, 4, 11) |
| `pytest/test_architecture.py` | Python | import graph: no cycles between services, forbidden edges (rules 3, 9, 11) |
| `dependency-cruiser/` | React/TS | forbidden imports between layers, no fetch outside clients (rules 3, 6, 11) |
| `ast-grep/` | any | forbidden constructs: `fetch` outside `clients/`, `os.environ`/`import.meta.env` outside the composition root (rules 1, 3) |
| `jscpd/` | any | duplicated code blocks (quality gate, ratchet) |
| `tools/` | all | per-language menu: dead code, duplication, size, boundaries (which tool for which finding) |
| `php/` | WordPress | `$wpdb` only in repositories, `wp_remote_*`/`wp_mail` only in clients, hook registrations not duplicated |

The first measurement is in [../baseline.md](../baseline.md).

## Order of adoption (ratchet)

1. **Measure first** — run jscpd / lizard / radon / phpmd without failing the
   build and record the current worst values.
2. **Set thresholds just below the worst value** so no regression passes; the
   existing debt is a baseline, not a failure.
3. **Add architecture tests** for the rules already true in the codebase, then
   one rule at a time as violations get fixed.
4. **Lower the thresholds** whenever a module improves.

Exit code: architecture and forbidden-construct checks fail the gate; size
and duplication checks start as warnings, become errors after the baseline.

## Where the checks run

No hosted CI is assumed. Checks run locally in three stages:

| Stage | Runs | Depth |
|---|---|---|
| pre-commit | fast checks on staged files (lint, secrets, ast-grep, boundary greps) | changed files |
| pre-push | moderate checks (architecture tests, types, dead code, size, duplication) | full repo, ratcheted |
| full run | everything, invoked by hand (e.g. `pre-commit run --all-files`, `make check`) before a release or periodically | full repo |

Any external runner (GitLab CI, Jenkins, a server cron) can call the same full
run command; nothing in the checks depends on GitHub Actions.

## Agent instructions (AGENTS.md / CLAUDE.md)

The "Code standards" section written in the repo points to this standard and to
the local checks, so every agent (Claude Code, opencode, commandmate) finds
them. Claude Code loads `CLAUDE.md` automatically but not `AGENTS.md`: if the
repo has no `CLAUDE.md`, create it as a pointer to `AGENTS.md` — do not copy
the rules:

```markdown
@AGENTS.md
```

One line is enough (Claude Code imports the file). If the repo has neither,
put the "Code standards" section in `AGENTS.md` and add this pointer.

## Tools

| Tool | Install |
|---|---|
| import-linter | `pip install import-linter` |
| pytest | `pytest -q` |
| dependency-cruiser | `npm i -D dependency-cruiser` |
| ast-grep | `brew install ast-grep` (binary `sg`/`ast-grep`) |
| jscpd | `npx jscpd` |
| lizard | `pip install lizard` |
| radon | `pip install radon` |
| phpmd / phpstan / phpcs | via composer dev deps |
| knip (dead code, TS) | `npx knip` |
