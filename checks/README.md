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

CI exit code: architecture and forbidden-construct checks fail the build; size
and duplication checks start as warnings, become errors after the baseline.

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
