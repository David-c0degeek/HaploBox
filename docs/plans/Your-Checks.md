# Your Checks

The one file for everything in the Finish plan and the Roundoff plan that waits on you. Only open items are in it. Each says why I ask, the steps, what to send, and has a line for your answer. Where you decide something, my recommendation and its reason stand with it.

## How to use it

- Write your answer on the **Your answer:** line of the item, in this file. Paste chat lines as they are. For a screenshot, write its file name.
- Save the file and tell me "read the checks". I read the answers, record them in the plans, and take the answered items out of this file.
- Do the parts in any order. "First" is short and unblocks the most.
- Nothing here needs a mount.
- A real vehicle is in "Later"; the flight's exit button is done.
- What you skip or cannot do, name it ("B1 step 6 skipped, no stances"). I record it as pending, never as fine.
- After you switch any part on or off, type `/reload` before you rely on it.
- In both of your `/hb taint` readings one line about the chat box showed: "autoCompleteParams (HaploBox)", the same before and after a `/hb` command. Its cause is not confirmed; no blocked action was reported with it. When it shows, copy it with the rest.
- If the game shows a red error, "Interface action failed because of an AddOn" or "action blocked": write what you did just before, then type `/hb errors` and paste the text of the newest entry.

## Before you start (once per play session)

1. Type `/reload` on every character you use. The game loads the development copy by itself.
2. Type `/hb options modules` and see that the part **Error catcher** is on. Why: it records every blocked action, so I get the exact text instead of a guess.

---

## First: readings and looks

### N1. The bear bar after a powershift: one more line and the comparison (Roundoff 01.27)
- **What your lines showed:** the game said "no form", and 59 thousandths of a second later it said the cast back into bear had succeeded. You see the bear at once. But at every printed line the game's form number was still "no form", and it printed nothing more when that changed. HaploBox's bar takes its page from that form number, so it shows the normal page until the game corrects it.
- **Why I ask again:** two things are missing before I can fix it honestly. First, whether the game's own bars wait just as long (step 4; you skipped it last time, and it decides the most). Second, whether the game shows the bear earlier through another sign that I could use; the line below watches two of them (the stance button's own "active" flag, and the Bear Form buff on you).
- **Steps:**
  1. On the druid, in bear form, out of combat. Paste (it watches for 8 seconds and prints only changes):
     `/run local t,l=0 C_Timer.NewTicker(.1,function() t=t+1 local _,a=GetShapeshiftFormInfo(1) local s=GetShapeshiftForm().." "..tostring(a).." "..tostring(C_UnitAuras.GetPlayerAuraBySpellID(5487)~=nil) if s~=l then l=s print(t,s) end end,80)`
  2. Within those 8 seconds press the bear macro **once**.
  3. Copy the printed lines (a count, the form number, then true or false twice).
  4. The comparison, two minutes: `/hb options modules`, switch **Action bars** off, `/reload`. In bear, press the same macro once and watch the game's own bar. Does it also show the normal buttons for a few seconds before the bear buttons come back? Then switch Action bars on again and `/reload`.
- **Send me:** the lines, and for step 4: "the game's bar waits too" or "the game's bar is on bear at once".
- **Your answer:**

### N3. Two fixes to look at, and one line (Roundoff 01.21, 06.7)
- **Why:** both are built from your reports and have not been seen in the game. The line checks the one thing about the game I took from its documentation instead of from the game.
- **Steps:**
  1. `/reload` on the leader.
  2. In a fight, look at the damage window: the number in brackets is a whole number now ("2.6K (81)"). The total in front keeps the game's short form ("2.6K"). If you want that one without a dot too, say so.
  3. Out of combat (in combat the fix waits until the fight ends): press Esc. Move the mouse over the buttons you can click: each gets lighter under the mouse. A greyed-out button does not, on purpose. Close the menu and open it again, three times: the same every time.
  4. Paste once, anywhere:
     `/run local b=CreateFrame("Button") b:HookScript("OnEnter",function() end) local h=b:GetScript("OnEnter")~=nil b:SetScript("OnEnter",nil) print("hook is the script:",h,"left after a new script:",b:GetScript("OnEnter")~=nil)`
- **Send me:** the damage window fine or not; the menu fine or not; the printed line.
- **Your answer:**

