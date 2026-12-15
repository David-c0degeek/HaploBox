# 04 - Enemy players and kill on sight

> Proposed by subject 00; boxes are written in 00.8 after the owner's answers (00.9).

## Goal
Enemy players the toons see on nameplates, target and mouseover: a nearby list, a kill-on-sight list with alerts, shared between the team's toons and with the guild (roadmap note); the parts the owner picks (Q3).

## Integration analysis
Seed from research §2 and §4; completed in 00.8 before any box. Existing: Alerts.lua and Hazards.lua for alerts, team messages, tooltips (Tooltips.lua), unit frames for a KOS mark. Forever has no combat log for addons (S-5), so sightings come from unit tokens. Risk: guild messages leave the team (privacy, rate limits; pre-mortem); secret unit fields in combat.

## Boxes
- TBD after 00.9.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed (touched files): dead code, duplicates, stale comments; caller searches repo-wide
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
