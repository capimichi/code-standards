# Go

The layer is a **package**. Go has no classes: a struct with methods is the
unit, and an empty struct with data fields is the anemic entity by default.

## How the layers translate

| Layer | Go construct | Package |
|---|---|---|
| controller | `http.HandlerFunc` / chi-router handlers | `internal/api/` |
| command | `cobra` command | `cmd/<tool>/` |
| task | worker handler | `internal/task/` |
| service | struct + methods; public methods = use cases | `internal/service/<domain>/` |
| repository | struct over `*sql.DB` / `pgxpool`; consumer-side interface | `internal/repository/` |
| client | struct over `net/http` / `exec.Command` | `internal/client/` |
| mapper | pure funcs `func(Record) (Entity, error)` or `MapX` | `internal/mapper/` |
| factory | constructor func `NewOrder(...) (*Order, error)` with creation rules | `internal/domain/` or `internal/factory/` |
| generator | pure func `GenerateSitemap(...) string` | `internal/generator/` |
| helper | pure funcs | `internal/helper/` or `pkg/` |
| entity | struct with fields only (no methods with rules) | `internal/domain/` |
| model | DTO structs with json tags | `internal/dto/` |
| manager | infra struct over pool/cache/fs | `internal/infra/` |
| config | struct per area filled from env at the root | `internal/config/` |
| container | wiring function + `main` | `cmd/app/main.go`, `internal/app/build.go` |

## Folder layout

```
cmd/
  api/main.go            # entry point: builds the app, runs the server
  cli/main.go            # cobra root
  worker/main.go         # background worker
internal/
  api/                   # handlers (controllers) + router
  cli/                   # cobra commands
  task/                  # worker tasks
  service/<domain>/      # business logic
  repository/            # persistence
  client/                # external systems
  mapper/                # pure translation
  factory/               # entity constructors with rules
  generator/             # derived content (pure)
  helper/                # generic pure funcs
  manager/               # infrastructure (db, cache, assets)
  domain/                # entities (structs)
  dto/                   # models (request/response/records)
  config/                # config structs
  app/                   # composition root: Build(...) and interfaces
```

## Rules specific to Go

### DI and composition root

- No DI framework by default. Constructors are plain functions
  `NewOrderService(repo OrderRepository, client PaymentClient, db TxManager)`
  and the single wiring lives in `internal/app/build.go`, called by `main`.
- **Interfaces on the consumer side** ("accept interfaces, return structs"):
  the service declares the small interface it needs (`OrderRepository`) and the
  concrete repository in `internal/repository` satisfies it. Declare the
  interface only when a fake is needed in tests or there is a second
  implementer (constitution rule 10).
- If the graph grows, `google/wire` generates the wiring at compile time; the
  resulting code is still plain constructors in `app/`.

### Errors (bend)

Go has no exceptions. The equivalents:

```go
// client: sentinel/typed error carried through fmt.Errorf %w
type ClientError struct { Status int; Message string }
func (e *ClientError) Error() string { return e.Message }

// service: domain error
var ErrAlreadySold = errors.New("painting already sold")

// handler: translate
if errors.Is(err, service.ErrAlreadySold) { writeStatus(w, http.StatusConflict) }
```

A layer returns errors as values; no panics for business cases.

### Transactions

A `TxManager` in `internal/manager` exposes

```go
db.WithTx(ctx context.Context, fn func(ctx context.Context) error) error
```

The service calls it and passes the returned `ctx` to repository calls; the
repository never commits. Same mandatory rule as `DatabaseManager.transaction()`.

### Naming and files (bend)

Go does not use one-class-per-file: a package can hold several files named by
topic (`order.go`, `order_service.go`). The role is the **package name**, not
the file suffix; types are still `OrderService`, `OrderRepository`,
`OrderClient` inside their packages.

### Context and timeouts

`ctx` is the first parameter of every I/O function (client, repository).
Client timeouts via `context.WithTimeout` or `http.Client{Timeout: ...}`;
never a client without timeout.

## Bends (explicit)

- One-class-per-file → **one package per role**; files by topic.
- Classes → structs + methods.
- Constructor DI framework → plain `New*` functions, optionally `wire`.
- Exceptions → error values (`errors.Is`/`errors.As`).
- Interfaces inline in the service package (consumer side), not in a shared
  "interfaces" package.

## Tooling choices

| Concern | Choice | Alternative | Why |
|---|---|---|---|
| DI | manual `New*` + `app.Build` | `google/wire` when the graph grows; `uber-go/fx` only for big servers | no runtime locator; compile-time |
| CLI | **cobra** | `urfave/cli`, `kong`, std `flag` | subcommands, help, completion |
| Config | `os.Getenv` at the root only | `envconfig`/`caarlos0/env` to fill structs | keep config structs declarative |
| HTTP server | std `net/http` (+ `chi` router) | gin, echo, fiber | std library first |
| HTTP client | `net/http` wrapped in `client/` | `resty` | confine in client |
| DB | `database/sql` + `pgx`/`sqlx` | - | repository only |
| DB access | explicit SQL queries | `sqlc` (generates typed code) | repository only |
| Migrations | `golang-migrate` | goose | infra |
| Logging | `log/slog` | zerolog | std |
| Validation | struct validation in DTO (e.g. `go-playground/validator`) | manual | boundary only |
| Tests | std `testing` + `testify` | - | fakes at client/repo boundary |
| Test doubles | hand-written fakes implementing consumer interfaces | `gomock`, `mockery` | fake > mock for repos/clients |
| Boundaries | `depguard` (golangci-lint) or `go-arch-lint` | custom test with `go/packages` | repo/client only in service |
| Lint | `golangci-lint` | - | enable `funlen`, `gocyclo`, `dupl`, `errcheck`, `wrapcheck` |
| Size | `funlen`, `gocyclo` in golangci-lint | - | ratchet thresholds |
| Duplication | `dupl` (in golangci-lint) or jscpd | - | case 3 |
| Dead code | `unused`, `deadcode`, `staticcheck` | - | case 4 |

## Known violations & context

No Go reference repo yet: this page is a template for the first Go project.
Start with `internal/` only; promote to `pkg/` only what other modules
genuinely import.

## Checks to enable

- golangci-lint with `depguard` rules: `internal/repository` and
  `internal/client` may be imported only by `internal/service/...` and
  `internal/app`; `internal/mapper` only by domain/transport packages; no
  import of `internal/api` from `internal/service`.
- a test walking `go/packages` imports for cycles between `service/<domain>`
  packages.
- `go-arch-lint` component diagram as an alternative to depguard.
