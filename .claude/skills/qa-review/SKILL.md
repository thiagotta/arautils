---
name: qa-review
description: QA reviewer for AraUtils, a native macOS menu-bar utility app. Checks from the user's side that a feature does what it is supposed to do and has everything it needs, using evidence from the real app and not just passing tests. Use it AFTER a feature is implemented and before its OpenSpec change is archived, whenever a user reports that something does not work or looks wrong, before any "it's done", "ready" or "MVP" claim, and for requests like "test this", "QA this", "does it work", "did we miss anything", "check everything". Trigger even when the user never says "QA", and even when unit tests and the UX review already passed.
---

# QA review for AraUtils

Unit tests show that the logic does what the developer thought. The UX review shows that the screens look and flow as designed. Neither shows that **a person can install this and get the thing they were promised**. That is this review's job.

Work as a sceptical user with a real Mac: one that has old builds, other utilities, half-granted permissions and several desktops. Look for the reason it does not work. A review that finds nothing on a new feature has usually not looked hard enough.

## When it runs

| Moment | Scope | Output |
|---|---|---|
| A change is built and its screen review is done | That change, plus the journeys it could break | `openspec/changes/<change>/qa.md` |
| The user reports a problem | That problem, its cause, and why QA missed it | the fix's change, plus a new journey or check here |
| Before telling the user something is ready | The core journeys | the answer to the user |

The change is not archived while a Blocker or Major finding is open. If you wrote the code, review it as if you had not: start from the promise, not from the implementation. When agents are available and the change is large, give this review to a fresh one, with the change's name and this skill but without your conclusions.

## How to review

### 1. Write down the promise
Read the user's own request first, then `proposal.md`, the delta specs and `ux.md`. List what a user will expect to be able to do, in their words. Include the obvious things nobody wrote down: an expectation missing from the specs is a finding, not an excuse.

### 2. Know what is actually running
Run `.claude/skills/qa-review/scripts/state.sh`. It reports whether the running copy is the build under test, its permissions, its recent log and crashes, and other apps that could interfere. Findings against an old build waste everyone's time, and so does asking the user to test one.

### 3. Trace every requirement to evidence
For each requirement and each promise from step 1, record the strongest evidence there is:

| Level | Meaning |
|---|---|
| **Live** | Seen working in the real app with real permissions and real windows |
| **Probed** | The real system call or command was run and its result checked, outside the app |
| **Simulated** | Unit test with fakes, or a snapshot from fixtures |
| **Read** | Concluded from reading the code |
| **None** | Not checked |

Only Live counts as "it works". Say "built and tested, not yet seen working" for the rest. Do not round up.

### 4. Walk the journeys
Use `references/journeys.md`: every journey the change touches, plus setup and the basic switch every time. At each step ask: what does the user see now, how do they know it worked, and what would they try if it did not?

### 5. Try to break it
Use `references/checklist.md`. Choose what fits the change; do not tick boxes.

### 6. Decide and report
Write `qa.md` from the template below. Fix Blockers and Majors, then check them again. For every fix, add what would have caught it: a unit test where possible, otherwise a step in `references/journeys.md`.

## What only the user can do

Claude must not grant permissions, type passwords or approve system prompts. When a check needs that, hand the user a short script: exact steps, what they should see at each one, and what to report back. At most five steps, most important first. Keep going with everything that does not depend on it.

Do not stop the user's running copy or start test copies on their desktop without telling them. Never start the executable directly: macOS then shows permission prompts under the name of the app that owns the shell.

## Severity

- **Blocker** — a core journey cannot be finished, the wrong window gets focus, input is lost, or something asks for trust under the wrong name.
- **Major** — a promised behaviour is missing or wrong, the app claims a state that is not true, or the user needs outside help to continue.
- **Minor** — works, but confusing, slow or rough.
- **Gap** — could not be checked. Not a pass.

## Template: `qa.md`

```markdown
# QA: <feature>

**Verdict:** <Pass | Pass with gaps | Fail> — <one sentence a user would understand>
Build: <commit>, running copy is this build: <yes/no>. Date.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| <in their words> | <Live / Probed / Simulated / Read / None: what exactly> | <works / fails / not proven> |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|

## Missing
<Things a user would expect that nobody specified. "None found" is acceptable only after step 1.>

## For the user to check
1. <step> → <what you should see>
```

"Pass" needs every promise at Live. "Pass with gaps" means nothing is known to be broken and the gaps are listed.

## References

- `references/journeys.md` — core user journeys, with the failures they are there to catch. Grows with every escaped bug.
- `references/checklist.md` — ways to break a macOS utility.
- `scripts/state.sh` — what is running, and in what condition.
