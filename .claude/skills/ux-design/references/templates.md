# Templates

Keep both documents short. Tables and lists over paragraphs; real numbers over adjectives.

## `openspec/changes/<change>/ux.md`

```markdown
# UX: <feature name>

## Job
<One sentence: who, doing what, why.>

## Moments that matter
1. <e.g. Summon — the panel is usable in the first frame>
2. ...

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| <Idle> | <nothing> | <⌥⇥ pressed → Showing> |

Unhappy paths: <zero items, one item, overflow, permission missing, target unresponsive>

## Surface
- Container: <material, radius, padding, shadow, max size, position>
- Item: <size rules, contents, type styles, truncation>
- Selection / hover: <treatment>
- States: <badges and their meaning>
- Appearances: <light, dark, reduced transparency, increased contrast>

Tokens added to the design system: <none | list>

## Input
| Input | Result |
|---|---|
| <⌥⇥> | <select next> |

Unhandled keys: <swallowed | passed through | dismiss>

## Motion
<What animates, duration, Reduce Motion behaviour. "None on the hot path" is a valid answer.>

## Copy
| Where | Text |
|---|---|

## Budgets
| Interaction | Target | Measured by |
|---|---|---|

## Alternatives considered
- <Option> — <why not>
```

## `openspec/changes/<change>/ux-review.md`

```markdown
# UX review: <feature name>

## Plan review — <date>
Reviewed: proposal.md, specs, design.md, tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | ... | ... | Fixed in specs/…: added scenario | 

Open after review: <none | list of Minor/Polish for the implementer>

## Screen review — <date>
Build: <commit>. Snapshots: <list of files reviewed>.

| # | Severity | Screen | Finding | Why it matters | Resolution |
|---|---|---|---|---|---|

### Measured
| Interaction | Target | Measured | How |
|---|---|---|---|

### Verified live
<What was exercised in the running app.>

### Not verified
<What could not be checked in this session and why.>

### Deferred
<Finding → follow-up change name>
```
