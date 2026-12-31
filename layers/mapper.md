# Mapper

## What it is

A translation of representation: takes an object that already exists and turns
it into another type with the same information. The mapper **decides nothing**
— it reshapes. If it needs to invent a value, decide state or apply a rule, it
is a factory or a service step.

## Rules

| Rule | Value |
|---|---|
| Purity | No I/O, no state beyond injected pure dependencies. Deterministic |
| Injectable dependencies | Config, language, formatters, **other mappers**. Never repository, `DatabaseManager`, client |
| Who calls it | Any layer, each at its own boundary: service (client record → entity; entity → service result), controller (request model → input, entity/result → response model) |
| Input | Data already loaded by the caller. It never "goes to fetch" anything |
| Errors | Missing/invalid source data → explicit default (`''`, `None`) or raise; never silent wrong values |
| Naming | `XMapper` with methods named after the pair: `to_painting(record)`, `to_response(entity)` |
| Interface | Not needed; the concrete class is fine |

### The test: mapper vs factory

1. Does the object already exist in another shape? → **mapper**.
2. Am I giving domain meaning to raw fields (initial status, default quantity,
   computed total, creation invariants)? → **factory**.
3. Does the constructor or the data model itself suffice? → neither.

## Examples

✅ Mapper pure, no dependencies:

```ts
// frontend/src/mappers/PaintingMapper.ts
toPainting(record: PaintingRecord, lang: Language): Painting {
  return { id: record.id, title: this.pick(record.title, lang), ... };
}
```

✅ Mapper injected with a dependency that is pure (language/formatter):

```python
class OrderMapper:
    def __init__(self, date_formatter: DateFormatter): ...

    def to_response(self, order: Order) -> OrderResponse: ...
```

✅ Mapper composing another mapper:

```python
class InvoiceMapper:
    def __init__(self, line_mapper: InvoiceLineMapper): ...

    def to_response(self, invoice: Invoice) -> InvoiceResponse:
        return InvoiceResponse(lines=[self.line_mapper.to_response(l) for l in invoice.lines])
```

❌ Mapper that calls a repository:

```python
# WRONG: I/O inside mapping, test needs a DB, can create cycles
class PaintingMapper:
    def __init__(self, artist_repo: ArtistRepository): ...

    def to_painting(self, record, lang) -> Painting:
        artist = self.artist_repo.get(record.artist_id)
        ...
```

If the artist is needed, the service loads it and passes it to the mapper
(input argument or an already-populated relation).

❌ Mapper that formats for the UI or assigns business values:

```python
# WRONG: price formatting is presentation, status=NEW is a creation rule
def to_response(self, order):
    return {"price": f"{order.price:.2f} €", "status": "NEW"}
```

❌ Mapper that is not called at all and duplicated inline (see "Known
violations").

## Known violations & context (reference repos)

- **frontend** — `src/clients/CartClient.ts:934-1000`: mapping from the Store
  API record to the `Cart` domain type happens inside the client (with
  formatting and total rules mixed in). Extract `CartMapper` and a pure
  `CartClient` returning `RawStoreCart`; decide whether totals belong to a
  service (`CartService` — a domain rule) or to the mapper.
- **frontend** — `src/services/PaintingService.ts`: `new PaintingMapper()` is
  created inside the service instead of being injected from the composition
  root. Two mappers exist in the codebase (`PaintingMapper`, inline mapping in
  `CartClient`): unify style.
- **frontend** — `example_mapper` twin in `ProductClient.getProducts`: the
  `data as Product[]` cast is not a mapping; either define a protocol record +
  mapper or accept that the API already returns the domain type and document
  it.
- **boilerplate** — `namespace/mapper/example_mapper.py`: static methods
  `to_dict`/`from_dict`, no dependencies. ✅ Compliant with "pure by default".
  `DefaultContainer._init_bindings` binds `ExampleMapper` as a singleton even
  though it is stateless: harmless, but don't add DI to mappers by habit.
- **backend** — `memi_format_product_for_api()` mixes mapping, computation and
  presentation: a `PaintingMapper` equivalent would take product + images and
  return the array shape.
- **backend** — `HST_*` has no mapper layer; translations are read/written as
  raw rows. Acceptable while no second representation exists.

## Checklist (review)

- [ ] Does the mapper import repository, client or `DatabaseManager`? (must not)
- [ ] Does it fetch or query anything? (must not)
- [ ] Does it format currency/dates for display or assign default domain
      states? If yes → presenter or factory
- [ ] Is every mapper method a pure function of its arguments + constructor
      dependencies?
- [ ] Is each boundary call covered (client→entity, entity→result,
      request→input, result→response)?
