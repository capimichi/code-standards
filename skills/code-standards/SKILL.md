---
name: code-standards
description: "Use ONLY when the user explicitly invokes the 'code-standards' skill or asks for a code-standards review. Reviews a diff, module or repo against the canonical architecture standards and reports findings."
---

# Code standards — review

The canonical rules live in `@CODE_STANDARDS_DIR@/` (cloned from
`capimichi/code-standards`). Read them from there; never copy content into
this skill.

## Steps

1. **Detect the stack** of the project you are in: `pyproject.toml`/`requirements.txt`
   → `stacks/python.md`; `package.json` with React → `stacks/react.md`; Node
   server → `stacks/node.md`; `composer.json`/WP plugin → `stacks/wordpress.md`
   or `stacks/php.md`; `go.mod` → `stacks/go.md`; `Cargo.toml` → `stacks/rust.md`.
   A monorepo can need more than one.
2. **Read** `@CODE_STANDARDS_DIR@/constitution.md`, the stack page(s),
   `checks/review-checklist.md` and the relevant `layers/*.md`.
3. **Determine the scope**: the user's target (diff vs main, or a module/path).
   If it is a diff, focus on changed lines plus their direct context; if a
   module, read it whole.
4. **Review** with the checklist. For each finding check the concrete failure
   scenario: a rule broken with no possible harm is not a finding.
5. **Output** — findings sorted by severity, one block each:

   ```
   [high|medium|low] path/file.ext:line — RULE-ID (e.g. constitution 3, client.md)
   What: <the defect in one sentence>
   Scenario: <inputs/state → wrong outcome>
   Fix: <smallest change that complies>
   ```

   Then a short "compliant / not found" list of the dimensions checked.
   Do not report style handled by automatic tools (formatting, imports,
   line length). Do not modify files unless the user asks after the report.

## Sub-checks

For a single dimension, the user can invoke the focused skills:
`code-standards-boundaries`, `code-standards-duplication`,
`code-standards-monoliths`, `code-standards-dead-code`, `code-standards-bugs`.
Each loads only what it needs.

## Rules of evidence

- Cite file:line of the actual code and the rule document that is violated.
- Local project rules (AGENTS.md / CLAUDE.md) may be stricter or differ from
  the standard: local wins for that project, and the conflict is flagged, not
  silently resolved.
- If the standard is silent on a case, say so and do not invent a rule.
