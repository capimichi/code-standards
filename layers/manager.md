# Manager (infrastructure)

## What it is

An adapter of infrastructure: an object that wraps a resource of the
environment — a connection, a folder, a cache — receives its configuration via
DI from the composition root, and exposes concrete operations on that
resource.

Examples: `DatabaseManager`, `CacheManager`, `AssetManager`.

## Rules

| Rule | Value |
|---|---|
| Role | Infrastructure only. No domain knowledge: it does not know what a `Painting` is |
| Configuration | Passed in the constructor by the composition root (path, DSN, cache dir). Never reads `os.environ` directly |
| Methods | Mechanical operations on the resource (`query`, `execute`, `transaction()`, `get`, `set`, `path_for`) |
| Who uses it | Service, repository (`DatabaseManager`), entry point only for technical things (e.g. asset path), other managers |
| Never inside | Business rules, domain entities decisions, HTTP clients |
| Boundary | The moment a manager contains a rule ("if the file exists do not overwrite", "cache expires based on the user plan"), that rule moves to the service: the manager keeps the mechanical operation |

## JobQueueManager

The queue manager is the infrastructure adapter between the services and the
background queue (Celery in Python, a queue client elsewhere). It is a
concrete injected class acting as an implicit port: no `Protocol`/`ABC` until
a second real implementation exists (rule 10); test fakes just implement the
same methods.

| Rule | Value |
|---|---|
| Configuration | Receives the queue client (the configured framework app) from the composition root; never builds it, never reads env |
| Methods | Mechanical operations by intent: `enqueue_download(cache_key)`, `enqueue_fetch_media(...)`, `inspect_tasks()`. Each method knows the task name and queue; they live in a constants module outside `task/` shared with the task wrappers |
| Publishing | By name on the queue client (`send_task(name, args=..., kwargs=..., queue=..., countdown=..., retry=False, ignore_result=True)` for fire-and-forget jobs), never by importing a task module. Explicit queue argument; no publish retry; short connection timeouts |
| Decisions | None: whether to enqueue, and which fallback on failure, belong to the service. The manager only reports success or raises |
| Errors | Wrap **only** broker/transport/timeout failures (`OperationalError`, `TimeoutError`, connection errors) in `JobQueueError`. Let programming errors (`TypeError`, `KeyError`) propagate: they are bugs, not an unavailable queue |
| Inspection | `inspect_tasks(timeout)` returns normalized dicts (`{"active": {}, "reserved": {}, "scheduled": {}}`): each call can return `None` when no worker answers, and every call is a separate broadcast that waits up to `timeout`, so give up on the first transport error. Call it from a sync context (a `def` route runs in the threadpool), not inline in `async def` |

```python
# manager/job_queue_manager.py
class JobQueueError(Exception):
    pass

class JobQueueManager:
    def __init__(self, celery_app):
        self._app = celery_app

    def _enqueue(self, name: str, args=(), kwargs=None, countdown=None) -> str | None:
        queue = TASK_QUEUE[name]
        try:
            result = self._app.send_task(
                name, args=list(args), kwargs=kwargs or {},
                queue=queue, countdown=countdown, retry=False, ignore_result=True,
            )
        except TRANSPORT_ERRORS as exc:          # kombu OperationalError, TimeoutError, ...
            raise JobQueueError(f"cannot publish {name}") from exc
        return result.id

    def enqueue_download(self, cache_key: str) -> None:
        self._enqueue(DOWNLOAD_MEDIA_TASK, args=[cache_key])
```

The app itself (broker URL, serializers, timeouts, routes, `set_default()`)
is built once in the composition root from a typed config object
(`CeleryConfig`), see `config-container.md`. The manager and the task
wrappers are the only layers that import the queue framework.

## DatabaseManager

The central nucleus for persistence. Owns the connection/session, exposes
`transaction()` (context manager, reuses the current scope if nested), is
injected into every repository and into the services that need transactions.
See `repository.md`.

## Examples

✅ Infrastructure manager:

```python
# manager/asset_manager.py
class AssetManager:
    def __init__(self, assets_root: Path):
        self._root = assets_root

    def path_for(self, relative: str) -> Path:
        return self._root / relative

    def exists(self, relative: str) -> bool: ...
```

✅ Cache manager configured at the root:

```python
# container/default_container.py
cache_manager = CacheManager(cache_dir=Path(os.environ.get("CACHE_DIR", "var/cache")))
```

❌ Manager that became a service:

```python
# WRONG: domain rule inside an infrastructure object
class AssetManager:
    def save_painting_image(self, painting, file) -> str:
        if painting.status == "sold":
            raise ValueError("cannot change sold painting image")
        ...
```

The check is a service rule (`PaintingService.change_image`), the file write
is the manager.

❌ Manager reading env in its constructor body:

```python
# borderline: the config must come from the composition root
class CacheManager:
    def __init__(self):
        self._dir = os.environ["CACHE_DIR"]
```

## Known violations & context (reference repos)

- **boilerplate** — `namespace/container/default_container.py:453-503`: the
  container itself plays the role of "configuration + directories + logging +
  bindings" (root dir, `var/`, logs, env vars). That is composition root
  behaviour, correct place. A `DatabaseManager` does not exist yet.
- **boilerplate** — `namespace/manager/example_manager.py` is **not**
  infrastructure: `create` → `repository.save`, `list_examples` →
  `repository.list_all`. It is a thin service over a repository. Either fold it
  into `ExampleService` or rename/reframe it. It must not be the model for new
  `manager/` classes.
- **boilerplate** — `namespace/repository/example_repository.py`: the in-memory
  storage lives inside the repository. When a real DB arrives, move the
  connection/session to `DatabaseManager`.
- **backend** — `HST_Database` (schema via `dbDelta`) and `HST_Settings`
  (options read/write) are infrastructure. `HST_Database` is a static class
  using the global `$wpdb`: in WordPress the global is the DI container. Accept
  it there, keep the class free of rules.
- **backend** — WordPress `wp_cache_*` usage inside `HST_Repository` is
  mechanical cache access: acceptable, but keep it a one-liner helper (a
  `CacheManager` equivalent) rather than spreading cache logic.
- **frontend** — no manager layer; `localStorage` access is confined to
  `CartClient.ts` (mechanical token storage). Fine; if it grows to a shared
  concern (session, preferences), extract a `StorageManager` in `utils/`.

## Checklist (review)

- [ ] Does the manager mention any domain entity/term?
- [ ] Does it read env/globals for configuration? (config must be injected)
- [ ] Does it contain `if` on domain state?
- [ ] Is the object it wraps a resource of the environment (connection, dir,
      cache, process pool)?
