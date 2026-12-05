# Pre-mortem records (Frames plan)

## Subject 01: one unit frame kit from the team frame (box 01.0, 2026-12-05)

Failed future: after the move, the team frame looks the same, but click-casting no longer binds some rows or the Mini Heal pet tiles (a click targets instead of casting), or a health text shows nothing in combat, and nobody notices until a dungeon, because the move changed how frames reach ClickCast and which file owns the painting.

Evidence read: Party.lua createRow 361-449, giveToClickCasters 353-359, updateHealth 526-568, updatePower 570-579, updateRange 623-637, createHeader 1096-1138, createPetTile 1163-1185; ClickCast.lua frames() 109-118 and its RowHooks.create/petCreate hooks 582-594; tests/test_clickcast.lua, tests/test_cold_load.lua.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | Click-casting misses frames: a header row, a direct row or a pet tile keeps a plain target click while bindings exist. | ClickCast reads frames from AllPartyRows plus AllPetTiles and binds new ones from RowHooks.create/petCreate; moving it to the kit's button list changes which frames it sees and when. | [evidence: ClickCast.lua:109-118, 582-594] [inference] | Before merge only if a test binds every kind of frame | Test first (01.1): with a binding, every header row, direct row and pet tile carries the click keys, before and after the move; a frame made by the kit outside the team frame also gets them (the new public way). | 01.1, 01.2 | Mitigated: tests/test_unit_kit.lua binds all five header rows, all five pet tiles, a direct row and a kit button made later; a mutation back to the old frame list without the kit hook fails them and test_healer's pet-tile test |
| PM-2 | Medium | A moved painter reads a value that was file-local in Party.lua and is now a nil global; health or power stays empty. | Lua turns a missing local into a global lookup and lint ignores globals. | [evidence: program lesson origin 9a1cc52] | Before merge: behaviour tests (the secret, deficit, offline and dead paths) | Kit tests for each painting path (plain, secret, deficit, offline, dead, no unit) plus the existing team frame tests unchanged. | 01.1, 01.2 | Mitigated: kit painter tests (plain, secret, deficit, offline, dead, no unit, range) and every team frame test pass unchanged |
| PM-3 | Medium | A part that is off still reacts to new kit frames. | A new hook list on the kit is filled outside OnEnable, or the cold-load test does not count it. | [inference] | Before merge: tests/test_cold_load.lua, once it counts the kit's hook list | The kit's hook list is filled only in OnEnable; the cold-load test counts its entries by defining file like the row hooks. | 01.2 | Prevented: ClickCast fills HB.Kit.Created only in OnEnable; tests/test_cold_load.lua counts the list by defining file and its positive check sees ClickCast's entry |

Verdict: PROCEED WITH GUARDRAILS.
