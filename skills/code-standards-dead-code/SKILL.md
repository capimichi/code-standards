---
name: code-standards-dead-code
description: "Use ONLY when the user explicitly invokes the 'code-standards-dead-code' skill or asks a dead-code check. Finds unused files, exports, functions, attributes, dependencies and leftovers with vulture/knip/PHPStan/unused, verifying each finding before proposing deletion."
---

# Code standards — dead code

Read `@CODE_STANDARDS_DIR@/checks/tools/README.md` (dead code row).

## 1. Detect (automatic)

| Stack | Command |
|---|---|
| Python | `vulture <package> --min-confidence 80`; `deptry .` for deps |
| TS/React/Node | `npx knip` (configure entry points: `src/main.tsx`, `scripts/*` if build scripts exist, `vite.config.ts`) |
| PHP | PHPStan `deadCode` + `unused` rules; `composer-unused` |
| Go | golangci-lint `unused`, `deadcode`; `go mod tidy` |
| Rust | compiler `dead_code` warnings; `cargo-machete` |

## 2. Verify every finding before proposing deletion

Known false positives to check one by one:
- framework-called names: route handlers, FastAPI/Pydantic fields, Celery
  tasks, hook callbacks, React components referenced only by build scripts or
  dynamic imports, Pydantic models in `response_model`;
- public API used from outside the scanned path (other repos, templates,
  `scripts/`, `alembic/`, `conftest.py`);
- strings used dynamically (`getattr`, `globals()`, reflection, WP hook names).
  grep the name across the repo (and `scripts/`, `templates/`, `static/`).

Classify: **dead** (propose delete), **used dynamically** (not dead, note),
**temporary flag** ("to remove after migration", commented blocks) →
propose removal if the migration is done.

## Output

Table: finding, location, confidence, verdict (dead / used dynamically /
verify), action. Only deletions confirmed by grep/caller check. No edits
unless asked.
