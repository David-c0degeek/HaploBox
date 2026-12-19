# Cleanup audit, 2026-12-09 (screen info work)

Whole-repo teardown review of the HaploBox addon after the screen info work (minimap, button bag, data bars, chat, vendor, interface, world map, gatherer map, buffs, flight bar, bag bar, loot prompts, layout corners). Report only; nothing in the code was changed. Previous whole-repo audit: docs/reviews/cleanup-audit-2026-12-07.md. Its F1 to F5 are closed (F4: Profiles.lua:228-234 now only notifies `ProfileChanged`; F5: CastProbe.lua and its TOC line are gone) and none has come back.

## 1. Executive summary

Examined: every shipped Lua file in HaploBox.toc (52), Bindings.xml, the TOC, README.md, docs/code-rules.md, tests/ (stubs, helpers, the test files' use of HB seams), tools/flight_data.py (header and purpose only). Read in full: Chat, Vendor, Interface, Gossip, WorldMap, Buffs, Minimap, MapButtons, DataBars and Flights, plus the changed parts of Loot.lua (loot prompts), Bags.lua (bag bar), Unlock.lua (Window, DragBy), Profiles.lua (layout corners), ProfileShare.lua (undo) and Auras.lua (overview windows). FlightData.lua is generated data: only its header and its users were checked.

Not examined: desk/ (`git log a596433..HEAD -- desk` is empty, so the 2026-12-05 audit still covers it), docs/plans/ (disposable), concept/, Media (the 2026-12-07 audit covered it; the new system-*.tga icons are named by Minimap.lua:67 and MapButtons.lua:25).

Tools: `python tests/run.py` (luacheck over the TOC files with 0 warnings, so no unused locals, globals or arguments; the HB.Test hook check; the bindings check; the behaviour tests) was not run again for this report, as asked; its last green run is the baseline. No Python linter runs on tools/flight_data.py, tests/run.py or docs/render_docs.py (the standard one is ruff); see the open questions.

Searches (whole repo, shipped code, tests, Bindings.xml, tools; string-built names included):
- All 277 `HB.*` definitions and the exports of HB.Unlock, HB.Kit, HB.Style, HB.UI, HB.Profiles and HB.Loadout against callers outside their own file. Every `HB.Test.*` seam has a test that uses it. `HB["..."]` appears only in tests (test_profiles.lua:236, 676-677).
- Bindings.xml names (MakeMeLeader, AcceptTeam, SetLeaderName, UnitIdent, TakeLead, Unlock.Toggle, ToggleView, SetMyRole, ToggleCheapest, ToggleGatherMap) all exist.
- Every helper named in docs/code-rules.md exists.
- No TODO, FIXME, XXX or HACK in shipped code. No compatibility code except M6. "Older" in Core.lua:253 and Flights.lua:28-50 is a client API fallback, which the rules allow.
- tests/stubs.lua: every stub global is used by shipped code, a test, or the stub's own client emulation.

Result: 8 high-confidence, 8 medium-confidence and 1 risky finding. Nothing is over-engineered enough to report. WorldMap.lua:93-107 drags the game's world map with its own cursor loop and not with `HB.Unlock.DragBy`, on purpose: the map is the game's frame, scaled and sometimes protected.

## 2. High-confidence safe cleanup

**H1. Two branches of one if run the same call** (dead branch).
- Where: Auras.lua:409-413, in the once-a-second ticker.
- Evidence: `if HB.db.teamBuffOverview or HB.db.teamDebuffOverview then HB.RefreshAuraOverviews() elseif overviews.buffs or overviews.debuffs then HB.RefreshAuraOverviews() end`: both branches make the same call.
- Confidence High, risk Low. Ruled out: no side effect differs between the branches.
- Action: one condition, `if A or B then HB.RefreshAuraOverviews() end`.
- Verify: `python tests/run.py` (test_auras.lua).
- Triage: fix now (one condition).

**H2. Loot part's title and help describe half of it** (stale UI text).
- Where: Loot.lua:14-15 (`title = "Free-for-all loot"`, help "Free-for-all loot while only the team is grouped, and faster auto loot.").
- Evidence: the part also closes the loot window when the bags are full (closeLootWhenFull) and answers the bind-on-pickup questions (lootConfirm, Loot.lua:254-288). Since 93abf38 the settings window lists the parts by title, so this title is the only way into these settings.
- Confidence High, risk Low (text only; the module id `loot` stays, so saved switches and `/hb options loot` keep working).
- Action: a title and help line that cover all four switches, for example "Loot".
- Verify: `python tests/run.py` (test_options_window.lua lists pages by title).
- Triage: fix now (title "Loot", help names all four switches).

(The README and code-rules drift findings H3 to H7 are in section 7; H8 is in section 5.)

## 3. Medium-confidence cleanup requiring verification

**M1. Exports with no caller outside their own file** (rule "Local by default", docs/code-rules.md:13-17).
- Where (internal helpers; each is called only in its own file, and by tests):
  - `HB.ReadAuras` Auras.lua:23; `HB.RefreshAuraOverviews` Auras.lua:351
  - `HB.StopClickBind` ClickBind.lua:255; `HB.ClearClickBindings` ClickCast.lua:421
  - `HB.RefreshDeathControls` Death.lua:52; `HB.DispelPlan` Dispels.lua:99
  - `HB.RosterHash` Lead.lua:42; `HB.MeterTitleClick` Meters.lua:251
  - `HB.SettingPages` Options.lua:122; `HB.RefreshPartyFrame` Party.lua:811; `HB.PendingTeamText` Team.lua:340
  - `HB.Loadout` (the whole table) Loadout.lua:891: 59 uses in tests/test_loadout.lua, none in another shipped file
  - `HB.Unlock.EditLayout` Unlock.lua:668; `HB.Unlock.ResetAll` Unlock.lua:727; `HB.UI.ShowNextQuestion` Widgets.lua:350
  - `HB.Profiles.MainWindowState` Profiles.lua:138 (36 test uses); `HB.Profiles.Wanted` :197; `HB.Profiles.CleanLayout` :496; `HB.Profiles.ScreenChanged` :534
  - `HB.Style.TEAL` Style.lua:26
- Evidence: a word search over all shipped files, Bindings.xml and tools finds no caller outside the defining file. The rule says a test alone is not a reason to export, and that a value only a test reads goes on `HB.Test`. The 2026-12-07 audit counted callers in the same file as shipped callers, so it did not see these.
- Ruled out: Bindings.xml (none of these names); `HB["..."]` string calls (tests only); slash words and settings `run` closures (they hold the function in the same file); comm kinds and callbacks (registered by function, not by name); SavedVariables (none are data keys).
- Not ruled out: a player's own `/run HaploBox.X()` macro (`_G.HaploBox` is public). These helpers are internal, so that risk is low. The entry points a macro is likely to call are kept apart in R1.
- Confidence Medium, risk Low to Medium (tests must move to `HB.Test` seams; test_profiles.lua:671-681 spies `HB.RefreshAuraOverviews` by name, see M8).
- Action: make each one `local`. Where a test needs it, add `HB.Test.<Name> = fn`. Remove the `HB.Loadout` row from code-rules or keep it only if the owner wants a public loadout API.
- Verify: `python tests/run.py`; `git grep -n -E "HB\.(ReadAuras|RefreshAuraOverviews|StopClickBind|ClearClickBindings|RefreshDeathControls|DispelPlan|RosterHash|MeterTitleClick|SettingPages|RefreshPartyFrame|PendingTeamText)\b" -- "*.lua" ":!tests"` finds only definitions made local.
- Triage: new plan: refactor backlog R017 (with R1; needs the owner's answer on the macro API, open question 1).

**M6. Code kept for older saved layout data** (compatibility code before the first stable release).
- Where: ProfileShare.lua:407-414 (an undo record "from before the layout strings' version 2" is dropped whole), ProfileShare.lua:422-424 (both sides re-encoded "in today's fields: a field no longer kept is no change"), Profiles.lua:882 (comment "(1 held fractions)"). Tests: tests/test_profileshare.lua:315-330 (a record "written by the version that still kept the team aura windows as screen fractions"), :638-645 ("layouts from an older HaploBox (screen fractions) are refused"), :647-656 ("an undo record from before the layout strings changed is dropped").
- Evidence: added in 81da897 (layout corners). docs/code-rules.md:21-25 says no code, comment or test is kept for older HaploBox builds or older saved data.
- Ruled out: the `HBL2:` prefix itself is a format marker, not compatibility code, and stays. A guard against an unreadable saved record is still reasonable.
- Confidence Medium. The re-encode at :424 may also make the strings canonical for the "refitted to another screen size" case (test_profileshare.lua:332-345). Risk Medium.
- Action: keep one plain guard ("unreadable undo record: dropped") without the version story. Remove the old-format comment and the three tests that build old-format strings. Compare `P.LayoutString(kind)` with `e.wrote` directly if the refit test still passes; otherwise keep the re-encode, with a comment that says why.
- Verify: `python tests/run.py` (test_profileshare.lua, test_layouts.lua); `git grep -n -i -E "version 2|older HaploBox|no longer kept|held fractions" -- "*.lua"` finds nothing.
- Triage: fix now (plain unreadable-record guard without the version story; the content compare stays, commented as "compared as this build reads a layout", with its test reworded; old-format comment gone; the old-format test strings replaced by unreadable input). Also fixed: Nodes.lua's GetMouseFocus fallback (WoW Forever has GetMouseFoci), found by the gate's compatibility grep.

**M8. Tests that pin internal names** (tests pinning implementation details).
- Where: tests/test_profiles.lua:671-681 (wraps `HB.LayoutPartyFrame`, `HB.RefreshAuraOverviews`, `HB.ApplyQuestTracker`, `HB.UpdateLeadButton`, `HB.UpdateCastButtons` by name to count redraws); tests/test_style.lua:19 (`eq(HB.THEME, S.COLORS)`, the alias in H8 of section 5).
- Evidence: the redraw test fixes which function each part redraws through, so those functions must stay exported (M1) and the test breaks on a rename that changes no behaviour.
- Confidence Medium, risk Low.
- Action: count calls to each part's `ProfileChanged` handler through a test seam, or check the observable result (a frame placed once). Drop the alias assertion with H8.
- Verify: `python tests/run.py`.
- Triage: test_style alias: fix now with H8. test_profiles redraw spy: with M2 in R018.

## 4. Risky cleanup candidates

**R1. Entry points a player's macro may call** (look unused, keep).
- Where: `HB.CastCommand` Cast.lua:292, `HB.PrintRoleControls` Lead.lua:342, `HB.ToggleLoadout` Loadout.lua:883, `HB.TeamDeathAction` Death.lua:39.
- Evidence: each has callers only in its own file (slash word, settings action button, click script) and in tests. Like `HB.ToggleSpellMacros` (triaged "won't fix (public API)" in docs/reviews/cleanup-audit-2026-12-03.md R1), they are the kind of function a `/run HaploBox.X()` macro calls, which no search can see.
- Confidence Low that they are unused. Risk Medium.
- Action: keep unless the owner says `_G.HaploBox` is not a macro API. If it is not, treat them as M1.
- Triage: won't fix now: kept until the owner rules on the macro API (open question 1, R017).

## 5. Duplicate/parallel systems to consolidate

**M2. Core knows every part's setting hook by name** (parallel to the `ProfileChanged` callback).
- Where: Core.lua:1798-1831 `HB.OptionEffects`: 21 checks by key or key prefix that call part hooks set in each part's OnEnable (`HB.UpdateChat` Chat.lua:441, `HB.UpdateInterface` Interface.lua:104, `HB.UpdateWorldMap` WorldMap.lua:140, `HB.UpdateMinimap` Minimap.lua:598, `HB.UpdateBuffs` Buffs.lua:174, `HB.UpdateButtonBag` MapButtons.lua:189, `HB.UpdateDataBars` DataBars.lua:208, `HB.UpdateBagBar` Bags.lua:1062, and others). Profiles.lua:247-255 `settle()` calls it for every changed key and then notifies `ProfileChanged`.
- Evidence: on a profile switch that changes, for example, a `chat*` or `mm*` key, the part applies twice: once via OptionEffects, once via its own `ProfileChanged` handler (Chat.lua:442, Minimap.lua:606, Buffs.lua:175, DataBars.lua:212, WorldMap.lua:141). The 2026-12-07 F4 fix moved profile switches to the callback for this same reason. Core still has to know other parts' function names and key prefixes. Every part added since 2026-12-07 extends the list.
- Survivor: a core callback, `HB.Notify("SettingChanged", key, value)`, which each part registers in OnEnable with `self:RegisterCallback` and filters by its own keys. Migration: one part at a time. Each part registers the callback and stops setting its `HB.UpdateX`, then its line in OptionEffects goes. The Style lines (Core.lua:1803-1806) stay in Core. `HB.UpdateMinimap` is also called by Bags.lua:959 and MapButtons.lua:181, so it becomes a `HB.Notify` too or stays as a hook between parts.
- Confidence High that they overlap. Risk Medium: the order of effects within one change, and pcall reporting per key (Profiles.lua:250-251), move to the callback runner.
- Verify: `python tests/run.py`. After the change, `git grep -n "HB.Update[A-Z][A-Za-z]* = " -- "*.lua"` lists only hooks shared between parts.
- Triage: new plan: refactor backlog R018 (one SettingChanged callback replaces the named hooks in HB.OptionEffects; with M8's redraw-spy test).

**M3. Three hand-built plain windows** (same helper written again).
- Where: Chat.lua:318-355 (copy window), SpellMacros.lua:190-210 (spell macro window), and in part Options.lua:1006-1025 (settings window).
- Evidence: the chat copy window repeats SpellMacros' window line for line: DIALOG strata, toplevel, clamped, movable, left-drag with StartMoving, `HB.Style.Border(w, "bg", "border")`, a `HaploBoxGameFontNormal` title at (14 or 17, -11), a 24x24 "X" `HB.UI.Button` at (-8, -8), and an `UISpecialFrames` entry. `HB.Unlock.Window` (Unlock.lua:103-130) does the same and also keeps a saved corner and an unlock element. Its close button is "x" 20x20, so the windows also look different.
- Survivor: `HB.Unlock.Window` for windows the player may place. Optionally, a small `HB.UI.Window(name, title)` in Widgets.lua for the frame, title, close and Esc, which `Unlock.Window` builds on and which the copy and macro windows use without a saved corner.
- Confidence Medium. Risk Low (look only), but whether these windows should be kept in place by unlock mode is the owner's decision (section 10).
- Verify: `python tests/run.py` (test_chat.lua, test_spell_macros.lua, test_unlock.lua).
- Triage: new plan: refactor backlog R019 (needs the owner's answer, open question 2).

**M4. Unlock element for a frame at a saved corner, written again** (parallel to Unlock.lua's own).
- Where: Flights.lua:332-346 (flight bar), Bags.lua:924-948 (bag bar), Auras.lua:358-377 (team aura windows), against Unlock.lua:55-71 `windowElement`.
- Evidence: each stores `{ left, top }` under its posKey, calls `HB.Unlock.PlaceWindow`, resets by clearing the key, lists `keys = { posKey }` and applies by placing again. Only `preview` differs a little. Unlock.lua's version is local, so every part writes its own.
- Survivor: `windowElement` exported as `HB.Unlock.Element(frame, title, preview)` (one optional preview function). Parts whose apply does more work (DataBars, Buffs, Minimap, CastBars, UnitFrames) keep their own.
- Confidence Medium. Risk Low.
- Verify: `python tests/run.py` (test_flights.lua, test_bags.lua, test_auras.lua, test_unlock.lua). Add a code-rules row with it.
- Triage: new plan: refactor backlog R020 (one exported corner element in HB.Unlock).

**M5. Two records of one loot window** (parallel state in one file).
- Where: Loot.lua:200-209 and 330-331 (`lootWindow`, for closing when bags are full and for faster loot), Loot.lua:324-328 (`lootOpen`, `lootSession`, `prompts`, for the loot prompts). `LOOT_OPENED` and `LOOT_CLOSED` are each registered twice. `onLootReady` sets both records (Loot.lua:228-229).
- Evidence: both track "a loot window is open, and this is its session". The prompt code even starts a window at LOOT_READY in the same way `lootWindow.fromReady` does.
- Survivor: `lootWindow` (it already has `fromReady`, `opened` and `closing`), with a session counter for the prompts. Migration: `prompts` keyed by that record, one handler per event.
- Confidence Medium. Risk Medium: the prompt checks (`p.session == lootSession`, Loot.lua:268) depend on the exact event order, which tests/test_loot.lua:303-376 and 502-560 cover.
- Verify: `python tests/run.py` (test_loot.lua).
- Triage: new plan: refactor backlog R021 (one loot window record; event order covered by test_loot).

**M7. Small helpers written twice** (low value; merge only when touching the files).
- Where and evidence:
  - Vendor.lua:28-32 `keepList` and Hazards.lua:69-73 `idList`: the same "numbers in a text into a set" loop.
  - Flights.lua:293-298 `text(parent, size, colour)` (font string, `HB.Style.SetFont(fs, size, "OUTLINE")`, colour), written out inline in Minimap.lua:455-458, 465-468, 478-481, 490-495, WorldMap.lua:124-127 and DataBars.lua:151-154.
  - Quests.lua:100 and 205 test `type(t) == "string" and t ~= ""` by hand. `HB.Str` (Core.lua:84-87, 101) does that and also refuses a secret value.
- Survivor: `HB.Style.Text(parent, size, colour)` in Style.lua for the font strings; `HB.Str` in Quests.lua; one id-list helper in Core.lua only if a third user appears.
- Confidence High that they repeat. Risk Low. Value low.
- Verify: `python tests/run.py`.
- Triage: new plan: refactor backlog R022 (merge when the files are next touched).

**H8. One colour table under two names**.
- Where: Style.lua:30 `S.COLORS`, Style.lua:53 `HB.THEME = S.COLORS` (comment at Style.lua:29). Users of `HB.THEME`: Auras.lua:242, Indicators.lua:65, Party.lua:87, UnitFrames.lua:13, UnitKit.lua:97 and 550. `HB.Style.COLORS` is used only in Style.lua and tests/test_style.lua:19.
- Evidence: two exported names for the same table. code-rules lists the style kit under `HB.Style`.
- Survivor: `HB.Style.COLORS`, because the colours belong to the style kit. Migration: the 6 lines above read `HB.Style.COLORS`, then `HB.THEME` and the alias test go.
- Confidence High. Risk Low (load order: Style.lua loads before every user).
- Verify: `python tests/run.py`; `git grep -n "HB.THEME"` finds nothing.
- Triage: fix now (HB.Style.COLORS survives; HB.THEME and its alias test gone).

## 6. Over-engineered areas to simplify

None found. The new parts build on the shared kit (`Kit.WhenSafe`, `Kit.ParkBlizzard`, `Kit.AuraRow`, `HB.Unlock.PlaceWindow`, `HB.HoldCVar`, `HB.MinimapEdges`, `HB.MinimapStack`). The duplicates found are in section 5.

## 7. Stale documentation/tests/configuration

**H3. README's list of frames that unlock mode moves is from before the Frames work.**
- Where: README.md:93 ("the team frame, the Lead button, the buff and debuff windows, the decurse bar and the meter windows").
- Evidence: unlock elements are also registered for the unit frames, cast bars, action bars, minimap, your buffs and debuffs, XP and reputation bars, flight bar, bag bar, and bag, bank, cheapest and item search windows (`git grep -n "Unlock.Register\|Unlock.Window(" -- "*.lua"`).
- Action: name them by kind, or say "every HaploBox frame and window". Verify: read-through.
- Triage: fix now (README names every kind of frame unlock mode moves).

**H4. README and one chat line send players to settings pages that no longer exist.**
- Where: README.md:152, 156, 160, 164 and 176 ("Settings > Minimap & screen"), 172 ("Settings > Interface & camera"), 230 ("Settings > Quests & travel"), 232 ("Settings > Vendor & trainer"); README.md:234 (the General pages leave out Profiles). In the game: Minimap.lua:571 ("pick "with its key" under Settings > Minimap & screen first").
- Evidence: since 93abf38 a section without core items is not a page (Options.lua:91 `isCorePage`). Part settings are on the part's page, named by the module title (Options.lua:122-133): Minimap, Minimap button bag, World map, XP and reputation bars, Your buffs and debuffs, Interface and camera, Flights, Vendor, summon and trainer. Profiles is a core page (Options.lua:28, 91).
- Action: name the part's page in each line. Verify: `python tests/run.py` (test_minimap.lua, if it checks the printed text) and a read-through against `HB.SettingPages()` titles.
- Triage: fix now (README and the Minimap chat line name the part pages; Profiles added to the General pages).

**H5. README's bindings and commands tables are incomplete.**
- Where: README.md:400-414 (Key bindings table), README.md:339-393 (Commands).
- Evidence: the bindings table lacks "Show or hide the cheapest items (Delete cheapest item)" (Bindings.xml HAPLOBOX_CHEAPEST, Core.lua:1758). The commands table lacks `/hb copy` (Chat.lua:443) and `/hb bagbar` (Bags.lua:1063). Both are only in their part sections. `/hb find` and `/hb cheapest` are in the parts table only.
- Action: add the rows. Verify: compare `git grep -h -o -E "RegisterSlash\(\"[a-z]+\"" -- "*.lua"` with the table.
- Triage: fix now (cheapest binding row; /hb copy and /hb bagbar rows).

**H6. README text that the newer parts made wrong.**
- Where and evidence:
  - README.md:150 (Minimap): "The game's buffs stay where the game puts them." With the Your buffs and debuffs part on, the game's buff frames are hidden (Buffs.lua:149).
  - README.md:174-176 (Your buffs and debuffs): the buff window "sits left of the minimap". Buffs.lua:68-106 puts it on the right when the left has no room, and under or over the map when neither side has room.
  - README.md:472 (Under the hood, Settings): leaves out `HaploBoxItems` (HaploBox.toc:6) and that `HaploBoxCharDB` now also holds the chat lines kept across /reload (Chat.lua:398).
- Action: correct the three passages. Verify: read-through.
- Triage: fix now (all three passages).

**H7. code-rules rows: one too many, four missing.**
- Where: docs/code-rules.md, "Shared helpers to use".
- Evidence:
  - The `HB.Loadout.*` row names a helper no other file uses (M1).
  - Missing, though shared by two or more files:
    - `HB.Str(v)` (text or nil, secret-safe; Flights, Interface, Quests and others) and `HB.secret(v)` (used in 30 files);
    - the `DataBarsPlaced` callback with `HB.DataBarsTop()` (DataBars.lua:127 and 207; ActionBars.lua:614 and 714);
    - `HB.ToggleBagBar` / `HB.BagBarOn` between Bags and Minimap (Bags.lua:962 and 1061; Minimap.lua:138 and 167);
    - the "part hook set in OnEnable, called from `HB.OptionEffects`" pattern, which every new part follows (or its replacement after M2).
- Action: add the rows, and drop or keep the Loadout row after M1. Verify: read-through.
- Triage: fix now (Loadout row dropped; rows for HB.secret/HB.Str, DataBarsTop/DataBarsPlaced, BagBarOn/ToggleBagBar and the OptionEffects pattern).

**M8** (tests pinning internals) is in section 3.

## 8. Phased cleanup plan

1. Docs and text only, no behaviour change: H2, H3, H4, H5, H6, H7.
2. Small code tidy, one commit each with `python tests/run.py`: H1, H8, M7 (only the parts the owner wants).
3. Exports to locals with HB.Test seams, after the owner answers question 1: M1, M8 together (M8's test rewrite frees `HB.RefreshAuraOverviews`).
4. Compatibility removal: M6.
5. Refactor backlog (docs/roadmap.md), each its own change with tests first: M2 (setting callback), M5 (loot window state), M4 (shared unlock element), M3 (plain window helper, after question 2).
6. R1 only after the owner's answer.

## 9. Validation checklist

- `python tests/run.py`: lint 0 warnings, hook and binding checks, every behaviour test passes, after each phase.
- `git grep -n "HB.THEME"`: nothing after H8.
- `git grep -n -i -E "version 2|older HaploBox|held fractions" -- "*.lua"`: nothing after M6.
- `git grep -n -E "HB\.Update[A-Z][A-Za-z]*\(" Core.lua`: nothing after M2.
- `git grep -n "RegisterEvent(\"LOOT_OPENED\"" Loot.lua`: one line after M5.
- `git grep -n -o -E "Settings > [A-Z][A-Za-z ,&]+" README.md "*.lua"`: every name is a core page title or a module title.
- In the game (the owner's checks): the settings links in chat (Minimap.lua:571) open the named page; a profile switch that changes a chat or minimap setting redraws once.

## 10. Open questions

1. Is `_G.HaploBox` a macro API for players (`/run HaploBox.X()`)? If yes, R1 stays and M1 should keep any helper the owner uses in macros. If no, R1 joins M1.
2. Should the chat copy window and the spell macro window keep their place through unlock mode like the bag and item search windows (`HB.Unlock.Window`), or stay centred each time (a plain `HB.UI.Window`)? This decides M3's survivor.
3. Should tests/run.py lint the Python files (tools/flight_data.py, tests/run.py, docs/render_docs.py) with ruff? There is no Python lint today.
