# 06 - The Team Frame In Raids

## Goal
The team frame shows a raid of up to 40 with the same row hooks and click-casting, on one secure group header, five to a column in group order (Shadowed Unit Frames' default raid layout; owner 2026-12-05: no invented modes); raid tile size per profile, placed and resized in unlock mode, shrunk to fit the screen.

## Integration analysis
- Existing: Party.lua makes the team frame. In a party, five rows come from one SecureGroupHeaderTemplate (all made out of combat); in a raid the team shows as direct rows bound to team names and redrawn after combat. Rows are kit buttons (createRow), decorated by row hooks (Dispels, ClickCast, indicators) through HB.AllPartyRows and HB.Kit.Created; unit events reach one row through unitRow.
- Preserve: party layout and every party test; the "team only" raid view (today's direct rows) as a choice; Blizzard's raid manager (markers, ready check, leader options).
- Owner, 2026-12-05, mid-subject: behaviour follows Bartender4, Shadowed Unit Frames and Plater ("no need to reinvent the wheel"), and a planned leader/healer view split was "overthinking and making up new things". So the raid layout is Shadowed Unit Frames' default raid unit (one header, groupBy GROUP, five per column; ideas only, no licence file in its repository).
- Reuse: createRow, bindKid (OnAttributeChanged unit), sizeRow and the compact (healer) row look, the party header's make-all-rows-out-of-combat way, Kit.ParkBlizzard (new, reversible, events kept) for CompactRaidFrameContainer and PartyFrame, HB.Unlock for placement (the team frame's own element).
- Do not duplicate: a second row builder, a second event dispatcher or a separate raid module; raid rows are team frame rows.
- Integration point: Party.lua LayoutPartyFrame, the raid branch (today's direct rows) gains the raid layout behind a setting; one raid group header (groupBy GROUP, five per column) under the team frame container.
- Fit: Frames plan D004 (hiding), D006 (no libraries); roadmap: the team frame grows to raid.
- Risks: pre-mortem.md subject 06, PM-1..PM-5.

## Boxes
- [x] **06.0** (agent) Pre-mortem on growing the team frame to raid; PM-* records. (pre-mortem.md, subject 06: PM-1..PM-5, proceed with guardrails)
- [x] **06.1** (agent) Raid layout on a secure group header; party layout unchanged.
- [x] **06.2** (agent) Row hooks, indicators and click-casting on raid rows; a test with 40 stubbed members checks the layout and size (rows per group, frame bounds on screen) and that one update touches only the rows it concerns (bounded work). FPS is checked only live (06.4).
- [x] **06.3** (agent) Options and unlock placement; Blizzard's raid frames hidden while on (00.4 path).
- [x] **06.4** (product-owner) In a raid in game: rows, click-casting and decurse colours work; no blocked-action message; no frame-rate drop the owner notices with the raid frame on. Owner 2026-12-06: all good.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

## Captain Hindsight (2026-12-06)
**Keep:** one secure raid header with all 40 rows made out of combat; one Raid frames switch (off keeps the team rows); only the raid frame container parked, the raid manager left to the game; rows reached by ClickCast and Dispels through HB.AllPartyRows.
**Fix before closing:** none. Owner 06.4: all good (rows, click-casting, decurse colours, no blocked action, no frame-rate drop noticed).
**Record:** PM-1..5 calibrated in pre-mortem.md.
**Risk:** a full 40-player raid in combat has not been played yet (owner checked in the raid at hand); PM-5 stays Inconclusive and the check is carried into the gate's play check G.1 (manual-actions.md).
**Verdict:** CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 06.0-06.3 · pre-mortem PM-1..5; one SecureGroupHeaderTemplate for the raid (40 rows made out of combat via the shared fillHeader with the party header), raid tiles with their own size (teamRaidW/H, 90x36), names, no strip or buff line; Raid frames switch (teamRaid; off = the team's direct rows); HB.AllPartyRows lists raid rows; Blizzard's CompactRaidFrameContainer parked reversibly (new Kit.ParkBlizzard, PartyFrame moved onto it), manager untouched · tests/test_raid.lua (11: 40 rows before combat, none in combat, packing and small-screen width, sparse raid order, one row per event, click-casting and dispel on 40, tiles, switch off, leaving the raid, park/restore without reload, combat flip, Edit Mode); mutations (no raid rows listed, 5 rows only, HideBlizzard instead of park) fail · checkpoint pending review
- 2026-12-06, 06.4: owner checked in game: all good.
- 2026-12-06, close-out: touched-files sweep (no dead export, lint 0 warnings), Captain Hindsight CLOSE; python tests/run.py 1120/1120 at 558944d (no code changed since).
