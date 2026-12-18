# 01 - Seasonal Event Quests

## Goal
Quest givers and objectives of holiday events (Winter Veil, Lunar Festival, Hallow's End, Midsummer, Love is in the Air, Children's Week, Harvest Festival, Darkmoon Faire) shown on the maps, in the tracker and in the guide while their event runs, and hidden otherwise; and the quests HaploBox hides all year today by mistake shown again (D003).

## Integration analysis
- **Existing code:** QuestTargets.lua:186-190 (REPEATABLE, NEEDS_EVENT, EVENT_SORTS) and gatesAllow (:251) decide which givers show; HB.QuestDB.Gates/Details (QuestDB.lua:537-572) give specialFlags and zoneOrSort; QuestPins.lua:96 option text; tests/test_questpins.lua:96-100 pin the current (wrong) reading; Guide.lua:227-228 reads zoneOrSort.
- **Behaviour to preserve:** repeatable and profession, reputation and class gates as they are; QuestieDB read at runtime only, version checked.
- **Reuse:** the gate stays in gatesAllow; a holiday is one more gate input. HB.Read for calendar values (S-1); HB.Options for the per-holiday switches.
- **New:** one data file of HaploBox's own event quest IDs per holiday (facts, written by us; Questie's lists are GPL, ideas only); one calendar reader (login, CALENDAR_UPDATE_EVENT_LIST, today's holidays by texture fileID; no CVar or filter changed; month view restored).
- **Team:** each toon reads its own calendar; nothing to sync (same realm, same calendar).
- **Risks:** a quest under -22 missing from the table stays hidden (fails closed, D003); Darkmoon Faire filter off hides it from the calendar: the manual switch covers it.

## Boxes
- [ ] **01.1** (agent) Event quest table: HaploBox's own list of event quest IDs per holiday for -22 Seasonal (74), the Children's Week quests under -284 (14) and the Darkmoon Faire quests filed under cities (7905, 7926); holiday sorts -364/-366/-369 map by sort. Test that every -22 quest in the installed QuestieDB is in the table or reported, so D003's "reliably hidden" condition is checked, not assumed.
- [ ] **01.2** (agent) Gate fix: specialFlags bit 2 no longer hides a quest; -284 hides only its event quests; an event quest shows only while its holiday is on. Tests replace test_questpins.lua:96-100's reading. Option text (QuestPins.lua:96) and README updated.
- [ ] **01.3** (agent) Calendar reader: which holidays run today, from the game's calendar at login and on CALENDAR_UPDATE_EVENT_LIST, matched by texture fileID; read only, the month view restored; a probe line (`/hb holidays`) lists what it read, for 01.4.
- [ ] **01.4** (product-owner) In game: `/hb holidays` during a running event (and once with none), report its lines; say which Darkmoon Faire site is up this month.
- [ ] **01.5** (agent) Per-holiday switches in the settings (auto, on, off) over the calendar (D004).
- [ ] **01.6** (agent) Darkmoon Faire site by month (D005) once 01.4 confirms the rotation; until then its quests show at no site.
- [ ] **01.7** (product-owner) In game: event givers show during an event and not after; the escorts that were hidden (e.g. 648 Rescue OOX-17/TN!, 863 The Escape) show; no event quest shows out of season.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
