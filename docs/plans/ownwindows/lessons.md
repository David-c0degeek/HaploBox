# Lessons (Own windows plan)

Per-plan run notes, added as they happen. Durable lessons move to the Program lessons in docs/roadmap.md at the §7 gate, each ending with its origin commit.

| # | Date | Lesson | Source |
|---|---|---|---|
| L1 | 2026-12-12 | A skin plan and a replacement plan over the same windows need an explicit rule for when each skin goes; shared window shells (one frame serving several tabs) cannot retire with their first replaced tab | Codex review of the plan draft (§6.29) |
| L2 | 2026-12-12 | Keeping a game panel from showing is judged by the panel slot, not by the frame: Hide and parking leave the slot taken (the next key press closes an unseen window), and HideUIPanel does nothing in combat. A probe for this reports GetUIPanel after each opening, and a replacement for an interaction window must also end the interaction, or the vendor session stays open behind it | Owner's probe runs, 01.2 |
| L3 | 2026-12-12 | Before building a window, compare how the popular suites solve it (skin the game's window or replace it, and how a replacement handles combat), and give the owner that comparison with its cost first. Asked after the spellbook was built, the answer (ElvUI and EllesmereUI skin; GW2 UI replaces with about what we built) confirmed the choice, but would have been cheaper before | Owner's question after 03.5 |
| L4 | 2026-12-13 | A state driver's hide is not immediate: the client resolves drivers on its next update, not on the event, so lockdown and an insecure repaint can come first. Secure buttons that must not act in combat need a restricted click guard (a wrapped OnClick that returns false while PlayerInCombat()) as well as the state driver; and when one window holds pages with different combat needs, an overlay of secure buttons keeps the window itself free instead of freezing all of it | Codex design review and review round 1 of 05.4 |
