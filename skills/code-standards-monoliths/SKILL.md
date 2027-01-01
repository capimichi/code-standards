---
name: code-standards-monoliths
description: "Use ONLY when the user explicitly invokes the 'code-standards-monoliths' skill or asks for a size/complexity check. Measures oversized files, functions, classes and complexity with lizard/radon/eslint/phpmd, then proposes splits by responsibility."
---

# Code standards — monoliths

Read `@CODE_STANDARDS_DIR@/checks/lizard/thresholds.md` and
`layers/service.md` (dependency count signal) in
`@CODE_STANDARDS_DIR@/`.

## 1. Measure (automatic)

- Any stack: `lizard <path> -C 12 -L 60 -a 5` (warnings only: CCN, function
  length, parameters).
- Python: `radon cc -n C <path>`, `ruff check --select C901,PLR0912,PLR0915`.
- TS: eslint `complexity`, `max-lines`, `max-depth`, `max-params`.
- PHP: `phpmd <path> text codesize`.
- Go: golangci-lint `funlen`, `gocyclo`, `gocognit`. Rust: clippy pedantic.
- Also look for: services with many injected dependencies (≥ 7-8), files with
  many unrelated exports, a component doing data fetching + presentation.

If thresholds are not configured, report against the project targets and the
ratchet values in `baseline.md` of the canonical repo.

## 2. Interpret (manual)

A big unit is a finding only if it mixes responsibilities. For each hotspot:
- list the responsibilities it carries (state the evidence: functions/sections);
- propose the split: extract step → private method or collaborator; extract
  component/hook; move rules to service; move presentation to presenter/template;
- name the smallest first move (the one that gives a testable seam).

Do not propose splitting a big but single-responsibility unit (e.g. a long
mapper table, a data constant) unless it hides branches.

## Output

Table: unit (file:line), NLOC, CCN, params, verdict (single responsibility /
mixed: list), proposed split. Ordered by impact. No edits unless asked.
