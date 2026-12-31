# Client

## What it is

Communication that crosses the process boundary towards a system you do not
own at code level: HTTP/REST APIs, external processes/subprocesses (ffmpeg,
git, rclone), cloud/SaaS SDKs (S3, Stripe, mail provider), queues/messaging
(Redis, RabbitMQ), SMTP.

The discriminant vs repository: **who owns the system**.
- Your own persistence, accessed through your `DatabaseManager` → repository
  (even if the DB server is remote).
- Anybody else's system, even a database you only read via API/SDK → client.

Naming inside `client/` makes the kind explicit: `http_client.py`,
`ffmpeg_client.py`, `s3_client.py`, `mail_client.py`.

## Rules

| Rule | Value |
|---|---|
| Responsibility | Path, headers, FormData, field names, response parsing, timeout. Never domain, never formatting/presentation |
| Request shaping | The client builds the request (path, headers, payload field names, FormData). It knows the external protocol, not the domain |
| Return type | A typed **protocol record** defined by the client itself (e.g. `RawStoreCart`, `PaintingRecord`). The mapper converts it to domain. For write-only calls: `void` or a typed ack (`SubmissionResult`) |
| Errors | Custom client exception (e.g. `HttpClientError` with status + server message). No automatic retry |
| Timeout | Explicit on every call (fetch AbortController, subprocess timeout, HTTP timeout). No retry unless the service requires it |
| Interface | Only when a second implementation exists or is needed (e.g. `ffmpeg` real vs fake in tests). Otherwise concrete class |
| Who calls it | Services only |
| Never inside | Entities of the domain, price formatting, locale, business decisions |

## Examples

✅ Client defines the protocol record and returns it:

```ts
// clients/CartClient.ts
interface RawStoreCart { items?: RawStoreCartItem[]; totals?: {...} }
async getCart(): Promise<RawStoreCart> { ... }
```

✅ Client with DI configuration, exposes capabilities through a small surface:

```python
class FfmpegClient:
    def __init__(self, executable_path: str, timeout: int = 120): ...
    def extract_frames(self, video: Path, out_dir: Path) -> list[Path]: ...
```

❌ Client that formats for the UI:

```ts
// frontend/src/clients/CartClient.ts:940-944 — WRONG
const formatPrice = (amountMinor: number | string) =>
  new Intl.NumberFormat('it-IT', { style: 'currency', currency }).format(val);
```

Currency formatting, locale and the default `€` symbol belong to the presenter
or the mapper, not to the client.

❌ Client that knows the domain and writes domain rules:

```ts
// frontend/src/clients/CartClient.ts:965-985 — WRONG
// "total = subtotal + shipping" and the empty-cart shortcut are business rules
const totalMinor = items.length > 0 ? ... : 0;
```

❌ Untyped return:

```ts
// frontend/src/clients/ProductClient.ts:1298-1305 — WRONG
const data = await response.json();
return data as Product[];   // cast that verifies nothing
```

## Known violations & context (reference repos)

- **frontend** — `src/clients/CartClient.ts`: does too much. Contains
  `mapRawCart` with currency formatting, locale `'it-IT'`, default `'EUR'/'€'`
  and total calculation. Split: protocol record + mapping in a mapper
  (price formatting to the presenter), pure transport in the client.
- **frontend** — `src/clients/CartClient.ts:829-837`: the client defaults to
  hardcoded `https://backend.memispaintings.com` and
  `https://checkout.memispaintings.com`. Defaults belong to the composition
  root (`servicesContext.tsx`), not inside the client.
- **frontend** — `PaintingClient`, `ContactClient`, `NewsletterClient`,
  `ProductClient` have three different HTTP error styles
  (`fetchJson`, inline `res.ok`, ad hoc). Use one shared custom error.
- **frontend** — `ContactClient.ts` and `NewsletterClient.ts` duplicate the
  CF7 FormData/post/`result.status !== 'mail_sent'` flow;
  `contactForm7Endpoint` (`NewsletterClient.ts:1135`) is already a shared
  piece.
- **frontend** — status codes: 200 on `wp-json` with non-JSON body on some
  endpoints must surface as the client exception, not as a parse crash.
- **boilerplate** — `namespace/client/example_client.py`: minimal placeholder,
  no I/O, no interface. Fine as a shape; when a real `FfmpegClient` arrives,
  add the interface only if a fake is needed.
- **backend** — `memi-core.php:575,605`: `wp_remote_post` (Turnstile,
  reCAPTCHA) and `wp_mail` (`memi-core.php:1053`) are called from hooks in the
  main plugin file. They behave as clients but live inline. Move to
  `includes/client-*.php` classes.

## Checklist (review)

- [ ] Does the client import any entity/domain/service? (must not)
- [ ] Is the returned type a record defined in/near the client, or `void`/ack?
- [ ] Any price/text/date formatting or locale-dependent logic?
- [ ] Does every call have an explicit timeout?
- [ ] Is the error a single custom client exception with status/message?
- [ ] Is the client constructed only in the composition root and injected only
      into services?
