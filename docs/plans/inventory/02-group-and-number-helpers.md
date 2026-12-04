# 02 - Group Helpers And Number Checks

## Goal
One set of party and raid helpers in Core replaces the hand-written unit loops and the three "team members in my group" helpers (R008); one finite/clamp helper replaces the six ways of checking numbers (R009). Behaviour stays the same.

## Integration analysis
Recorded before the first box:
- Hand loops: Core.lua SetTeamFromGroup, Cast.lua teamTank, Hazards, Pets (audit 2026-12-04 P1, P2, P3).
- Number checks: audit P5.
- Team sync (12) will use the group helpers for "accepted peer, grouped now".
- Reused and extended: HB.PartyUnits (withMe), HB.GroupUnits (unchanged), HB.TeamMembersInGroup (now with a scope; HB.TeamMembersHere and the local teamMembersInRaid removed). New: HB.Finite and HB.Clamp in Core, because no shared number check existed.
- Kept on purpose: HB.GroupStatus scans all 40 raid slots, because it checks what it finds against GetNumGroupMembers; Pets keeps the player first before the group units (Codex review), so solo and a raid with a missing own token still list the player first.
- Behaviour: unchanged, pinned by tests written and run before the change (pet reminder order solo, party, raid, raid without my token; party scale, aura position and screen size edge cases). Meters' clamp now gives the lower bound for an infinite input instead of the upper one; its inputs are numbers it computes, so this case does not occur.

## Boxes
- [x] **02.1** (agent) Tests pin the current behaviour of each loop and helper being replaced.
- [x] **02.2** (agent) One set of group helpers in Core with explicit scopes; every hand loop and old helper replaced and removed; docs/code-rules.md lists the helpers.
- [x] **02.3** (agent) One finite/clamp helper in Core; the six variants replaced and removed.
- [x] **02.4** (product-owner) In a group in game: team frame, tank pick, hazard sounds and pet bars behave as before.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep: git grep finds no HB.TeamMembersHere or teamMembersInRaid left. The remaining `for i = 1, 40` and `MAX_PARTY` loops walk auras (Hazards, Party readBuffs, Pets) or header children (Party), not group units. Inline `math.max(lo, math.min(hi, ...))` stays in Auras, Dispels, Heals, Meters, Party, SpellMacros and Widgets: each bounds a number the code computed or a setting the settings items already check, so HB.Clamp (for values that can be secret, NaN or infinite) is not needed there. Triaged won't-fix.

Captain Hindsight, 2026-12-04:
- Keep: pinning tests written and run on the old code before the helpers replaced it.
- Fix before closing: none.
- Record: HB.Clamp and HB.Finite are for values from outside (the client, saved data); code-rules.md lists them.
- Risk: none open; the owner's group check (02.4) passed.
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · 02.1-02.3 · pinning tests first (7, passed on the old code), then the helpers and every caller; python tests/run.py 749/749, lint 0 warnings; code-rules rows updated.
- 2026-12-04 · slice 2 · 02.2 · review round 1: HB.PartyUnits(true) adds the player only when the player unit exists (as the old loops checked); pinned; 749/749, lint 0.
- 2026-12-04 · owner check · 02.4 · the owner reported every in-game and Desk check fine ("Everything works perfectly").
