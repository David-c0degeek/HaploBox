# 04 - Cost

## Goal
Less work per event where a measurement shows it matters. Report §5, P1 to P6. Only 04.1 is free of a measurement; it depends on nothing but 00. From 04.2 on the subject waits for Roundoff 01.10.

## Integration analysis
- **Existing:** HB.NextFrame merges a burst into one pass; Party.lua routes unit events through one map; ActionBars paints every button per event; Errors.lua walks the stack before its duplicate check; `/hb cpu` gives per-handler numbers (Roundoff 01.10).
- **Preserve:** the global unit routing's property that a registration is never lost (their per-frame registration lost events after slot moves and loading screens).
- **Reuse:** HB.NextFrame for paint merging; the idle test of 01.3 and 01.4 as the guard after each change.
- **Risk:** optimising blind. 04.2 to 04.6 start only from the owner's lines.

## Boxes
- [x] **04.1** (agent) **Done.** Error reports: the duplicate check before the stack walk; a repeating error is reported at its 1st, 10th, 100th and 1000th time. Tests: counts stay right, the stack is walked once.
- [ ] **04.2** (agent) Read Roundoff 01.10's lines; name the handlers that cost. The boxes below are built only for handlers on that list; the others are abandoned with the numbers as the reason.
- [ ] **04.3** (agent) Unit events for one unit registered for that unit (Hazards.lua:272, Pets.lua:233 first), re-registered on a roster change.
- [ ] **04.4** (agent) One power event, with a path that sets the value only (Party.lua:1634, UnitKit.lua:87-96).
- [ ] **04.5** (agent) Action buttons painted once per frame, skipping hidden and unchanged ones; cooldowns from plain numbers when they are plain (ActionBars.lua:203-210, 326-331). If 06 is built, after it, so the paint path changes once; if 06 was not selected, as soon as 04.2 names it.
- [ ] **04.6** (agent) No ticker for the target's target while there is none; colour objects reused per hidden cast (UnitFrames.lua:631, UnitKit.lua:502-503).
- [ ] **04.7** (product-owner) `/hb cpu` again in the same place after 04.3 to 04.6; send the lines.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-23, slice 1: 04.1.
  - Before: every error read its stack and its locals before the duplicate was found (the key held the stack's first line), every caught error went to the handler each time, and the catcher passed every one on to the handler it replaced. Failing first: "the stack read for the first only: expected 1, got 50"; the replaced handler called 1001 times of 1001; "the handler behind it at the 1st and the 10th: expected 2, got 12".
  - Now: the catcher's key is kind and message, so a repeat is known first and only counts; stack and locals are read for a new entry only. One rule, HB.ReportDue (1st, 10th, 100th, 1000th), has two users: the catcher's pass-on to the handler it replaced (its own count takes every one, so the window stays exact), and Core's report of a caught error when the installed handler is not the catcher (counted by the error's text, at most 200 texts before the counts start again; an error that is not a readable text shares one count and is never read). The chat fallback follows the same rule.
  - Behaviour changes, stated: the same message raised from two places is one entry with the first place's stack (before: two entries); only a message without a position of its own can meet this. A repeating error no longer reaches the game's handler every time. With another addon's handler wrapped around the catcher, Core cannot see the catcher and counts by the rule, so the catcher's count for errors HaploBox caught itself is then the due ones only. Looked at and not used: reading one frame with debugstack(level, 1, 0) to keep the place in the key; the UI source neither documents debugstack nor calls it with counts.
  - Review round 1: the catcher made any error value into text (a table read differently each time, so 12 reports of one gave 12 entries and 12 walks, and a value's own text code could run). Now only a string or a number is read; anything else is kept as "(not text)" on one entry, and the handler behind still gets the value as it came.
  - Kept: the longer message in the key, a follower's report apart from the toon's own entries, eviction, Clear, an error raised while recording (counted, still passed on) and one whose stack cannot be read (kept, passed on).
  - Observed: 1001 repeats give passes at 1, 10, 100, 1000 and a count of 1001; 50 repeats read the stack once; with the part off, a caught error reaches the handler at the same four times; a handler put in later gets 2 of 12.
  - Checks: reuse searched: HB.PCall (used for the origin read, one raw pcall fewer in Errors.lua: 8 to 7 in tests/raw-pcall.json), secret(). Orphans: none. Not run in the game.
