# Entry points: controller, command, task

All entry points have the same shape: **receive → validate → map to domain
input → call ONE public service method → map the result to their own output
format**. Zero business logic, zero repository/client/transaction calls.

## Controller

| Rule | Value |
|---|---|
| Responsibility | Transport HTTP only: validate the request model, map input → domain input, call one service method, map entity/result → response model |
| Dependencies | The service only (plus mappers). One service per route |
| Grouping | One controller per domain area, exposing its routes; split when it grows |
| Never inside | Business rules, repository, client, transactions, SQL, `task.delay()` / `.apply_async()` / `.send_task()` |
| Output | Its own `XResponse` model, built with a mapper — never the service's type if that type is a domain model meant for other callers |

```python
# controller/painting_controller.py
@router.post("/paintings", response_model=PaintingResponse)
async def create_painting(request: PaintingCreateRequest):
    result = painting_service.publish(painting_mapper.to_input(request))
    return painting_mapper.to_response(result)
```

## Command (CLI)

Same rules as the controller:

- parsing of options/arguments, output formatting (text, tables, progress) —
  allowed, it is presentation;
- one service method per command;
- no repository/client/business rules;
- the command returns an exit code, the service returns domain data.

`Click` options and output belong here. `AbstractCommand.to_click_command()`
in the boilerplate is the right shape.

```python
class ExampleCommand(AbstractCommand):
    def run(self, title: str | None = None, repeat: int = 1):
        example = self.example_service.get_example(title=title)
        click.echo(example.title)
```

## Task (background / Celery)

- The task is only an adapter: resolves dependencies from the composition
  root (the worker is another process, so the task wrapper is the entry point
  of that process and the `container.get` at its first line is its composition
  root) and delegates to **one** service method. The resolved object is used
  there and passed as an argument, not re-resolved.
- No business logic, no repository, no client calls, no retry policy beyond
  what Celery config declares.
- Return value: a plain serializable dict/JSON of the result (task result), not
  a response model.
- The task class + `@shared_task` wrapper pattern in the boilerplate is
  correct; the import inside the wrapper is justified (separate process).

```python
# task/example_task.py — correct shape
@shared_task(name="namespace.task.example_task")
def example_task(title: str | None = None) -> dict:
    from namespace.container.default_container import DefaultContainer
    task_instance: ExampleTask = DefaultContainer.getInstance().get(ExampleTask)
    return task_instance.run(title=title)
```

## Who starts a background task

The **service** decides that a job must be queued, not the controller
(constitution rule 2). The service never knows the queue framework and never
imports a task module: it asks a **queue manager** (`JobQueueManager` or the
equivalent name in the stack), an injected infrastructure manager built by the
composition root. The manager owns the framework client, the task names and
the queue names; it publishes by name. The whole flow:

```
service ──▶ queue manager ──▶ broker ──▶ worker ──▶ task ──▶ service
             (producer side)      (async boundary)  (executor side)
```

- The broker is an asynchronous boundary: `service → queue manager` is an
  outbound call to an external system, not a call to the task entry point.
  There is no `service ↔ task` loop.
- The task is the entry point of the worker process only: it runs a job the
  broker delivered. It is never invoked by the service and it never enqueues
  or calls another task (no `task → task`, no `.delay()` / `.apply_async()` /
  `.send_task()` inside `task/`). A job that chains another job delegates to
  a public method of a service, which asks the queue manager like any other
  caller.
- The queue manager holds no domain rules: it does not decide *whether* to
  enqueue (the service does) and it does not know domain entities. Its
  operations are mechanical: enqueue a named task on a named queue with
  arguments and an optional countdown, inspect active/reserved/scheduled
  tasks. It is a concrete injected class acting as an implicit port — no
  `Protocol`/`ABC` until a second implementation exists (rule 10); test fakes
  do not need one.
- Task names and queue names are a contract in a module of constants **outside**
  `task/` (e.g. `task_names.py`), shared by the task wrappers (worker side)
  and the queue manager (producer side). `task/__init__.py` stays empty, so
  importing the constants never imports a task module or the framework.
- Error boundary: the manager wraps only broker/transport/timeout failures in
  its own exception (`JobQueueError`); programming errors (`TypeError`,
  `KeyError` from a wrong call) propagate. The service catches `JobQueueError`
  and applies its fallback (log, run inline, mark as failed).
- Publishing must not stall the caller: no publish retry (`task_publish_retry =
  False`, `retry=False` on the send call), short connection timeouts, and on an
  async event loop a blocking send runs in the threadpool (a sync route or
  `run_in_threadpool`), never inline in `async def`.
- Only the queue manager (producer) and the tasks (worker) import the queue
  framework. `service/` never imports `celery`/`kombu` (or the stack
  equivalent) and never imports `task/`.

The controller still never enqueues: it either calls a service method that
queues (e.g. `service.schedule_publish(input)`) or a service method that
decides, from its rules, whether to run inline or to enqueue.

When **one fact has several independent reactions** (or spans bounded
contexts), the service may instead emit a domain event through an injected
event dispatcher and each listener calls the queue manager. That is the
evolution of this rule, not its default: do not build a dispatcher for a
single reaction (rule 10). Periodic tasks (beat/cron) are declared in the
scheduler configuration and never triggered by a service.

## Known violations & context (reference repos)

- **boilerplate** — `controller/example_controller.py:594-596`:
  `example_task.delay(...)` called from the controller → move into
  `ExampleService`.
- **boilerplate** — `controller/example_controller.py:591-592`: returns
  `ExampleModel`, which is the service's own return type and the Pydantic
  model: no mapping at the boundary. Add `ExampleResponse` + mapping.
- **boilerplate** — `task/example_task.py:826-833`: the `@shared_task` name
  duplicates `ExampleTask.task_name` (`namespace.task.example_task` hardcoded
  twice). Keep one constant.
- **boilerplate** — `worker.py:405`: `include=["namespace.task.example_task"]`
  lists task modules by hand; keep it as an explicit tuple in the container
  (task names and queues live in `task_names.py`, `task/__init__.py` stays
  empty).
- **boilerplate** — `namespace/api.py` `health_check` and `root` are technical
  endpoints, allowed without service.
- **boilerplate** — `command/example_command.py`: thin, correct.
- **backend** — every `add_action`/`add_filter` callback is a WordPress entry
  point. The thin version is "callback → service method". `memi-core.php` is
  the opposite: hooks with the logic inline. `functions.php:452-468`
  (`woocommerce_cart_item_name`) builds HTML in a hook: presentation belonging
  to the theme, acceptable only as template/presenter.
- **backend** — REST routes in `memi-core.php:419-485` are the controller
  layer: they should receive, map, call one service, return.
- **frontend** — pages/components are the entry points; pages call one query
  hook / one service method. `CartPage.tsx` calls `useCart()` (context) which
  today embeds logic (see service.md).

## Checklist (review)

- [ ] Does the controller/command/task import repository, client or
      DatabaseManager?
- [ ] Does it contain any `if` expressing a business rule?
- [ ] Does it call more than one service method?
- [ ] Does it map the response into its own type (controller) / format (CLI) /
      dict (task)?
- [ ] Does any entry point call `.delay()` / `.apply_async()` / `.send_task()`
      directly? (must not)
- [ ] Does any service import a `task/` module or the queue framework instead
      of using the injected queue manager? (must not)
- [ ] Does any task call or enqueue another task? (must not: delegate to a
      service method)
