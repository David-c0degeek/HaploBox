# Lessons (Questing plan run notes)

Append as they happen. Durable ones move to the roadmap's Program lessons at the gate.

- L1 (2026-12-09, subject 00): Play each owner answer back in one line before building on it. One owner answer (training: "just professions and recipes") came from a misread question and was corrected mid-turn when it was played back; a scope question that names what an option drops ("no class spells") gets a truer answer.
- L2 (2026-12-10, close-out sweeps): A guard helper takes a missing value too. `AnchorSafe` indexed its frame first, so it raised an error for a game window not loaded yet (the spells window), the very case a guard exists for. Every safety check starts with the type of what it is given.
- L3 (2026-12-15, subject 09 hindsight): An overlay on a game frame keeps clear of the game's controls by where it is anchored, not by its frame level: the quest log's search row drew over the Guide page even at a level far above the list. Rows of fixed-width controls are summed against the frame's nominal width from the UI source before the owner sees them; the test stubs render nothing, so overlap and overflow only show in game.
