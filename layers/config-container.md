# Config and container

## Config

| Rule | Value |
|---|---|
| What it is | Typed config objects grouped by area (`ApiConfig`, `CeleryConfig`, `DatabaseConfig`), with defaults centralized. In Python these are Pydantic models (see `stacks/python.md`), never dataclasses |
| Who reads env | Only the composition root (container / `servicesContext.tsx` / plugin main file). Nowhere else: no `os.environ`, no `import.meta.env`, no `getenv` scattered in services, clients, repositories |
| How it travels | Built at the root from env, injected (whole object or fields) into whoever needs it |
| Secrets | Never logged, never in code; read from env at the root |
| Validation | Fail at startup if a required variable is missing, naming the variable |

```python
# config/celery_config.py — a Pydantic model, no env reads inside
from pydantic import BaseModel

class CeleryConfig(BaseModel):
    broker_url: str = "redis://localhost:6379/0"
    timezone: str = "UTC"
```

```python
# container/default_container.py — the only place reading env
celery_config = CeleryConfig(
    broker_url=os.environ.get("CELERY_BROKER_URL", "redis://localhost:6379/0"),
)
```

A `pydantic-settings` `BaseSettings` subclass is fine too, provided it is
instantiated only in the composition root: it declares the env variable names
and validates them at startup, and nobody else reads env.

Framework clients are built in the root too, once, from that config. In
Python the Celery app is the example: the root builds `Celery(...)` from
`CeleryConfig` (broker, backend, timezone, time limits, socket timeouts,
`visibility_timeout` inside `broker_transport_options`) and calls
`set_default()` so every process shares the same configured app: the API
publishes with `send_task`, worker and beat start from it, and `@shared_task`
proxies bind to it. No module other than the container reads `CELERY_*` env
variables or constructs a `Celery` instance. (Send/publish timeouts and no
publish retry protect request handlers; keep the socket timeout above the
Kombu polling interval because the worker consumer shares it.)

## Composition root

| Rule | Value |
|---|---|
| How many | One per entry point — and entries sharing the same object graph share the same root definition (single root module for the app) |
| What it does | Reads env, builds config, constructs managers/clients/repositories/mappers/factories, binds what is injectable, wires services with their collaborators, exposes entry points' dependencies |
| Who uses it | Entry points only (`api.py`, `cli.py`, `worker.py`; `main.tsx`/`App.tsx` via `ServicesProvider`) |
| Service locator | Allowed only where the framework owns `main`: a Celery task wrapper (separate process) and WordPress hook callbacks are entry points of their own, so reading the root once at the first line of the top-level function is their composition root. The resolved object is then passed as an argument or captured, never re-resolved inside services, loops or helpers. Never a pattern inside services/repositories |
| Never inside | Business logic; tests shouldn't need it (they construct explicitly) |

```python
# boilerplate container/default_container.py — correct shape
-default_container = DefaultContainer.getInstance()
-...
-        self.injector.binder.bind(ExampleService, to=example_service)
```

Options for Python: `injector` (current boilerplate) or explicit typed
construction in a `build_container()` function. Both fine; keep one style per
project. For React: `servicesContext.tsx` with explicit `new`s and a
`useServices()` hook. For WordPress: a `memi_container(): object` factory (or
`HST_Services`) returning singletons built from options.

## Known violations & context (reference repos)

- **frontend** — `src/servicesContext.tsx:33-57`: the composition root is
  correct (builds clients, services, exposes via context). Issues: (a) it reads
  env inline (correct place, but should call a small `config.ts` to centralize
  defaults); (b) `CartClient` is not built here → `src/contexts/CartContext.tsx:31`
  creates `new CartClient()` itself. Add it here.
- **frontend** — `src/clients/CartClient.ts:833-836`: hardcoded backend and
  checkout URLs as fallback defaults. Defaults belong to config at the root.
- **frontend** — `src/clients/PaintingClient.ts:1203` and
  `ProductClient`/`ContactClient` receive `backendUrl` from the root: correct.
  Unify: all clients get their URL from the root.
- **boilerplate** — `namespace/container/default_container.py:469-503`: root
  builds config, directories, logging, bindings. Fine. It is over 130 lines
  because of the many example classes; real projects will have fewer.
  `get_var()` is a service locator aside: acceptable only for the root's own
  values.
- **boilerplate** — `namespace/api.py:363-368`: uses `default_container.get_var("api_port")`
  in `__main__`: that's an entry point reading root-owned config, acceptable
  (the root is built there).
- **backend** — `memi-core.php:20`: `getenv('FRONTEND_URL') ?: ($_ENV['FRONTEND_URL'] ?? ...)`
  read inside a hook. Move to one config function called by the composition
  root. Same for `RECAPTCHA_SECRET_KEY` (`memi-core.php:600`).
- **backend** — `config/application.php` (Bedrock) is a config file as code
  convention: keep env reads there; plugin code reads through
  `wp-config` constants or the plugin's config object.
- **backend** — `HST_Settings::get_settings()` is the closest to a config
  object (`includes/class-settings.php`); add the DI-like accessor for services
  in the plugin main file.

## Checklist (review)

- [ ] Any `os.environ` / `import.meta.env` / `getenv` outside the root?
- [ ] Are all constructors of services/clients/repos wired in one place?
- [ ] Does any non-root file call `new`/`()` on a service/client/repo/mapper?
- [ ] Does the root contain logic beyond construction/config?
