---
name: code-standards-duplication
description: "Use ONLY when the user explicitly invokes the 'code-standards-duplication' skill or asks a duplication check. Finds literal clones with jscpd/dupl and semantic duplication (same rule in two places) with the review checklist."
---

# Code standards — duplication

Read `@CODE_STANDARDS_DIR@/checks/tools/README.md` and the
Duplication section of `checks/review-checklist.md`.

## 1. Literal clones (automatic)

- `npx jscpd <path> --config checks/jscpd/.jscpd.json` (copy of the template in
  `@CODE_STANDARDS_DIR@/checks/jscpd/.jscpd.json`) — exclude generated
  artifacts (`.playwright-mcp`, lockfiles, generated css, `var/`, `public/`).
- Go: `dupl` via golangci-lint. PHP: phpmd `DuplicateCode`. Python: jscpd or
  pylint `duplicate-code`.
- Report each clone group: files:lines, size, and whether it is:
  - **true duplication** → propose the extraction (one function/module);
  - **coincidental** (same structure, different meaning) → no action;
  - **different on purpose** → flag the divergence, ask which is right.

## 2. Semantic duplication (manual — tools cannot see it)

Search for the same rule, constant or list in more than one place, especially
with different behaviour:
- grep domain phrases and constants (`"max 1"`, `quantity: 1`, `sold_individually`,
  language lists, URLs, form field maps, validation rules, error messages);
- same hook/filter/event registered twice;
- two near-identical components/flows that differ in a few fields;
- same business decision implemented in two layers (the authoritative one must
  be the service; the others enforce without re-deciding).

For each: show both places, say whether they agree today, who would fail to
update both, and where the single source should live (service/constant
`helper/`/factory).

## Output

Groups with locations, verdict (true / coincidental / divergent), proposal.
No edits unless asked.
