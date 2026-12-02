# 00 - Tooling Research And Readiness

## Goal
Research the stack and the Forever APIs this plan needs before implementation: aura containers and dispel filters, secret values on health and auras, secure group headers and click bindings, C_UnitAuras.AddAuraSound, C_DamageMeter, threat APIs, trade and conjure flows. Turn findings into rules, gates and boxes.

## Boxes
- [ ] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, design-notes S-1..S-8, compliance, the five family index files); list constraints, licences and the intended direction.
- [ ] **00.2** (agent) Inventory the addon (modules, team frame, auras, heals, spell macros, options, unlock, comms) and map where each subject belongs (prior-art map); record target versions (Interface 16001, test harness).
- [ ] **00.3** (agent) Run the baseline (`python tests/run.py`) and confirm the §2 Verification-commands table.
- [ ] **00.4** (agent) Research Forever best practice for secure frames, secret values and combat lockdown from the forever UI source and working Forever addons (EllesmereUI, Decursive, Details), with versions and dates.
- [ ] **00.5** (agent) Verify each API this plan relies on exists on Forever and how it behaves in combat: AuraContainer/SetAuraSlotCandidateFilters, C_UnitAuras.GetAuraDispelTypeColor, C_CurveUtil, StatusBar with secret values, UnitDetailedThreatSituation, C_DamageMeter, C_UnitAuras.AddAuraSound, C_RestrictedActions, trade APIs; mark each verified (source) or unverified with the in-game check that settles it. Threat, aggro and C_DamageMeter must be shown working in combat on the real Forever client (an in-game probe) before subject 06 promises combat data; Blizzard's Midnight secret-value notes are background only.
- [ ] **00.6** (agent) Capability discovery (five rungs, web search on the concrete names); record adopt/defer/reject.
- [ ] **00.7** (agent) Set up only approved tooling; record none if none.
- [ ] **00.8** (agent) Bake findings into the plan (boxes, gates, decisions, in-game check boxes); doc surfaces to touch (README, design-notes, options help); readiness summary. Decide which subjects run a pre-mortem (at least 01 and 03: secure frames).

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
