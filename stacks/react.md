# React / TypeScript

Reference: `memispaintings-frontend` (`src/`).

## How the layers translate

React collapses several layers: there is no local DB (no repository), no ORM
entity (the domain type plays that role), and reads are handled by React Query
hooks instead of service classes.

| Backend layer | React equivalent | Notes |
|---|---|---|
| controller | page component (`pages/`) | renders, calls hooks/services |
| service | `services/` and `queries/` | `queries/` for reads via React Query; `services/` for logic that is not a plain read (cart, cart rules) |
| client | `clients/` | only `fetch` + protocol records; no formatting, no domain rules |
| mapper | `mappers/` | record → domain type |
| entity / model | `types/` | domain type = entity; interfaces for input/records |
| factory / generator | absent | use pure functions in `utils/` if needed |
| helper | `utils/` | pure functions; no React |
| manager | absent | `localStorage` access confined to one module |
| config | `import.meta.env` in the composition root only | |
| container | `servicesContext.tsx` (`ServicesProvider` + `useServices()`) | the single place where clients and services are built |

## Folder layout

```
src/
  pages/            # entry points (routes)
  components/       # presentational; call hooks/services via props or hooks
  layouts/
  router.tsx
  queries/          # use*Query hooks (reads via React Query) — call services or clients
  services/         # logic that is not a plain read (cart, checkout)
  contexts/         # UI state shared across components (cart state, etc.)
  clients/          # fetch; protocol records
  mappers/          # record -> domain
  types/            # domain types and input types
  utils/            # pure helpers
  servicesContext.tsx  # composition root
```

## Rules specific to React

### Reads vs logic

- A plain read (list paintings, get product) is a **query hook** calling a
  service or client, with `queryKey` including the context it depends on
  (language).
- Logic that decides something (cart rules, totals, state transitions) is a
  **service** injected by the provider. A `use*` hook does not contain business
  rules; it delegates.
- `contexts/` hold state and orchestration for the UI; they do not create
  clients (`new CartClient()` in `CartContext`) — clients come from
  `useServices()`.

### Clients

- `fetch` appears only inside `clients/`.
- A client returns a typed protocol record defined next to it; conversion to
  domain types happens in `mappers/`.
- No formatting (`Intl.NumberFormat`), no locale, no domain computation inside
  a client.
- One error type: `HttpClientError` with status and server message.

### Composition root

- `servicesContext.tsx` creates every client and service once (memoized) and
  exposes them via `useServices()`.
- Env (`import.meta.env`) is read only there.
- Defaults (URLs, fallbacks) live in a small `config.ts` read by the provider,
  not inside clients.

### Types

- Domain types (`types/painting/Painting.ts`) have no serialization concerns.
- Protocol records (`RawStoreCart`, `PaintingRecord`) belong to the boundary
  that receives them.
- No `as` casts on network data: parse or map through a typed structure.

### Hooks naming

- `useXQuery` for React Query reads, `use<Feature>` for UI state hooks.
- One hook = one purpose.

## Known violations & context

- `contexts/CartContext.tsx:31`: `new CartClient()` inside the context →
  client from `useServices()`; cart rules to a `CartService`.
- `clients/CartClient.ts`: contains mapping, currency formatting (`Intl`),
  default totals and hardcoded URLs → extract `CartMapper`, move formatting to
  a presenter/util, URLs to the provider config.
- `clients/ProductClient.ts:1298-1305`: `data as Product[]` → define record and
  mapper, or document the API contract.
- `clients/ContactClient.ts` / `NewsletterClient.ts`: duplicated CF7 flow →
  shared helper/`Cf7Client`.
- `services/PaintingService.ts`: imports `i18n` singleton to read language →
  pass language from the hook (which already computes `getValidLanguage`).
- `queries/`: good pattern (language in the queryKey); keep it.
- `router.tsx`: language route prefixes repeated 5× — generate from one
  `SUPPORTED_LANGUAGES` constant (also duplicated in `i18n.ts`,
  `utils/i18nUtil.ts`, `scripts/prerender.js`, `scripts/generate-sitemap.js`).
- `scripts/*.js` (build-time Node scripts) read the same paintings JSON with
  ad-hoc parsing: treat them as small entry points with a shared `lib/`
  (read/parse once, languages once).

## Checks to enable

- `dependency-cruiser` with forbidden rules (see `checks/dependency-cruiser/`).
- ESLint: `complexity`, `max-lines`, `max-depth`, `max-params`,
  `no-restricted-imports` for layer boundaries, `no-restricted-globals` for
  `fetch` outside clients.
- `tsc --noEmit` in CI with `strict: true` (already on).
