# 04 - Settings Checks And Team-List Editing

## Goal
SetOption checks a value against the settings item's own choices, so each choice list exists once (R003). The team-list editing moves out of Core.lua into its own file (R010).

## Integration analysis
Recorded before the first box:
- CHOICES table in Core plus the items in Options (R003).
- Core.lua about 2100 lines (audit O2).
- R003 finding: the choice lists already lived once in the items; Core's CHOICES and RANGES were copies built from them. Now Core keeps one reference to each item and CheckOption reads its choices and range (Codex review); the scale limits moved onto the partyScale item, and the 200-character text limit is HB.TEXT_MAX (Hazards had a copy).
- R010: the whole team cluster moved to Team.lua (core, loads after Core.lua): team storage and message, setting the team from the group, my role, make me leader, the team list, team and role messages, the offer popup. Core keeps the protocol table and its checks, the leader (HB.SetLeaderRaw) and HB.RefreshTeam; the dispatcher calls HB.OnTeamMessage and HB.OnRoleMessage. New exports used by Team.lua: HB.CleanName, HB.ValidRole.

## Boxes
- [x] **04.1** (agent) One choice list per setting; SetOption reads it; the duplicate table removed; tests.
- [x] **04.2** (agent) Team-list editing in its own file, loaded through the TOC; behaviour unchanged; tests.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep: Core lost setRole, applyTeam, teamWire, currentWire, checkTeam, TEAM_MAX_BYTES, the enrol and offer popups, SCALE_MIN/MAX, CHOICES/RANGES and the forward declaration; none is left behind (git grep). Team.lua uses every alias it declares (lint).

Captain Hindsight, 2026-12-04:
- Keep: one reference to each settings item; limits declared on the item; the team code in one file with the protocol checks still in Core.
- Fix before closing: none in code.
- Record: lesson on lint ignoring globals (lessons.md); candidate for the gate's cleanup audit: a lint rule for undefined lowercase globals.
- Risk: Team.lua takes Core functions as locals at load, so a test or later code that replaces HB.Whisper or HB.SendGroup at runtime would not reach Team.lua (none does today).
- Verdict: CLOSE (after the navigator's AGREE).

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 04.1-04.2 · settings checks read the item (3 new tests; the choice and scale ones also pass on the old code), Team.lua; python tests/run.py 762/762, lint 0. The move first left two file-locals of Core (partyUnits, isTeamName) as nil globals: luacheck ignores globals here, the behaviour tests caught them.
