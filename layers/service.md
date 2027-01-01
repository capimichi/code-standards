# Service

## What it is

The only place where business logic lives. One service per domain area
(`OrderService`, `PaintingService`) with **public methods = use cases** and
**private methods = steps**. It orchestrates repository, client, mapper,
factory, generator and infrastructure managers; it opens transactions when
needed.

There is no separate `orchestrator/` layer: a multi-step flow is a public
method of the service.

## Rules

| Rule | Value |
|---|---|
| Granularity | Per domain. Public method = a complete use case leaving the system in a valid state (`publish`, `update_price`, `mark_sold`) |
| Private steps | Helpers of the same service (`_create`, `_generate_variants`, `_notify_published`). A private step alone is not a use case unless it makes sense on its own (`regenerate_images(painting_id)` can be public) |
| Shared step | If a step serves another service or entity, extract it into an injected collaborator (`ImageService`), do not make the step public "to reuse it" |
| Dependencies | Repository, client, mapper, factory, generator, manager, collaborators via constructor DI. Collaborators allowed if the injection graph is **acyclic** |
| Who calls it | Controller, command, task, UI (React). Never entities, mappers, factories, other entry points. It never imports a task module or the queue framework: to queue work it calls the injected queue manager (`JobQueueManager`) |
| Return | Entity, or a domain result model when the output needs more than the entity. Never the response model of a specific caller |
| Transactions | The service owns them via `DatabaseManager.transaction()` (see repository.md) |
| Never inside | FastAPI/Click/React/HTTP details, SQL, formatting for the UI, env reads (injected via config), `celery`/`kombu` or any `task/` import |
| Dependencies growing | A service with 7–8 injected dependencies or > ~300 lines signals extraction: move collaborators out |
| Facade services | A service that only forwards (no rules) is allowed as a facade, but everyone must go through it; nobody calls the underlying client/repo directly |

## Relationship rules

- A service may inject another service as a **collaborator** (specialized
  work), provided the graph has no cycles.
- A service never injects a caller of itself (controller → service, never the
  reverse).
- Before injecting another service, ask: is it specialized work (yes,
  collaborator) or is it "I need a rule from another domain" (then it is a
  design smell: maybe the rule belongs here or to a shared collaborator).

## Examples

✅ Service with use cases as public methods and steps private:

```python
# service/paintings/painting_service.py
class PaintingService:
    def __init__(self, db, paintings: PaintingRepository, images: ImageService,
                 translator: TranslationService, factory: PaintingFactory,
                 mapper: PaintingMapper):
        ...

    def publish(self, data: PaintingInput) -> Painting:      # use case
        with self.db.transaction():
            painting = self._create(data)
            self._import_source_texts(painting)
        self._generate_variants(painting)                     # slow, outside tx
        return painting

    def _create(self, data: PaintingInput) -> Painting: ...   # step
```

✅ Service that queues work through the injected queue manager:

```python
# service/download_queue_service.py
class DownloadQueueService:
    def __init__(self, cache_manager: CacheManager, job_queue: JobQueueManager):
        self.cache_manager = cache_manager
        self.job_queue = job_queue

    async def enqueue_download(self, cache_key: str) -> bool:
        if not await self.cache_manager.enqueue_download(cache_key):
            return False
        try:
            self.job_queue.enqueue_download(cache_key)   # the manager knows the task name and queue
        except JobQueueError:
            self.logger.warning("queue unavailable, download stays queued in the db", extra={"cache_key": cache_key})
        return True
```

❌ Service importing the task module to enqueue it (the loop
`service → task → service` comes back, and the task module gets loaded in
the API process):

```python
# service/download_queue_service.py — WRONG
async def enqueue_download(self, cache_key: str) -> bool:
    if not await self.cache_manager.enqueue_download(cache_key):
        return False
    from namespace.task.download_task import download_task   # WRONG: producer imports the worker entry point
    download_task.apply_async(args=[cache_key], queue="downloads")
    return True
```

