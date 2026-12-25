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

### N5. The loot window at a mob with nothing on it (Roundoff 01.20)
- **Why:** your seven readings all say the same: at an empty mob the game opens the loot window with nothing in it ("LOOT_OPENED true false 0") and it is closed again ("LOOT_CLOSED"). That is the order the fix expects. The lines do not tell me what your eyes saw: nothing, a short flash, or a window that stays.
- **Steps:** loot a mob with nothing on it, as before. No line to paste.
- **Send me:** one of: "no window", "flashes for a moment", or "stays until I close it".
- **Your answer:**

### N6. The game's own Lua error window stays closed (Finish 04.8)
- **Why:** your reading "1 of 1 - error - x25" shows the count works: one entry for 25 errors. You also wrote that the game's own "Lua Error" window still opens and that you do not want it. Built: while the Error catcher is on, HaploBox now keeps that window closed (it switches the game's setting "scriptErrors" off and remembers what it was). Tested outside the game only.
- **Steps:**
  1. `/reload`.
  2. Paste the same line again and wait 6 seconds:
     `/run for i=1,25 do C_Timer.After(i*0.2, function() error("hb repeat test") end) end`
  3. Type `/hb errors`: the entry is there, with x25.
- **Send me:** "no game window" or "it still opens". And one thing I still miss from last time: did the chat stay calm (one line about new errors) or fill with lines?
- **Good to know:** to get the game's window back, switch off **Hide the game's own Lua error window** in `/hb options` on the Advanced page. Switching the Error catcher off gives it back too, after a `/reload`.
- **Your answer:**

### N7. The error when you set a target icon in a fight (Roundoff 06.8, 06.9)
- **Why:** you answered how (right-click on the target frame) and that the icon appeared, so the click itself worked. What is left is which code raised the error. I have leads only (TradeSkillMaster filters system chat messages; HaploBox does not touch chat filters), nothing proven. The stack may narrow it down.
- **Steps:** only if it is no trouble. On the character that had the error, type `/hb errors`. If the entry is not there (a reload starts a new session), tick **All sessions**. Step with **<** to the entry with "secret string value". If it is gone, say so.
- **Send me:** from that entry, the error line and the Stack part only. Stop before "Locals": that part can hold chat text; leave it out, and blank anything private. Also useful: does it happen again each time you set an icon in a fight, or was it once?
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
  1. Done: the probe in a town and next to Vulgara the Insatiable. Neither probe listed a rare unit. To check how the game classifies your target: keep **Rares** on, target Vulgara or a mob you know is a rare, and run both without changing targets:
     `/run print(UnitName("target"), UnitClassification("target"))`
     then `/hb rares probe`.
  2. `/hb profdump` exists only while the **Professions** part is on; with it off, HaploBox lists its commands instead, which is what you saw. Type `/hb`, find **Professions** in the settings window, switch it on, `/reload`. Then on each character: open every profession window once and type `/hb profdump`.
- **Send me:** the printed line and the probe's lines; the profdump lines, and whether unlearned recipes have a colour in the profession window.
- **Your answer:**

---

### A13. Your own sounds for enemy players (Roundoff 05.22)
- **Why:** you wrote "Horrible sounds, please use the sounds from here: D:\sounds". HaploBox has two enemy sounds, so I took the two files that fit: `detected-nearby.mp3` (an enemy player comes near) and `detected-kos.mp3` (one from your kill-on-sight list). They are copied into HaploBox's `Sounds` folder, which the game loads. They stay on this PC only: the files have no licence with them, so they do not go into the published addon, and its standard sounds stay the game's own.
- **Steps:**
  1. Close the game completely and start it again, once. The game only finds new sound files at start; `/reload` is not enough.
  2. On one character type these two lines. Each plays its sound once when you set it:
     `/hb sound enemySeen Interface\AddOns\HaploBox\Sounds\detected-nearby.mp3`
     `/hb sound enemyKos Interface\AddOns\HaploBox\Sounds\detected-kos.mp3`
  3. That sets it for the profile the character uses, and every character on that profile. A character on another profile needs the two lines too.
- **Send me:** "both fine", or what is wrong (no sound, too often). If you want another of your six files for one of the two, name it and I copy it.
- **Your answer:**

### A14. New spell ranks on the action bars after training (Roundoff 05.24)
- **Why:** you asked for it and it is built: when you close a trainer, a "New spell ranks" window lists the spells on your bars that you now know a higher rank of, each with a switch. Tests pass, but I could not see the game do it. Two things only the game can show: whether a button tells an addon which rank it holds, and whether the spellbook names ranks as "Rank 2".
- **Steps:**
  1. `/reload`.
  2. On a character that has an old rank on a bar: type `/hb training ranks`. A window should list it ("Shadow Bolt: Rank 2 > Rank 3 (1 button)"). If the chat says "no higher rank found" although a bar holds an old rank, tell me that.
  3. Leave one row switched on and, if there is a second, switch it off. Click **Update**. The chat says how many buttons changed.
  4. Look at the bar: the switched-on spell is the new rank (hover it), the switched-off one is unchanged.
  5. Next time you train a new rank at a trainer and close the window, the offer should come by itself, without the rank you switched off. It comes only when the setting is on (Settings, Training: "After training, offer new spell ranks for the action bars") and a bar still holds a lower rank, placed directly as a spell, that you have not switched off. After you updated or kept everything, no window is the right result.
