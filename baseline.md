# Baseline (2026-12-31)

First measurement of the three reference repos against the checks. Purpose:
set ratchet thresholds and record where the architectural debt is.

Tools: jscpd 4.1.1 (`--min-tokens 70 --min-lines 6`), lizard (`-C 12 -L 60 -a 5`).
Generated artifacts excluded (`.playwright-mcp/`, `fonts.css`, lockfiles,
`public/paintings`, `var/`).

## jscpd — literal duplication

| Repo | Clones | Duplicated lines | % | Notes |
|---|---|---|---|---|
| memispaintings-frontend | 1 | 31 | 0.32 % | only `scripts/prerender.js` (block repeated at lines 345 and 437) |
| memispaintings-backend | 0 | 0 | 0 % | PHP duplication is semantic (hooks, form flows), not literal |
| python-boilerplate | 0 | 0 | 0 % | — |

Without the generated-artifact exclusions the frontend reported 17 % (55
clones), almost all from `.playwright-mcp/*.yml`: the `.jscpd.json` in
`checks/` now ignores them.

**Reading:** jscpd does not see the real duplications found by reading the code
(rule "1 piece per painting" in 3 layers; language list in 4 places; CF7 flow
in ContactClient/NewsletterClient; form submit state in two components). Those
are **semantic duplicates** and are case 3 findings for the review checklist /
LLM, not for a token-based clone detector. Threshold: 3 % (leave room for the
frontend's 0.32 % and future growth; lower after the first cleanup).

## lizard — size and complexity (warnings only: CCN > 12, NLOC > 60, params > 5)

### memispaintings-backend + python-boilerplate

| Function | NLOC | CCN | Function file |
|---|---|---|---|
| `memi_format_product_for_api` | 148 | 42 | memi-core.php:267 |
| `wp_head` inline CSS callback | 396 | 4 | theme functions.php:54 |
| `rest_api_init` callback (REST routes) | 66 | 6 | memi-core.php:419 |
| `wpcf7_validate` handler (anti-spam) | 75 | 15 | memi-core.php:547 |
| Woo redirect/checkout handler | 40 | 21 | memi-core.php:648 |
| template_redirect handler | 47 | 21 | memi-core.php:727 |
| newsletter REST routes | 68 | 7 | memi-core.php:1147 |
| `python-boilerplate` | — | — | no warnings (all files < 60 NLOC) |

### memispaintings-frontend (src)

| Function | NLOC | CCN | Function file |
|---|---|---|---|
| `PaintingDetailPage` | 436 | 23 | pages/PaintingDetailPage.tsx:15 |
| anonymous body inside it | 61 | 9 | same, line 85 |
| `GalleryPage` | 75 | 3 | pages/GalleryPage.tsx:11 |
| `HomePage` | 64 | 1 | pages/HomePage.tsx:11 |

### memispaintings-frontend (scripts)

| Function | NLOC | CCN | Function file |
|---|---|---|---|
| `buildStaticPages` | 232 | 16 | scripts/prerender.js:613 |
| anonymous | 92 | 17 | scripts/prerender.js:339 |
| anonymous | 75 | 17 | scripts/prerender.js:728 |
| anonymous | 72 | 6 | scripts/prerender.js:486 |
| `renderPaintingDetailBody` | 63 | 16 | scripts/prerender.js:339 |
| `responsiveImageAttrs` | 32 | 14 | scripts/prerender.js:93 |
| `buildRecord` | 28 | 16 | scripts/sync-paintings.js:71 |

**Reading:** the three largest hotspots map exactly to the three case-4
findings: `memi-core.php` (monolith), `functions.php` (390 lines of inline
CSS), `PaintingDetailPage.tsx` (436 lines in one component) and
`scripts/prerender.js` (846 lines; the largest file in the frontend).

## Dead code

- **frontend (knip)**: 8 unused files (`LazyImage`, `NewsletterForm`,
  `NewsletterSection`, `ProductsGrid`, `useProductsQuery`,
  `types/painting/PaintingIndex`, `utils/fileUtils`, `utils/imageUtil`),
  2 unused `@types` deps, unused exports (`contactForm7Endpoint`,
  `supportedLanguages`, `LEGAL_SLUG`, several `seoUtils`), 1 duplicate export
  (`LegalPage`). Verify components against `scripts/prerender.js` before
  deleting: knip does not follow the build scripts.
- **python-boilerplate (vulture, 80)**: no findings at 80 %; at 60 % many
  framework-called names (`root`, `health_check`, Pydantic fields) that are
  not dead.

## Suggested initial thresholds (ratchet)

| Metric | Threshold | Rationale |
|---|---|---|
| jscpd duplication % | 3 % | baseline 0.32 % frontend, 0 others |
| file NLOC (`max-lines`) | 350 | just below `PaintingDetailPage` 436; fixes the worst first |
| function NLOC (`lizard -L`) | 100 | just below the 148 of `memi_format_product_for_api` |
| CCN (`-C`) | 25 | just below `PaintingDetailPage` 23 → 20 (fix it first) |
| params | 5 | no violations today |
| service dependencies | 8 | no data yet (boilerplate has 2) |

After cleanup: file ≥ 300, function ≥ 60, CCN ≥ 12 (see
`checks/lizard/thresholds.md`).
