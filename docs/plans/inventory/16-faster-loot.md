# 16 - Faster Loot

## Goal
Looting takes every item at once without the loot window delay (Faster Loot's feature). Switchable. Own code (FasterLoot is AGPL): on LOOT_READY, when auto loot applies (autoLootDefault versus the modifier), take every slot in reverse with a short throttle; bind-on-pickup prompts stay the game's.

## Integration analysis
- Existing: Loot.lua owns the loot window events and the full-bags close (closeLootWhenFull). Faster loot is a setting there (fasterLoot), not a new module: one place for loot window handling.
- Behaviour kept: the full-bags close; one window token now spans LOOT_READY and the first LOOT_OPENED, and later opens get a new token, so a close still never hits a later window.
- Auto loot is worked out from the CVar and the AUTOLOOTTOGGLE key (both read, either unreadable: no pass), not from the event payload.
- Own code; FasterLoot (AGPL) for the idea only.

## Boxes
- [x] **16.1** (agent) Feature with tests.
- [x] **16.2** (product-owner) In game: loot is fast; full bags and bind-on-pickup prompts still work; switch Faster Loot and Leatrix Plus "faster auto loot" off after the check.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep (2026-12-05, repo-wide): every HB.* definition checked against all references (string lookups, the REDRAW list, Bindings.xml, tests): none unused, every HB.Test seam has a reader. Identical local function bodies across all files: the item info reader (Bags, Cheapest, ItemOwners) became HB.ItemInfo/ItemLoading/ItemClass (fce93ef); Cheapest queueRedraw and ItemOwners redrawSoon kept (four lines over each window's own state); four spellName copies and Options reloadPending / Profiles partsDiffer predate this plan, recorded as roadmap R011. No plan reference in code, tests or README (git grep); this subject's commit messages are plan-free.

Captain Hindsight, 2026-12-05:
- Keep: one loot window token shared with the full-bags close; the reverse pass that skips locked slots.
- Fix before closing: none.
- Record: nothing new.
- Risk: none open; 16.2 passed and Faster Loot is off.
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 16.1 · Loot.lua setting fasterLoot: LOOT_READY pass in reverse (locked skipped, one pass per 0.3 s) when the CVar and the key say auto loot; shared window token with the full-bags close. test_loot.lua (5: a by-hand open after a fast pass is never closed; reverse and locked, both directions of the key, off/unreadable/double ready, full bags during the pass before LOOT_OPENED). README, compliance row. python tests/run.py lint 37 files 0, 877/877.
