# Your Checks

The one file for everything in the Finish plan and the Roundoff plan that waits on you. Only open items are in it. Each says why I ask, the steps, what to send, and has a line for your answer. Where you decide something, my recommendation and its reason stand with it.

## How to use it

- Write your answer on the **Your answer:** line of the item, in this file. Paste chat lines as they are. For a screenshot, write its file name.
- Save the file and tell me "read the checks". I read the answers, record them in the plans, and take the answered items out of this file.
- Do the parts in any order. "First" is short and unblocks the most.
- Nothing here needs a mount.
- "Vehicle": a flight counts for one thing only, the exit button (C5). A real vehicle is in "Later".
- What you skip or cannot do, name it ("B1 step 6 skipped, no stances"). I record it as pending, never as fine.
- After you switch any part on or off, type `/reload` before you rely on it.
- If the game shows a red error, "Interface action failed because of an AddOn" or "action blocked": write what you did just before, then type `/hb errors` and paste the text of the newest entry.

## Before you start (once per play session)

1. Type `/reload` on every character you use. The game loads the development copy by itself.
2. Check that the addons BugSack and !BugGrabber are disabled. Why: while !BugGrabber is loaded, HaploBox's Error catcher stands down and `/hb errors` does not exist.
3. Type `/hb options modules` and see that the part **Error catcher** is on. Why: it records every blocked action, so I get the exact text instead of a guess.

---

## First: three readings and three questions

### N1. Why the bear bar comes late (Roundoff 01.27)
- **Why:** three things happen in a row: the game reports the new form, the bar's page changes, the buttons are redrawn. I do not know which of the three is late. This line prints the first two with their times, so I fix the right one and not a guess.
- **Steps:**
  1. On the druid, out of combat, with HaploBox's main bar on, stand in cat form (or the form you shift from when it goes wrong).
  2. Paste this line. It watches for 10 seconds and prints only when something changes:
     `/run local t,l=0 C_Timer.NewTicker(.1,function() t=t+.1 local s=GetShapeshiftForm().." "..GetBonusBarOffset().." "..SecureCmdOptionParse("[form:1]f;n").." "..HaploBoxActionBarmain:GetAttribute("actionpage") if s~=l then l=s print(t,s) end end,100)`
  3. Within those 10 seconds press your bear macro once.
  4. Wait until the bar shows the bear page.
- **Send me:** every line it printed (time, form number, bonus bar, f or n, page), and about how many seconds passed until you saw the bear buttons. I compare the two: if the page number changes at once but the buttons come late, the fault is in the redraw.
- **Assumption in the line:** bear is your first form (it is for a druid). If your stance bar shows another form first, say so.
- **Your answer:**

### N2. Hand-ins in a list like Marcy Baker's (Roundoff 01.29)
- **Why:** you asked that such quests are picked for you. First I must know whether the game lists them as quests you have (to hand in) or as new quests (to take); your screenshot shows the mark of new quests, and HaploBox only picks new quests it knows are safe. The line prints both lists with what the game says about each.
- **Steps:**
  1. With crates in your bags, hold Shift and talk to Marcy Baker (Shift stops HaploBox from picking anything, so the list stays open).
  2. Paste:
     `/run for _,k in ipairs({"GetActiveQuests","GetAvailableQuests"}) do for _,q in ipairs(C_GossipInfo[k]()) do print(k,q.title,q.questID,q.isComplete,q.repeatable,q.frequency) end end`
- **Send me:** the printed lines.
- **My recommendation for the build (a proposal, the design follows the reading):** pick such a quest only when it is verified to be a delivery you can hand in at once, under your existing "hand in quests" switch, and with Shift held nothing is picked, as now. Reason: one switch you already know is simpler than a new one. "Repeatable" alone is not enough to call a quest safe, so the reading decides the rule.
- **Your answer:**

### N3. Loot window keeps showing on the leader (Roundoff 01.24, 01.30)
- **Why:** your settings read right ("fast true auto 1 part true"), so the fast loot should take everything before the window shows. This line prints which loot events the game sends at each corpse, in which order and how close together. It does not show whether the fast loot itself ran; it tells me where to look next.
- **Steps:**
  1. On Haplina, paste once (it stays on until `/reload`):
     `/run local f=CreateFrame("Frame") f:RegisterEvent("LOOT_READY") f:RegisterEvent("LOOT_OPENED") f:SetScript("OnEvent",function(_,e,a) print(e,a,GetNumLootItems(),IsModifiedClick("AUTOLOOTTOGGLE"),GetTime()) end)`
  2. Loot three or four corpses as you normally do.
  3. When the loot window shows, take a screenshot of it before it closes.
