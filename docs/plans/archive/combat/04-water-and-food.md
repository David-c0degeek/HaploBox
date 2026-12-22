# 04 - Water And Food

## Goal
The team sees each member's water, food and healthstones, and the conjurer (mage, warlock) fills a trade to a teammate with that member's amount in one click.

## Integration analysis
- Existing code: Core's team stats (S message: level, XP, money, bag space, ammo; team/mixed/raid routing, throttling, StatsChanged callback), Party's stats line (bags and ammo), Alerts.lua (ammo low/out to the leader, once per crossing), SpellMacros conjure macros.
- Compared: Water Dispenser (MIT, reused with attribution: item and spell rank tables, use levels, default amounts per class, split-to-count, combat safety); no other installed addon counts team supplies. Its auto-fill on trade open is not taken: one click = one action (compliance).
- Reused: the S message gets three more fields (water, food, healthstones), as ammo did before (older builds ignore extra fields); Party's stats line; the StatsChanged callback for the low alert. Not duplicated: no second stats message or routing.
- New: Supplies.lua (module "supplies"): the counts, the text on the line, the leader's low alert, and (04.2) the trade fill.
- Fit: switchable; counts only inform, never start an action; trades never in combat.
- Risks: PM-8 to PM-11 in pre-mortem.md (trade fill).

## Boxes
- [x] **04.1** (agent) Team stock: each toon reports its water, food and healthstone counts on change; the team frame shows them; low-stock alert to the leader; tests including cold load.
- [x] **04.2** (agent) Trade fill: on a trade with a teammate, each click places one stack of that member's configured item (split to the amount still needed) or starts one conjure when stock is short; accepting the trade stays the player's own click. Before every click HaploBox re-checks the trade partner, that the trade is still the same one (closing and reopening starts over), and the bag slot and count. Never in combat; only configured items. Stock counts and team messages only inform; they never start an action. Tests.
- [x] **04.3** (product-owner) In game: the mage's trade with a team member fills itself when it opens (D015). The other checks first listed here moved to 04.4.
- [x] **04.4** (product-owner) In game, the parts of 04.3 the owner's answer did not name: Give adds one stack per click, both players accept the trade by hand, Conjure buttons usable after a fight, a low-level member gets a rank it can use, the split timing on the live client, the counts on the team frame, and that no healthstone warning is wanted (D013).

## Hindsight checkpoint
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

### Captain Hindsight (2026-12-03)
- **Keep:** one S message with three more fields instead of a second message; the counts only inform and never start an action; one trade driver per trade that takes the next step only after its last stack is seen in the slot; every Give re-checks the trade session, partner, team, window, bag slot and cursor; the conjure buttons are set only out of combat and cleared by the secure combat state; the Water Dispenser MIT notice is shipped in full (Licenses/, README credits).
- **Fix before closing:** Supplies.lua carried a plan decision ID in a comment ("(D013)"); it now reads "the owner's choice". docs/compliance.md named D015 in the trade-fill row; the ID is gone, the dated owner decision stays. A git grep for D###/PM-* outside docs/plans finds no other hit in this plan's files (desk/docs/implementation.md holds Desk's own earlier PM-* history, outside this plan). Tests 623/623.
- **Record:** D015 (trade fills itself on open) is in the decision log and docs/compliance.md; PM-8 to PM-11 calibrated in pre-mortem.md; lesson added to lessons.md.
- **Risk:** the owner's 04.3 answer confirms only that the trade fills itself; the Conjure buttons after a fight, the rank for a low-level member, the split timing, the team-frame counts and the healthstone question have no live evidence. They moved to 04.4.
- **Verdict:** DO NOT CLOSE until 04.4 is done. Then rerun this review for 04.4 only.