### N4. The right-click menu and the group panel in our look (Roundoff 06.8, 06.9)
- **Why:** you found both in the game's art. They are restyled now, but both sit next to actions the game protects (Set Focus, raid markers), so I need your eyes and three clicks in a fight.
- **Steps:**
  1. `/reload`. Right-click a party frame: the menu has our dark background and thin edge. The entries, the yellow titles and the highlight still look like the game's; that is on purpose for now.
  2. In a fight: right-click a party member's frame and click **Set Focus**. It must work, with no "action blocked" message.
  3. Open the group panel at the left screen edge (the small arrow tab): dark background, **Leave Party** in our button look. In a fight: click a raid marker in it (the skull). It must work.
  4. After that open any other menu or drop-down (for example the chat tab's right-click menu, or a drop-down in the game's options): nothing missing, ticks and arrows where they belong.
- **You decide:** in the panel, the arrow tab, the "Unit / Ground" tabs and the marker buttons keep the game's look. Leave them, or restyle them too? My recommendation: leave them unless they bother you. Reason: they are the game's own icons and tabs, and every piece I restyle there is one more place close to a protected click.
- **Send me:** per step fine or what you saw; any blocked action (then `/hb errors`, newest entry); "leave" or "restyle".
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

---

## Part A: one character, anywhere

### A11. What is left of the quick probes (Roundoff 02.1, 05.1)
- **Why:** the guides need two more facts from this game version. (Done already: dungeon entrances, position outside, flight points.)
- **Steps:**
  1. Once the holiday is over and no event runs: type `/hb holidays`.
  2. With the QuestieDB addon loaded: type `/hb questfacts parity`, wait until chat says it is done, then log out.
- **Send me:** the lines of step 1, "parity done" after step 2, and which Darkmoon Faire site is up this month.
- **Your answer:**

### A12. Two more probes with a part switched on (Roundoff 03.1, 04.1)
- **Why:** the Rares part and the Profession guides are built on guesses about what the game reports. (Done: the probe at a chest. It showed that the game lists nothing for it.)
- **Steps:**
  1. With **Rares** on: type `/hb rares probe` once near a rare mob (when you meet one) and once in a town.
  2. With **Professions** on, on each character: open every profession window once, then type `/hb profdump`.
- **Send me:** the lines, and whether unlearned recipes have a colour in the profession window.
- **Your answer:**

---

## Part D: with the team (two or more characters)

### D2. Four single actions, each read on its own (Finish 02.10)
- **Why:** each action runs a spot in the code that could mark game values. Only a reading right after the one action, on a fresh reload, can tie a mark to that action. (a) the Game menu button and (c) the shared quest worked for you; their readings were not sent, so I list them again as optional.
- **Steps, the same for every letter:** `/reload`, stay out of combat, do the one action, type `/hb taint` at once, copy the lines.
  - (b) Press Esc, click **Options**. In the options window click the tab **AddOns** at the top, click **HaploBox** in the list on the left, then the button **Open HaploBox settings**. HaploBox's settings window opens.
  - (d) As leader, when a follower gets a whisper and it shows in your chat: click the name in that line. A reply draft opens in the chat box. No need to send. Say if the cursor was in another window's text field when you clicked.
  - (e) Right-click a quest in the quest tracker: the quest log opens at that quest.
  - (f) With the world map open, go to a guide step that sets a waypoint (not a quest from your log).
  - Optional, for their readings only: (a) click the **Game menu** button in the strip beside the minimap, open and close; (c) share a quest from the leader to a follower that has "accept shared quests" on, and type `/hb taint` on that follower.
- **Send me:** per letter "works" or what you saw, and its lines. A letter you cannot do stays open; that is fine.
- **Your answer:**

### D3. Skinned windows, without a special round (Finish 02.11, Roundoff 06.1)
- **You said:** there are so many windows. Agreed: no round through all of them.
- **Found so far (thank you):** the group panel at the left screen edge and the right-click menu of a unit. Both are restyled now (N4). The game menu's buttons losing their hover is fixed (N3).
- **Why it still matters:** the skins touch the game's windows. A reading after an evening shows whether anything is marked, and your eye tells me what still looks like the game's own art. Limit: such a reading cannot say which skin left a mark; if one shows, I ask a narrower round for that window only.
- **Steps:**
  1. Play an evening as usual, with the **Quest tracker** part on.
  2. When a window you open still looks like the game's own art (gold frame, parchment) instead of HaploBox's dark look, write its name down.
  3. At the end type `/hb taint` and copy the lines.
  4. Then accept a quest, see the tracker show it, and type `/hb taint` once more. Copy those lines apart from the first.
  5. Write roughly which windows you used that evening (for example "character, bags, mail, vendor, quest"), and which of them you also opened during a fight.
