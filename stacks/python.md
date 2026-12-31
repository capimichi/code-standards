# Python

Reference: `python-boilerplate`, package root `namespace/`.

## Folder layout

```
namespace/
  api.py                  # FastAPI entry point
  cli.py                  # Click entry point
  worker.py               # Celery entry point
  controller/             # FastAPI routers (entry point)
  command/                # Click commands (entry point)
  task/                   # Celery tasks (entry point)
  service/<domain>/       # business logic — flat until a domain has >= 2 files
  repository/             # persistence via DatabaseManager
  client/                 # external systems
  mapper/                 # protocol/domain/API translations
  factory/                # entity builders with creation rules
  generator/              # derived content (pure)
  helper/                 # generic pure functions
  manager/                # infrastructure (DatabaseManager, CacheManager, ...)
  entity/                 # ORM rows
  model/
    api/                  # request/response Pydantic models
    client/               # protocol records (optional: can live near the client)
    service/              # service results
  config/                 # Pydantic models populated by the container
  container/              # composition root
```

## Rules specific to Python

### Imports and DI

- Use constructor injection. `injector` (`@inject` on `__init__`) or explicit
  construction in `build_container()` — pick one per project.
- Import direction (enforced with import-linter or a pytest architecture test):

  | Module | May import |
  |---|---|
  | `controller`, `command`, `task` | `service`, `model`, `mapper`; `task` also `container` inside the wrapper (separate process) |
  | `service` | `repository`, `client`, `mapper`, `factory`, `generator`, `manager`, `entity`, `model`, `helper`, `config`, `task` (only to enqueue: `.delay()` / `.apply_async()`, never `run()`) |
  | `repository` | `entity`, `manager` (DatabaseManager), `helper` |
  | `client` | `model/client`, `helper`, `config` |
  | `mapper` | `entity`, `model`, `helper`, `mapper` |
  | `factory`, `generator`, `helper` | `entity`, `model`, `helper` (generator: no I/O) |
  | `container` | everything (composition root) |

  Forbidden in particular: `service → controller`; `repository → client`;
  `mapper → repository | client`; `client → entity`.

### Models, config and Pydantic

- Do not use `dataclasses`. Pydantic models play every data role:
  - `model/api/`, `model/client/`, `model/service/` — request bodies, response
    models, records, service results;
  - `config/` — config objects (`ApiConfig`, `CeleryConfig`, `DatabaseConfig`),
    built by the composition root, never reading env themselves.
  `pydantic-settings` (`BaseSettings`) is allowed for config if instantiated
  only in the composition root; it declares env names and validates at startup.
- Entities stay as ORM rows (SQLAlchemy models); projects without an ORM (e.g.
  Click/CLI tools) use Pydantic for entities too.
- `model_config = ConfigDict(frozen=True)` for value objects and config is good
  practice but not mandatory.

### DatabaseManager

```python
class DatabaseManager:
    def __init__(self, dsn: str): ...
    @contextmanager
    def transaction(self): ...   # reuses the current scope if nested
```

- Owns the session/connection; repositories receive the same instance.
- Outside `transaction()`, each operation is its own implicit transaction.

### Async

- FastAPI can be `async`; if the DB driver is sync, keep service methods sync
  and let the controller call them (`def` endpoint, FastAPI runs it in a
  threadpool). Do not mix `asyncio` with sync drivers inside services.
- Celery tasks are sync by nature; do not await in tasks.

### Errors

- Client raises `ClientError` (subclass with `status`, `message`).
- Service raises domain exceptions (`OrderAlreadyPaidError`); entry points
  translate to HTTP status (controller), exit code (command), Celery failure
  (task). No `HTTPException` inside services.

### Naming

- Files `snake_case.py`; classes `CapWords`; role suffixes: `OrderService`,
  `PaintingRepository`, `FfmpegClient`, `PaintingMapper`, `OrderFactory`.

## Tooling choices

| Concern | Choice | Alternative | Why |
|---|---|---|---|
| DI | `injector` (current boilerplate) or explicit `build_container()` | `dependency-injector`, manual | Small graphs do not need a framework; keep one style per project |
| CLI | **Click** | `typer` (typed args), `argparse` for trivial tools | Click is the house standard; Typer optional where type hints are wanted |
| Models/validation | Pydantic v2 (models, config, no dataclasses) | — | one data style across the project |
| HTTP (clients) | `httpx` or `requests` | `aiohttp` if async | confined to `client/` |
| DB (repository) | SQLAlchemy 2 + Alembic | `databases`, raw driver | entities = ORM rows |
| Async tasks | Celery | arq / dramatiq | task = thin adapter |
| Tests | pytest | — | + architecture test (checks/pytest) |
| Lint/format | ruff | black + isort | single tool |
| Types | mypy or pyright | — | strict on `namespace/` |
| Boundaries | import-linter | — | layer contracts |
| Size | radon, lizard | — | ratchet thresholds |
| Duplication | jscpd | pylint `duplicate-code` | case 3 |
| Dead code | vulture | — | case 4 |

## Checks to enable

- `import-linter` (`.importlinter` in `checks/importlinter/`) with layers +
  independence from mappers.
- `pytest` test hitting the import graph for cycles between services.
- `radon cc`/`lizard` thresholds.
- `ruff` with `C901`, `PLR0912/PLR0915` (branches/statements), line length.

## Known violations & context

- `service/example_service.py` returns `ExampleModel` (API model): introduce
  `ExampleResponse` in `model/api/`.
- `controller/example_controller.py` calls `example_task.delay()`: move the
  scheduling into `ExampleService`.
- `orchestrator/`, `entity/`, `enum/`, `factory/`, `generator/`, `prompt/`
  hold only examples: remove when starting a real project unless they get a
  real member (constitution rule 10).
- `manager/example_manager.py` is a thin business layer: fold into the service.