- **Send me:** "works", or what is wrong: nothing listed, a wrong spell listed, the chat says "not confirmed" or "left as before", or the offer does not come after a trainer. The chat line helps.
- **Your answer:**

## Part D: with the team (two or more characters)

### D2. Two single actions, each read on its own (Finish 02.10)
- **Why:** each action runs a spot in the code that could mark game values. Only a reading right after the one action, on a fresh reload, ties a mark to that action. Done: (a), (b) and (c) work. Off the list: (e), it needs HaploBox's quest tracker, which you do not use.
- **Steps, the same for both:** `/reload`, stay out of combat, do the one action, type `/hb taint` at once, copy the lines.
  - (d) As leader, when a follower gets a whisper and it shows in your chat: click the name in that line. A reply draft opens in the chat box. No need to send. Say if the cursor was in another window's text field when you clicked.
  - (f) The guide sets the game's waypoint (the pin on the world map) while the map is open. First look: type `/hb`, find **Guide arrow** in the settings. Is **Also use the game's waypoint** ticked?
    - Not ticked (and the Guide arrow part is on): answer "not ticked" and skip (f). The guide then never sets the game's pin, so there is nothing to read. Do not tick it for my sake.
    - Ticked, or the Guide arrow part is off:
      1. `/reload`. Type `/hb guide window`. The guide window opens.
      2. Press M. Leave the world map open.
      3. In the guide window click the small **>** button (Skip step). The guide moves to its next step.
      4. Look at the map: did a waypoint pin appear or jump to a new place? Only then the reading counts. If not, say "no pin" (a step for a quest in your log sets none).
      5. Type `/hb taint` and copy the lines.
      6. Click the small **<** button (Undo last skip), so your guide is as before.
- **Send me:** per letter "works" or what you saw, and its lines; for (f) also "not ticked", "no pin" or "pin moved". A letter you cannot do stays open; that is fine.
- **Your answer:**

### D3. Skinned windows, without a special round (Finish 02.11, Roundoff 06.1)
- **You said:** there are so many windows. Agreed: no round through all of them.
- **Found so far (thank you):** the group panel at the left screen edge and the right-click menu of a unit. Both are restyled, and you accepted the menu's look ("amazing."). The game menu's buttons losing their hover is fixed and seen by you. A blocked action from either: see Later.
- **Why it still matters:** the skins touch the game's windows. A reading after an evening shows whether anything is marked, and your eye tells me what still looks like the game's own art. Limit: such a reading cannot say which skin left a mark; if one shows, I ask a narrower round for that window only.
- **Steps:**
  1. Play an evening as usual, with the **Quest tracker** part on.
  2. When a window you open still looks like the game's own art (gold frame, parchment) instead of HaploBox's dark look, write its name down.
  3. At the end type `/hb taint` and copy the lines.
  4. Then accept a quest, see the tracker show it, and type `/hb taint` once more. Copy those lines apart from the first.
  5. Write roughly which windows you used that evening (for example "character, bags, mail, vendor, quest"), and which of them you also opened during a fight.
- **Send me:** both sets of lines, the windows you used (and which in a fight), and the ones that looked wrong. Windows you did not open stay pending; that is fine.
- **Your answer:**

---

