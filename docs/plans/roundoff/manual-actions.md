# Your List

**The walk-through with steps, reasons and my recommendations for every open item of both plans is [Your Checks](../Your-Checks.md). You only need that file; this list is the plan's short register.**

Everything that needs you, in the order that unblocks the most work. Answer by number; a screenshot is fine. Answered on 2026-12-24: 01.1, 01.10, 01.13, 01.22, 01.25, 02.7, 05.11; in part 01.9, 01.23, 01.24, 02.1, 05.1. 01.7 ("no idea") waits for the quest to show wrong again; nothing to do until then. Before you start: `/reload` every toon. Send any red error or "blocked action" with what you just did.

## Session 1: probes on one toon

- **01.1** Open the popup with Yes and No again. Move the mouse over No: does the missing left edge move to No? Mouse away from both: are all edges there?
- **01.25** On a hunter: is the pet's mood face on HaploBox's pet frame (the portrait's bottom corner), in a good place and size? Does it change when the pet is fed or grows unhappy?
- **01.23** Buff stacks. With Well-Rested on you at two or three stacks, out of combat, paste this line and send what it prints (a "nil" in the last two columns only means this client has no such value). And say which team view should show the number: the buff icons on the team rows, the Buff watch window, or both.
  `/run for i=1,40 do local a=C_UnitAuras.GetAuraDataByIndex("player",i,"HELPFUL") if not a then break end print(a.name,a.applications,a.charges,a.maxCharges) end`
- **01.24** Fast loot. Paste this line on the character where looting felt slow and send the line it prints. And three answers: since about when is it slower; on every corpse or only some (many items, quest items, in a group, or the second of two corpses looted right after each other); and do you loot with auto loot on, or with the auto loot key held?
  `/run print("fast",HaploBox.db.fasterLoot,"auto",GetCVar("autoLootDefault"),"part",HaploBox.IsModuleOn("loot"))`
- **01.22** Mark a target with a skull or star: does the mark show on HaploBox's target frame, and go when you clear it?
- **01.13** At the bank: Buy slot, then Yes. Is the slot bought, with no blocked action? Then Buy slot again and close the bank without answering: does the question close too?
- **01.7** Which Scarlet Monastery quest did not count for its dungeon? Or: does it show right now?
- **02.1** Four probes. The first runs anywhere; the second once outside and once inside a dungeon; the third on two characters of one account in the same zone.
  ```
  /run for _,m in ipairs({1436,1413}) do local e=C_EncounterJournal.GetDungeonEntrancesForMap(m) print(m,e and #e) for _,d in ipairs(e or {}) do print(d.name,d.journalInstanceID,d.position and d.position.x,d.position and d.position.y) end end
  ```
  ```
  /run print(UnitPosition("player"))
  ```
  ```
  /run local m=C_Map.GetBestMapForUnit("player") local u,t=0,0 for _,d in ipairs(C_TaxiMap.GetTaxiNodesForMap(m) or {}) do t=t+1 if d.isUndiscovered then u=u+1 print(d.name) end end print(m,t,u)
  ```
  Fourth, with QuestieDB loaded: `/hb questfacts parity`, wait until chat says it is done, log out.
- **03.1** Switch the Rares part on, `/reload`. Type `/hb rares probe` near a rare, near a treasure and in a town. Send the lines.
- **04.1** Switch the Professions part on, `/reload`. Open every profession window on each toon, then `/hb profdump`. Do unlearned recipes have a colour?
- **01.10** In busy Stormwind: `/hb cpu`, stand still for 30 seconds, send the lines.
- **05.1** Which Darkmoon Faire site is up this month? After Winter Veil, with no event running: `/hb holidays`.

- **New 2026-12-24, in Your Checks as N4:** the right-click menu and the group manager panel in our look (06.8, 06.9): a look, Set Focus from the menu in a fight, a raid marker from the panel in a fight, and whether the panel's tabs and marker buttons should be restyled too.
- **New 2026-12-24, in Your Checks as N5:** the loot window at a mob with nothing on it (01.20): with Fast loot on it should no longer stay. **2026-12-25: the event lines came, without what was seen; N5 asks "no window", "flashes" or "stays".** **05.20 answered 2026-12-25. 05.22 (A13): the owner's own two sound files to set and hear.** And G2: the owner's word on removing the bag click probe (01.6).
- **Eighth batch, 2026-12-24:** 03.1 in part: the probe in a town and next to a named mob (0 vignettes, 0 rare units each); one line with the target's classification asked.
- **Seventh batch, 2026-12-24:** 06.9 the menu's look accepted ("amazing."); the clicks in a fight never named, moved to Later; the panel's kept parts stay as recommended.
- **Sixth batch, 2026-12-24:** 01.27 answered (fourth reading; 01.26 closed with no change: no test the client evaluates turns true before the form report); 06.9: the owner wants the tooltip's edge effect and less padding, built, asked again as N4 with the clicks in a fight and leave-or-restyle.
- **Fifth batch, 2026-12-24:** answered 09.2 ("drop it."), 05.10, 06.5, 06.6 ("good!" for D4's eight steps), the look at 01.21 and the game menu's hover ("all good."), 06.8 and 06.9 ("good ... It works"; a gray menu edge built on the owner's wish; the clicks in a fight and leave-or-restyle asked again as N4); 01.26 third reading in, a fourth asked (N1); 06.4 in part; 04.1 needs the Professions part on.
- **Fourth batch, 2026-12-24:** 01.30 answered (the loot window did not show; waits for the next time); 01.27 second reading in, a third asked (N1); 01.19 seen ("Fantastic"); 02.1 and 02.8 in part (no position and no map inside; the four wings read the same); 03.1 in part (a chest: no vignette); 06.1 found two unskinned things (new boxes 06.8, 06.9) and one fault (fixed).
- **Third batch, 2026-12-24:** answered 01.9 (flight timer), 05.6, 05.7, 05.14, 05.16 ("All good."); 01.27 in part (the first shift reading; a second one is N1 in Your Checks); 06.3 waits (Main view on every character); 06.1 is now one reading after a normal evening.
- **01.27, 01.29, 01.30** New on 2026-12-24, with their chat lines and steps in [Your Checks](../Your-Checks.md), items N1 to N3 (the owner answers in that file): the shift reading for the late bear page, the gossip reading for hand-ins in a list, the loot reading on the leader. N4 there asks which team buff view gets the stack number (01.23).

## Session 2: recorder probe

- **02.3** `/hb recorder probe`. Take and hand in a quest outside and in a dungeon; ride a boat, a zeppelin, a lift and the Deeprun Tram; use a hearthstone and a portal. Type it again to stop. Send the lines starting with "probe:".

## Session 3: a normal evening

- **02.5** Play as usual with the Guide recorder, Guide window and Guide arrow on. Halfway, type `/hb questfacts haplobox`. Log out at the end and say "done", with which quest facts you ended on; from then on I may read your real saved file. What to look at:
  - **Guide window:** drags, keeps its place over `/reload`, moves in unlock mode. Its directions match the Guide page and the tracker. Team lines are right on the leader and on a follower. `<` and `>` work. The band, icon and bar read well. All of it in and out of combat.
  - **Arrow:** turns as you walk and turn, the distance counts down, green on arrival. A step in another zone goes through the zone crossing, or a flight when quicker. In a zone you farmed it takes sensible ways, not your loops, and it follows a way you walked once.
  - **Arrow with the team:** two toons starting in different zones, or with different picks, both point at the leader's step, each by its own way. In and out of combat. Inside an instance: no arrow is right.
  - **Stutter:** no hitch when the quest log changes, and none after walking new ground.
  - **Own facts:** missing givers, wrong places, steps that make no sense. Also the recorder's size (`/hb recorder`) and anything odd about it.
- **01.5** Answered 2026-12-24 ("all seems okay now"); the probe is removed (01.6). Right-click items in the bags after a bank visit. Any blocked action or "bag probe" line?
- **01.9** Bear macro from cat form shows the bear page; borders right after a Desk swap in combat; flight timer right on a route you flew before; no cursor jump on a swap.
- **01.15** With the updated Desk: when a window switch feels stuck, note the time, which WoW window, and what it was doing (loading, busy city, logging out).
- **05.3** Event quest givers during the event, none after.
- **05.4** An escort with "Say Yes to the leader's escort for the followers" on.
- **05.5** First check that BugSack and !BugGrabber are gone or disabled. Then `/run error("test")` twice on the leader and once on a follower, and a blocked action when one happens: `/hb errors` on the leader shows each with the right count, the follower's under its name.
- **05.6** Buff watch page, Send to the team; on a follower Accept, then Undo.
- **05.7** Enemy players, "Small window", `/reload`, size it in unlock mode, right-click a row.
- **05.14** Enemy players window: it shows after `/reload` on the main character; the skull above the team frame hides and shows it, in and out of combat; hidden stays hidden after another `/reload`.
- **05.16** Settings, Quests & travel, Town services: switch on Quartermasters. In a capital their pins stand at the right NPCs on the minimap.
- **05.8** Interact glow, what is left: a chest and a quest object; the dim, flash and grey states; a few effects; still glowing late in a long session; then the part off and `/reload`, nothing stays changed.
- **05.9** Gathering tooltips, what is left: a beast; whichever display mode you have not used yet (skill only, or all colour steps). Any herb, ore vein or beast without the line? Does an ore vein or a beast still give points when it shows green?
- **05.10** Invite someone outside the team: they get a row. Flip a few row switches under Team frame.
- **05.11** Cast a slow heal on a hurt member: a light segment after the health, in and out of combat.
- **06.1** (2026-12-24: asked over a normal evening instead of one round; the owner names the windows used and which in a fight.) Open and use each game window, in and out of combat. Note what still looks like Blizzard's.
- **06.5** Decurse bar off, unlock mode open, someone joins or leaves: the bar stays shown to be placed and hides when unlock mode closes. Meter windows keep their places after `/reload`. `/hb frame` options and sending a profile still work.
- **06.6** `/hb copy` with the settings open: it shows above them, moves by a drag and in unlock mode, and keeps its place after `/reload`.

## Session 4: dungeons

- **06.4** A dungeon with every part on: whispers, map and windows in and out of combat.
- **06.3** On a gatherer's follower window: the see-through map at full size, pins in place, its key toggles it. Swap that window with the main one, in and out of combat: the normal minimap comes back, and the Main view never shows the gatherer map.
- **02.8** In each wing of Scarlet Monastery, Dire Maul, Stratholme and Blackrock Spire run the line and note any quest in the wrong wing or marked "(wing not known)". Once, follow a dungeon guide with the team from giver to hand-in: it leads to each giver, says what to do inside, waits for the team, and the Guide page, tracker and window agree.
  ```
  /run print(C_Map.GetBestMapForUnit("player"), select(8, GetInstanceInfo()))
  ```

## Session 5: guide trial

- **02.11** With `/hb questfacts haplobox`: one zone band per faction with the team on the generated guide. Note each poor step: where and what.
- **02.13** After my fixes: the same zones again. Then three answers: does this trial replace the older Questing guide and arrow checks, may QuestieDB go, may Zygor go?
- **11.9** Answered 2026-12-25: "neither a nor b. Nothing gets imported, so no rebuild is needed." (D010).
- **11.11** Done 2026-12-25: the line printed "1 NightElfSolo 20".
- **05.25** Answered 2026-12-25: "a" (the published standard stays).
- **01.33** (N8): "Only style errors." 2026-12-26; after the next dungeon run, /hb errors: whether the two came back.
- **01.6** (G2): answered "remove" 2026-12-26; done.
- **01.29** (N2): answered 2026-12-26 with three lines.
- **01.28** (N2, new): at Marcy Baker with crates: are they picked and handed in one after another, and does it stop?
- **01.20** (N5): the owner chose a reading first ("c", 2026-12-25); /hb lootprobe at three empty mobs, the lines pasted. **01.32** (N7): what was on screen when the frameLeft error came.
- **11.7** (alone: now, Your-Checks.md G3; with the team: waits for 11.5) Follow a route in HaploBox's guide for a stretch alone, then with the team. Note each poor step: where and what.

## When I ask, or when the chance comes

- **02.7** Yes or no to removing the arrow's old saved walks, once my facts build has read them. The learned zone crossings stay.
- **03.6** Rare alert, button, pins and sharing; then uninstall RareScanner.
- **02.5, 04.6** (Your-Checks.md E3) The guide window's new layout and the trainer for Alchemy 300: a screenshot, and what is still unclear.
- **04.6, 04.8** Switch the Profession guide part on, `/reload`. Quest log, Guide page, zone list, Professions: pick one. Play along its path and note each poor step. Look whether the guide window lists the reagents while the profession window is closed. Then check the others and "My professions".
- **06.2** A socketed item, dual spec, a vehicle.
- **08.2, 08.4** Moved on 2026-12-23 to the Finish plan: see [its list](../finish/manual-actions.md).
- **09.2** Dungeon arrow: build or drop.
- **10.4** Done 2026-12-23. The final run after the last code change may need it once more.
- **10.8, 10.10, 10.11** Final play, merge to main, sign-off.
