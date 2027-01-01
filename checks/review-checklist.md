# Review checklist (judgement rules)

For human review and LLM review prompts. One block per concern; quote file and
line for each finding.

## Architecture (constitution rules 1, 2, 3, 7, 8)

- [ ] Any `new`/constructor of a service, client, repository or mapper outside
      the composition root?
- [ ] Any business rule outside `service/` (controller, component, repository,
      client, mapper, factory)?
- [ ] Does the service return a model shaped for one caller (response model)?
- [ ] Does the entity carry behaviour?
- [ ] Does any entry point call `.delay()` / `.apply_async()` / `.send_task()`
      directly? (must not)
- [ ] Does any service import a `task/` module or `celery`/`kombu` instead of
      using the injected queue manager (`JobQueueManager`)? (must not)
- [ ] Does any task call or enqueue another task instead of delegating to a
      service method? (must not)
- [ ] Does the queue manager make domain decisions or wrap programming errors
      in `JobQueueError`? (must not: only transport/timeout failures)

## Service design (rules 5, 9)

- [ ] Is each public method a complete use case with a meaningful name?
- [ ] Are internal steps private? Any step exposed only "to reuse it"?
- [ ] Does a service inject another service cyclically or reuse a caller?
- [ ] Is the transaction opened at the right level (service), not in a repo?
- [ ] More than 7–8 injected dependencies or > 300 lines? Signal to extract.

## Repository and client (rules 4, 6, 11)

- [ ] Does the repository contain a decision, a calculation, a fetch or
      formatting?
- [ ] Does the client format, know the domain or return untyped JSON?
- [ ] Are the transactions absent from the repository?
- [ ] Are queries explicit, typed methods (no filter dict from the service)?
- [ ] Are timeouts explicit, errors wrapped in one custom exception?

## Duplication (case 3)

- [ ] Same business rule written in two places with potentially different
      behaviour? (grep for phrases/constants: e.g. "max 1", "quantity: 1")
- [ ] Same constant/list duplicated (languages, URLs, form field names)?
- [ ] Same hook/filter registered twice?
- [ ] Two near-identical components/flows differing only in a few fields?
- [ ] Apparent duplicates that are actually *different* on purpose: confirm or
      unify (do not merge semantically different rules).

## Maintainability (case 4, rule 12, anti-over-engineering)

- [ ] File/function over threshold or with nested conditionals > 3 levels?
- [ ] Dead code, temporary flags ("to remove after migration"), commented-out
      blocks?
- [ ] Abstraction with a single implementer and no test fake?
- [ ] A layer/folder holding a single file or a placeholder only?
- [ ] Can the code be simplified by deleting instead of adding?

## Output format for a review

For each finding: severity (high/medium/low), file:line, rule violated, the
concrete failure scenario, and a suggested fix. Do not report style nits that
are handled by automatic tools.
