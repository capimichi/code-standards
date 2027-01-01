---
name: code-standards-boundaries
description: "Use ONLY when the user explicitly invokes the 'code-standards-boundaries' skill or asks a layer-boundaries check. Verifies that imports follow the layer map (who may depend on whom) with the appropriate tool for the stack."
---

# Code standards — boundaries

Read `@CODE_STANDARDS_DIR@/constitution.md` (rules 1, 3, 4, 11),
`layers/overview.md`, and the stack page in `stacks/`.

## 1. Automatic pass (stack-appropriate)

| Stack | Tool | Template |
|---|---|---|
| Python | import-linter + `pytest` architecture test | `checks/importlinter/`, `checks/pytest/test_architecture.py` |
| TS/React/Node | dependency-cruiser | `checks/dependency-cruiser/` |
| PHP | Deptrac or `checks/php/check-boundaries.sh` | `checks/php/` |
| Go | `depguard` / `go-arch-lint` | `stacks/go.md` |
| Rust | `cargo-modules` + custom test | `stacks/rust.md` |

If the project has no config yet, run the template adjusted to the real
package names **in report mode** (do not write files unless asked); if the
tool is missing, say how to install it and offer to.

## 2. Manual pass (rules a tool cannot check)

- Entry points (controller, command, task, page) calling repository, client
  or manager directly.
- `.env` / `os.environ` / `import.meta.env` / `getenv` outside the composition
  root (exception: the task wrapper and WP hooks, once at first line — see
  `constitution.md` rule 1 and `stacks/wordpress.md`).
- Objects created (`new`, `()`) outside the composition root.
- Mappers importing repository/client/manager.
- Service injects a caller of itself, or a cycle in the service graph.

## Output

Findings in the format of `code-standards` review: severity, file:line,
rule document, what/scenario/fix. For each automatic tool: command run and its
summary (violations or "clean").
