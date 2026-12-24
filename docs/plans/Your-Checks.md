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

### N1. The bear bar after a powershift: what happens in the gap (Roundoff 01.27)
- **What your lines showed:** in bear the bar was on the bear page. Then one line where the game itself says "no form", with the bar on the normal page. About 29 samples later (the line samples ten times a second, so roughly 3 seconds) the game says "bear" again, and one sample later the bar is back on the bear page. So in these samples the bar's page changed together with what the game reported. The line does not show when the buttons were redrawn on the screen.
- **Why I ask again:** I do not know what happens in that gap: whether one press takes you out of bear and only a second press puts you back, whether the cast back fails, or whether the game is slow to report. This line prints the game's own form and cast events with real times.
- **Steps:**
  1. On the druid, in bear form, out of combat. Paste (it stays on until `/reload`):
     `/run local f=CreateFrame("Frame") f:RegisterAllEvents() f:SetScript("OnEvent",function(_,e,u,...) if e:find("SHAPESHIFT") or e:find("SPELLCAST") and u=="player" then print(GetTime(),GetShapeshiftForm(),e,u,...) end end)`
  2. Press the bear macro **once**. Do not press again. Wait 5 seconds.
  3. In those seconds look: is the character a bear on the screen? Do the bar's buttons change at the same moment as the character? Does red text show (for example "Not enough mana" or "not ready yet")?
  4. Only if you are still not a bear after 5 seconds: press once more.
  5. Copy the printed lines, then `/reload`.
  6. A comparison, two minutes: `/hb options modules`, switch **Action bars** off, `/reload`. In bear, press the same macro once, with the game's own bars. Does the game's bar also show the normal page for those seconds? Then switch Action bars on again and `/reload`.
- **Send me:** the lines; how many times you pressed; bear on the screen during the wait, yes or no; any red text; and what the game's own bar did in step 6.
- **What it tells me:** where to look next, not yet the fix. If the game's own bar waits as long, I look at the macro and the game's shift first; if only HaploBox's bar waits, I look at the bar.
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

### N8. The stack number in the Team buffs window (Roundoff 01.19)
- **Why:** built on your reading, never seen in the game. (The banner title you called clear; that part is done.)
- **Steps:** with Well-Rested at two or three stacks, look at the **Team buffs** window: the number sits in the icon's top right corner, the time stays at the bottom.
- **Send me:** is the number readable at that size, and in a good place?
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

## Part D: with the team (two or more characters)

### D1. Range: one more pair of lines (Finish 05.10)
- **Which row (you asked):** the row of your other character in HaploBox's **Team frame**, the list of your team with their health bars. When that character is too far away to heal, its row goes dim. That is the "faded" row.
- **Why:** I have your pair of lines from the spot where the row is dim ("general false true", "spell false"). I need the same pair from one step closer, where the row is bright again, to know that both tests can also say "in range".
- **Steps:** two characters in a party, out of combat, on the character that has the heal.
  1. Walk away from the other character until its row in the Team frame goes dim.
  2. Take one step back toward it. Wait a second until the row is bright again.
  3. Paste (put the heal you used last time in place of Flash Heal):
     `/run local u,s="party1","Flash Heal" print("general",UnitInRange(u)) print("spell",C_Spell.IsSpellInRange(s,u))`
- **Send me:** the two lines.
- **Your answer:**

### D2. Six single actions, each read on its own (Finish 02.10)
- **Why:** each action runs a spot in the code that I suspect of marking game values. The reading proves or clears each spot. One action per reload, otherwise I cannot tell which action did it.
- **Steps, the same for every action:** `/reload`, stay out of combat, do the one action, type `/hb taint`, copy the lines.
  - (a) The **Game menu** button in HaploBox's strip of small buttons down the right side of the minimap (it stands in place of the game's micro menu; the setting is "System buttons beside the minimap" under `/hb options minimap`). Click it: the Esc menu opens. Click it again: it closes. (I wrote "under the minimap" before; that was wrong.)
  - (b) Open the game's own settings, the HaploBox category, click **Open HaploBox settings**.
  - (c) On a follower with "accept shared quests" on: share a quest from the leader. The follower takes it and its quest window closes. Type `/hb taint` on the follower.
  - (d) As leader: click the name in a forwarded whisper so the reply draft opens. No need to send. Say if the cursor was in another window's text field when you clicked.
  - (e) Right-click a row of the quest tracker so the quest log opens.
  - (f) With the world map open: a guide step that sets a waypoint.
- **Send me:** the lines per letter. If an action cannot be done as written, say so; it stays open and that is fine.
- **Your answer:**

### D3. Skinned windows, without a special round (Finish 02.11, Roundoff 06.1)
- **You said:** there are so many windows. Agreed: no round through all of them.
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

### D7. Compass bar (Finish 11.1, part)
- **What it is:** part of **Gathering nodes** (off by default). A bar at the top of the screen with the directions (N, E, S, W) and the herbs and ore your team remembered within 500 yards. You asked for a choice between see-through and solid.
- **Needs:** `/hb options modules`, switch **Gathering nodes** on, `/reload`. On its settings page: **Compass bar with the nearest remembered places** ticked.
- **Steps:** on that page switch **See-through compass bar** off and on. Look at the bar over bright and dark ground.
- **Send me:** do both read well? Or "not using gathering nodes" and I take it off your list.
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
- **Your answer:** decide after F5 (recorded 2026-12-24)

---

## Later (nothing to do now)

| What | Why it waits |
|---|---|
| Gatherer map (Roundoff 06.3) | it exists only in the Follower view, and you use the Main view on every character. Tell me if that changes; the steps come then. |
| A blocked action on a follower showing on the leader's `/hb errors` under the follower's name | nothing to force; say so when you see one |
| A window switch on the Desk that feels stuck (Roundoff 01.15) | when it happens: note the time, which window, and what it was doing (loading, busy city, logging out) |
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

20 minutes: N1 (the bear gap, with its two-minute comparison), N2 and N3, then a look at N8. That unblocks the bear bar, the hand-in pick and the loot window.