- **Send me:** the printed lines, the screenshot, and: since about when; every corpse or only some; do you loot with a click or with the Interact key?
- **Your answer:**

### N4. Stack number on Well-Rested: where, and what the game reports (Roundoff 01.23)
- **Why:** you want the number in the team's buff view, not on the buff bar. "Team buff view" can mean two things that are built apart, and I still need to see in which field the game keeps the number.
- **Steps:**
  1. Have Well-Rested at two or three stacks, out of combat.
  2. Paste this line:
     `/run for i=1,40 do local a=C_UnitAuras.GetAuraDataByIndex("player",i,"HELPFUL") if not a then break end print(a.name,a.applications,a.charges,a.maxCharges) end`
  3. Look where you expect the number and take a screenshot with Well-Rested in it.
- **Send me:** the printed lines (a "nil" is normal), and one of: (a) the small buff icons on each team row, (b) the Buff watch window, (c) both.
- **My recommendation:** (c) both. Reason: it is one number read once and drawn in two places; having it in one and not the other would look like a bug.
- **Your answer:**

### N5. Unlock mode: say plainly which layout is moved (Finish 08.3)
- **What is there today:** a banner in unlock mode with a small "Layout" word and a drop-down beside it. You did not find it, so it is not clear enough.
- **You decide:** may I put the layout's name in the banner's title, large, as "Moving: Main view" (or "Moving: Follower view: healer"), and keep the drop-down for switching?
- **My recommendation:** yes. Reason: you look at the title first; no new control, only the words move to where the eye is.
- **Your answer:**

### N6. Sample raid in unlock mode (Finish 12.3)
- **Why:** yes, the ten-tile window you saw in unlock mode is the sample raid. It lets you place the raid frames without being in a raid. Still unknown: whether it moves, sizes and goes away.
- **Needs:** the **Team frame** part on. In `/hb options frame` both **Raid frames** and **Unlock mode: show a sample raid** ticked.
- **Steps:**
  1. Outside a raid, type `/hb unlock`.
  2. Drag the sample raid. Size it by its corner.
  3. Type `/hb unlock` again to close.
  4. Do the same on a follower.
- **Send me:** can you move it; can you size it; is it gone after closing? For Main and for the follower.
- **Your answer:**

---

## Part A: one character, anywhere

### A2. Who wrote which game value (Finish 01.2)
- **Why:** this is the baseline for every "blocked action" hunt. It shows whether HaploBox marked game values it must not mark. Without it I may not change the suspected spots, because the plan allows a change only on a reading.
- **Steps:**
  1. Out of combat, type `/reload`.
  2. Type `/hb taint`.
  3. Copy every chat line that starts with "taint:" (about seven).
  4. Go to a bank, open it, close it.
  5. Type `/hb taint` again and copy those lines too.
- **Send me:** both sets of lines, marked "after login" and "after bank".
- **Your answer:**

### A11. What is left of the quick probes (Roundoff 02.1, 05.1)
- **Why:** the guides need two more facts from this game version. (Done already: dungeon entrances, position outside, flight points.)
- **Steps:**
  1. Once the holiday is over and no event runs: type `/hb holidays`.
  2. With the QuestieDB addon loaded: type `/hb questfacts parity`, wait until chat says it is done, then log out.
- **Send me:** the lines of step 1, "parity done" after step 2, and which Darkmoon Faire site is up this month.
- **Your answer:**

### A12. Two more probes with a part switched on (Roundoff 03.1, 04.1)
- **Why:** the Rares part and the Profession guides are built on guesses about what the game reports. These readings replace the guesses.
- **Steps:**
  1. `/hb options modules`, switch **Rares** and **Professions** on, `/reload`.
  2. Type `/hb rares probe` near a rare, near a treasure, and in a town.
  3. On each character: open every profession window once, then type `/hb profdump`.
- **Send me:** the lines, and whether unlearned recipes have a colour in the profession window.
- **Your answer:**

---

## Part B: one character, in a fight

Any mobs will do.

### B1. Button states on the bars (Finish 06.3)
- **Why:** the button look draws its own "held", "active", "unusable" and "out of range" marks. Only a fight shows whether they are right and whether a click is ever blocked. You reported the late bear page (that is N1); these single states are still unreported.
- **Steps, in combat, once with the mouse and once with keys:**
  1. Hold a button down: a dark wash.
  2. Use an action that stays active (a stance, a toggled attack): an accent (teal) wash.
  3. An action you cannot use now (no mana, no rage): grey icon.
  4. Target a far mob: the button goes red.
  5. Use an action with a cooldown: the cooldown sweep and its time show.
  6. Change the page in combat (a form, a stance, or Shift and the mouse wheel on the main bar): no leftover colour on any button. (How fast the bear page comes is N1; this step is only about leftover colour.)
  7. Look at every bar you have switched on, not only the main bar.
