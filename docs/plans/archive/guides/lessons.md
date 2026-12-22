# Guides plan lessons

Run-notes for this plan, added as they happen. Durable lessons move to docs/roadmap.md Program lessons at the gate.

- 2026-12-21: a source's licence and its data's origin are separate checks: pfQuest is MIT, but its data was extracted from GPL databases (research §1).
- 2026-12-21: observed data (who did what before what, which side's scans got a quest) is evidence for ordering and display, never a rule that hides content; a hard gate needs a verified requirement.
- 2026-12-21: hand-made fixtures repeat the author's assumptions (every fixture quest had objectives); following the guide through the shipped data found that a quest the source states no objectives for (a quarter of them: talk-to quests) was dropped from the guide's log, so it got no turn-in step and held no chain. Run the real data end to end before calling a generator done.
- 2026-12-21: time a rebuild at the synchronous entry the game calls (SetPick, an event), not a simulated step that also advances frames; the first figure (100 ms a step) mixed in the simulation's own work, the entry measured 34 ms.
- 2026-12-21: with 40 flight masters a way had 1560 flight options; sorting them all on every call was the cost (4.4 ms), while only two or three are ever costed: a repeated scan for the least is enough (0.35 ms).
- 2026-12-21: a rebuild that grows from 10 to 34 ms is a stutter to the player even if the order is better; work that runs on game events and can grow with the data goes in beats from the start, with the result applied in one piece at the end (compute apart from publication), not left synchronous because callers read at once.
