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
  | `controller`, `command`, `task` | `service`, `model`, `mapper`; `task` also `container` inside the wrapper (separate process) and the task-name constants |
  | `service` | `repository`, `client`, `mapper`, `factory`, `generator`, `manager`, `entity`, `model`, `helper`, `config` — **never** `task`, never `celery`/`kombu` |
  | `repository` | `entity`, `manager` (DatabaseManager), `helper` |
  | `client` | `model/client`, `helper`, `config` |
  | `mapper` | `entity`, `model`, `helper`, `mapper` |
  | `factory`, `generator`, `helper` | `entity`, `model`, `helper` (generator: no I/O) |
  | `manager` (queue) | `task_names` constants only — never the `task/` modules, never the container |
  | `task_names.py` | nothing (pure constants) |
  | `container` | everything (composition root), including `celery` and the `task/` modules for `include` |

  Forbidden in particular: `service → controller | command | task`;
  `task → task`; `repository → client`; `mapper → repository | client`;
  `client → entity`. `task/__init__.py` stays empty: importing
  `from namespace.task_names import ...` must never execute task code or
  import the queue framework outside the worker.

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

### Background tasks (Celery)

- The Celery app is built **once** in the container from `CeleryConfig`
  (Pydantic: broker, result backend, timezone, task time limits,
  `visibility_timeout`, socket/connection timeouts; validate
  `visibility_timeout >= task_time_limit`) and made the default app with
  `celery_app.set_default()`. Every process (API, worker, beat) obtains it
  from the container; no other module reads `CELERY_*` env vars or builds a
  `Celery` instance. `worker.py` / `beat.py` stay thin: `celery_app =
  DefaultContainer.getInstance().get(Celery)` at module level (so `celery -A
  package.worker` keeps working), `worker_main` / `Beat(...).run()` in
  `__main__`.
- Publishing: the queue manager (`manager/job_queue_manager.py`) receives the
  app and calls `send_task(name, args=..., kwargs=..., queue=..., countdown=...,
  retry=False, ignore_result=True)` with `name` and `queue` from `task_names.py`.
  `ignore_result=True`: fire-and-forget jobs need no backend entry, and the
  Redis backend would otherwise attach a result consumer (extra connection and
  a retry loop that hangs for seconds when Redis is down). It does not import
  task modules and does not use `.delay()` / `.apply_async()`. Wrap only
  transport errors (`kombu.exceptions.OperationalError`, `TimeoutError`,
  `ConnectionError`) in `JobQueueError`.
- Do not stall request handlers on the broker: `task_publish_retry = False`,
  `retry=False` on `send_task`, short `broker_connection_timeout`,
  `broker_connection_retry` off / `broker_connection_max_retries` bounded,
  `socket_connect_timeout` short and `socket_timeout` of a few seconds (it is
  shared with the worker consumer: too low causes reconnects; if needed,
  re-enable connection retry for worker/beat only). `visibility_timeout` goes
  inside `broker_transport_options`. Set short timeouts for the Redis result
  backend too. In `async def` routes, a synchronous publish must run in the
  threadpool: make the route `def` when it has no real `await`, otherwise
  `run_in_threadpool` / `asyncio.to_thread`.
- Inspection (`inspect_tasks`): `control.inspect(timeout).active() /
  .reserved() / .scheduled()` are three separate broadcasts that each wait up
  to `timeout` (worst case 3 × timeout) and may return `None` when no worker
  answers. Normalize `None` to `{}`, stop at the first transport error, and do
  not call it inline from `async def`.
- `task_names.py` (outside `task/`) is the single contract: task name
  constants, queue constants, one `TASK_QUEUE: dict[str, str]` name→queue map
  used by the queue manager and to build `conf.task_routes`; the `include`
  list stays an explicit tuple of modules in the container. Contract test:
  after the included task modules are loaded, every name in `TASK_QUEUE` is
  in `celery_app.tasks`, and every queue in the map is consumed by the
  worker's `-Q` list. Task wrappers declare their task name with the same
  constant; they never enqueue other tasks (delegate to a service method).
- Logging hooks (`after_setup_logger` etc.): connect them once per process
  with a fixed `dispatch_uid` and take paths from the container config, not
  `os.environ`; connect them only where the signal fires (worker).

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
  scheduling into `ExampleService`, which asks the injected `JobQueueManager`.
- `orchestrator/`, `entity/`, `enum/`, `factory/`, `generator/`, `prompt/`
  hold only examples: remove when starting a real project unless they get a
  real member (constitution rule 10).
- `manager/example_manager.py` is a thin business layer: fold into the service.
