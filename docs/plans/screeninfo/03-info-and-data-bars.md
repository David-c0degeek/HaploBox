# 03 - Info Bar And Data Bars

## Goal
An info bar under the minimap (bag slots, gold, durability, fps, latency, coordinates) and XP and reputation bars, each item and bar its own switch.

## Integration analysis
- Existing: `HB.BagSpace()` and the money text (Core.lua:657-680), team stats fields (Core.lua:645), Bags' MERCHANT and money events (Bags.lua:905); coordinates from `C_Map.GetPlayerMapPosition` as Nodes.lua:113-116 reads them.
- Preserve: the team stats messages and the bag window's money line.
- Reuse: BagSpace and the money text unchanged; one coordinate helper shared with 07 (no second copy).
- Integration point: the info bar is a part of the minimap module under the minimap; the XP and reputation bars are their own module (placed anywhere) with the game's status bar containers parked (Edit Mode systems, StatusTrackingBar.xml:41, :49).
- References: EllesmereUIDataBars blocks (ideas only); research §4-5.

## Boxes
- [x] **03.1** (agent) Info bar: bag slots free, gold, durability, fps and latency in a row under the map (coordinates already sit on the map, 01.2); tooltips and clicks (bags, character) like EllesmereUI's; reuses `HB.BagSpace` and `HB.FormatMoney`; each item its own switch; tests.
- [x] **03.2** (agent) XP and reputation bars (rested, watched faction), placed in unlock mode, hidden at the level cap or with no watched faction; tests.
- [x] **03.3** (product-owner) In game: the info bar values match the game's; the XP and reputation bars fill as the game's do.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (touched-files scope, caller searches repo-wide): Minimap.lua's info row, DataBars.lua, ActionBars' placeBar, Core's HB.Commas and HB.FormatMoney coins. HB.DataBarsTop and "DataBarsPlaced" have one sender and one receiver; HB.Commas is shared by Core, DataBars and the money text; FormatMoney's new argument has its caller. No finding to fix.
- [x] Captain Hindsight review recorded (below)
- [x] Verdict is `CLOSE`

**Keep:** the row packed from measured widths with room reserved for live values; the money coins a choice (all by default); data bars as their own part with the game's containers parked; the action bars stacked on them through a callback, not a hard dependency (ActionBars works without the part).
**Fix before closing:** none. Verification: python tests/run.py 1223/1223, lint 0 at a31cd2f; owner check 03.3 done.
**Record:** CH-MISS-1 and two lessons (reserve live values' width; ask what "hide" and "compact" cover) in lessons.md; D019 in the log.
**Risk:** the test font model (6 px a character) approximates the shipped font; a different font can change where the row wraps.
**Verdict:** CLOSE

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-07, 1, 03.1: the row is part of the minimap module (Minimap.lua INFO table, switches mmInfoBags/Gold/Durability/Fps/Latency, default on): a 20 px row inside the frame under the map, the frame that much taller (so the buffs and the edges follow), the shown items sharing the map's width; bags, gold and durability repaint on BAG_UPDATE_DELAYED, PLAYER_MONEY, UPDATE_INVENTORY_DURABILITY and PLAYER_ENTERING_WORLD, frame rate and latency on the existing half-second tick; clicks look up ToggleAllBags / ToggleCharacter at the click. Stubs gained GetFramerate, GetNetStats, GetInventoryItemDurability. Verified 1202/1202, lint 0; mutations (money event, tick refresh, row height) caught. Reuse: HB.BagSpace, HB.FormatMoney, the minimap's tick and frame.
- 2026-12-07, 2, 03.1 (Codex #541): each item's cell is as wide as its drawn text (+8 px), the cells packed into centred 18 px lines across the map's width, as many lines as needed; the frame grows or shrinks (out of combat) when a new value needs another number of lines. Test with a font-width model (6 px a character, 14 an icon): every text fits its cell and every cell its line at the default and the smallest map, more lines on the smallest, the frame follows after a wider value arrives. Mutations caught: line wrap, re-size on a wider value. 1203/1203, lint 0.
- 2026-12-07, 3, 03.1 (Codex #542; owner): packing is computed apart from placing; a value needing another number of lines leaves the cells where they are (texts cut short inside them) until the frame resizes out of combat; one line at the default 270 (owner: one row by default, more only on a smaller map). Tests: wrap in combat and after PLAYER_REGEN_ENABLED at 640x480, the saved corner kept. Mutation caught: placing in combat. 1207/1207, lint 0.
- 2026-12-07, 4, 03.2: DataBars.lua (part "databars", default off; dbXP, dbRep, dbText), two Kit.Bar bars with posKeys xpBarPos/repBarPos (layout keys), unlock elements "xpbar"/"repbar" with a preview that shows a hidden bar; XP from UnitXP/UnitXPMax/GetXPExhaustion, hidden by GameRulesUtil.IsPlayerAtEffectiveMaxLevel (else GetMaxPlayerLevel) or IsXPUserDisabled; reputation from C_Reputation.GetWatchedFactionData, colour FACTION_BAR_COLORS; the game's MainStatusTrackingBarContainer and SecondaryStatusTrackingBarContainer parked. HB.Commas moved out of Core's money text for reuse. Tests tests/test_data_bars.lua (6). 1216/1216, lint 0.
- 2026-12-07, 5, 03.2 (owner's game check): bars look good; default place centred at the very bottom (y 0, HaploBox's action bars default from y 160 above), the reputation bar off by default and on top of the XP bar while that shows at its default place, at the bottom otherwise; the minimap default 250 (owner: 270 too big). Test added. 1217/1217, lint 0.
- 2026-12-07, 6, 03.1-03.2 (owner, D019): HB.DataBarsTop() + "DataBarsPlaced" callback; ActionBars placeBar() puts the main bar's default right above it (others +40 each as before; 160 without the part); every game action bar parked while abHideBlizzard (main/override still tied to abMain); macro names (C_ActionBar.UsesActionText/GetActionText) on HaploBox buttons; info row compact (gold only from 1g, "fps"/"ms" unspaced), reserved width for fps/latency ("999fps", "999ms"), the spare width shared between cells. Tests: data bars + action bars stacking, all game bars parked, macro names, no jump on a third digit. 1222/1222, lint 0.
- 2026-12-07, 7, 03.1 (owner: "I'd rather have the choice, default should show all"): setting mmInfoCoins ("gold, silver, copper" default, "gold and silver", "gold"); HB.FormatMoney gained coins (keep that many, from the largest there is); item icons 12 px, cell pad 2, so all three coins fit one line at 250 (font model: 6 px a character, 3 a space, icons their size). 03.3 DONE (owner "fantastic, all works" before this change). 1223/1223, lint 0.
- 2026-12-07: Hindsight checkpoint: sweep clean, review recorded, verdict CLOSE; subject DONE.
