# 06 - Talents

## Goal
HaploBox's own talent window: the talent tree drawn in the HaploBox look, without the game's tree pictures (P030), with learning, the staged changes and the spec switch.

## Integration analysis
- **Game functions:** C_Traits and CommitConfig are free. SetActiveSpecGroup is AllowedWhenUntainted and needs the probe (06.1). The SwitchToLoadout calls are avoided.
- **The game's window:** it shares PlayerSpellsFrame with the spellbook (subject 03).
- **Risks:** PM-2, PM-4.

## Boxes
- [ ] **06.1** (product-owner) In game: run the probe command from 06.2's first unit that calls SetActiveSpecGroup from HaploBox code; report the result (manual-actions.md 06.1).
- [ ] **06.2** (agent) Talent window: the tree (nodes, edges, gates, ranks) in our look, learn and refund staged, apply and undo, spec switch as 06.1 allows. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **06.3** (agent) Window look: the PlayerSpellsFrame spec retires with its contract paths and tests (plan §6.29); ClickBindingFrame keeps its own spec (D002).
- [ ] **06.4** (product-owner) In game: N opens ours. Learning, undo, apply and the spec switch work. No taint (manual-actions.md 06.4).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
