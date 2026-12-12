# Proposal: A permission screen that tells the truth

## Why
First real use of the setup window went wrong in four ways. One button was blue and the other grey for no visible reason. "Optional" on Screen Recording made no sense to someone who wants window pictures. A permission switched on in System Settings got no check mark. And when the entry belonged to an earlier build's signature, the user had to repair it by hand.

## What Changes
- Both permissions look the same: one button each, "Allow…".
- The text says what each permission is for and what happens without it, instead of "Optional".
- The Screen Recording check mark appears within two seconds of allowing it, with a Restart button, because macOS applies it only from the next start.
- "Allow…" clears AraUtils' own leftover entry before asking, so a stale one can no longer get in the way.

## Capabilities
### New Capabilities
None.
### Modified Capabilities
- `permissions`

## Impact
`Permissions`, `LaunchIdentity`, the setup window and its snapshots.
