# Repository

## What it is

Local persistence — and only that. The repository is the only layer that talks
to the database, through a `DatabaseManager` injected via DI. If a project has
no database, the repository layer does not exist.

## Rules

| Rule | Value |
|---|---|
| Base | Generic base repository with common methods (`save`, `get_by_id`, `list`, `find`) + dedicated query methods in each concrete repository |
| Types | Entities in, entities (or lists of entities) out. Never dict, DTO or projections |
| Injected type | Concrete class / base; no interface just for the sake of it. Tests run against a real DB (in-memory or transaction rollback) |
| Who calls it | Services only |
| Queries | Explicit, typed methods (`find_by_status(status)`, `find_older_than(date)`). No SQL strings built in the service, no generic filter dicts |
| Transactions | Never opened/closed by the repository. The `DatabaseManager` injected into the service owns them |
| Never inside | Business rules, HTTP/SDK/network calls, UI formatting, transaction boundaries (commit/rollback) |

## Transactions

The transaction is a property of the connection, not of the entity. A single
shared `DatabaseManager` (one per process/request, injected) exposes
`transaction()` as a context manager. The service uses it only when several
steps must be atomic; outside a block, every repository call is self-contained.

Nested `transaction()` reuses the existing scope (managed by the manager), it
does not open a truly nested transaction.

```python
# service/orders/order_service.py — the service owns the transaction
def place_order(self, data: OrderInput) -> Order:
    with self.db.transaction():
        order = self.orders.save(OrderFactory.create(data))
        self.stock.decrement_for(order)
    return order
```

## Examples

✅ Dedicated typed query on the concrete repository:

```python
class PaintingRepository(BaseRepository[Painting]):
    def find_available(self) -> list[Painting]:
        ...
```

❌ Business rule inside the repository:

```python
# WRONG: deciding the final price here is a domain rule
def get_price(self, painting_id: int) -> Decimal:
    price = self._fetch(painting_id)
    return price * Decimal("0.9") if self._is_promo(painting_id) else price
```

❌ Client call from the repository:

```python
# WRONG: network I/O is the client's job
def refresh_stock(self):
    response = requests.get(f"{self.supplier_url}/stock")
```

❌ Filter dict built by the service:

```python
# WRONG: query shape leaks from the service
self.paintings.find_by_filters({"status": "sold", "year_gte": 2020})
```

## Known violations & context (reference repos)

- **boilerplate** — `namespace/repository/abstract_example_repository.py`:
  abstract contract with `save/get_by_id/list_all`, and `example_repository.py`
  is an in-memory implementation. Aligned with the base+extensions rule.
- **boilerplate** — `namespace/container/default_container.py:512-513`: the
  repository is built in the composition root (✅). There is no
  `DatabaseManager` yet: the in-memory storage lives inside the repository. The
  first real DB must introduce the manager and move the connection there.
- **backend** — `headless-string-translator/includes/class-database.php`
  (schema, `dbDelta`) and `class-repository.php` (queries + `wp_cache_*`,
  static methods, no base class). Form matches the idea (database vs
  repository); the repository handles cache invalidation, which is acceptable
  as long as it stays mechanical.
- **backend** — `class-admin.php:71-75` and `admin/views/view-edit.php:25` call
  `HST_Repository::save_translation` / `get_translations` directly from the
  admin layer. **Violation**: the repository is called outside a service.
- **backend** — `includes/api.php:12-33` reads through `HST_Repository` from an
  API helper. Borderline: the helper plays the role of service; name and move
  the decision logic accordingly.
- **frontend** — no repository layer (no local DB). `CartClient` talks to a
  remote API: that is a **client**, not a repository, even though it caches
  tokens in `localStorage` (`src/clients/CartClient.ts:800-877`).

## Checklist (review)

- [ ] Does the repository import only entities, models, the `DatabaseManager`
      and typing utilities?
- [ ] Are there any `if`/calculation beyond query composition?
- [ ] Any network call, formatting, or user-facing text?
- [ ] Is the method name specific (query name) rather than generic?
- [ ] Is there a transaction call (`commit`, `rollback`, `transaction`)?