- **Send me:** both sets of lines, the windows you used (and which in a fight), and the ones that looked wrong. Windows you did not open stay pending; that is fine.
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

---

## Part F: in a dungeon

### F2. A dungeon with every part on (Finish 02.16, Roundoff 06.4)
- **Why:** the real test for blocked actions: everything on, in combat, with the team.
- **Steps:** switch every part on, `/reload`, run a dungeon: whisper, open the map and windows in and out of combat. At the end type `/hb taint`.
- **Send me:** the lines and any blocked action.
- **Your answer:**

### F5. One dungeon guide with the team (Roundoff 02.8)
- **Why:** your lines showed that inside Scarlet Monastery the game gives no position and no map, and that its four wings read the same. Left is the guide itself. (The same line in Dire Maul, Stratholme and Blackrock Spire is in "Later".)
- **Steps:**
  1. Once: follow a dungeon guide with the team from the quest giver to the hand-in.
  2. Note any quest shown in the wrong wing or marked "(wing not known)".
- **Send me:** whether the guide led to each giver, waited for the team, and agreed with the tracker and the window.
- **Your answer:**

---

## Part G: you decide (no play needed)

### B2. The mark of a switched-on action: wash or ring? (Finish 11.1)
- **What it is (you asked):** some actions stay "on" after you press them: Attack while you are auto-attacking, Bear Form's button while you are a bear, Prowl while stealthed, an aspect or aura. HaploBox shows that with a teal tint over the whole icon (the "wash"). It is not the dark press while you hold a button, and not the glow when an ability becomes ready.
- **Where to look:** put **Attack** on a bar, target a mob and start attacking: its button turns teal. Or look at a form or stance button of your action bar while you are in that form.
- **You decide:** keep the teal wash, or a teal ring round the icon instead?
- **My recommendation:** keep the wash. Reason: it is flat like the rest of the look and reads at small button sizes; a ring needs a second art layer and takes icon space. Change only if an icon becomes hard to read under the wash.
- **Send me:** "wash" or "ring".
- **Your answer:**

### G1. Dungeon arrow: build or drop (Roundoff 09.2)
- **What F5 showed:** inside Scarlet Monastery, the one dungeon read so far, the game gives no position ("nil nil nil 189") and no map.
- **My recommendation:** drop it. Reason: an arrow needs to know where you stand, and we have no position in Scarlet Monastery, the one dungeon read. The dungeon guide already tells what to do inside.
- **Send me:** "drop" or "build anyway".
- **Your answer:**

---

## Later (nothing to do now)

| What | Why it waits |
|---|---|
| Gatherer map (Roundoff 06.3) | it exists only in the Follower view, and you use the Main view on every character. Tell me if that changes; the steps come then. |
| A blocked action on a follower showing on the leader's `/hb errors` under the follower's name | nothing to force; say so when you see one |
| A window switch on the Desk that feels stuck (Roundoff 01.15) | when it happens: note the time, which window, and what it was doing (loading, busy city, logging out) |
| The loot window showing on the leader again (Roundoff 01.20) | it worked this time. When it shows again: a screenshot of the window before it closes, and what kind of corpse or chest it was |
| The wing line in Dire Maul, Stratholme and Blackrock Spire (Roundoff 02.8): `/run print(C_Map.GetBestMapForUnit("player"), select(8, GetInstanceInfo()))` in each wing | when you run them; another dungeon may report a map where Scarlet Monastery did not |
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

20 minutes: N1 (one paste, one press, then the two-minute comparison with the game's own bars), N3 (two looks and one paste), N4 (the menu and the panel, three clicks in a fight) and N2 at Marcy Baker. Then B2 and G1: one word each.

---

## General issues

Write anything here that fits no item: what you saw, where, and a screenshot's file name if you have one.

- (2026-12-24, from chat) The damage window showed long decimals in a fight ("2.6K (81.787878787879)"). Fixed: the number in brackets is a whole number now.
- (2026-12-24, from chat) The right-click menu on a party frame is not skinned. Built: see N4.
