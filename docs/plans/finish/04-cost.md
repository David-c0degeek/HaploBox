# 04 - Cost

## Goal
Less work per event where a measurement shows it matters. Report §5, P1 to P6. Only 04.1 is free of a measurement; it depends on nothing but 00. From 04.2 on the subject waits for Roundoff 01.10.

## Integration analysis
- **Existing:** HB.NextFrame merges a burst into one pass; Party.lua routes unit events through one map; ActionBars paints every button per event; Errors.lua walks the stack before its duplicate check; `/hb cpu` gives per-handler numbers (Roundoff 01.10).
- **Preserve:** the global unit routing's property that a registration is never lost (their per-frame registration lost events after slot moves and loading screens).
- **Reuse:** HB.NextFrame for paint merging; the idle test of 01.3 and 01.4 as the guard after each change.
- **Risk:** optimising blind. 04.2 to 04.6 start only from the owner's lines.

## Boxes
- [ ] **04.1** (agent) Error reports: the duplicate check before the stack walk; a repeating error is reported at its 1st, 10th, 100th and 1000th time. Tests: counts stay right, the stack is walked once.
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
