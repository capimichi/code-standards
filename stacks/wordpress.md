# WordPress

Reference: `memispaintings-backend` — `web/app/plugins/headless-string-translator`
(good shape) vs `web/app/plugins/memi-core/memi-core.php` (monolith to fix).

## How the layers translate

WordPress is hook-driven and has globals (`$wpdb`, `$_POST`, options). The
translation:

| Layer | WordPress shape |
|---|---|
| composition root | the **main plugin file**: registers hooks and builds/wires services (one `memi_services()` factory or a small `Container` class returning singletons) |
| controller / entry point | `add_action`, `add_filter`, `register_rest_route` callbacks: thin, delegate to one service method |
| service | classes in `includes/class-*-service.php` (e.g. `MEMI_Painting_Service`) |
| repository | `includes/class-*-repository.php` using `$wpdb` |
| database manager | a class owning table name/prefix/schema (`HST_Database`), injected or passed to repositories |
| client | `includes/class-*-client.php` wrapping `wp_remote_post`, `wp_mail`, HTTP to third parties |
| mapper | functions/classes converting WP/WC objects ↔ arrays/models for the REST response |
| settings/config | one class reading options and constants (`HST_Settings`); env/constants only at the plugin bootstrap |
| entity | `WP_Post`, `WC_Product`, or a small class wrapping them; no logic |

## Folder layout (plugin)

```
plugin-name/
  plugin-name.php          # header, requires, bootstrap: hooks + service wiring only
  includes/
    class-database.php     # schema / table name
    class-repository.php   # queries only
    class-service.php      # business rules; hook callbacks delegate here
    class-client.php       # external calls
    class-settings.php     # options access
    class-cli.php          # WP-CLI command (entry point)
  admin/
    class-admin.php        # admin pages/actions (entry point) -> service
    views/                 # templates only (echo/HTML, no queries)
```

## Rules specific to WordPress

- **Main file registers, classes decide.** A hook callback in the main file is
  at most 1–3 lines: read input, call a service, return.
- **Wiring hooks.** The bootstrap builds the services once and the closure
  captures them (preferred):

  ```php
  $services = memi_services();                 // composition root, once
  add_action('save_post', function ($post_id) use ($services) {
      $services->paintings->on_save($post_id); // captured, not re-resolved
  });
  ```

  A `memi_services()->paintings` call inside the callback is allowed only when
  the service depends on state that exists at runtime (current order, cart
  session, current user) or when building it at bootstrap would be too costly
  or would create an init cycle. Then: **one resolution at the first line,
  passed as an argument**; never inside the service, a loop or a helper.
  `memi-core.php` today is not this exception: it runs the logic inline in the
  hook instead of resolving and delegating.
- **No `$wpdb` outside repositories**; no `wp_remote_*`/`wp_mail` outside
  clients; no `update_post_meta` scattered in templates.
- **Views are templates**: no queries, no business decisions, only escape and
  echo data prepared by the caller (`admin/views/*.php` in HST is the model).
- **Static methods**: accepted in plugin code where DI is not available
  (hooks), but the service layer should be reachable from one bootstrap
  function so tests can substitute it. Prefer one instance-based service per
  domain over static everywhere.
- **One hook, one responsibility.** If a company hook (`wpcf7_posted_data`,
  `woocommerce_checkout_order_processed`) is added in two places, merge them
  into one that calls services.
- **Templates (theme)**: `functions.php` keeps theme concerns only (enqueue,
  locale, Woo template tweaks). Large inline CSS/JS blocks move to enqueued
  assets.
- **Schema changes** belong to activation/upgrade hooks in `*_Database::create_tables`;
  the table name comes from one helper.
- **No `getenv`/`$_ENV` in hooks**: config comes from the plugin bootstrap
  (constants or a config object).
- **Feature flags / transient code**: no "temporary reCAPTCHA next to
  Turnstile": remove dead verification paths when replaced.

## Known violations & context

- `memi-core.php` (1,326 lines): contains CORS, WebP generation, REST routes,
  CF7 anti-spam injection, Woo checkout redirects, email dedup, duplicate hook
  registrations and the newsletter (schema, strings, confirm/unsubscribe
  endpoints). Target: split into `includes/class-*-service.php`,
  `class-*-repository.php`, `class-*-client.php`; the main file keeps hook
  registration only.
- `memi-core.php:628` and `functions.php:35`: the same
  `woocommerce_checkout_redirect_empty_cart` filter registered twice in two
  files → one place.
- `memi-core.php:524` and `:1098`: two `wpcf7_posted_data` filters, one for
  contact anti-spam, one for newsletter → two services, one hook each or one
  dispatcher.
- `memi-core.php:575-620`: reCAPTCHA v3 next to Turnstile marked "temporary":
  remove the reCAPTCHA branch and its `wp_remote_post` client call once
  Turnstile is confirmed.
- `functions.php:55-447`: ~390 lines of CSS inside a `wp_head` hook → enqueued
  stylesheet.
- `functions.php:452-468`: HTML built in `woocommerce_cart_item_name` →
  template partial or presenter function.
- `HST`: `class-sync.php` is a service called by hooks ✅; `admin/class-admin.php`
  and `views/view-edit.php` call `HST_Repository` directly ❌ → go through
  `HST_Service`. `HST_Repository` is all static: acceptable, but the service
  calls it, not the admin.
- `HST_Database` schema inside the main file's activation hook ✅.

## Tooling choices

| Concern | Choice | Alternative | Why |
|---|---|---|---|
| DI | one bootstrap factory in the main plugin file (`memi_services()`) | a small container class | WordPress has no container; the globals are its locator |
| CLI | **WP-CLI** (`HST_CLI` pattern) | — | standard |
| HTTP (clients) | `wp_remote_*` wrapped in `class-*-client.php` | Guzzle via Composer | use the WP API, keep it confined |
| DB (repository) | `$wpdb` in `class-*-repository.php`; schema in `class-database.php` | — | no ORM in WP by default |
| Settings | one `class-settings.php` reading options | — | config in one place |
| Tests | PHPUnit + `wp-browser` (integration), Brain Monkey (hook unit tests) | — | — |
| Lint | PHPCS + WordPress Coding Standards | — | `phpcs --standard=WordPress` |
| Types/static analysis | PHPStan (`szepeviktor/phpstan-wordpress`) | — | level 5+ with baseline |
| Boundaries | grep script (`checks/php/check-boundaries.sh`) | Deptrac | no Composer autoload in classic plugins |
| Size | phpmd (`codesize`) | — | ratchet |
| Duplication | jscpd | — | PHP blocks |

## Checks to enable

- PHP_CodeSniffer with WordPress/PSR-12 and a custom sniff list;
  `phpstan` (or larastan-like) level ≥ 5 with a baseline.
- Grep-based boundary check (pre-commit script): `$wpdb` only in `class-*-repository.php`/`database`;
  `wp_remote_*`/`wp_mail` only in `class-*-client.php`.
- jscpd for duplicated PHP blocks (e.g. duplicated hook registrations).
- PHPMessDetector (`ExcessiveClassLength`, `Complexity`, `CyclomaticComplexity`)
  with ratchet thresholds.
