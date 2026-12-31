# Stack template

Copy this file to `stacks/<language>.md` and fill in. The constitution does not
change: a stack page only **translates roles into constructs** and declares
the few **bends** allowed in that language. Anything not listed as a bend
follows the constitution as written.

## Sections

1. **How the layers translate** — table: backend layer → construct in this
   language (package, module, struct, trait, decorator, …)
2. **Folder layout** — concrete tree, with entry points first
3. **Rules specific to the stack** — DI and composition root, errors,
   transactions, types, naming, async
4. **Bends (explicit)** — what this language does differently from the
   constitution and why (e.g. Go: packages instead of one-class-per-file;
   Rust: `Result` instead of exceptions; WordPress: globals as locator)
5. **Tooling choices** — table: concern | choice | alternative | why (one row
   per concern: DI, CLI, HTTP, DB, tests, lint, boundaries, size, duplication)
6. **Known violations & context** — from the reference repo, with `file:line`
7. **Checks to enable** — how the constitution rules map to tools here

## Tooling choice criteria

- **No service locator.** A runtime container that allows `container.get(X)`
  anywhere breaks constitution rule 1. Locator only where construction at the
  top is impossible (background workers, WordPress hooks).
- **Compile-time over reflection** when both exist.
- **Testable without the container**: constructing a service by hand with a
  fake must remain trivial; the DI tool must not leak into constructors.
- **No lock-in**: the DI library is a construction mechanism in the
  composition root, not a layer and not an annotation plastered over services.