- **Send me:** per step fine or what you saw; any blocked action.
- **Your answer:**

### B2. Active mark: wash or ring? (Finish 06.6)
- **You decide:** the active mark is a wash over the icon. Keep it, or a ring round the icon? (Glow and flash themselves: you said good.)
- **My recommendation:** keep the wash. Reason: it is flat like the rest of the look and reads at small button sizes; a ring needs a second art layer and steals icon space. Change only if an icon becomes hard to read.
- **Your answer:**

---

## Part C: flight

### C5. Flight: the exit button (Finish 06.6)
- **Why:** this is the only "vehicle" check you can do today. On a flight the vehicle exit button turns into "land early".
- **Steps:**
  1. Take a flight with more than one stop.
  2. Look for the exit button. Click it once.
  3. It should show as checked and greyed until you land at the next stop.
- **Send me:** fine or what you saw. Also: was the flight timer right, if you flew this route before (Roundoff 01.9)?
- **Your answer:**

---

## Part D: with the team (two or more characters)

### D1. Range: one more pair of lines (Finish 05.10)
- **Why:** I have your pair at the spot where the row fades ("general false true", "spell false"). I need the pair one step closer to know which of the two tests is the right one for dimming a row.
- **Steps:** same character, same party of two, out of combat.
  1. Stand where the member's row is faded.
  2. Take one step toward the member. Wait a second until the row is full again.
  3. Paste (put the heal you used last time in place of Flash Heal):
     `/run local u,s="party1","Flash Heal" print("general",UnitInRange(u)) print("spell",C_Spell.IsSpellInRange(s,u))`
- **Send me:** the two lines.
- **Your answer:**

### D2. Six single actions, each read on its own (Finish 02.10)
- **Why:** each action runs a spot in the code that I suspect of marking game values. The reading proves or clears each spot. One action per reload, otherwise I cannot tell which action did it.
- **Steps, the same for every action:** `/reload`, stay out of combat, do the one action, type `/hb taint`, copy the lines.
  - (a) Click the HaploBox button under the minimap: open, close.
  - (b) Open the game's own settings, the HaploBox category, click **Open HaploBox settings**.
  - (c) On a follower with "accept shared quests" on: share a quest from the leader. The follower takes it and its quest window closes. Type `/hb taint` on the follower.
  - (d) As leader: click the name in a forwarded whisper so the reply draft opens. No need to send. Say if the cursor was in another window's text field when you clicked.
  - (e) Right-click a row of the quest tracker so the quest log opens.
  - (f) With the world map open: a guide step that sets a waypoint.
- **Send me:** the lines per letter. If an action cannot be done as written, say so; it stays open and that is fine.
- **Your answer:**

### D3. Every skinned window once (Finish 02.11, Roundoff 06.1)
- **Why:** the skins touch the game's windows. One reading after using them all shows whether a skin marked something. The same round tells me what still looks like the game's own art.
- **Steps:**
  1. `/reload`.
  2. Open and use each once out of combat, and again in a fight where the game lets you (name the ones you did not try in a fight; they stay pending): character, spellbook, talents, professions, mail, vendor, auction, social, quest and gossip, world map. If you pass them: inspect, trainer, stable, guild bank, calendar, a book or letter.
  3. Type `/hb taint`, copy the lines.
  4. Accept a quest (Quest tracker part on), then `/hb taint` once more.
- **Send me:** both sets of lines, and a note for every window that still looks like Blizzard's.
- **Your answer:**

### D4. Small frame checks (Finish 05.9; Roundoff 05.10, 06.5, 06.6)
- **Steps:**
  1. Move a HaploBox frame in unlock mode: its edges stay sharp, not blurred.
  2. Walk far from a team member: their row dims.
  3. Invite someone outside the team: they get a row below the team.
  4. Type `/hb options frame` and flip a few row switches: each part shows and hides. Type `/hb frame xp` twice: the level and XP part hides and comes back.
  5. Profile sending. Careful: `/hb profile send` without a name offers every profile except Default and the role assignments, and an Accept replaces settings on the follower. Needs the **Profile sharing** part on on both characters, and "Take profiles that team members send" ticked on the follower; otherwise no question shows. So send one named test profile only: `/hb profile send <name>` (not Default). On the follower a question shows: read it, then Accept or Decline. After an Accept, `/hb profile undo` on that follower puts the old settings back.
  6. With the settings open type `/hb copy`: the copy window stands above the settings, drags, also moves in unlock mode, and keeps its place after `/reload`.
  7. The meter windows keep their places after `/reload`.
  8. Decurse bar off, unlock mode open, someone joins or leaves: the bar stays shown to be placed and hides when unlock mode closes.
