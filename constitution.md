# Constitution

The non-negotiable rules. A change that breaks one is rejected in review or
becomes an explicit, documented exception in the PR (never silent).

## Rules

1. **One composition root per entry point / process.** Only `container/`
   (Python), `servicesContext.tsx` (React), the main plugin file (WordPress)
   construct dependencies. No `new` of service/client/repository/mapper
   anywhere else. Processes that are not ours (a Celery worker, a WordPress
   hook) are entry points of their own: the framework calls their top-level
   function, so that function is where the root is read — once, first line —
   and the resolved object is passed as an argument or captured, never
   re-resolved inside services or loops. In WordPress the default is capturing
   services in the hook closure at bootstrap; a single `get` in the callback
   is allowed only for state that exists at runtime (order, session, user).
   *(verification: grep + code review)*

2. **Business logic lives in `service/`.** Controllers, commands, tasks, UI
   components, repositories, clients, mappers and factories contain no domain
   rules. *(judgement)*

3. **Repository and client are used only by services.** Controllers, commands,
   tasks, UI and other layers never touch them. `.env` / `import.meta.env` are
   read only in the composition root. *(automatic: architecture test)*

4. **The repository has no network I/O and makes no decisions.** It talks only
   to `DatabaseManager`; it takes and returns entities, not models, not SQL from
   the service, no formatting. It never opens or closes transactions.
   *(automatic + judgement)*

5. **The transaction belongs to the service.** The `DatabaseManager` injected
   into the service exposes `transaction()` as a context manager. Outside a
   block, every single call is self-contained. *(judgement)*

6. **Client = external systems, repository = your own persistence.** A client
   returns the protocol record it defines; the mapper turns it into domain. A
   client knows no entity and no presentation. *(judgement)*

7. **Anemic entity.** The entity (ORM row) holds data and relations, no logic.
   The service manipulates it. *(judgement)*

8. **The service does not know its caller's format.** It returns an entity or a
   domain result model; each entry point maps its own output (API response
   model, CLI text, task dict). *(judgement)*

9. **One public service method = one complete use case.** Internal steps are
   private. A step shared with another service is extracted into an injected
   collaborator. The service graph is acyclic. *(automatic: cycles; judgement:
   granularity)*

10. **Factor only when a second case exists.** No factory, generator,
    interface or layer folder without a second real (or planned, for test
    fakes) implementer/use. No folders holding a single placeholder file.
    *(judgement)*

11. **Mappers are pure.** No I/O, no repository/client injected; they may
    receive config, formatters, other mappers. If a conversion must "go and
    fetch" data, it is not mapping: it is a service step. *(automatic: forbidden
    imports in mappers)*

12. **One class per responsibility, one responsibility per file**, role-based
    names (`*Service`, `*Client`, `*Mapper`, `*Repository`, `*Manager`,
    `*Factory`, `*Generator`, `use*Query`, `class-*` in PHP). Above a threshold
    (file > 300 lines, function > 60, complexity > 12) split or extract.
    *(automatic: lizard/radon/eslint complexity, ratchet thresholds)*

## Anti-over-engineering clauses

- Do not create an abstraction (interface, factory, layer) for a single
  implementer, unless it exists to allow a test fake.
- Does the constructor or the data model itself suffice? Then no factory.
- A generic pure function goes in `helper/`, not in a new folder.
- A service that only forwards without adding rules is a facade: allowed only
  if everyone uses it and nobody calls the underlying client/repo directly.
- Size thresholds are ratchets: set just below the current worst value and
  lower them as the code improves.

## Quick verification table

| Rule | How it is verified |
|---|---|
| 1 composition root | grep for `new`/constructor calls of service types outside the root; review |
| 3 only services use repo/client | import-linter / dependency-cruiser / forbidden import lists |
| 4 repository | architecture test (client imports inside repositories) |
| 9 acyclic | architecture test on the import graph |
| 11 pure mappers | architecture test (repo/client imports inside mappers) |
| 12 sizes | lizard / radon / eslint complexity in the size gate |
| 2, 5, 6, 7, 8, 10 | review checklist (judgement) |
