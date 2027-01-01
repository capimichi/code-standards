# Code Standards

Structure and architecture rules for our projects. Derived from the three
reference repos (`python-boilerplate`, `memispaintings-frontend`,
`memispaintings-backend`) and defined layer by layer.

## Install

No dotfile manager required:

```sh
git clone https://github.com/capimichi/code-standards.git
cd code-standards && ./install.sh
```

The script clones (or fast-forwards) the repo into
`$CODE_STANDARDS_HOME`, default `$XDG_DATA_HOME/code-standards`
(`~/.local/share/code-standards`), and installs the skills from `skills/`
into `~/.claude/skills/<name>/SKILL.md` (and `~/.config/opencode/skills`
when present), rewriting the `@CODE_STANDARDS_DIR@` placeholder in each
`SKILL.md` to the install directory. Re-run it to update; the repo does
not depend on where it lives. Any dotfile manager (chezmoi, etc.) can call
the same script.

## How to read this

1. `constitution.md` — the non-negotiables in one page. Always in context.
2. `layers/` — one chapter per layer: what it is, who calls it, what must never
   end up inside, examples taken from the real repos (✅ / ❌).
3. `stacks/` — how the layers translate to Python, React and WordPress.
4. `checks/` — runnable configuration (architecture tests, dependency-cruiser,
   ast-grep) to fail the build on machine-verifiable rules.

## Golden rule

Every rule states **how it is verified**: *automatic* (tool/gate) or *judgement*
(review checklist for humans/LLM). If it can be verified by machine, the check
lives in `checks/`; the document only explains the why.

## Index

| Document | Content |
|---|---|
| [constitution.md](constitution.md) | The 12 non-negotiable rules |
| [layers/overview.md](layers/overview.md) | Layer map, call flow, "who calls whom" table |
| [layers/repository.md](layers/repository.md) | Local persistence, `DatabaseManager`, transactions |
| [layers/client.md](layers/client.md) | Communication with external systems |
| [layers/entity-model.md](layers/entity-model.md) | ORM entity vs transit model |
| [layers/mapper.md](layers/mapper.md) | Translation between representations |
| [layers/factory-generator-helper.md](layers/factory-generator-helper.md) | Entity construction, derived content, pure utility |
| [layers/service.md](layers/service.md) | Business logic, use cases, transactions |
| [layers/manager.md](layers/manager.md) | Infrastructure adapters |
| [layers/entrypoints.md](layers/entrypoints.md) | Controller, CLI command, Celery task |
| [layers/config-container.md](layers/config-container.md) | Config from env, composition root |
| [stacks/python.md](stacks/python.md) | Python translation |
| [stacks/react.md](stacks/react.md) | React / TypeScript translation |
| [stacks/wordpress.md](stacks/wordpress.md) | WordPress translation (hooks, plugins) |
| [stacks/go.md](stacks/go.md) | Go translation (packages, consumer-side interfaces) |
| [stacks/rust.md](stacks/rust.md) | Rust translation (modules, traits, Result) |
| [stacks/node.md](stacks/node.md) | Node / TypeScript backend (NestJS, Express/Fastify) |
| [stacks/php.md](stacks/php.md) | PHP (plain, Laravel, Symfony) |
| [stacks/_template.md](stacks/_template.md) | Template and criteria for adding a new stack |
| [checks/README.md](checks/README.md) | Automated checks and how to enable them |
| [skills/](skills/) | Agent skills (Claude Code, opencode) installed by `install.sh` |
| [baseline.md](baseline.md) | First measurement of the three reference repos (jscpd, lizard) and initial thresholds |

## Document conventions

- ✅ = compliant example · ❌ = non-compliant example, with the file reference.
- "Known violations" = places in the current repos to fix, not new rules.
- Paths are relative to the root of the project the rule applies to.
- Repo names: `boilerplate` = python-boilerplate, `frontend` =
  memispaintings-frontend, `backend` = memispaintings-backend.