- **Send me:** per step fine or what you saw.
- **Your answer:**

### D5. Team features never confirmed (Roundoff 05.4 to 05.7, 05.14, 05.16)
- **Steps:**
  1. Error window: first check that BugSack and !BugGrabber are off. Type `/run error("test")` twice on the leader and once on a follower. `/hb errors` on the leader shows each with the right count, the follower's under its name.
  2. Buff watch page: **Send to the team**; on a follower **Accept**, then **Undo**.
  3. Enemy players: switch on "Small window", `/reload`, size it in unlock mode, right-click a row. The skull above the team frame hides and shows it, in and out of combat; hidden stays hidden after `/reload`.
  4. Settings, Quests & travel, Town services: switch on **Quartermasters**. In a capital their pins stand at the right NPCs on the minimap.
  5. When an escort quest comes: with "Say Yes to the leader's escort for the followers" on, each follower joins without a click, or chat says the game refused.
- **Send me:** per step fine or what you saw.
- **Your answer:**

### D6. Desk and window swaps (Roundoff 01.9, 01.15, 06.3)
- **Steps:**
  1. Swap windows with Desk, in combat and out of combat: the borders are right and the cursor does not jump.
  2. When a switch feels stuck: note the time, which window, and what it was doing (loading, busy city, logging out).
  3. On a gatherer's follower window: the see-through map at full size, pins in place, its key toggles it. Swap it with the main window, in combat and out of combat: the normal minimap comes back, and Main never shows the gatherer map.
- **Send me:** per step fine or what you saw.
- **Your answer:**

### D7. Compass bar setting (Finish 11.1, part)
- **Why:** you asked for see-through or solid, default as now. Built, never seen.
- **Steps:** Gathering nodes settings, **See-through compass bar** off and on. Look at it over bright and dark ground.
- **Send me:** do both read well?
- **Your answer:**

---

## Part E: a normal evening of play

Play as usual. Only notice things.

### E1. Guide recorder, window and arrow (Roundoff 02.5)
- **Why:** this evening produces the facts HaploBox's own guides are built from, and shows whether window and arrow hold up in real play.
- **Steps:**
  1. Switch on Guide recorder, Guide window and Guide arrow, then `/reload`.
  2. Halfway through, type `/hb questfacts haplobox`.
  3. Log out at the end.
- **Notice:**
  - Window: drags, keeps its place over `/reload`, moves in unlock mode, its band, icon and bar read well, matches the Guide page and the tracker, right on leader and follower, `<` and `>` work, in and out of combat.
  - Arrow: turns as you turn, distance counts down, green on arrival; a step in another zone goes through the crossing or a flight; in a zone you farmed it takes sensible ways, not your loops, and it follows a way you walked once; no arrow inside an instance.
  - Team: two characters in different zones both point at the leader's step, each by its own way.
  - Stutter: no hitch when the quest log changes or after walking new ground.
  - Wrong facts: missing givers, wrong places, steps that make no sense.
  - Recorder: type `/hb recorder` once and note the size it reports, and anything odd.
- **Send me:** "done", which quest facts you ended on, and what you noticed. From then on I may read your saved file.
- **Your answer:**

### E2. Recorder probe (Roundoff 02.3)
- **Steps:** type `/hb recorder probe`. Take and hand in a quest outside and in a dungeon; ride a boat, a zeppelin, a lift and the Deeprun Tram; use a hearthstone and a portal. Type it again to stop.
- **Send me:** the lines that start with "probe:". (No mount needed; do the rides you can reach and name the ones you skipped.)
- **Your answer:**

### E3. Things to keep an eye on (Roundoff 01.5, 05.3, 05.8, 05.9; Finish 02.13)
- Right-click items in the bags after a bank visit: any blocked action or "bag probe" line?
- Interact glow: a chest and a quest object glow; dim, flash and grey states; try a few of the effects on the part's page; still glowing late in a long session; after a flight, a loading screen or dragging a spell, are nameplates and speech bubbles still there?
- Interact glow, at the end: switch the part off, `/reload`: nothing stays changed.
- Gathering tooltips: a beast; both display modes (skill only, and all colour steps); any herb, ore vein or beast without the line; does a vein or beast still give points when green?
- Event quest givers show while their event runs and are gone after it. Escort quests that were hidden before show again.
- **Send me:** only what was wrong, or "E3 fine".
- **Your answer:**

