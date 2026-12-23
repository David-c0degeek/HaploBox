# 01 - Tools That Give A Reading

## Goal
Small tools that answer "did HaploBox mark a game value" and "what runs while nothing happens", so open checks no longer depend on days of play. Report §5, T1, T2, T5, T6, T8. The pattern list (T4) is built in 02, from what 02 shows.

## Integration analysis
- **Existing:** Errors.lua catches blocked actions and keeps them; tests/blizzard pins every touch point statically; `/hb cpu` (Core.lua) is a temporary probe that Roundoff 10.3 removes; tests/stubs.lua records tickers in W.tickers and runs no per-frame scripts; tests/run.py takes no arguments.
- **Preserve:** the touch-point contract check; a fresh Lua state per test; the rule that shipped files never read HB.Test.
- **Reuse:** the slash-word registry and HB.print for the command; HB.Call for every client read; the stubs' ticker record for the census; tests/run.py's file list from the .toc.
- **Integration point:** the reading is a slash word in Errors.lua (it is error tooling and registers nothing until typed). The idle check is a test file beside test_cold_load.lua. The name filter is an argument of tests/run.py.
- **New touch points:** issecurevariable and the frame enumeration need contracts and pins.
- **Risk:** the reading itself must not mark anything: it only asks.

## Boxes
- [ ] **01.1** (agent) A reading command: lists the game values HaploBox wrote last, by asking the client which named values are no longer secure. Starts from a short list (the bank panel's type, the bag opener, the nameplate driver's cached settings, the panel manager's state) that 02 extends. Test: with a stub that marks one value, the command names it and nothing else.
- [ ] **01.2** (product-owner) Type the command after login and after a bank visit; send the lines. Gives the baseline for 02 and a reading for Roundoff 01.5. Before it: I check which checkout the game loads and at which commit.
- [ ] **01.3** (agent) An idle test: after a simulated login with every part on, list every frame that still has a per-frame script and every ticker faster than a floor; each must be on a list with its reason. The stub learns to keep per-frame scripts for this.
- [ ] **01.4** (agent) An instruction count for one idle frame through Lua's debug hook, with a ceiling taken from today's number. Serves Roundoff 01.11 and outlives `/hb cpu`.
- [ ] **01.5** (agent) The names of our temporary probes as a list that fails the suite at the gate while any is present (serves Roundoff 10.3); every media path named in code exists.
- [ ] **01.6** (agent) `python tests/run.py <name>` runs the files whose name contains it; lint and the full run stay the default.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
