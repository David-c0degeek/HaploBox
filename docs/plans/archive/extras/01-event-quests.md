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
- [x] **01.1** (agent) Event quest table: HaploBox's own list of event quest IDs per holiday for -22 Seasonal (74), the Children's Week quests under -284 (14) and the Darkmoon Faire quests filed under cities (7905, 7926); holiday sorts -364/-366/-369 map by sort. Test that every -22 quest in the installed QuestieDB is in the table or reported, so D003's "reliably hidden" condition is checked, not assumed.
- [x] **01.2** (agent) Gate fix: specialFlags bit 2 no longer hides a quest; -284 hides only its event quests; an event quest shows only while its holiday is on. Tests replace test_questpins.lua:96-100's reading. Option text (QuestPins.lua:96) and README updated.
- [x] **01.3** (agent) Calendar reader: which holidays run today, from the game's calendar at login, on CALENDAR_UPDATE_EVENT_LIST and once an hour, matched by the calendar's English title (a match by texture fileID waits for the IDs 01.4 reports); read only, the shown month never changed; a probe line (`/hb holidays`) lists each event's title and texture, for 01.4.
- [ ] **01.4** (product-owner) In game: `/hb holidays` during a running event (and once with none), report its lines (titles and texture IDs: they confirm the title match or give the fileIDs to match by); say which Darkmoon Faire site is up this month.
- [x] **01.5** (agent) Per-holiday switches in the settings (auto, on, off) over the calendar (D004).
- [ ] **01.6** (agent) Darkmoon Faire site by month (D005) once 01.4 confirms the rotation; until then its quests show at no site.
- [ ] **01.7** (product-owner) In game: event givers show during an event and not after; the escorts that were hidden (e.g. 648 Rescue OOX-17/TN!, 863 The Escape) show; no event quest shows out of season.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-18, 2, 01.4 (owner): /hb holidays during Winter Veil: "calendar: Feast of Winter Veil (texture 235484) -> winterveil", "Feast of Winter Veil: auto, on"; another event listed, "Call to Arms: Arathi Basin (texture nil)", not one of ours. Title match confirmed; texture IDs not needed. Open: a run with no event, the Darkmoon Faire site.
- 2026-12-18, 1, 01.1-01.3, 01.5: Holidays.lua (a "Seasonal events" part, off by default; only a part registers settings, callbacks and /hb words): our table (74 Seasonal quests in four holidays, the same 74 as the installed QuestieDB dump in research.md; 14 Children's Week quests under -284; Darkmoon 7905, 7926 and -364; Lunar -366, Midsummer -369), HolidayOf/Active, a setting per holiday (auto, on, off), the calendar read at login, on CALENDAR_UPDATE_EVENT_LIST and once an hour (holidays start on the hour), by a month offset from the shown month so the calendar's month is never changed; each reading keeps the events' start and end, checked against the time now at every check, so an event ends on time even while the calendar cannot be read (a player browsing months away); every calendar field read through HB.ReadField; /hb holidays. Matched by the calendar's English title rather than texture fileID: the fileIDs are not known until 01.4; the probe prints both. QuestTargets: NEEDS_EVENT and EVENT_SORTS gone; T.Refresh() when the set of running holidays changes (pair review: the givers cache would otherwise stay stale). Darkmoon quests stay hidden until 01.6. Tests: test_questpins (flag 2 and -284 shown; calendar, start later in the day and end earlier in the day, hourly read, an end while the calendar cannot be read, override on and back, event gone), mutation-checked (Active forced off; Refresh without a redraw; spans not checked against now). python tests/run.py: exit 0, 2050/2050, lint 193 files 0 warnings. Contract calendar-holidays.
