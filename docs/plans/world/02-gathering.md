# 02 - Gathering

> Proposed by subject 00; boxes are written in 00.8 after the owner's answers (00.9).

## Goal
NodeSight's useful parts grown into the existing Gathering nodes part (Nodes.lua): the parts the owner picks among the skill a node needs in its tooltip, remembered gathering places on the minimap and world map, sparkles on the node in front of the toon, and the finder switch; shared between the team's toons.

## Integration analysis
Seed from research §2 and §4; completed in 00.8 before any box. Existing: Nodes.lua (followers' nodes on the leader's minimap, the secret minimap tooltip on Forever), MinimapMath.lua, QuestPins/WorldMap pin code. Must not duplicate Nodes; extend it. Risk: the finder switch acts without a click (owner ruling, Q2); soft-interact CVars changed by a part must be given back when it is switched off.

## Boxes
- TBD after 00.9.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed (touched files): dead code, duplicates, stale comments; caller searches repo-wide
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
