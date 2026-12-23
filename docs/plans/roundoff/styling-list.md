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
| B1 | Team frame | Names at normal size, everything else small. Its footer has a gold line and gold "TEAM", the only gold line in HaploBox | |
| B2 | Team frame, status boxes | Label size fixed at 9, experience text at 8; both stay that size when a row grows | |
| B3 | Raid tiles | Name and percent at 9, outlined; the team rows are plain | |
| B4 | Decurse bar | Plain squares with their own grey edge (A8) | |
| B5 | Team buffs, Team debuffs | See-through, no edge (A7); small title (A1); time text at 8 | |
| B6 | Player, pet, target, target's target, focus | The player and target names are normal size, the others small. A soft shadow round the frames, which no other HaploBox frame has | |
| B7 | Combo points and druid mana | Same shadow as the unit frames | |
| B8 | Cast bars | Even | |
| B9 | Your buffs and debuffs | Black icon edge (A8) | |
| B10 | Action bars, stance, pet, vehicle | The game's own button art; only the numbers and key texts are HaploBox's. The most visible difference from the flat frames around them | yes (owner, 2026-12-23) |
| B11 | Experience and reputation bars | Even; the glow at the bar's end is the game's | |
| B12 | Minimap | Clock 14, zone and coordinates 12, row under the map 11. The gatherer map on a follower is a variant of its own: see-through, large, in the middle of the screen, without HaploBox's frame, clock and row | |
| B13 | Addon button bag | Its icon is dimmed; its panel has no title | |
| B14 | Bag bar | Even | |
| B15 | Bags and bank | "Sort" is in the title row in the bags and in the footer in the bank. The bags' title row holds up to four controls beside the title; the bank's has "Blizzard bank" | |
| B16 | Item search | Even; no title row for its columns | |
| B17 | Cheapest items | Rows 34 high, as in enemy players; item search rows are 22 | |
| B18 | Bars, keys and macros | Three rows of controls above the list; edge space 10 (A4) | |
| B19 | Errors | Edge space 14 (A4), higher layer (A9) | |
| B20 | Error counter | A bare button on the screen | |
| B21 | Copy chat | Edge space 14; normal-size text, the errors window uses small | |
| B22 | Chat windows | HaploBox background and input box; tabs keep the game's shape | |
| B23 | Enemy players, small window | Rows 18 high; no tabs; edge as the big one | |
| B24 | Enemy players, big window | Rows 34 high | |
| B25 | Quest tracker | Title "Quests" in yellow (A1), edge space 6 (A4), small close button (A5). The guide's lines use the same yellow as quest names | |
| B26 | Guide window | Outlined text (A2); two small "<" and ">" buttons under the title instead of in it | |
| B27 | Guide page in the quest log | Three button widths in one row; outlined text (A2) | |
| B28 | Guide arrow and next-node arrow | Even with each other: no background, distance 12, name 10 in grey | |
| B29 | Gathering compass | Its half see-through black is drawn on top of the near-black background, so it looks solid. The see-through look was probably meant | |
| B30 | Flight timer | Text 13, larger than any other bar | |
| B31 | Meters | Title bar 16 high with a coloured strip; the windows from part A have no strip | |
| B32 | Settings | Large title, 16 edge space, strips at the side and bottom. The only window built this way, which fits its size | |
| B33 | Quick settings | A line in the leader's colour on top; close button 18 | |
| B34 | Unlock bar, frame outlines | Accent-coloured edge, on purpose: it shows unlock mode is on | |
| B35 | Question window | Accent-coloured edge and the lighter footer grey; the menus have the accent edge on near-black | |
| B36 | Click-casting panel | "Done" where the other windows have a close button | |
| B37 | Spellbook pages (training, spell macros) | Yellow outlined title at 14 (A1) | |
| B38 | Trade panel | No title; its conjure buttons are the secure kind with a plain label, "Give" is a HaploBox button, so the two do not match | |
| B39 | Release and Rezz team, Lead, "KOS +" | Bare buttons on the screen: 21, 22 and 18 high (A6) | |
| B40 | World map coordinates, quest log marks, tooltips | Even | |
| B41 | World map button and its menu | A HaploBox button, 26 square, under the game's round map buttons; the menu is the shared one | |
| B42 | Quest, town and gathering pins on the minimap and world map | Quest and town pins have size settings. Gathering pins are fixed on the minimap: 12 for markers, 9 for remembered places | |
| B43 | Interact glow, its name and icon | An effect in the game world, with its own settings; name 13, icon 22 | |
| B44 | HaploBox Desk's windows (outside the game) | Windows' own dark look; not part of this pass unless you want it | |

## C. Only the screen can tell

- Whether text is cut off or crowded in a small follower window.
- Whether an edge looks thicker on one side.
- The skinned game windows: they are checked in 06.1.
