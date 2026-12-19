# Review queue

Commits made while the pair reviewer did not answer (Codex silent from 2026-12-19 00:39 UTC, no limit shown). Each waits for one review; findings get fixed in new commits. Remove this file once every entry is reviewed.

| Commit | Change | Files | Checks | Open questions |
|---|---|---|---|---|
| 87b9454 | 02.5: the owner's buff list (teamWatchList: names, spell IDs, "<N"), per-member switches (account key teamWatchOff, settings block), teamRequiredBuffs retired with the row text | Auras.lua, BuffFamilies.lua, Party.lua, README.md, docs/compliance.md, tests/test_auras.lua, tests/test_mini.lua, 02 log | tests/run.py EXIT 0, 2085/2085, lint 0 | The PLAN (pair message claude:39) and REVIEW_REQUEST (claude:40) went unanswered; review both as one |
| 8b997e0 | 02.7 click to cast (secure buttons per castable icon, under a state handler on UIParent, placed out of combat; combat state driver clears; roster change and hidden window clear) and 02.8 (any blessing, already covered) | Auras.lua, README.md, docs/compliance.md, tests/test_auras.lua, 02 log, pre-mortem resolutions | tests/run.py EXIT 0, 2089/2089, lint 0; mutations: snippet, roster clear, self-only, combat guard all caught | Real-client protection rules are only modelled by the stub (parents up); 02.9 checks for blocked actions in game |