### Captain Hindsight for 04.4 (2026-12-04)
- **Keep:** Give re-plans from the trade slots and bags at every click; a second click now also gives the mage's reserve, and a missing kind no longer blocks the other; the team-frame counts show on the party frames.
- **Fix before closing:** none. Tests 736/736 at 39e52c0.
- **Record:** 04.4 passed: Give, both accepts, Conjure after a fight, rank and split good (owner 2026-12-03); the team-frame counts and the second Give click fixed and confirmed in game (owner 2026-12-04: "works", "Everything works"). No healthstone warning stays the owner's choice. PM-11 calibrated; CH-MISS-2 recorded.
- **Risk:** none open for this subject.
- **Verdict:** CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-02 · slice 1 · — · owner answers recorded (D013); integration analysis filled.
- 2026-12-02 · slice 2 · 04.1 · Supplies.lua (module supplies, Water Dispenser tables with MIT credit): bag counts of conjured water, food and healthstones in three new S fields (unknown vs 0 kept, values checked, held in combat when alone), team-frame text with low/out colours for who needs it, the leader's low/out warning between known counts while a mage is in the team (no healthstone warning, owner confirms in 04.3), sound event suppliesLow; README credits. Tests 493/493 (9 new; the ammo test reads its field by position now).
- 2026-12-02 · slice 3 · 04.1 · review round 1: full MIT notice shipped (Licenses/Water-Dispenser-LICENSE.txt, pointed to from Supplies.lua and README); the stats line measures its text: all counts when they fit before the gold, else only the low ones, else none, and the buffs get the measured room between; full counts in the member's unit tooltip and /hb supplies; a failed item read makes that kind unknown; mixed-party and part-off receiver tests; unused helper dropped. Tests 498/498.
- 2026-12-02 · slice 4 · 04.1 · review round 2: when auras cannot be read, the last good buff list is laid out again in the room there is now (not left in place). Tests 499/499.
- 2026-12-02 · slice 5 · 04.1 · review round 3: the kept buff list is tied to the character and unit it was read for; someone else behind the same unit gets none. Tests 500/500.
- 2026-12-02 · slice 6 · 04.2 · trade fill in Supplies.lua: Give (one stack per click, split to need, mage keeps 20 water, best rank for the partner's level, re-checks of trade session, partner, team, slots, bag slot and cursor; split and placement waits) and secure Conjure buttons disarmed by the secure state on combat entry and re-armed only after a fresh check; option tradeFill; README and design notes. Tests 512/512 (12 new).
- 2026-12-03 · slice 7 · 04.2 · review round 1: a placed stack counts only when its slot shows that item and amount (or is back in the bag, slot and cursor empty); the split wait needs the same item and count back, unlocked, cursor empty; the reserve and amounts read unlocked bag stacks (unreadable bags: no water); show, close, option, profile and team changes all go through one out-of-combat check that hides the panel and clears the buttons; Give needs the trade window shown. Tests 516/516.
- 2026-12-03 · slice 8 · 04.2 · review round 2: a placed stack is released as not placed only when its item is seen back, unlocked, in its bag slot (a failed read keeps the wait); a team trade opened with the option off is still recorded, so switching it on shows the panel; design note matches. Tests 518/518.
- 2026-12-03 · slice 9 · 04.2 · review round 3 finding (owner restarted the review count at round 1): "not placed" needs the source bag slot's whole original count back, so a split's remainder alone keeps the wait. Tests 518/518.
- 2026-12-03 · slice 10 · 04.2 · owner feedback (D015): the trade fills itself when it opens, through one driver per trade that takes the next step only after the last stack was seen in its slot (no re-entry, no timers, never for an older trade; waits for the trade window to show); Give stays for adding by hand; the mage's reserve covers water and food and is a setting (default 20). Tests 551/551.
- 2026-12-03 · slice 11 · 04.2 · review round 1: auto-fill ends for that trade when a step does anything but place a stack, or when the player clicks Give; it only waits for a stack it placed itself. Bag space is not read during a loading screen (the last reading stays). Tests 552/552.
- 2026-12-03 · slice 12 · 04.2 · review round 2: switching auto-fill (or trade fill) off ends it for the open trade; switching it on again waits for a new trade. Tests 553/553.
- 2026-12-03 · owner check · 04.3 · owner: the trade fills itself when it opens: good.
- 2026-12-03 · slice 13 · hindsight · Captain Hindsight DO NOT CLOSE: the live checks the owner did not name moved to 04.4; plan IDs removed from a Supplies.lua comment and docs/compliance.md; PM-8 to PM-11 calibrated. Tests 623/623.
- 2026-12-04 · owner check · 04.4 · owner: Give one stack per click and the reserve on a second click, counts on the team frame: works; box ticked. Captain Hindsight CLOSE.
