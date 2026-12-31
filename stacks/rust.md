# Rust

Layers are **modules** (`src/<role>/`). Boundaries are **traits**. Fallibility
is expressed with `Result` — there are no exceptions, so the "custom client
exception" becomes a typed error enum.

## How the layers translate

| Layer | Rust construct | Module |
|---|---|---|
| controller | axum handler (or actix) | `src/handler/` |
| command | clap subcommand | `src/cli/` |
| task | job handler spawned on a runtime | `src/task/` |
| service | struct with use-case methods | `src/service/` |
| repository | struct over pool; trait declared where the service uses it | `src/repository/` |
| client | struct over `reqwest` / `tokio::process` | `src/client/` |
| mapper | `impl From<&Record> for Entity` or free fns | `src/mapper/` |
| factory | constructor fns `Order::new(...) -> Result<Order, DomainError>` | `src/domain/` or `src/factory/` |
| generator | pure fns | `src/generator/` |
| helper | pure fns | `src/helper/` or `src/util/` |
| entity | plain struct (serde only on DTOs) | `src/domain/` |
| model | serde structs for request/response/records | `src/dto/` |
| manager | struct over `PgPool`, fs, cache | `src/infra/` |
| config | struct per area (`figment`/`envy` at the root) | `src/config/` |
| container | `AppState` built in `main.rs` | `src/main.rs` |

## Folder layout

```
src/
  main.rs                # composition root: build AppState, run server
  lib.rs                 # module declarations (crate root for tests)
  handler/               # controllers (axum handlers)
  cli/                   # clap commands (optional binary)
  task/                  # background jobs
  service/               # business logic
  repository/            # persistence
  client/                # external systems
  mapper/                # pure translation
  factory/               # constructor functions with rules
  generator/             # derived content (pure)
  helper/                # generic pure funcs
  domain/                # entities (structs, enums)
  dto/                   # models (serde Deserialize/Serialize)
  infra/                 # managers (db, cache, assets)
  config/                # config structs
```

## Rules specific to Rust

### DI and composition root

- **No DI framework.** Rust's ecosystem (`shaku`, `teloc`) is immature and not
  idiomatic. Wiring is plain struct construction in `main.rs` into an
  `AppState` (usually `Arc<AppState>` passed to the router).
- Service structs take collaborators as generics (`S: OrderService`) or as
  `Arc<dyn Port>` when dynamic dispatch is needed; traits are declared at the
  consumer side. Easier for tests: `Arc<dyn Trait>` with a fake.
- The contribution of `Arc<dyn Trait>` is a constructor parameter, like Python
  DI. Do not add a provider/container crate for small graphs.

### Errors (bend)

```rust
#[derive(Debug, thiserror::Error)]
pub enum ClientError { #[error("http {status}: {message}")] Http { status: u16, message: String } }

#[derive(Debug, thiserror::Error)]
pub enum DomainError { #[error("painting already sold")] AlreadySold }

// axum: IntoResponse for DomainError -> status code
```

Layers return `Result<T, E>`; `unwrap()`/`expect()` only in tests and
infallible cases. No `anyhow` inside the core (services/domain); `anyhow` is
fine at the binary edge (`main`) and in scripts.

### Transactions

`infra::Db::with_tx(|tx| async move { ... })` receives a transaction object
and passes it to repository methods (`repo.save(&mut *tx, entity)`). The
repository never begins/commits; the service calls `with_tx`.

### Async

`tokio`; timeouts with `tokio::time::timeout(Duration, ...)` inside clients.
Choose `sqlx` (async, compile-time checked queries) or `diesel` (sync) once;
the repository is the only place that sees the driver.

### Naming and files (bend)

Files are `snake_case.rs` by topic, not one-struct-per-file; the role is the
module (`service::`, `repository::`). Types keep the role word only where
ambiguous (`OrderService`, `OrderRepository`).

## Bends (explicit)

- No DI container: manual `AppState` + `Arc<dyn Trait>` at the boundary.
- Traits at the consumer side, `Arc<dyn>` for injected collaborators.
- Errors as `Result<T, E>` (`thiserror`), mapped to HTTP in `IntoResponse`.
- One struct per file not required; module = layer role.
- No annotations/frameworks in service constructors.

## Tooling choices

| Concern | Choice | Alternative | Why |
|---|---|---|---|
| DI | manual (`AppState`, `Arc<dyn Trait>`) | shaku, teloc | ecosystem immature; manual is idiomatic |
| CLI | **clap** (derive) | argh, bpaf | derive, help, completion |
| Config | `figment` or `envy` (serde structs) at root | `std::env` directly | typed config |
| HTTP server | axum | actix-web, poem | tokio, tower |
| HTTP client | `reqwest` in `client/` | `ureq` (blocking) | confine in client |
| DB | `sqlx` (async) | diesel, sea-orm | repository only |
| Migrations | `sqlx migrate` | refinery | infra |
| Errors | `thiserror` | manual `impl Error` | typed per layer |
| Validation | manual in domain/DTO (`validator`) | - | boundary |
| Tests | `cargo test` + `tokio::test` | rstest | fakes at boundary |
| Boundaries | `cargo-modules` (graph + cycles) + clippy `disallowed_*` | custom test parsing `use` | no cycles, no upward imports |
| Lint | `clippy` (`-D warnings`, pedantic) | - | `too_many_lines`, `cognitive_complexity`, `too_many_arguments` |
| Duplication | jscpd | jscpd priority | case 3 |
| Dead code | compiler `dead_code` + `cargo-machete` | - | case 4 |

## Known violations & context

No Rust reference repo yet. Keep the binary crate thin and put the logic in
`lib.rs` modules so integration tests can exercise the pieces.

## Checks to enable

- clippy pedantic in the pre-push gate (`too_many_lines`, `too_many_arguments`,
  `cognitive_complexity`) with ratchet thresholds;
- `cargo-modules dependencies --max-depth 2` to spot layer crossings;
- a test walking `use` statements (or `cargo-modules`) asserting no
  `service -> handler`, no `repository -> client`, no `mapper -> repository`.
