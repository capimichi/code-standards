# Size and complexity thresholds (ratchet)

These are starting targets, to be set just below the current worst value of
the codebase and tightened when it improves.

| Tool | Metric | Target (new code) |
|---|---|---|
| lizard | function length | ≤ 60 lines |
| lizard | cyclomatic complexity CCN | ≤ 12 |
| lizard | parameters | ≤ 5 |
| radon | CC | A/B (≤ 10) |
| eslint | `complexity` | ≤ 12 |
| eslint | `max-lines` (per file) | ≤ 300 |
| eslint | `max-depth` | ≤ 4 |
| eslint | `max-params` | ≤ 4 |
| phpmd | `CyclomaticComplexity` | ≤ 12 |
| phpmd | `ExcessiveClassLength` | ≤ 300 |
| phpmd | `ExcessiveMethodLength` | ≤ 60 |
| jscpd | duplication % | threshold 5 %, min 70 tokens / 6 lines |

## lizard

```bash
lizard namespace --CCN 12 --length 60 --arguments 5 --warnings-only
```

## radon

```bash
radon cc namespace -n B --total-average
radon maintainability-index namespace
```

## eslint (flat config snippet)

```js
rules: {
  complexity: ['warn', 12],
  'max-depth': ['warn', 4],
  'max-params': ['warn', 4],
  'max-lines': ['warn', { max: 300, skipBlankLines: true, skipComments: true }],
}
```

## phpmd

```bash
phpmd web/app/plugins text codesize
```

## Suggested adoption sequence

1. Run without thresholds and record the 95th percentile per metric.
2. Set the CI threshold ~10 % above that percentile (never fail on legacy).
3. Add a ratchet file (`var/thresholds.json`) and lower it on each clean-up PR.