### D6. The resurrection icon on the team frame (Roundoff 05.18)
- **Why:** you asked for it and it is built: while someone resurrects a group member, that member's row shows the game's resurrection icon where the health text is. Tests pass, but I could not see the game draw it.
- **Steps:** `/reload` on the characters. When one of the team is dead, resurrect it with another and watch the dead one's row on the team frame while the cast runs. No need to die on purpose: the next death will do.
- **Send me:** "icon shows" or "no icon"; whether "dead" is back after a cancelled cast; and if it looks too small, too big or odd, a screenshot. If you see one cast in a fight (a druid's rebirth), say what showed.
- **Your answer:**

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
- **Noted 2026-12-24:** "so far so good." What I still need is the `/hb taint` lines typed at the end of a dungeon run.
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

### G2. Remove the bag click probe? (Roundoff 01.6)
- **What it is:** a temporary watcher in the bag window. When a right-click on a bag item was not handled by the game, it printed an orange "bag probe" line in chat. It was added to find the blocked right-click after a bank visit, and you asked to keep it until that was settled.
- **Where it stands:** the cause was fixed, and your answer on right-clicks after bank visits was "all seems okay now".
- **My recommendation:** remove it. Reason: it found what it was for, and it hooks every bag slot's clicks for nothing now. If the fault ever comes back I can put it back in a few minutes.
- **Send me:** "remove" or "keep".
- **Your answer:**

---

### G3. Three inputs of the route data without a clear licence (Roundoff 11.9)
- **Why:** HaploBox is now under GPL-3.0, as you decided, and the route data can come in. Before importing I read the licence of every input the routes are built from. Polestar's data carries a GPL-3.0 statement from its publisher. Factoruide's travel links sit in two files that neither of its licence statements names (its code is MIT, its database GPL-3.0), which I still have to verify. Three direct inputs are not settled, and your wish alone cannot settle another author's rights:
  1. **Questfarer's database** (who gives a quest, where, for which race and class). It says it comes from QuestieDB "under the GPLv3 terms it allows".
  2. **QuestieDB's drop rates and area table.** QuestieDB's own licence file says: when in doubt, treat its older content as "all rights reserved", because not every past contributor agreed to a licence.
  3. **The "is this quest live" filter.** It counts how many other guides use a quest, and some of those guides are paid. Only the choice of quests reaches HaploBox, no text and no count, but the choice was learned from them.
- **The choices:**
  - **a. Regenerate the routes without those three (my recommendation).** Your other session rebuilds the routes from Polestar's data, Factoruide's travel links and the game's own tables only, and I import that. That removes the three direct inputs. Three things remain to check after it, before I import: what Polestar's own data rests on (its notice also credits QuestieDB and one GPL-2.0 database), which terms cover Factoruide's travel files (else boats, zeppelins and portals are left out), and how many quests the routes lose. These checks are still pending.
  - **b. Wait.** The import waits until a published licence text is found that covers the three. I do not contact authors (your rule), so this may wait long.
- **Also yours to say, separately:** whether the plan's rule itself should change (today: proprietary, unlicensed and paid-guide sources stay out). Changing the rule would only change our plan; it would not give us anyone's permission.
- **Send me:** a or b. For a: tell your other session "rebuild the routes from Polestar, Factoruide and client tables only; no Questfarer, no QuestieDB files, no corpus filter", and tell me when it is done.
- **Your answer:**

## Later (nothing to do now)

| What | Why it waits |
|---|---|
| Gatherer map (Roundoff 06.3) | it exists only in the Follower view, and you use the Main view on every character. Tell me if that changes; the steps come then. |
| A blocked action on a follower showing on the leader's `/hb errors` under the follower's name | nothing to force; say so when you see one |
| A window switch on the Desk that feels stuck (Roundoff 01.15) | when it happens: note the time, which window, and what it was doing (loading, busy city, logging out) |
| The wing line in Dire Maul, Stratholme and Blackrock Spire (Roundoff 02.8): `/run print(C_Map.GetBestMapForUnit("player"), select(8, GetInstanceInfo()))` in each wing | when you run them; another dungeon may report a map where Scarlet Monastery did not |
| Set Focus from a skinned right-click menu, or a raid marker from the group panel's buttons, refused in a fight (Roundoff 06.8, 06.9; a marker from the target frame's right-click menu worked on 2026-12-24) | nothing to force. If the game ever says "action blocked" there: `/hb errors`, newest entry |
| A real vehicle: exit button and vehicle bar (Finish 06.6, Roundoff 06.2) | you have no vehicle yet. The plan records it as pending by name. |
| Gem socketing, dual spec (Roundoff 06.2) | when you have them |
| Join or leave a raid in combat: do raid tiles and the decurse bar follow? (Finish 02.14) | when a raid happens |
| Guild repair above the limit: which chat lines, who pays the rest? (Finish 05.9) | needs a guild with a repair limit |
| The line for Interact glow (Finish 02.13) | I owe you the line first |
| Before-and-after look at every window (Finish 11.1, 11.3) | I ask when the remaining look changes are in |
| Guide trial on HaploBox's own quest facts, then whether QuestieDB and Zygor may go (Roundoff 02.11, 02.13) | after E1 and my facts build; steps come then |
| Rares: alert, button, pins, sharing; then uninstall RareScanner (Roundoff 03.6) | after A12 and my build |
| Profession guides: play one along its path, check the others (Roundoff 04.6, 04.8) | after A12 and my build |
| Final play, merge to main, sign-off (Finish 10.5, 10.7; Roundoff 10.8, 10.10, 10.11) | last |

## The shortest useful session

2 minutes: N2 at Marcy Baker, and G2 (one word). N5 comes by itself while you play.

## General issues

Write anything here that fits no item: what you saw, where, and a screenshot's file name if you have one.

- (2026-12-24, from chat) The damage window showed long decimals in a fight ("2.6K (81.787878787879)"). Fixed: the number in brackets is a whole number now.
- (2026-12-24, from chat) The right-click menu on a party frame is not skinned. Built and accepted ("amazing.").
