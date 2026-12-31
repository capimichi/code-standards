# Tools per kind of finding

Which tool finds what, per language. "Automatic" = runnable by a check (hook or manual full run); "review" =
needs the LLM checklist, tools only point at the area.

## Summary: what each tool actually catches

| Kind of finding | What catches it | What does NOT |
|---|---|---|
| Dead code (unused files, exports, attributes) | knip (TS), vulture (Py), compiler/`unused` (Go), `cargo-deny`/`dead_code` (Rust), PHPStan deadCode (PHP) | linters (ruff F401 only unused *imports*) |
| Duplicated code — literal | jscpd (all), dupl (Go, in golangci-lint), phpmd (PHP), pylint duplicate-code | — |
| Duplicated code — semantic (same rule in 2 places with different behaviour) | **nobody automatically** → review checklist + tests of the rule in one place | jscpd (it sees tokens, not meaning) |
| Size / complexity | lizard (multi), radon/ruff (Py), eslint (TS), golangci-lint (Go), clippy (Rust), phpmd (PHP) | — |
| Layer boundaries | import-linter (Py), dependency-cruiser (TS), depguard/go-arch-lint (Go), cargo-modules (Rust), Deptrac (PHP), grep (WP) | type checkers |
| Unused dependencies | knip (TS), deptry (Py), `go mod tidy`, `cargo-machete` (Rust), `composer-unused` (PHP) | package managers |
| Logic bugs | types + static analysis + tests (property-based, mutation) + review | linters |

## Per language

### Python

| Concern | Tool | Command | On the reference repo |
|---|---|---|---|
| Dead code | **vulture** | `vulture namespace --min-confidence 80` | boilerplate: only framework-called names at 60 % (`root`, `health_check`, `task_id` in Pydantic models) → not actionable until a real app exists; raise threshold to 80+ in CI |
| Unused deps | deptry | `deptry .` | — |
| Duplication | jscpd or pylint `duplicate-code` | `jscpd --config .jscpd.json` | 0 clones |
| Size | radon / ruff `C901`, `PLR0912` | `radon cc -n C`, `ruff check --select C901,PLR` | no warnings |
| Boundaries | import-linter | `lint-imports` | template in `checks/importlinter/` |
| Dead imports | ruff `F401` | — | — |

### TypeScript (frontend + Node)

| Concern | Tool | Command | On the reference repo |
|---|---|---|---|
| Dead code | **knip** | `npx knip` | frontend: **8 unused files** (`LazyImage.tsx`, `NewsletterForm.tsx`, `NewsletterSection.tsx`, `ProductsGrid.tsx`, `useProductsQuery.ts`, `types/painting/PaintingIndex.ts`, `utils/fileUtils.ts`, `utils/imageUtil.ts`), 1 unused dep, 1 unused devDep, 5 unused exports (e.g. `contactForm7Endpoint`, `supportedLanguages`), 1 duplicate export. Verify each: components may be referenced only by `scripts/prerender.js` (which knip does not follow) |
| Duplication | jscpd | `npx jscpd src` | 1 clone in `scripts/prerender.js` |
| Size | eslint `complexity`/`max-lines`, or jscpd/lizard | `npm run lint` (rules not enabled yet) | `PaintingDetailPage` 436 NLOC |
| Boundaries | dependency-cruiser | `npx depcruise src --config .dependency-cruiser.cjs` | template in `checks/dependency-cruiser/` |
| Unused deps | knip (also reports deps) | — | `@types/svg-parser`, `@types/react-helmet` |
| Unreachable code | eslint `no-unreachable` (in recommended) | — | — |

Knip config note: add `scripts` as entry points (or a `knip.json` with
`entry: ['src/main.tsx', 'scripts/*.js', 'vite.config.ts']`) or the build
scripts count as dead.

### PHP (WordPress, plain, Laravel, Symfony)

| Concern | Tool | Command | Notes |
|---|---|---|---|
| Dead code | PHPStan `deadCode` + `unused` rules | `phpstan analyse -c phpstan.neon` | needs autoload; for classic WP plugins use the PHPStan WordPress extension |
| Unused deps | `composer-unused` | `composer unused` | Composer projects only |
| Duplication | jscpd or phpmd `DuplicateCode` | — | template excludes `fonts.css` |
| Size / complexity | phpmd `codesize` | `phpmd src text codesize` | `ExcessiveClassLength`, `ExcessiveMethodLength`, `CyclomaticComplexity` |
| Boundaries | Deptrac (Composer) or `checks/php/check-boundaries.sh` (no autoload) | — | `$wpdb` only in repositories, `wp_remote_*` only in clients |
| Unreachable | PHPStan | — | — |

### Go

| Concern | Tool | Notes |
|---|---|---|
| Dead code | compiler (`unused`), golangci-lint `unused`/`deadcode` | unused private funcs/types flagged; exported API not |
| Duplication | `dupl` (in golangci-lint) | clone detection on tokens |
| Size | `funlen`, `gocyclo`, `gocognit`, `maintidx` | ratchet |
| Boundaries | `depguard` or `go-arch-lint` | repo/client only in service |
| Unused deps | `go mod tidy` + `staticcheck` | — |

### Rust

| Concern | Tool | Notes |
|---|---|---|
| Dead code | compiler `dead_code` lint (warn) + `#[allow(dead_code)]` audit | unused private items flagged automatically |
| Unused deps | `cargo-machete` / `cargo-udeps` | |
| Duplication | jscpd | no native clone detector worth adding |
| Size | `clippy::too_many_lines`, `too_many_arguments`, `cognitive_complexity` (pedantic) | ratchet |
| Boundaries | `cargo-modules` (graph, cycles) | no layer rule: custom test on `use` |
| Unsafe / suspicious | `cargo clippy` | |

## What stays manual (case 2 and case 3 semantic)

- **Semantic duplication**: the same rule implemented in two places with
  possibly different behaviour. jscpd/dupl cannot see it. Grep for the
  constant/phrase (`"quantity: 1"`, `"sold_individually"`, language lists) +
  review checklist.
- **Logic bugs**: property-based tests (Hypothesis, fast-check, proptest),
  mutation testing (mutmut, Stryker, cargo-mutants) as periodic metrics,
  review with a scenario.

## Suggested gate layout (local hooks, no hosted CI assumed)

| Stage | Tools | Fails the gate? |
|---|---|---|
| pre-commit · lint/format | ruff / eslint / golangci-lint / clippy / phpcs (staged files) | yes |
| pre-commit · secrets | betterleaks / gitleaks (staged files) | yes |
| pre-commit · forbidden constructs | ast-grep, boundary greps (staged files) | yes |
| pre-push · types | mypy / tsc / phpstan | yes |
| pre-push · boundaries | import-linter / dependency-cruiser / depguard / deptrac | yes |
| pre-push · tests | unit + architecture | yes |
| pre-push · dead code | knip / vulture / unused | warn first, then yes with baseline |
| pre-push · complexity | lizard / eslint / phpmd | warn → yes with ratchet |
| pre-push · duplication | jscpd | warn → yes with ratchet (3 %) |
| full run (manual, periodic) | everything above + mutation tests | yes |

The full run is a single command in the repo (a `make check` target or
`pre-commit run --all-files`); any external runner can call it, but none is
required.
