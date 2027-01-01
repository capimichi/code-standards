# Layer map

```
entry         controller/   command/   task/   (UI: pages/, components/ + queries/)
                   │            │          │
                   └────────────┼──────────┘
                                ▼
                        service/<domain>/     ← business logic, transactions
                   ┌──────────┬─┴────────┬────────────┬─────────────┐
                   ▼          ▼          ▼            ▼             ▼
            repository/   client/   mapper/   factory/ generator/  manager/ (infrastructure)
                   │          │          │            │             │
                   ▼          ▼          ▼            ▼             ▼
            DatabaseManager  external systems   entity/ model/   config/
```

## Layer table

| Layer | What it is | Who calls it | Injectable dependencies | Never inside |
|---|---|---|---|---|
| `entity/` | ORM row/table + relations, anemic | repository, service, mapper | — | logic, I/O |
| `model/` | per-context data objects (API in/out, service result, client record) | any layer as DTO | — | behaviour, DB access |
| `client/` | communication with external systems; returns a typed raw record | services only | config | entities, formatting, rules |
| `repository/` | local persistence via `DatabaseManager`; generic base + dedicated queries | services only | `DatabaseManager` | rules, network, formatting, transactions |
| `mapper/` | translation between representations, no decisions | any layer at its own boundary | config, formatters, other mappers | repo, client, `DatabaseManager` |
| `factory/` | builds entities with creation rules | services only | DI, pure | saving, DB checks |
| `generator/` | derived values/content (token, sitemap, texts) | services only, another generator | none (pure) | I/O |
| `helper/` | generic pure functions, no domain knowledge | everyone | — | state, I/O |
| `service/` | per domain; public = use cases, private = steps | controller, command, task, UI | repo, client, mapper, factory, generator, collaborators (acyclic) | FastAPI/Click/React |
| `manager/` | infrastructure (Db, Cache, Asset, JobQueue), no domain | service, repo, entry point (technical things) | config | domain rules |
| `task_names.py` (Python) | constants: task names, queue names, name→queue map | queue manager, task wrappers, container | — | logic, imports of `task/` |
| `controller/` | validate → map → one service → map response | router | the service | logic, repo, client |
| `command/`, `task/` | thin entry points like the controller | runner / Celery | the service | logic, repo |
| `config/` | typed config object per area (Pydantic in Python), populated by the composition root | container | — | scattered env reads |
| `container/` | the single place that builds the object graph per entry point | entry point | — | — |

## Call flow (short version)

- `controller/command/task` → **one** public method of a service → response
  mapped by the entry point.
- service → repository, client, mapper, factory, generator, manager.
- Background jobs triggered by the domain: service → queue manager (publishes
  by task name) → broker → worker → task (entry point) → service. The service
  never imports `task/` or the queue framework.
- repository → `DatabaseManager`.
- No backward calls (service → controller never; mapper → repository never).
- No cycles between domain services.

## Roles that no longer exist

- `orchestrator/` — removed as a layer. Multi-step composition lives in a
  public method of the domain service. If two use cases share steps, extract a
  collaborator, not an "orchestrator".
- `ExampleGenerator` as an "entity generator" — merged into the factory.

## Checklist for a new feature

1. Which entry point does it come in through? (route, command, task, UI
   component)
2. What is the use case? → one public method on the domain service
3. What data goes in/out? → input model, entity/result model out
4. Does it need an external system? → client
5. Does it need to save/read? → repository (with a dedicated query)
6. Does it need to build an entity with rules? → factory
7. Where is it wired in the composition root? (one line, single place)
8. Who maps what, at which boundary? (controller: input and output; service:
   client record → entity via mapper)
