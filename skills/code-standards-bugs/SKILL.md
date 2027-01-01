---
name: code-standards-bugs
description: "Use ONLY when the user explicitly invokes the 'code-standards-bugs' skill or asks a logic-bug hunt. Reviews code for correctness bugs: edge cases, error handling, state, concurrency, boundaries — with concrete failure scenarios."
---

# Code standards — bugs

Scope: the user's target (diff, path, function). This is case 2: **logic bugs**,
not style.

## Method

1. Read the changed code and its callers/callees as needed. Read the tests
   that cover it (if any) and check whether they actually assert the behaviour.
2. Walk these dimensions on the target:
   - boundary values: empty, null/None, 0, one item, duplicates, missing key;
   - error paths: what happens when the client/repo fails, error swallowed,
     mixed error types, retry without idempotence;
   - state and ordering: flags set too early/late, cache invalidation,
     race conditions between hooks, queue tasks that replay;
   - data units: minor units (cents) vs major, time zones, timeouts;
   - partial failures: multi-step operations not in a transaction, or
     transaction covering a slow side effect;
   - assumptions the code makes about external data (API shape, presence).
3. For each candidate write the **concrete scenario**: inputs/state →
   what the code does → what is wrong. If you cannot write it, drop it.
4. Where cheap, propose a test that would fail today (unit or property-based:
   Hypothesis for Python, fast-check for TS) — this doubles as the proof.

## Output

Findings sorted by severity (`[high|medium|low] file:line — title`), with:
What, Scenario, Evidence (code lines), Fix (or "add test first"). Say clearly
if no finding survived. Do not edit files unless asked.
