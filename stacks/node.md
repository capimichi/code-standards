# Node / TypeScript (backend)

Same language and same layer translation as `react.md` (client, mapper,
types), plus a server: no local types collapse, entities are ORM classes or
rows, and the composition root is a module (NestJS) or a hand-written
`container.ts` (Express/Fastify).

## How the layers translate

| Layer | NestJS | Express / Fastify |
|---|---|---|
| controller | `@Controller()` with route decorators | router handlers |
| command | `nest-commander` or a standalone clap-like `commander` script | `commander` |
| task | `@nestjs/bullmq` processor | BullMQ worker handler |
| service | `@Injectable()` provider | class + `new` in container |
| repository | `@Injectable()` TypeORM/Prisma repository wrapper | class over `pg`/Prisma |
| client | `@Injectable()` HTTP client wrapper | class over `fetch`/`undici` |
| mapper | pure class/functions | pure class/functions |
| factory | `new`/functions | `new`/functions |
| generator | pure functions | pure functions |
| helper | pure functions | pure functions |
| entity | TypeORM `@Entity()` / Prisma model | domain class/type |
| model | DTO with `class-validator`/`zod` | DTO types + `zod` |
| manager | infra provider | infra class |
| config | `@nestjs/config` (`ConfigService`) | `dotenv` + config module |
| container | Nest module system (providers + `useFactory`) | `container.ts` + `app.ts` |

## Folder layout

```
src/
  main.ts               # bootstrap (Nest: NestFactory.create) or app.ts + server
  app.module.ts          # Nest only: providers wiring = composition root
  container.ts           # Express/Fastify only: build dependencies (single place)
  <domain>/
    controller.ts
    service.ts
    repository.ts
    client.ts
    mapper.ts
    dto/
    entity/
  common/
    errors/
    helper/
  config/
```

Nest's module system is the composition root: `providers` + `useFactory`
replace the hand-written `new`s. Classic Nest declares providers by class
token and resolves the graph by reflection: it is a locator, allowed because it
is the root, but do not inject `ModuleRef` to `get()` inside services.

## Rules specific to Node

### DI and composition root

- **NestJS**: use its module/provider system; services inject via constructor.
  No `ModuleRef.get()` inside services.
- **Express/Fastify**: one `container.ts` that constructs every client,
  repository, mapper and service and returns a typed object; the `app.ts`
  handler closures close over it (equivalent of `servicesContext.tsx`).
  Do not `new` a client inside a route handler.
- `tsyringe`/`inversify` only if decorators are already in the project; they
  require `emitDecoratorMetadata` and add lock-in to constructors. Prefer the
  framework's own container or a manual one.

### Errors

One `HttpClientError` (status, message) in `client/`; domain errors (classes
extending `Error` or a `DomainError` union) in `service/`; a global exception
filter maps to HTTP (Nest) or an `onError` hook does it (Fastify). No `throw`
of plain objects.

### Transactions

`TxManager.withTransaction(async (tx) => { ... })` injected into the service;
repositories accept `tx` as the first parameter (Nest: a request-scoped
provider or explicit parameter). Repositories never call `commit`/`rollback`.

### Validation and types

strict `tsconfig` (`strict`, `noUncheckedIndexedAccess`), DTO with `zod` or
`class-validator` at the boundary. No `any`; `unknown` + narrowing if needed.

## Bends (explicit)

- Nest decorators (`@Injectable`, `@Controller`) are accepted: the framework
  is the composition root.
- Express/Fastify has no framework DI: manual container module, same rules as
  React `servicesContext.tsx`.
- One class per file is kept (TS modules), unlike Go.

## Tooling choices

| Concern | Choice | Alternative | Why |
|---|---|---|---|
| DI | Nest module providers | manual `container.ts` | framework's own container; no extra DI lib |
| CLI | **commander** | yargs, oclif for distributed CLIs | light, standard |
| Config | `@nestjs/config` / `dotenv` + typed config module | `zod` env schema | fail fast at startup |
| HTTP server | Nest (Fastify adapter) or Fastify | Express | Fastify faster, Express more common |
| HTTP client | `undici`/`fetch` in `client/` | axios | Node 18+ fetch is enough |
| DB | Prisma or TypeORM | Kysely, Drizzle | repository only |
| Migrations | Prisma migrate / TypeORM migrations | - | infra |
| Validation | `zod` | class-validator | boundary |
| Logging | `pino` | winston | std-ish |
| Tests | vitest (or jest for Nest) + Supertest | - | fakes at boundaries |
| Boundaries | dependency-cruiser (same config as the frontend) | eslint-plugin-boundaries | `clients-are-leaves`, `mappers-pure` |
| Lint/format | eslint + prettier | biome | reuse frontend config |
| Size | eslint complexity/max-lines, `max-params` | - | ratchet |
| Duplication | jscpd | - | case 3 |
| Dead code | knip | - | case 4 |

## Known violations & context

No Node backend reference repo yet. "products.json" and other reads in React
clients stay clients; nothing becomes a repository without a database.

## Checks to enable

- dependency-cruiser (copy from `checks/dependency-cruiser/` with paths
  adapted): clients/leaves, mappers pure, no controller imports of repository
  or client.
- a `no-restricted-imports` ESLint rule for `src/repository/*` from
  controller/service code.
- `knip` in the pre-push gate.
