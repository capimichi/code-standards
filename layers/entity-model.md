# Entity and model

## What they are

- **Entity** — the representation of a database table (ORM row) with all its
  relations (one-to-many, many-to-many, …). It is the transport object across
  the domain: what repositories save and return, what services manipulate, what
  mappers convert to other models.
- **Model** — every other data object used along the flow, one per context:
  - `model/api/` — objects provided by the controller (request) and returned
    by the API (response), Pydantic in Python / plain types in TS;
  - `model/client/` — records returned by clients, shape of an external
    service;
  - `model/service/` — results returned by a service when the output needs
    more than the entity (aggregates, computed fields, combined sources);
  - any other support data object is a Pydantic model in Python too (no
    dataclasses; config objects are Pydantic as well, see
    `config-container.md`).

## Rules

| Rule | Value |
|---|---|
| Entity content | Data + ORM relations only (anemic). No business logic |
| Where the logic lives | In the service. Entities do not decide |
| Where models live | By context (`api`, `client`, `service`) inside `model/`. One model per purpose |
| Who uses entities | Repository, service, mapper |
| Who uses models | Every layer, only at its boundary |
| Mapping | Every layer converts to the model it needs through a mapper. Repository never sees models |
| When an entity leaves a service | Relations needed by the caller must be explicitly loaded (eager load) before returning. Never leak a detached entity whose lazy relations are unloaded |
| Entity → API response | The entry point maps entity → response model (see `entrypoints.md`). No presenter layer |

> In TypeScript there is no separate entity: the domain type (e.g. `Painting`)
> plays the entity role; other interfaces are models. In WordPress / PHP the
> entity may be a `WP_Post`/`WC_Product` or a custom class wrapping them.

## Examples

✅ Anemic entity (SQLAlchemy sketch):

```python
class Painting(Base):
    __tablename__ = "paintings"
    id: Mapped[int] = mapped_column(primary_key=True)
    title: Mapped[str]
    price: Mapped[Decimal]
    status: Mapped[PaintingStatus]
    images: Mapped[list[Image]] = relationship()
```

✅ Model per context:

```python
class PaintingCreateRequest(BaseModel):   # model/api
    title: str
    price: Decimal

class PaintingResponse(BaseModel):         # model/api
    id: int
    title: str
    status: str

class PaintingSummary(BaseModel):          # model/service
    total: int
    available: int
```

❌ Business logic on the entity:

```python
# WRONG: the discount rule must be in the service
class Painting(Base):
    def final_price(self, customer) -> Decimal: ...
```

❌ Repository returning a response model:

```python
# WRONG
def get_painting(self, pid: int) -> PaintingResponse: ...
```

## Known violations & context (reference repos)

- **boilerplate** — `namespace/entity/example_entity.py` (dataclass, anemic)
  and `namespace/model/example_model.py` (Pydantic) coexist. ✅ The shape is
  right; the entity should become a Pydantic model too (no dataclasses).
  `model/` is flat: split into `api/`, `client/`, `service/` only when more
  than a couple of models exist.
- **boilerplate** — `namespace/entity/example_entity.py:907-913`: `id:
  Optional[int]` with `field(default=None)`: fine for an in-memory placeholder,
  with a real ORM the id is managed by the DB.
- **frontend** — `src/types/painting/Painting.ts` (domain type = entity) and
  `PaintingRecord.ts` (protocol record from the backend = client model). ✅
- **frontend** — `src/types/cart/Cart.ts`, `CartItem.ts`: domain types.
  `RawStoreCart` is declared inside `CartClient.ts` (correct: protocol record
  belongs to the client).
- **backend** — `memi_format_product_for_api()` (`memi-core.php:267-416`)
  mixes entity reading, computation and response shape in one function: it is
  an undocumented "presenter + service". Split when touched.
- **backend** — `HST_*` classes do not model entities; rows are plain arrays
  from `$wpdb`. Acceptable in WordPress, but the repository must return a
  consistent shape.

## Checklist (review)

- [ ] Does the entity class contain data and relations only?
- [ ] Is each model placed in the context folder that uses it?
- [ ] Does any layer return a model it does not own (repo → response model)?
- [ ] Are needed relations loaded before an entity leaves the service?