✅ Facade service (no logic, but everyone uses it):

```ts
// frontend/src/services/ProductService.ts
async getProducts(): Promise<Product[]> { return this.client.getProducts(); }
```

Only if components call `productService.getProducts()` and never
`productClient.getProducts()`.

❌ Service that returns the caller's response model:

```python
# boilerplate namespace/service/example_service.py — WRONG
def get_example(self) -> ExampleModel:   # ExampleModel is also the controller's response_model
```

The controller should map the result into its own `ExampleResponse`.

❌ Controller calling `.delay()` directly (composizione in the entry point):

```python
# boilerplate namespace/controller/example_controller.py:594-596 — WRONG
async def trigger_async_task(...):
    async_result = example_task.delay(title=title, message=message)
```

The use case must live in a service method (e.g. `ExampleService.schedule_example(...)`),
which the controller and the task wrapper both call.

❌ Business rule duplicated in service and client:

- Rule "one piece per painting" appears in `CartContext.tsx:76-78`,
  `CartClient.ts:1010-1024` (quantity forced to 1) and backend
  `memi-core.php:860` (`woocommerce_is_sold_individually`). It must be a rule
  of **one** service (server-side is the authoritative one); the others enforce
  without re-deciding.

❌ Service importing framework details indirectly:

```ts
// frontend/src/services/PaintingService.ts:1,19-21 — borderline
import i18n from "@/i18n";
private getLocale() { return getValidLanguage(i18n.language); }
```

The language is context: get it from the caller (the query hook already passes
it) instead of the global singleton.

## Known violations & context (reference repos)

- **boilerplate** — `service/example_service.py` returns `ExampleModel` (the
  API response model) → violates rule 8. Also thin: `ExampleService` wraps a
  single client call.
- **boilerplate** — `orchestrator/example_orchestrator.py` exists only as a
  placeholder: delete the folder when porting the structure (see overview).
- **boilerplate** — `manager/example_manager.py` is business on top of the
  repository (`create`, `list_examples`): per the manager rules it should
  become part of the service, not a separate infrastructure manager.
- **frontend** — `PaintingService`, `ProductService`, `ContactService`,
  `NewsletterService` are classes with one method each; the first two are
  pure facades. Accepted as facade, provided the UI never bypasses them.
- **frontend** — `CartContext.tsx` holds a business rule ("max 1 piece per
  painting") and instantiates `CartClient` directly: the cart logic should be a
  `CartService` injected by `ServicesProvider`.
- **backend** — `memi-core.php` is 1,326 lines of hooks doing CORS, WebP, REST
  paintings, anti-spam, Woo checkout, email dedup and newsletter. That is the
  service+entrypoint layer all in one file. Target shape:
  `includes/service-*.php`, `includes/repository-*.php`,
  `includes/client-*.php`, main file = registration only.
- **backend** — `headless-string-translator`: `HST_Sync` is the closest thing
  to a service (copies source texts on save), but it calls
  `HST_Repository::*` statically and is itself called from WordPress hooks
  (`save_post`, `saved_term`, …). Hook → HST_Sync is the allowed direction;
  the admin (`class-admin.php`) calling the repository directly is the
  violation.
- **backend** — CF7 has two ways of handling newsletter and contact sharing the
  same `wpcf7_posted_data` filter (`memi-core.php:524` and `:1098`): two
  responsibilities in one hook; each should be its own service hooked once.

## Checklist (review)

- [ ] Does the service import FastAPI/Click/React/HTTP framework symbols?
- [ ] Does it read env or build URLs/config itself?
- [ ] Does every public method represent a complete use case?
- [ ] Are there rules duplicated in an entry point or a client?
- [ ] Is the injection graph acyclic?
- [ ] Are transactions opened only here?
- [ ] Does it return a caller-specific model?
