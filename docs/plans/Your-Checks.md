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

### N5. What the loot window does at an empty mob: a reading (Roundoff 01.20)
- **Why:** the loot window still flashes at a mob with nothing on it. You chose to look first ("c"). I think the flash is the game's own closing fade, but I only read that in the game's code. This reading shows what the window really does, so the next step is not a guess.
- **Steps:**
  1. `/reload`.
  2. Type `/hb lootprobe`. The chat says the reading is on.
  3. Loot three mobs that have nothing on them. Each prints a few lines starting with "lootprobe".
  4. Type `/hb lootprobe` again. The chat says it is off.
- **Send me:** the "lootprobe" lines, pasted as they are. Also one word: did you see the flash on those three, yes or no.
- **Good to know:** the reading changes nothing about looting. It is off again after a `/reload`. I take the command out once the answer is in.
- **Your answer:**

### N8. The 7 errors HaploBox caught (Roundoff 01.33)
- **Why:** you pasted two of them (Style.lua:320 and Style.lua:233, on Haplina Pureheart). Both are fixed: HaploBox tried to restyle its own pieces inside the game's buff icons at a moment the game does not allow touching them. It now leaves them alone until the game allows it. The other errors I have not seen: the saved files do not hold this session yet. (The counter adds up repeats, so 7 may be just these two.)
- **Steps:**
  1. Open `/hb errors`. If it lists anything other than Style.lua:320 and Style.lua:233, paste that text here.
  2. `/reload`, then play as usual.
- **Send me:** any other error text from step 1, or "only those two". Later: whether any Style.lua error with "forbidden object" (ClearAllPoints or SetFont, whatever the line number) came back after the reload.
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
- **Done so far:** Alchemy on one character ("46 learned ... 0 not learned"): recorded. Still open: step 1 (the rare), and `/hb profdump` for your other professions and characters, whenever you have their windows open anyway.
- **Your answer:**

---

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

### D6. The resurrection icon on the team frame, now large (Roundoff 05.18)
- **Why:** you wrote "Way too small. can be big, in the middle of the bar. large, very visible." It is rebuilt: the icon now stands on the middle of the health bar, as large as the row allows, and the "dead" text stays beside it. I could not see the game draw it.
- **Steps:** `/reload` on the characters. At the next death, resurrect the dead one with another and watch its row while the cast runs.
- **Send me:** "good", or what is wrong (still too small, covers something you need, wrong place). A screenshot helps. If you want it bigger than the row, say so.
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

### E3. The guide window as a step card (Roundoff 02.5, 04.6)
- **Why:** you wrote "Guide window still looks horrid. please take examples from other guides and how they sort it." with three example screenshots. I took their order and grouping, in HaploBox's own colours; I could not see the game draw it.
- **What it is now, top to bottom:**
  - Top row: what you follow at the left ("Alchemy", a zone, or the route's name); at the right `<`, the steps left or "Step 12 of 55" on a route, `>`.
  - A small teal label: ACCEPT QUEST, HAND IN, OBJECTIVES, LEARN, MAKE, TRAVEL and so on.
  - A large headline: the NPC to see, the quest, or the profession's step.
  - Dim, under it: where, the distance and the direction.
  - The quests in teal; each objective on its own row with the count at the right ("3/10"); a finished one dim with a tick.
  - One thin line, then the next steps, numbered, with the NPC at the right.
  - The teal-tinted block behind the step is gone.
- **Steps:** `/reload`. Open the guide window (`/hb guide window`) once on a quest step with objectives and once on the Alchemy step.
- **Send me:** a screenshot of each. Then what still looks wrong: sizes, spacing, colours, order, something missing. Also: does the Alchemy step now name the right trainer?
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
- **Noted 2026-12-25:** your eight `/hb taint` lines are recorded: all clean, except the one known line about the chat box. One thing I cannot tell from them: were they typed at the end of a dungeon run?
- **Send me:** "after a dungeon" (and which), or "not in a dungeon". And any blocked action you saw.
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

### G3. Follow a levelling route in HaploBox; HaploLeveling's own window hidden (Roundoff 11.7)
- **Why:** your line printed "1 NightElfSolo 20": HaploLeveling answers in the game, with 20 routes. And you wrote: "when haplobox is installed with the HaploLeveling addon, i don't want to see the HaploLeveling addon's own guide screens etc". That is built: while HaploBox's part **Levelling routes** is on, HaploLeveling shows nothing of its own, whatever HaploBox's guide shows. The part is off until you switch it on; the switch is kept per WoW account, so each of your accounts needs step 1 once.
- **Good to know:** while it stands by, HaploLeveling also stops taking quests by itself and stops its own team messages. HaploBox's own quest automation is not changed.
- **Steps:**
  1. On each account (one character of it is enough): type `/hb options modules` and switch on **Team in the quest log**, **Guides** and **Levelling routes**. Then `/reload`. HaploLeveling's window (the one in your screenshot, "Use your hearthstone") must be gone.
  2. Type `/hb guide on` (in case the guide was switched off on this character).
  3. Open the quest log (beside the world map). On its right edge are two side tabs: pick the lower one, **Guide**. Open the zone list there. It has a submenu **Levelling routes**. Pick its first entry (your character's own, with the hours).
  4. Follow it for a few steps. A step like "Travel on", "Learn the flight path" or "Make this inn your home" does not move on by itself yet: press **Skip** (`>`) when you have done it.
  5. To go back to the usual guide: the same list, pick **Current zone** or a zone. HaploLeveling stays hidden.
- **Send me:** is HaploLeveling's own window gone on every character after step 1; did "Levelling routes" show in the list; did the steps make sense; did they move on when you took, did and handed in a quest. Name each poor step: where and what. If there is no Guide tab or no "Levelling routes": say which is missing, and paste what `/run print(HaploLeveling and HaploLeveling.API, HaploBox.RouteGuide and #HaploBox.RouteGuide.Routes())` prints.
- **Your answer:**

## Later (nothing to do now)

| What | Why it waits |
|---|---|
| Gatherer map (Roundoff 06.3) | it exists only in the Follower view, and you use the Main view on every character. Tell me if that changes; the steps come then. |
| The error "arithmetic on local 'frameLeft'" (Roundoff 01.32) | you do not remember what set it off, and I found no path to it. When it comes again: what you did in the two seconds before, and in a fight or not |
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
