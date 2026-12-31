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
| Never inside | Business rules, repository, client, transactions, SQL, `task.delay()` |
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

The **service** schedules the task, not the controller (constitution rule 2).
Two variants:

- the controller calls `service.schedule_publish(input)` which enqueues
  `publish_task.delay(...)`;
- or the controller calls `service.publish(input)` and the service decides,
  from its rules, whether it is cheap enough to run inline or to enqueue.

Either way the controller never touches `.delay()`. In Python the service
therefore imports the task module (inside the method, to avoid import cycles)
to call `.delay()` / `.apply_async()`; that outbound import is expected and is
not a backward layer dependency. The service never calls the task's `run()`.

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
  lists task modules by hand; a registry list in `task/__init__.py` would
  keep it in one place.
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
- [ ] Does any entry point call `.delay()` directly? (must not)
