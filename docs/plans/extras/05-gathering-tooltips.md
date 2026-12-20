# 05 - Gathering tooltips

## Goal
Hovering a herb, an ore vein or a beast shows the skill it needs: either only the skill needed, or every colour step (red below it, then orange, yellow, green, grey) with its skill level, in the game's skill-up colours. The setting picks which, and which kinds (herbs, ore, skinning) get the line (D025).

## Integration analysis
- **Existing code:** TooltipDataProcessor post-calls for objects and units (QuestTips.lua:106-164, Training.lua:392, EnemyPlayers.lua:943); the toon's skill with its bonuses (HB.SkillRank, Core.lua); skill line IDs for Herbalism 182 and Mining 186 (InteractGlow.lua GATHER_LINE, Nodes.lua SKILL_LINE); secret-safe reads (HB.Read, HB.Call, readField patterns).
- **Reuse:** HB.SkillRank for the toon's own skill; the object tooltip's first line as the node name (as QuestTips objectByName reads it); UnitCreatureType's id and UnitLevel for beasts.
- **Not duplicated:** Gathering nodes (Nodes.lua) had its own node table (KNOWN/SKILL) and its own tooltip skill line (nodeSkill). The table moves to GatherSkills.lua (HB.GatherSkills.NODES, LINE), which Nodes and InteractGlow read; Nodes' tooltip line and its setting are retired (D026), so one tooltip never gets two skill lines.
- **Integration point:** a new part ("Gathering tooltips", off by default, under Profession trainers), so the tooltip look (Tooltips.lua) and quest lines (QuestTips.lua) stay as they are.
- **Data:** WoW Forever's own numbers (research.md §6): the four published steps per herb and ore vein as listed (Dreamfoil and the from-1 rows break the +25/+65/+100 pattern); steps no Forever list gives are worked out by that pattern (estimates); veins only Classic lists keep their need alone. Skinning: the need from the creature level (published bands), steps +25/+50/+100 (estimates: "works the same as in Classic"). The toon's colour: red below the need with bonuses, else the step its skill without bonuses reached. Names are English: another client language gets no line.
- **Team:** nothing sent; each toon reads its own skill.
- **Risks:** a node name the table misses (no line, never a wrong one); the estimated steps (ore green per source conflict, the thorium veins' later steps, all skinning steps) unconfirmed in game (05.3). Lost with D026: the skill line on minimap tooltips (Gathering nodes read them; the new part reads world objects).

## Boxes
- [x] **05.1** (agent) The part, off by default: herb and ore tooltips (by node name) and living or dead beasts (by level) get the skill line; the setting "Show" picks "Skill needed" or "All colour steps", and a switch per kind; the toon's own skill colours the line (red when too low or not learned).
- [x] **05.2** (agent) Tests: each kind and each colour step, the toon's own colour, a node not in the table and a non-beast show nothing, the part off adds nothing; README entry.
- [ ] **05.3** (product-owner) In game: herbs, ore and beasts show the line in both modes; report a node without a line; whether an ore vein or a beast still gives points when it shows green (the green step; ore green, the thorium veins' later steps and all skinning steps are estimates).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic, each finding fixed or triaged
- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-20, 1, 05.1-05.2: GatherSkills.lua (shared node table and skill lines), GatherTips.lua (the part), HB.SkillRank's third value (rank without bonuses); Nodes reads the shared table, its tooltip skill line and nodeSkill retired with their three tests and README text; InteractGlow's skill lines from the shared table; contract node-skill names UnitCreatureType (pinned). tests/test_gathertips.lua: every boundary, bonus against base, unreadable and missing skill, need-only veins, published exceptions, beasts by level, players, other creatures, hidden level, secret type, per-kind switches, another tooltip's data, part off. Reuse: HB.SkillRank, QuestTips' post-call pattern, QuestDifficultyColors, HB.Style.ColorText. In game: not yet (05.3).
- 2026-12-20, 2, 05.3 (part): owner in game: the gathering tooltips work on herbs and ore. Still open: beasts, both modes, and whether green still gives points (the estimated steps).