---

## Part F: in a dungeon

### F1. Menu on the target-of-target frame (Finish 03.7)
- **Why:** a fix of 2026-12-23. Before it, the menu binding did nothing on that frame in a dungeon. The fix must open the right person's menu, never yours for someone else.
- **Needs:** Unit frames with "Target frame" and "Target of target" on; Click casting on.
- **Steps:**
  1. Out of combat type `/hb click list`.
  2. If a Menu binding is listed, use that one and skip step 3.
  3. If none: add a temporary one on a combination the list does not show, for example `/hb click add 3 alt-ctrl- menu`. Careful: a combination that is already listed gets replaced.
  4. In the dungeon, target a mob whose target is a party member, not you. The target-of-target frame shows that member.
  5. Use the Menu binding on that frame.
  6. Expected: that member's menu, their name at the top, with whisper, trade, inspect.
  7. Do the same once outside a dungeon.
  8. If you added a temporary binding: `/hb click list`, then `/hb click remove <its number>`, only that one.
- **Send me:** whose menu opened, inside and outside.
- **Your answer:**

### F2. A dungeon with every part on (Finish 02.16, Roundoff 06.4)
- **Why:** the real test for blocked actions: everything on, in combat, with the team.
- **Steps:** switch every part on, `/reload`, run a dungeon: whisper, open the map and windows in and out of combat. At the end type `/hb taint`.
- **Send me:** the lines and any blocked action.
- **Your answer:**

### F3. Bars on a follower in combat (Finish 06.3, 06.6)
- **Steps:** during the dungeon repeat B1 on one follower window.
- **Send me:** fine or what you saw.
- **Your answer:**

### F4. Smallest tiles (Finish 07.5)
- **Why:** the warning marks (pause, broken link) share a very small tile with names, numbers and icons.
- **Steps:** with "Follow box" on, set the Mini Heal or Simple tiles to the smallest size. Look during the run.
- **Send me:** do long names, health numbers, the aggro edge and heal-over-time icons still read with a mark on?
- **Your answer:**

### F5. Position and wings (Roundoff 02.1 part, 02.8)
- **Steps:**
  1. Inside any dungeon paste: `/run print(UnitPosition("player"))`
  2. In each wing of Scarlet Monastery (later also Dire Maul, Stratholme, Blackrock Spire) paste:
     `/run print(C_Map.GetBestMapForUnit("player"), select(8, GetInstanceInfo()))`
  3. Note any quest shown in the wrong wing or marked "(wing not known)".
  4. Once: follow a dungeon guide with the team from giver to hand-in.
- **Send me:** the lines per wing; whether the guide led to each giver, waited for the team, and agreed with the tracker and the window.
- **Your answer:**

---

## Part G: you decide (no play needed)

### G1. Dungeon arrow: build or drop (Roundoff 09.2)
- **My recommendation:** decide after F5 step 1. If the line prints nothing useful inside a dungeon, drop it. Reason: without a position inside an instance an arrow cannot be built honestly, and the dungeon guide already says what to do inside.
- **Your answer:**

---

## Later (nothing to do now)

| What | Why it waits |
|---|---|
| A real vehicle: exit button and vehicle bar (Finish 06.6, Roundoff 06.2) | you have no vehicle yet. The plan records it as pending by name. |
| Gem socketing, dual spec (Roundoff 06.2) | when you have them |
| Join or leave a raid in combat: do raid tiles and the decurse bar follow? (Finish 02.14) | when a raid happens |
| Guild repair above the limit: which chat lines, who pays the rest? (Finish 05.9) | needs a guild with a repair limit |
| The line for Interact glow (Finish 02.13) | I owe you the line first |
| `/hb cpu` a second time, in Stormwind (Finish 04.7) | after my changes that follow your first reading |
| Before-and-after look at every window (Finish 11.1, 11.3) | I ask when the remaining look changes are in |
| Guide trial on HaploBox's own quest facts, then whether QuestieDB and Zygor may go (Roundoff 02.11, 02.13) | after E1 and my facts build; steps come then |
| Rares: alert, button, pins, sharing; then uninstall RareScanner (Roundoff 03.6) | after A12 and my build |
| Profession guides: play one along its path, check the others (Roundoff 04.6, 04.8) | after A12 and my build |
| Final play, merge to main, sign-off (Finish 10.5, 10.7; Roundoff 10.8, 10.10, 10.11) | last |

## The shortest useful session

20 minutes: N1, N2 and N3, then A2. That unblocks the late bear page, the hand-in pick, the loot window and the blocked-action hunt.
