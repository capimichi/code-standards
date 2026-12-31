# PHP (plain, Laravel, Symfony)

WordPress has its own page (`wordpress.md`), because the hook system changes
the entry point model. This page covers PHP applications with autoloading and
a framework container.

## How the layers translate

| Layer | Plain PHP | Laravel | Symfony |
|---|---|---|---|
| controller | front controller + handler class | `Controller` + route | `AbstractController` |
| command | Symfony Console / click | `Artisan` command | Console `Command` |
| task | `queue` worker handler | `Job` class | `MessageHandler` |
| service | class with use-case methods | `app/Service` + container | `src/Service` |
| repository | class over PDO (`Repository` pattern) | `app/Repository` + Eloquent/repository | Doctrine `ServiceEntityRepository` |
| client | class over Guzzle `HttpClient` | Laravel `Http` facade wrapped in client | Symfony HttpClient wrapped in client |
| mapper | pure class/functions | pure class/functions | pure class/functions |
| factory | `OrderFactory::create()` | same | same |
| generator | pure classes | same | same |
| helper | pure functions | `app/Support` | `src/Support` |
| entity | ORM entity (Doctrine/Eloquent model) | Eloquent `Model` | Doctrine `Entity` |
| model | DTO/Form Request/Resource | `FormRequest` + `Resource` | DTO classes (`symfony/serializer`) |
| manager | infra class (PDO, cache, fs) | `App\Support` | `src/Infrastructure` |
| config | PHP array config read at bootstrap | `config/*.php` + `.env` | `config/*.yaml` + `%env()%` |
| container | manual `container.php` | `AppServiceProvider` / container | `services.yaml` + autowiring |

## Folder layout

```
src/
  Controller/
  Command/
  Job/ (or MessageHandler/)
  Service/<Domain>/
  Repository/
  Client/
  Mapper/
  Factory/
  Generator/
  Helper/
  Entity/
  Dto/
  Infrastructure/
  Config/
config/
  services.yaml          # Symfony: composition root (autowiring + bindings)
```

Laravel's `AppServiceProvider` and Symfony's `services.yaml` are the
composition roots: `bind`/`interface → implementation` and parameters go there.
Controller, command and job resolve services by constructor injection.

## Rules specific to PHP

- **Composition root**: Laravel `AppServiceProvider` / Symfony `services.yaml`
  + autowiring. No `app()`, `resolve()`, `Container::get()` inside services.
- **Interfaces**: bind the contract in the root only when a second implementation
  or a fake exists (constitution rule 10). Symfony autowiring naturally
  injects interfaces declared in the constructor.
- **Typed properties** with `readonly` for injected dependencies; PHP 8.1+.
- **Errors**: `HttpClientException` in client, domain exceptions in service;
  Laravel `Handler` / Symfony `ExceptionListener` map to HTTP.
- **Transactions**: Doctrine `EntityManager::wrapInTransaction(fn)` (the
  original Unit of Work) or Laravel `DB::transaction(fn)` injected via a
  `TxManager`; services call it, repositories accept the entity manager.
- **Validation**: FormRequest (Laravel) / DTO + validator (Symfony) at the
  boundary.

## Bends (explicit)

- Symfony/Laravel autowiring by type hint is accepted as DI: it is constructor
  injection, not a service locator.
- Laravel Eloquent models are active record (ORM + query methods): keep the
  Eloquent model as entity, and keep queries in repository classes that wrap
  them (`Model::query()->...`), not scattered in services.
- One class per file is kept (PSR-4).

## Tooling choices

| Concern | Choice | Alternative | Why |
|---|---|---|---|
| DI | framework container (Symfony `services.yaml`, Laravel providers) | PHP-DI | framework-native |
| CLI | **Symfony Console** | Laravel Artisan | component reusable in plain PHP |
| HTTP server | framework | - | - |
| HTTP client | Symfony HttpClient / Laravel Http wrapped in `Client` | Guzzle | confine in client |
| DB | Doctrine ORM (Symfony) / Eloquent (Laravel) | raw PDO in plain PHP | repository wraps it |
| Migrations | Doctrine migrations / Laravel migrations | phinx | infra |
| Validation | Symfony Validator / FormRequest | - | boundary |
| Static analysis | **PHPStan** level 8 (or Psalm) + baseline | - | catches type errors |
| Lint | PHP_CodeSniffer (PSR-12) | PHP-CS-Fixer | style |
| Boundaries | Deptrac (layer rules from a YAML) | custom phpstan rule | repo/client only in service |
| Size | PHP Mess Detector (`codesize`) | - | ratchet |
| Tests | PHPUnit | Pest | fakes at boundaries |
| Duplication | jscpd | - | case 3 |
| Dead code | PHPStan `deadCode` ruleset, `unused` | - | case 4 |

## Known violations & context

- The WordPress plugin `headless-string-translator` is the closest existing
  code: class-based, `includes/` + `admin/`, but static and without a service
  layer for the admin calls (see `wordpress.md`).
- `memi-core.php` is procedural: it is the negative reference, not this page.

## Checks to enable

- Deptrac: `Controller -> Service -> Repository/Client`, `Mapper` pure,
  no `Service -> Controller`.
- PHPStan in the pre-push gate with `deadCode` rules.
- phpcs with PSR-12.
- phpmd `codesize` with ratchet thresholds.
