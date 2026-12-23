# Styling list

Every HaploBox frame and what is uneven in it, read from the code on 2026-12-23, not from the screen. Sizes are in UI units. "Uneven" means different from the other HaploBox frames; some differences may be wanted.

**Marked on 2026-12-23:** the owner accepted all nine proposals of part A, and B10 (the action buttons are restyled). Part B follows part A: a frame changes only where an accepted part A rule applies; anything beyond is asked per frame when it is reached. The work is in the Finish plan (docs/plans/Finish-Plan.md, subjects 06 to 08 and 11).

**How to use it:** write **yes**, **no** or a remark in the Mark column. Add screenshots of what you like. Part A changes many frames at once, so start there.

## A. Differences that run through many frames

| # | What differs | Where | Proposal | Mark |
|---|---|---|---|---|
| A1 | Window titles come in four looks: accent colour at normal size, accent large, accent small, yellow outlined | Normal: most windows. Large: settings, unlock bar. Small: meters, team buffs and debuffs. Yellow outlined: quest tracker, spellbook pages | Accent colour everywhere: large for settings and the unlock bar, normal for windows, small for the slim title bars. Yellow stays for quest names only | yes (owner, 2026-12-23) |
| A2 | Text is outlined in some frames and plain in others | Outlined: guide window, quest tracker, quest log page, flight timer, training page. Plain: bags, bank, errors, item search, cheapest, enemy players, meters, team frame, settings | Outline only where text sits on the game world, the map or a bar; plain on a dark background | yes (owner, 2026-12-23) |
| A3 | Yellow, grey, green and light blue text colours are written out again in five files; the shared style has its own gold and dim grey, a little different | Quest tracker, quest log page, guide window, training page, spellbook pages, arrows | One shared set of text colours | yes (owner, 2026-12-23) |
| A4 | The space between a window's edge and its content is 6, 8, 10, 12, 14 or 16 | 6: quest tracker. 8: most windows. 10: bars, keys and macros; quick settings. 12: question, unlock bar, spellbook pages. 14: errors, copy chat. 16: settings | 8 for windows, 16 for settings | yes (owner, 2026-12-23) |
| A5 | Close buttons are 16, 18, 20 or 24 | 16: quest tracker. 18: quick settings. 20: windows. 24: settings | 20 for windows, 16 on slim title bars | yes (owner, 2026-12-23) |
| A6 | Buttons are 14 to 24 high, most of them 20 or 22 | 14: Skip and the meters' Clear. 18: "KOS +". 20: bags, enemy players, click-casting. 21: release and rezz. 22: errors, questions, settings. 23: spell macros | 22 in windows, 16 on slim title bars and rows | yes (owner, 2026-12-23) |
| A7 | Four backgrounds: near-black, solid, row grey, and see-through without an edge | Near-black: windows, team frame, meters. Solid: settings, quest log page. Row grey: unit frames, cast bars, minimap. See-through: team buffs and debuffs | Keep near-black, solid and row grey; give team buffs and debuffs the near-black with an edge | yes (owner, 2026-12-23) |
| A8 | The line round an icon is black, light grey or a darker grey | Black: buffs and debuffs, unit frame auras. Light grey: bag slots, item buttons. Darker grey: icons in the team frame and team buffs. The decurse squares have their own grey | One edge colour for icons; quality and class colours stay on top of it | yes (owner, 2026-12-23) |
| A9 | Windows open on different layers, so one can cover another | Lowest: gatherer map, interact glow. Low: minimap, experience bars, enemy players (it stays on screen, so the game's windows cover it; on purpose). Middle: quest tracker, compass, arrows, flight timer, bag bar. High: most windows, error counter, world map button. Dialog: settings, quick settings, errors, copy chat, click-casting, addon button panel. Top: questions, menus and unlock mode, above settings on purpose | Errors and copy chat on the same layer as the other windows; the rest stays | yes (owner, 2026-12-23) |

## B. Frame by frame

"Even" means nothing stands out beyond part A.

| # | Frame | What stands out | Mark |
|---|---|---|---|
| B1 | Team frame | Names at normal size, everything else small. Its footer has a gold line and gold "TEAM", the only gold line in HaploBox | kept (look lead, 2026-12-23): the gold line is the team frame's own mark |
| B2 | Team frame, status boxes | Label size fixed at 9, experience text at 8; both stay that size when a row grows | kept (look lead, 2026-12-23): fixed sizes |
| B3 | Raid tiles | Pet tiles: name and percent fixed at 9, outlined (on a bar). Raid member tiles take their text from the tile's size, outlined on taller tiles | kept (look lead, 2026-12-23): existing sizing |
| B4 | Decurse bar | Plain squares with their own grey edge (A8) | A8 built (Finish 07.4): black neutral edge |
| B5 | Team buffs, Team debuffs | See-through, no edge (A7); small title (A1); time text at 8 | A7 and A1 built (Finish 07.4); the time text stays at 8 (look lead, 2026-12-23) |
| B6 | Player, pet, target, target's target, focus | The player and target names are normal size, the others small. A soft shadow round the frames, which no other HaploBox frame has | kept (look lead, 2026-12-23): the shadow is a setting of the unit frames |
| B7 | Combo points and druid mana | Same shadow as the unit frames | kept (look lead, 2026-12-23): as B6 |
| B8 | Cast bars | Even | unchanged: even |
| B9 | Your buffs and debuffs | Black icon edge (A8) | unchanged: black already (A8) |
| B10 | Action bars, stance, pet, vehicle | The game's own button art; only the numbers and key texts are HaploBox's. The most visible difference from the flat frames around them | yes (owner, 2026-12-23) |
| B11 | Experience and reputation bars | Even; the glow at the bar's end is the game's | unchanged: even |
| B12 | Minimap | Clock 14, zone and coordinates 12, row under the map 11. The gatherer map on a follower is a variant of its own: see-through, large, in the middle of the screen, without HaploBox's frame, clock and row | kept (2026-12-23): beyond part A |
| B13 | Addon button bag | Its icon is dimmed; its panel has no title | kept (2026-12-23): beyond part A |
| B14 | Bag bar | Even | A8 built (Finish 07.4): its icons' edge |
| B15 | Bags and bank | "Sort" is in the title row in the bags and in the footer in the bank. The bags' title row holds up to four controls beside the title; the bank's has "Blizzard bank" | A6 and A8 built (Finish 07.4): buttons 22, centred in the footer; icon edges black. Sort's place kept: beyond part A |
| B16 | Item search | Even; no title row for its columns | unchanged: even |
| B17 | Cheapest items | Rows 34 high, as in enemy players; item search rows are 22 | kept (2026-12-23): beyond part A |
| B18 | Bars, keys and macros | Three rows of controls above the list; edge space 10 (A4) | A4 built (Finish 07.4) |
| B19 | Errors | Edge space 14 (A4), higher layer (A9) | A4 and A9 built (Finish 07.4) |
| B20 | Error counter | A bare button on the screen | A6 built (Finish 07.4): 22 high; still a bare button, kept |
| B21 | Copy chat | Edge space 14; normal-size text, the errors window uses small | A4 and A9 built (Finish 07.4); its text size kept |
| B22 | Chat windows | HaploBox background and input box; tabs keep the game's shape | kept (2026-12-23): beyond part A |
| B23 | Enemy players, small window | Rows 18 high; no tabs; edge as the big one | kept (2026-12-23): beyond part A |
| B24 | Enemy players, big window | Rows 34 high | kept (2026-12-23): beyond part A |
| B25 | Quest tracker | Title "Quests" in yellow (A1), edge space 6 (A4), small close button (A5). The guide's lines use the same yellow as quest names | A1, A4, A5 built (Finish 07.4); the guide's lines keep the quest names' gold: content, not titles |
| B26 | Guide window | Outlined text (A2); two small "<" and ">" buttons under the title instead of in it | A2 built (Finish 07.4); the step buttons' place kept: beyond part A |
| B27 | Guide page in the quest log | Three button widths in one row; outlined text (A2) | A2 and A6 built (Finish 07.4); the three widths kept: beyond part A |
| B28 | Guide arrow and next-node arrow | Even with each other: no background, distance 12, name 10 in grey | A3 built (Finish 07.4): its grey and colours from the style |
| B29 | Gathering compass | Its half see-through black is drawn on top of the near-black background, so it looks solid. The see-through look was probably meant | asked of the owner; answered "both options" on 2026-12-23 and confirmed on 2026-12-24 (Finish D011): a setting between see-through and solid, the default as it draws today; built 2026-12-24 ("See-through compass bar") |
| B30 | Flight timer | Text 13, larger than any other bar | kept (2026-12-23): beyond part A |
| B31 | Meters | Title bar 16 high with a coloured strip; the windows from part A have no strip | A6 built (Finish 07.4): Clear 16; the strip kept |
| B32 | Settings | Large title, 16 edge space, strips at the side and bottom. The only window built this way, which fits its size | kept: settings are the named exception of A4 and A6 |
| B33 | Quick settings | A line in the leader's colour on top; close button 18 | A4 and A5 built (Finish 07.4); the top line kept |
| B34 | Unlock bar, frame outlines | Accent-coloured edge, on purpose: it shows unlock mode is on | kept: on purpose |
| B35 | Question window | Accent-coloured edge and the lighter footer grey; the menus have the accent edge on near-black | A4 built (Finish 07.4); its edge and fill kept |
| B36 | Click-casting panel | "Done" where the other windows have a close button | A6 built (Finish 07.4); "Done" kept: a tool panel |
| B37 | Spellbook pages (training, spell macros) | Yellow outlined title at 14 (A1) | A1, A2, A4 built (Finish 07.4) |
| B38 | Trade panel | No title; its conjure buttons are the secure kind with a plain label, "Give" is a HaploBox button, so the two do not match | built 2026-12-23 (owner's yes, Finish D010): the conjure buttons are the shared button with the secure template, their casting unchanged; the panel is 200 wide so "Conjure water" fits |
| B39 | Release and Rezz team, Lead, "KOS +" | Bare buttons on the screen: 21, 22 and 18 high (A6) | A6 built (Finish 07.4): all 22 |
| B40 | World map coordinates, quest log marks, tooltips | Even | unchanged: even |
| B41 | World map button and its menu | A HaploBox button, 26 square, under the game's round map buttons; the menu is the shared one | kept: a named exception of A6 (an icon button) |
| B42 | Quest, town and gathering pins on the minimap and world map | Quest and town pins have size settings. Gathering pins are fixed on the minimap: 12 for markers, 9 for remembered places | kept (2026-12-23): beyond part A |
| B43 | Interact glow, its name and icon | An effect in the game world, with its own settings; name 13, icon 22 | kept (2026-12-23): beyond part A |
| B44 | HaploBox Desk's windows (outside the game) | Windows' own dark look; not part of this pass unless you want it | outside the game: not part of this pass |

## D. The accepted marks, mapped (2026-12-23)

Each accepted row as one shared rule, where the rule lives, the frames it changes, and what is left as it is on purpose. Read from the code on 2026-12-23; a frame's line number is checked again when the frame is built. Nothing here is built yet: the boxes that build it are Finish 07.3 to 07.6, and 06 for B10.

| Row | The shared rule | Where it lives | Frames that change | Left as it is, and why |
|---|---|---|---|---|
| A1 | A title is made by `S.Title(parent, size)`: accent colour; "Large" for settings and the unlock bar, no size for windows, "Small" for slim title bars | Style.lua (exists; 12 callers) | Quest tracker ("Quests", today yellow and outlined through `S.Text`): Small. Spellbook pages (training, spell macros; today yellow and outlined at 14, SpellbookPages.lua:14): the window size | Quest names stay yellow: they are content, not titles |
| A2 | `S.Text` outlines every text it makes. The rule: outlined only on the game world, the map, a bar or an icon; on a HaploBox background the text is plain | Style.lua: `S.Text` gets a way to make plain text; the callers choose by where the text sits | Quest tracker's lines (QuestTracker.lua:102), the guide window's step counter between its two buttons (GuideWindow.lua:345), the body lines of the guide window and of the quest log's guide page (both made by `UI.TextLines`, Widgets.lua), the training page's rows, total and hint (TrainingTab.lua:35, 39, 107, 115). The two titles made by `S.Text` today (QuestTracker.lua:210, SpellbookPages.lua:103) lose their outline under A1, not here | The guide window's item stack number (GuideWindow.lua:180, on an icon); the team mark on the game's own quest log row (QuestLog.lua:90, not our page); flight timer, experience bars, raid tile name and percent, team frame bar texts (on a bar); minimap texts, compass, arrows, interact glow name, world map coordinates (on the map or the world); stacks on icons |
| A3 | One set of text colours as tokens in `S.COLORS`. **Decided (look lead, 2026-12-23):** ordinary yellow text is the style's `gold` (1, 0.82, 0.30) and ordinary grey text its `textDim` (0.63, 0.65, 0.69); the green (0.3, 0.9, 0.3), light blue (0.5, 0.8, 1), orange (1, 0.6, 0.2) and red (1, 0.3, 0.25) the files share become tokens | Style.lua | The local tables go: QuestTracker.lua:68, QuestLog.lua:179, GuideWindow.lua:22, TrainingTab.lua:7, SpellbookPages.lua:14, Widgets.lua:698 (arrows). Their yellow (1, 0.82, 0) and grey (0.6, 0.6, 0.6) take the two decided values: the two small visible changes of this row | Colour codes in chat lines (they are chat, not frames); bar fill colours (Flights.lua:115-116); status, class, quality and warning colours and every other colour that carries a meaning |
| A4 | Edge space is one number for windows, 8, and 16 for settings | Style.lua (a named number); `U.Window` already places title and close button by it | Quest tracker (6, QuestTracker.lua:66), bars, keys and macros (10, Loadout.lua:616), quick settings (10), question window and unlock bar (12), spellbook pages (12, SpellbookPages.lua:11: the space inside our own bordered page), errors and copy chat (14) | Settings (16). The spellbook pages' gap under the game's category tabs (TOP_GAP, SpellbookPages.lua:13, 64) and their place on the game's page: the game's geometry, not our edge space. Map button panel (4): an icon grid, not a window |
| A5 | A close button is 20, or 16 on a slim title bar; `UI.CloseButton` takes "slim" or nothing instead of a free size. Where a button is drawn smaller than today, the area that takes the click is not made smaller | Widgets.lua | Settings (24, Options.lua:1172) and quick settings (18, Options.lua:1327): 20 | Quest tracker (16, slim); every `U.Window` (20) |
| A6 | A button is 22 high in a window, 16 on a slim title bar or in a row; two named heights in Widgets.lua, and the callers use them. Where a button is drawn lower than today (24 or 23 to 22), the area that takes the click is not made smaller | Widgets.lua | 20 to 22: bags and bank (7 buttons), click-casting (6), enemy players' guild sync, error counter, settings' +, - and Test, quest log page's Off and Window. 21 to 22: release and rezz. 23 to 22: spell macros (3). 18 to 22: "KOS +". 24 to 22: Reload UI, Open HaploBox settings. 14 to 16: Skip (quest tracker, quest log page), the meters' Clear | Settings' side list (28: a list of pages, not buttons); the world map button (26 square, an icon); the guide window's two step buttons (square); a dropdown (a control of its own, 20); buttons that carry a game template keep its behaviour and take the height only |
| A7 | Three backgrounds: near-black `bg` with an edge (`S.Border`), solid `bgSolid`, row grey `rowBg` | Style.lua (exists) | Team buffs and team debuffs (Auras.lua:254-262: a see-through footer grey, no edge): `S.Border` near-black with an edge; their title strip stays | The other frames already use one of the three |
| A8 | An icon's neutral edge is one colour. **Decided (look lead, 2026-12-23):** black, the frame edge `border`, as on your buffs and the unit frame auras (UnitKit.lua:259); quality, class and dispel colours are drawn over it | Style.lua token (exists); the icon makers give the edge by `S.Border(face, fill, "border")` and reset to it by `UI.Edge(face, "border")` | Bag and bank slots and item buttons (today the grey `unknown`: where the edge is made, Bags.lua:299, and where it is reset after a quality colour, Bags.lua:208), icons in the team frame and team buffs (darker grey), decurse squares (their own grey) | Each maker's fill (a slot's `footer` fill stays; only the edge changes); a slot's quality edge and an offline slot's edge (Bags.lua:206-208); the decurse button's class-colour outer edge (Dispels.lua:301) |
| A9 | A window opens on the layer `U.Window` gives it (HIGH) | Unlock.lua (exists) | Errors (Errors.lua:288) and copy chat (Chat.lua:373) drop their own DIALOG layer | Settings, quick settings, click-casting and the addon button panel stay on DIALOG; questions, menus and unlock mode above them, on purpose |
| B10 | The action, stance, pet and vehicle buttons get HaploBox's look | Finish subject 06 | Action bars | - |

Both look choices of this table are decided by the look lead (2026-12-23): the yellow and grey of the one set (A3) and the black icon edge (A8).

## C. Only the screen can tell

- Whether text is cut off or crowded in a small follower window.
- Whether an edge looks thicker on one side.
- The skinned game windows: they are checked in 06.1.
