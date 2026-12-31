# Factory, generator, helper

Three small layers that get confused with each other. The discriminants:

| | Output | Knows domain? | Who calls it | Dependencies | I/O |
|---|---|---|---|---|---|
| **Factory** | an entity to be saved | yes (creation rules) | services only | DI, pure | no |
| **Generator** | derived value/content (token, sitemap, text) | yes (domain-specific) | services only, or another generator | none | no |
| **Helper** | generic value (slug, date, string) | no | anyone | none (static/pure) | no |

## Factory

**What it is** — builds an entity (ORM row or domain object) from elementary
input or other entities, applying the rules of *creation*: defaults, initial
state, normalization (trim, slug), fields derived at birth, invariants.

**Rules**

| Rule | Value |
|---|---|
| Who calls it | Services only |
| Dependencies | Injectable, but pure (no I/O). May use helpers |
| Never inside | Repository/saving, client calls, checks that need the DB (e.g. "email already exists" is a service decision) |
| When NOT to use it | When the constructor or the data model itself suffices. No factory for the sake of it |

```python
# factory/orders/order_factory.py
class OrderFactory:
    def create(self, customer_id: int, items: list[OrderItem]) -> Order:
        return Order(
            customer_id=customer_id,
            status=OrderStatus.NEW,          # initial state: a rule
            total=sum(i.price * i.quantity for i in items),  # derived value
            items=items,
        )
```

## Generator

**What it is** — produces a *value, content or derived payload* from a domain
input: a token, a slug, a sitemap XML, a confirmation text per language, an
image variant. The output is not an entity to persist.

**Rules**

| Rule | Value |
|---|---|
| Who calls it | Services only (or another generator, for composition) |
| Dependencies | None: pure. If content depends on external data (e.g. an LLM
description), the service calls the client, then passes the result to the
generator |
| Domain | It is domain-specific (`SitemapGenerator` knows about paintings). Generic utilities are helpers |
| Never inside | I/O, repository, client, database access |

```python
# generator/newsletter/confirmation_mail_generator.py
class ConfirmationMailGenerator:
    def subject(self, lang: str) -> str: ...
    def body(self, lang: str, confirm_url: str) -> str: ...
```

```python
# generator/paintings/sitemap_generator.py
class SitemapGenerator:
    def generate(self, paintings: list[Painting]) -> str: ...
```

## Helper

**What it is** — reusable pure functions without state and without I/O.
Generic, no domain knowledge.

```python
# helper/slug_helper.py
class SlugHelper:
    @staticmethod
    def slugify(value: str) -> str: ...
```

**Rules:** no state, no I/O, no domain rules, no knowledge of entities. If a
function starts to encode a domain rule ("status SOLD cannot be edited"), it
is a service/factory decision, not a helper.

## Known violations & context (reference repos)

- **boilerplate** — `namespace/factory/example_factory.py` and
  `namespace/generator/example_generator.py` do nearly the same thing (build an
  `ExampleEntity` with a slugified title and default description). The
  generator is a **second factory in disguise**: merge it into the factory or
  delete it. `ExampleFactory` is also a thin candidate: a constructor with
  defaults could replace it.
- **boilerplate** — `namespace/helper/example_helper.py`: `slugify`, pure,
  static. ✅
- **boilerplate** — `namespace/config` is not helper; `namespace/prompt` has
  `format_prompt` (pure, domain text → generator if it grows, otherwise a
  constant + helper).
- **boilerplate** — folders `entity/, enum/, factory/, generator/, helper/,
  manager/, orchestrator/, prompt/` hold one 8–20 line example file each.
  They are placeholders: when a real project starts, carry over only the
  folders that get a real member (see constitution rule 10).
- **backend** — `memi_newsletter_strings(string $lang): array` is a
  **generator** (per-language texts).
  `memi_newsletter_unsubscribe_url()` is a small URL builder (helper/factory).
  `memi_newsletter_install()` is infrastructure (manager/repository schema), not
  helper.
- **frontend** — no factory/generator folders; `utils/paintingUtils.ts`,
  `utils/seoUtils.ts` are helpers (pure) — fine.

## Checklist (review)

- [ ] Is a new factory/generator adding a real second use? If not, delete it
- [ ] Does the factory save, query or call a client? (must not)
- [ ] Does the generator do I/O? (must not)
- [ ] Is the helper free of domain terminology?
- [ ] Is the output an entity to save → factory; a value/content → generator;
      generic pure function → helper
