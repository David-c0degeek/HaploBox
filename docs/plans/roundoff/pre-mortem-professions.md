# Pre-mortem: profession guides

Written 2026-12-23, before the code. Verdict: proceed with guardrails.

| ID | Severity | Failure | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|
| PM-1 | High | The path sends the toon to make something absurdly costly or impossible, because the tables have no reagents | Reagents shown when the game gives them; Skip takes the next best; gated recipes never sent for; called an estimate | 04.3, 04.6 | Pending (04.6) |
| PM-2 | High | Profession steps leak into the team guide | No team queue and no leader's step with a profession picked; the followers are sent "none" | 04.5 | Prevented, tested |
| PM-3 | Medium | A reader of the steps fails on one without quests | Tests drive the window, tracker, Guide page and arrow with the new kinds | 04.3 | Prevented, tested |
| PM-4 | Medium | The waypoint code treats the step as a quest | The game's waypoint is used for these steps | 04.3 | Prevented, tested |
| PM-5 | Medium | An unreadable skill gives a path from 0 | No steps when a profession cannot be read | 04.4 | Prevented, tested |
| PM-6 | Low | The tables cost load time on five clients | Compact rows: 36 KB for 2195 recipes | 04.2 | Accepted |
