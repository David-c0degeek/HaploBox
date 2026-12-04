# 04 - Settings Checks And Team-List Editing

## Goal
SetOption checks a value against the settings item's own choices, so each choice list exists once (R003). The team-list editing moves out of Core.lua into its own file (R010).

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- CHOICES table in Core plus the items in Options (R003).
- Core.lua about 2100 lines (audit O2).

## Boxes
- [ ] **04.1** (agent) One choice list per setting; SetOption reads it; the duplicate table removed; tests.
- [ ] **04.2** (agent) Team-list editing in its own file, loaded through the TOC; behaviour unchanged; tests.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
