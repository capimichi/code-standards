---
name: code-standards-init
description: "Use ONLY when the user explicitly invokes the 'code-standards-init' skill or asks to initialize code standards in a project. Detects stack and tools, measures a baseline, proposes where to put checks (pre-commit, pre-push, manual full run — no hosted CI assumed) and writes the configuration after confirmation."
---

# Code standards — init

Canonical sources: `@CODE_STANDARDS_DIR@/` (`constitution.md`,
`stacks/<stack>.md`, `checks/README.md`, `checks/tools/README.md`,
`checks/<tool>/`, `baseline.md`).

## Guiding rule

Measure first, then set thresholds just below the current worst value
(ratchet). Never make an existing debt fail the build on first install.

## Steps

1. **Inspect the repo** (read-only): language(s), framework, package manager,
   existing tools (ruff/eslint/golangci-lint/clippy/phpstan/what else is in
   `devDependencies`/`pyproject`/`.pre-commit-config.yaml`),
   existing hooks (`.git/hooks`, `core.hooksPath`, husky, lefthook, pre-commit),
   local rules (`AGENTS.md`/`CLAUDE.md`).
2. **Pick checks** from `checks/tools/README.md` for the stack. Classify:

   | Stage | What goes here | Why |
   |---|---|---|
   | pre-commit | fast, on staged files only: lint/format (ruff, eslint, gofmt), secret scan (existing, e.g. betterleaks/gitleaks), ast-grep rules on staged files, boundary greps | seconds, blocks obvious regressions |
   | pre-push | moderate on the full repo: architecture test, type check, vulture/knip, jscpd, lizard/phpmd, tests | tens of seconds, ratcheted |
   | full run | everything, invoked by hand (e.g. `pre-commit run --all-files` or a `make check` target) | before releases / periodically |

   Do NOT set up GitHub Actions or assume a hosted CI. The full run must be a
   single command in the repo, so an external runner (any host) could call it
   later, but none is configured. Hooks are local git hooks (pre-commit
   framework or `core.hooksPath` script).
3. **Baseline**: run the measurement tools without thresholds (jscpd, lizard,
   vulture/knip, import-linter in report mode) and record the values in
   `baseline.md` at the project root (or the existing docs folder).
4. **Propose** to the user, before writing: the list of tools with the stage
   for each, the files to add/change (paths), the initial thresholds and the
   exceptions (pre-existing files/patterns to ignore). Use `AskUserQuestion`
   for the choices. Wait for approval.
5. **Write**, then verify: run each hook/script on the current tree; they must
   pass on the baseline (warn, not fail, on existing debt).
6. **Mark in the repo**: add a short "Code standards" section to `AGENTS.md` /
   `CLAUDE.md` pointing to `@CODE_STANDARDS_DIR@` and to the local
   files added. Never copy the standard documents into the project.
   Claude Code loads `CLAUDE.md`, not `AGENTS.md`: if the repo has no
   `CLAUDE.md`, create it with just `@AGENTS.md` (a pointer, see
   `checks/README.md` "Agent instructions").
7. **Report**: what was installed, what was measured, what is left manual.

## Rules

- Do not install anything globally without asking; use the project's own
  manager (`uv`, `npm -D`, `go install` in tools, composer dev).
- Prefer the project's existing tool options over adding new tools
  (e.g. golangci-lint config if golangci-lint is already there).
- One config file per tool, at the path the tool expects.
- No pre-commit hook on the whole repo for slow tools.
- Never add `.github/workflows` or other hosted-CI config unless the user
  explicitly asks for it.
