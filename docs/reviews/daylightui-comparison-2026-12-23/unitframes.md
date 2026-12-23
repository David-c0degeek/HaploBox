> Study notes of 2026-12-23, read from source at DaylightUI 3.0.4 (75b146e8) and HaploBox df8bada. Nothing here was run or checked in the game; lines marked UNVERIFIED were inferred. Techniques are described in our own words; DaylightUI is all rights reserved and none of its code, art or layouts is reproduced.

# Unit frames: DaylightUI (THEIRS) vs HaploBox (OURS)

Read-only study, 2026-12-23. THEIRS = D:/repos/DaylightUI v3.0.4 (all rights reserved: techniques described in own words, identifiers and file:line only). OURS = the HaploBox tree. Client contracts checked in D:/repos/HaploBox-refs/clones/wow-ui-source-forever where stated.

Paths: `UF/` = DaylightUI/DaylightUI_UnitFrames/. Core files sit in DaylightUI/.

**How much was read.** Read in full or in the load-bearing parts: UF/Group.lua (all 910 lines), UF/UnitFrames.lua (outline of all 7056 lines; bodies of 3771-3810, 4249-4410, 4714-4768, 5428-5500, 5763-5809, 6097-6142, 6263-6685, 6755-7000), UF/Units.lua 505-885, UF/ClickCast.lua 395-524, UF/Blizzard.lua 1-110, UF/Module.lua, UF/Defaults.lua 1-60, Health.lua (all), CONTRIBUTING.md (all), tests/test_uf_speed.lua (head + every test's intent), tests/test_lag.lua 1-45, tests/test_group.lua 845-875 and test names. For the other files (Swing, CastBar body, Personal, DruidBars, Leader, Pull, Moments, HealLook, Combo, Happiness, Arena, PartyPets, PartyTargets, PartyCasts, RaidPets, Texts, TestMode, Sweep, Options, Dots, DotsDraw, Dodges, Interrupt, Threat, Weapons, Spots, PrivateAuras) only the file header, the function outline and greps were read: statements about them are marked **(header)** and their bodies are UNVERIFIED.

---

## 1. Inventory: what THEIRS does

| Feature | Where | Notes |
|---|---|---|
| Single frames: player, target, target of target, pet, focus (+ focustarget, pettarget) | UF/Units.lua:1168 (ns.Build), UF/UnitFrames.lua:1020 (UF.Create), 1066 (UF.Build) | One builder for every frame and group tile; a "spec" table says which parts a frame has. Secure unit button + the game's pingable template (UnitFrames.lua:1018). Unit watch for show/hide (Units.lua:225). |
| Party frames | UF/Party.lua (197 lines), UF/Group.lua | Thin wrapper over the group engine. Can show solo, hide self, step aside for raid tiles. |
| Raid frames, 10/20/40 setups | UF/Raid.lua:100-230 (sizes, Follow 10, own spot per size), Group.lua | One header, or one header per raid group for "group, then role" (Group.lua:498-505). |
| Raid pets | UF/RaidPets.lua **(header)** | Game's pet group header template through the same engine (Group.lua:85 opts.template). |
| Party pets / party targets / party cast bars | UF/PartyPets.lua:160, UF/PartyTargets.lua:157, UF/PartyCasts.lua **(header)** | Child secure buttons that take the parent's unit plus a suffix, shown by unit watch; cast bars follow the tile's unit. |
| Enemy flag carriers (arena tokens in battlegrounds) | UF/Arena.lua **(header)** | Fixed-unit secure buttons + unit watch. |
| Group sorting | Group.lua:33-43 (SORT_ATTRS), 514-523 (SetSort), 526-572 (ApplyDirection) | By group, role, class, name, group-then-role; grow up/left/center; tiles per line; groups shown 1..n. All header attributes. |
| Health bar, text formats, gradient colour | Health.lua:145-160, 229-254; UnitFrames.lua:5763-5809 | Client does every number (percent, short, missing, hide-at-full, colour by curve). |
| Heal prediction, absorbs, overshield, heal absorbs, split "my heals / others" | UnitFrames.lua:4249-4410 | Client's heal prediction calculator, one per frame. |
| Incoming heal looks (glow tip, flow) | UF/HealLook.lua **(header)** | Optional, built only when picked. |
| Power bar, druid alt mana, cost preview, free power bar, "ribbon" line | UnitFrames.lua:5921-6095, 6816-6939; UF/PowerBar.lua **(header)** | Own power polled, others evented with a shared glide driver. |
| Ghost bar (lost health lingers) | UnitFrames.lua:5476-5760 | Hidden helper bar keeps the old value; no Lua per frame. |
| Range fade | UnitFrames.lua:6526-6680; Units.lua:519-546 | Class heal spell range first, UnitInRange fallback; one shared ticker at 0.2 s (UnitFrames.lua:6255). |
| Out-of-combat fade, "only at full health/mana" | UnitFrames.lua:6328-6486 | Curves evaluated by the client so secret health/mana decide the alpha. |
| Threat: aggro glow on tiles, threat % tag on target, portrait ring fill | UnitFrames.lua:4529-4768; Threat.lua **(header)** | Plain state where readable; secret "is tanking" flag passed to boolean setters. |
| Portraits: class icon, NPC icon sets, 2D face, 3D model, shapes, rings, backdrop card | UnitFrames.lua:2588-3600 (outline only) | Very large (about 1000 lines). |
| Status icons: leader, resting, combat, PvP + timer, level badge, role, ready check, summon, rez, raid marker | UnitFrames.lua:4770-5430, 6229; Units.lua:719-800 | Each batched to one pass per frame. |
| Auras: target/player/focus/pet rows, group tile aura groups, aura lists (hide / show-only) | UF/Auras.lua:473-535, UF/AuraGroups.lua, UF/AuraLists.lua **(header)** | Client aura containers (CustomAuraContainerTemplate, Auras.lua:513); addon never reads an aura. |
| Dispel corner icon, tile tint, glow | UF/GroupParts.lua:166-400 | Same container technique. |
| Heal indicators (coloured squares per HoT/shield) | UF/Indicators.lua, UF/HealSpells.lua **(header)** | One container per square, matched by spell id by the client. |
| Private (boss) auras on tiles | PrivateAuras.lua:23-112, UF/GroupPrivate.lua | Anchors lent to the client; changes wait for combat end. |
| Cast bars: player, target, focus, party; interrupt-ready mark; channel ticks; instant-cast flash; craft batches | UF/CastBar.lua (2181 lines; greps only), Interrupt.lua **(header)** | Fill driven by the client's duration object (CastBar.lua:2148-2151). |
| Swing timers (main, off, ranged; queued next-swing attack; hunter wind-up) | UF/Swing.lua (1926 lines) **(header)** | PLAYER_SWING + C_SwingTimer, no combat log. |
| Combo points | UF/Combo.lua **(header)** | One tiny bar per pip spanning (i-1, i) so a secret count still fills. |
| Druid form bars with a Furor model | UF/DruidBars.lua, UF/FormModel.lua **(header)** | |
| Hunter pet happiness | UF/Happiness.lua **(header)** | |
| Personal resource display under the character | UF/Personal.lua **(header)** | Position derived from the camera. |
| DoT damage-left veil + "will die" skull on target | Dots.lua, DotsDraw.lua **(header)** | Learns DoTs from own casts and hit rhythm. |
| Overpower window (Dodges), weapon enchants (Weapons), piece placement math (Spots) | Dodges.lua, Weapons.lua, Spots.lua **(header)** | Shared with nameplates/procs. |
| Click-casting + spellbook binder + options page | UF/ClickCast.lua, UF/ClickBinder.lua, UF/ClickCastPage.lua | Per character, per talent set; steps aside for Clique. |
| Leader drawer (ready check, role check, pull, markers), pull countdown | UF/Leader.lua, UF/Pull.lua **(header)** | Secure marker buttons; secure snippet toggles the card in combat. |
| Arrival animation, fight "moments" lights | UF/Arrive.lua, UF/Moments.lua **(header)** | Only non-protected pieces move. |
| Test mode, samples, look sweep | UF/TestMode.lua, UF/Sample.lua, UF/Sweep.lua; Group.lua:744-910 | Plain (non-secure) sample tiles, built on first use. |
| Hiding Blizzard frames | UF/Blizzard.lua:1-110 | Park under a hidden frame, no hooks; waits for Edit Mode close and combat end. |
| Plugin API over frames | UnitFrames.lua:6999-7056 | Parts table, claims, repainter. |
| Extra text slots per frame | UF/Texts.lua **(header)** | |

---

## 2. How THEIRS does it

### 2.1 Architecture
- Module addon registered with the core (UF/Module.lua:6): a list of named parts (the module turns itself off if a file is missing), `defaults`, `options`, OnEnable, OnSettingChanged(path), OnSettingsChanged(paths) for batches, OnStyleChanged.
- One frame builder (UF.Build) driven by a spec table; group tiles, party buttons, pets, arena carriers and samples all pass through it. Single dispatch table UNIT_EVENTS (UnitFrames.lua:6781-6807) maps event to updater; UF.Wire sets one OnEvent per frame (6947).
- Group engine (Group.lua): Group.New(opts) with about 25 option fields (Group.lua:63-91); Raid/Party/RaidPets are option sets. Holder (plain, movable) + secure header(s) + lazily built sample tiles.

### 2.2 Secure group headers (the part asked for)
- Header: SecureGroupHeaderTemplate, child template = secure unit button + pingable (Group.lua:420-421).
- initialConfigFunction snippet (Group.lua:49-61) runs in the restricted environment for each new child: sizes it from header attributes unitWidth/unitHeight, sets wildcard click types (target, togglemenu), registers with Clique's header when present, then calls back into Lua with the child's name (CallMethod). Client contract confirmed: Blizzard_RestrictedAddOnEnvironment/SecureGroupHeaders.lua:115.
- **Make ahead, dress late** (Group.lua:671-708, 223-324): children are forced into existence out of combat by setting startingIndex to a negative number and back (contract: SecureGroupHeaders.lua:141-160), because their note says the client skips initialConfigFunction for a child born in combat (UNVERIFIED by me in client source). The child stays "bare" (sized, clickable) and is only fully built ("dressed") when it first gets a unit, in combat too, since building touches nothing protected; aura container layout is repeated after combat (Group.lua:307-318). Two spare tiles are dressed ahead on a 1 s timer, never in combat (Group.lua:448-483). Stated reason: dressing one tile costs about 60 ms (Group.lua:223-225, their figure).
- Unit rebinding: HookScript on OnAttributeChanged for "unit" (Group.lua:231-254). Ignores a same-value set (the header re-sets it on every roster update), re-registers unit events, re-points aura containers, redraws, and stores a "who" id so the later roster pass can skip unchanged tiles.
- Same token, new person: roster pass compares a plain id per token (GUID, else name-realm; Units.lua:557-568) and fully redraws only changed tiles (Units.lua:801-855). Also redraws every tile after a loading screen (Units.lua:869-883).
- Visibility: state driver on unit-token existence, not on the group conditional (Group.lua:24-30, 710-728). Their claim: the [group] conditionals keep the value from the start of combat, unit tokens do not. Tested only against their own fake client (tests/test_group.lua:862). **UNVERIFIED in the real client.**
- Layout changes: header keeps old anchors on children (it never clears points), so after any attribute change they clear every child's points and poke an attribute to force a fresh layout (Group.lua:611-630). Sort changes set order before groupBy and remove in reverse so a shown header never groups without an order (Group.lua:510-523).
- Click-cast on children born in combat: header attributes `_initialAttribute-<name>` + `_initialAttributeNames` are copied onto each new child by the client (ClickCast.lua:395-403; contract confirmed SecureGroupHeaders.lua:124-127). `_ignore` is set while writing so the header does not re-layout per attribute (ClickCast.lua:396-403).
- Party pets/targets: child secure button with useparent-unit + unitsuffix, shown by unit watch, so header sorting carries them in combat (PartyPets.lua header + :160).

### 2.3 Secret values
- Rule (CONTRIBUTING.md:44-54): secrets may go into widget setters and client formatters, never into a compare, arithmetic, truth test or table key. A CLI (tools/api.lua) says per API whether returns can be secret.
- Health: UnitHealth goes straight to the bar; text through the client's formatters; percent via UnitHealthPercent with a scale curve; "hide at full" via an alpha curve (Health.lua:109-140); gradient colour via a colour curve (Health.lua:229-254).
- Dead/ghost/offline: each flag is checked for secrecy first; a secret flag counts as "not set" and the unit is drawn as it is (UnitFrames.lua:5435-5465).
- Range: answer cached per frame as "none / unchecked / read"; a secret boolean is handed to SetAlphaFromBoolean (UnitFrames.lua:6560-6600, 6641-6675).
- Alpha from a secret poisons read-back: after a secret-driven alpha the client gives addon code no effective alpha for children, so they never read alpha back and keep a record of how each frame was painted (paintHow) to mirror it onto 3D models, which ignore parent alpha (UnitFrames.lua:6271-6313, 6626-6638).
- "Only at full health/mana" fades: curves with a step at 0.999, cached per (alpha, cap) pair (UnitFrames.lua:6332-6392).
- Heal prediction: calculator object with clamp modes set once; outputs only go to bars; overshield visibility by SetAlphaFromBoolean (UnitFrames.lua:4287-4386). No `x and a or b` on amounts (4366).
- Threat: plain state used when readable; on a boss only the secret "is tanking" flag is forwarded to setters (UnitFrames.lua:4739-4752).
- Class hidden in instances/battlegrounds: resolve the unit to a group token and read the class there, cached for the current frame time (UnitFrames.lua:3771-3806).
- Auras: no aura is read at all; the client's containers filter (dispellable, mine, spell-id lists) and draw (Auras.lua:473-535). Identity filters only work where the client allows it (AuraLists.lua header).
- Cast bars: duration object from UnitCastingDuration/UnitChannelDuration into SetTimerDuration (CastBar.lua:2148-2151); not-interruptible colour via a boolean colour setter (CastBar.lua:1071).
- Interrupt mark: hidden status bar whose range is the cast and whose value is the cooldown end; the mark rides its edge (Interrupt.lua header). Combo pips: one bar per pip (Combo.lua header).

### 2.4 Combat lockdown
- DUI.AfterCombat(fn, key) (Core.lua:776) keyed so repeats collapse; DUI.AfterRestrictions for client-made aura buttons (Core.lua:818).
- Everything protected (header attributes, sizes, hit rects, RegisterForClicks, state drivers, unit watch, private aura anchors) is tagged "Protected, out of combat only" in comments and called through AfterCombat (e.g. Group.lua:256-260, 632).
- Preview in combat: real header goes to alpha 0 (allowed in combat), samples are plain frames (Group.lua:730-736).

### 2.5 Idle cost and throttling
- Unit events registered per frame per unit with RegisterUnitEvent (UnitFrames.lua:6810-6814), so the client filters.
- UNIT_POWER_UPDATE is deliberately not wired; only UNIT_POWER_FREQUENT, with a value-only updater (UnitFrames.lua:6784-6789, 5998).
- Own power polled at 0.05 s; others at 0.25 s through one shared OnUpdate driver that also steps gains smoothly; nothing polled when the power bar is hidden (UnitFrames.lua:6816-6939).
- One range ticker for all frames, 0.2 s, only shown frames; in-group answer cached per roster generation (Units.lua:519-546; UnitFrames.lua:6505-6524).
- Burst coalescing with one generic "run once next frame" queue (Units.lua:570-584) for threat, status, roles, ready check, summons, rez, roster, markers. Threat pass only touches tiles whose own unit fired (Units.lua:674-701).
- Tile heal prediction read once per frame per tile (UnitFrames.lua:4388-4409); skipped redraws when threat level/percent unchanged (4714-4768) and when flags that matter did not change (6097-6139).
- Stateless iterator over every tile to avoid a closure per walk (Group.lua:98-115).
- Sample tiles built on first use (Group.lua:788-808).

### 2.6 Settings, defaults, options
- Defaults: one big nested table per frame key (Defaults.lua:52+); fixed "slots" for optional texts/aura groups so every option row has a default (Defaults.lua:13-37).
- Options: declarative rows `{ type, key, label, desc, min, max, disabled }` in ns.OPTIONS (Options.lua:2816-2843, 3755 lines); the options window draws and searches them.
- Setting change gives a path; module decides how wide a redraw is (Module.lua:15-33). Raid sizes map page keys to per-size keys (Raid.lua:153).
- Upgrade steps for saved settings (UF/Upgrade.lua, 853 lines) with tests (test_group.lua:228-627).

---

## 3. OURS: the equivalent in HaploBox

| Area | Where | How it differs |
|---|---|---|
| Kit | UnitKit.lua (703 lines) | Bars, painters, secure unit button, aura row, cast driver, Blizzard hide/park. Documented in docs/code-rules.md:99. |
| Single frames | UnitFrames.lua (637 lines): build :268, apply :513, events :581-636 | Player, pet, target, ToT, focus. Events registered globally through the module (Core.lua:1807, addEvent :1795-1800) and routed by unit to paintUnit (:592-594). ToT by a 0.2 s ticker that always runs (:631, totTick :574). Unit watch (:523). |
| Team frame (party + raid) | Party.lua (1754 lines) | Multibox-first: follow box, XP/bags/gold strip, team totals, AWAY rows, stale rows. Header sorted by NAMELIST in team order (:1185-1189); raid header by group (:1204-1209). |
| Header children | Party.lua:1142-1180 | No initialConfigFunction. All rows made out of combat by the same negative startingIndex trick (:1159-1161), then fully built at once (createRow) and bound via OnAttributeChanged "unit" (:1175-1177, bindKid :1130). Falls back to direct rows when the template is missing or the fill fails (:1164-1168). |
| Visibility | Party.lua:1312, 1343, 1391; Dispels.lua:513, 529 | State drivers on [group:raid]. |
| Health paint | UnitKit.lua:42-83 | Bar takes raw values; text by plain math when readable, else client percent / missing-health formatters. Offline/dead via HB.Call (secret answers give nil). |
| Power | UnitKit.lua:87-96; Party.lua:1634 | Both UNIT_POWER_UPDATE and UNIT_POWER_FREQUENT wired for rows; every power event re-reads type, colour, max and value. |
| Range | UnitKit.lua:180-192; Party.lua:1656-1666 | UnitInRange only; secret answer to SetAlphaFromBoolean. 0.5 s ticker that also repaints health on every shown row. |
| Threat | Party.lua:592-600 | Aggro edge on Mini Heal tiles only; secret gives no edge. |
| Incoming heals | Indicators.lua:14-25 | UnitGetIncomingHeals into a clipped bar. No absorbs, no overshield, no per-frame coalescing. |
| Cast bars | UnitKit.lua:395-545; CastBars.lua | Readable casts: own OnUpdate tick with numbers; hidden casts: client timer (SetTimerDuration :490) on an overlay bar. Interrupt/failed flash with the game's own cast-id test (:470-478). Two colour objects created per hidden non-interruptible cast (:502-503). |
| Click-cast | ClickCast.lua (587), ClickBind.lua (367) | Own frames plus Blizzard's unit frames with save/restore of each key (:224-280); takes frames out of ClickCastFrames while it has bindings; reports conflicts with Blizzard click bindings (:308-330). One list per character (no per-talent-set list). |
| Dispels | Dispels.lua (614) | Client aura containers for colours (same technique as theirs), plus a decurse bar: secure header by name with pre-bound cure per mouse button. Hides a cue when the unit behind a row changed in combat (:259-269). |
| Auras | Auras.lua (784); UnitKit.lua:318-380 | Kit aura rows drawn by the client; HoT icons, buff watch and debuff windows read auras when readable and remember buffs in combat (:95). |
| Pets | Pets.lua (242); Party.lua:1217-1316 | Pet tiles via a pet header; pet state shared over addon messages. |
| Death | Death.lua (117) | Team release/rezz buttons. No equivalent in theirs. |
| Blizzard frames | UnitKit.lua:592-703 | Hide (permanent until reload) and Park (reversible, events kept), both wait for combat end and Edit Mode close. |
| Coalescing | Core.lua:118 HB.NextFrame; Party.lua:1642 | Used for roster layout only. |
| Settings | flat keys (teamShowBuffs, ufCombo ...) in HB.db; SettingChanged callback with key lists (Party.lua:1723-1736) | No nested paths, no upgrade steps (project rule: no legacy before first stable). |
| Tests | tests/test_unit_frames.lua (54), test_unit_kit.lua (9), test_header.lua (20), test_raid.lua (18), test_frame.lua (9), test_castbars.lua (29), test_clickcast.lua (31), test_clickbind.lua (18), test_dispels.lua (34), test_auras.lua (39), test_indicators.lua (9), test_pets.lua (12), test_death.lua (8), test_healer.lua (22), test_mini.lua (11), test_blizzparty.lua (5) | Secrets are plain values listed in a table (tests/stubs.lua:9-11, :42): arithmetic and compares on them succeed in tests. |

Size: ours about 6.1k lines for this area; theirs about 36.5k in the module plus about 3.2k core.

---

## 4. Verdict table

| Feature | Verdict | Reason and evidence |
|---|---|---|
| Secure header for party/raid, children made before combat | equal | Same startingIndex technique both sides (Group.lua:679-688; Party.lua:1158-1162). |
| Cost of creating 40 tiles | theirs better (for their heavy tiles); ours fine | Theirs dresses on first unit + 2 spares (Group.lua:223-324, 448-483). Ours builds 40 at once (Party.lua:1172-1178) but our row is far lighter. No stall measured on our side: UNVERIFIED either way. |
| Click actions on a child born in combat | equal in effect | Theirs: snippet + _initialAttribute copy (Group.lua:49-61; ClickCast.lua:395-403). Ours: no child is ever born in combat; test "a header row the game made but HaploBox did not set up cannot be clicked" (tests/test_header.lua:198). |
| Header visibility when the group changes in combat | theirs better if their client claim holds | Unit-token conditions (Group.lua:24-30) vs our [group:raid] (Party.lua:1343, 1391). Claim UNVERIFIED in the real client. |
| Same token, new person | equal | Theirs who-id compare (Units.lua:826-855); ours bindKid + stale rows (Party.lua:1130-1138, 524-555; tests/test_header.lua:150, 162). |
| Unit event routing | each has a point | Theirs per-frame RegisterUnitEvent: client filters, but they had lost-event bugs after slot moves and loading screens and now re-register on roster/world entry (Units.lua:801-883; CHANGELOG.md:262, 569). Ours global events + unit map (Party.lua:1690-1707): never loses a registration, pays a Lua dispatch for every unit in the world. |
| Power updates | theirs better | One event, value-only path (UnitFrames.lua:6784-6789). Ours two events, full repaint each (Party.lua:1634; UnitKit.lua:87-96). |
| Health text under secrets | equal | Both use client formatters and curves (Health.lua:145-160; UnitKit.lua:57-82, 101-145). Theirs offers more formats. |
| Dead/offline/ghost under secrets | equal | Both treat a secret flag as unknown (UnitFrames.lua:5435-5465; UnitKit.lua:49-50). Theirs also separates ghost and feign death. |
| Range fade | theirs better | Heal-spell range, cached group test, pets handled (UnitFrames.lua:6526-6600). Ours UnitInRange only (UnitKit.lua:180-192). |
| Out-of-combat / full-health fade | missing in ours | UnitFrames.lua:6328-6486. Not asked for in HaploBox. |
| Heal prediction | theirs better | Calculator, overheal cap, split mine/others, per-frame coalescing on tiles (UnitFrames.lua:4287-4409). Ours one bar (Indicators.lua:14-25). |
| Absorbs / overshield / heal absorbs | missing in ours | UnitFrames.lua:4326-4386. Low relevance in classic content (shields exist, heal absorbs rare). |
| Threat on tiles | equal | Same status 2/3 rule (UnitFrames.lua:4728-4733; Party.lua:592-600). Theirs skips unchanged repaints and batches. |
| Threat % tag on target | missing in ours | UnitFrames.lua:4739-4768. |
| Cast bars: hidden (secret) casts | equal | Both use the client timer (CastBar.lua:2148-2151; UnitKit.lua:486-512). |
| Cast bars: readable casts | theirs simpler in principle | They always use the duration object; we run a Lua tick with numbers when readable (UnitKit.lua:440-446) to show a time text. Ours shows remaining seconds without a formatter; fine. |
| Interrupt-ready mark, channel ticks, instant flash, party cast bars with modes | missing in ours (party cast bar exists, slim) | Interrupt.lua header; CastBar.lua. |
| Swing timers | missing in ours | UF/Swing.lua. |
| Click-casting on own frames | equal | Both write type/spell attributes out of combat, binder over the spellbook without touching it (ClickCast.lua; ClickBinder.lua header; ours ClickCast.lua:143-183, ClickBind.lua). |
| Click-casting on Blizzard's frames with restore | missing in theirs | Ours ClickCast.lua:191-280. Theirs hides Blizzard's frames instead. |
| Per-talent-set binding lists | missing in ours | ClickCast.lua header (clickCast[1|2]). |
| Dispel colours without reading auras | equal | Both client containers (GroupParts.lua:166-400; Dispels.lua:132-270). |
| Decurse bar with pre-bound cures | missing in theirs | Dispels.lua:296-545. |
| Heal indicators (HoT squares) | theirs better in combat | Client matches spell ids so it works under restrictions (Indicators.lua header). Ours reads auras and shows unknown/remembered in combat (Auras.lua:95-117, 172-200). |
| Private boss auras on tiles | missing in ours | PrivateAuras.lua:82-112. We park Blizzard's party/raid frames (Party.lua:1554-1562), which normally carry those anchors. Relevance on this client's content UNVERIFIED. |
| Portraits | theirs far richer; ours enough | UnitFrames.lua:2588-3600 vs UnitKit.lua:149-177. |
| Raid pets, party targets, flag carriers | missing in ours (pet tiles exist) | RaidPets.lua, PartyTargets.lua, Arena.lua headers; ours Party.lua:1217-1316. |
| Sorting options | theirs better | Group.lua:33-43, 526-572. Ours fixed: team order / group order (Party.lua:1185-1209), which is what a multibox team wants. |
| Raid size profiles (10/20/40) | missing in ours | Raid.lua:100-230. Ours shrinks to fit (tests/test_raid.lua:69). |
| Test mode / sample tiles | missing in ours | Group.lua:744-910. Ours has unlock-mode previews only (CastBars.lua:75). |
| Team data on rows (follow state, XP, bags, gold, pets, buff watch, AWAY rows) | missing in theirs | Party.lua:570-590, 637-870; Pets.lua; Auras.lua. |
| Team death controls | missing in theirs | Death.lua. |
| Hiding Blizzard frames | ours better | Ours has reversible parking with want()/changed callbacks and one WhenSafe gate (UnitKit.lua:592-703). Theirs parks once at load, re-parks on a 0.25 s retry while Edit Mode is open (Blizzard.lua:79-82, 100-103). |
| Idle cost guard | theirs better | Permanent test counts idle OnUpdate drivers and Lua instructions per idle frame (tests/test_lag.lua:1-28). Ours has a temporary /hb cpu tool (tests/test_cpu.lua:11; Roundoff 01.10, 10.3). |
| Secret-safety tests | theirs better | Fake client derives secrecy from the game's API docs and secret values fail on compare (tests/secret_api.lua:1-30; test_secrets.lua:128-247 scans every file). Ours: secrets are plain values that still compare (tests/stubs.lua:9-11). |
| Code size / KISS | ours better | 6.1k vs about 40k lines for the area. |

---

## 5. Ideas worth adopting (ranked: value against effort)

Each is a behaviour or technique to rebuild ourselves. No code of theirs is to be copied.

1. **One power event, value-only repaint.** Stop listening to UNIT_POWER_UPDATE where UNIT_POWER_FREQUENT is wired, and on a plain value change set only the bar value; read type, colour and max only on UNIT_MAXPOWER / UNIT_DISPLAYPOWER. Lands in Party.lua:1634 (unitEvents), UnitFrames.lua:592 and :622, UnitKit.lua:87 (split K.PaintPower or add a value-only painter). Removes a registration; halves row power work in a raid. Effort: small. Their evidence: UnitFrames.lua:6784-6789.
2. **Secret values that fail in tests.** Make the test secret a value type that errors on compare, arithmetic, concat and truth-sensitive use, and mark which stubbed APIs return secrets from the game's own API docs. Lands in tests/stubs.lua (and helpers). Today a compare on a secret passes our tests (tests/stubs.lua:9-11). Effort: medium (many tests pick odd numbers as secrets). Value: high for a maintainer across patches. KISS: skip their per-line source scanners (test_secrets.lua:128-247); failing values catch the real thing.
3. **Permanent idle budget test instead of /hb cpu.** Count frames with an OnUpdate that run while idle, with an allow-list and a reason per file, and tickers faster than a floor. Lands in tests/test_cpu.lua (replacing the probe test). Would let Roundoff 10.3 remove /hb cpu and keep a guard. Effort: medium (our stub runs no OnUpdate today: tests/stubs.lua:5-6). KISS: the instruction-count budget is heavier than we need; the driver/ticker inventory is enough.
4. **Range by the healer's own spell.** When the player's class has a heal, ask the client whether that spell reaches the unit, fall back to UnitInRange when the answer is "cannot tell", keep pets unfaded when only UnitInRange is available. Lands in UnitKit.lua:180 (K.PaintRange) plus a small spell pick on SPELLS_CHANGED. Effort: small. Their claim that UnitInRange is a little short of 40 yd is UNVERIFIED; check in game first.
5. **Visibility by unit token, not by group conditional.** If a check in game confirms that [group:raid] keeps its pre-combat value during combat, switch the five drivers to token-existence conditions. Lands in Party.lua:1312, 1343, 1391 and Dispels.lua:513, 529. Effort: tiny; no code removed. **Verify first** (form a raid in combat with the team frame on).
6. **Coalesce tile heal prediction to once per frame.** In a raid, health and prediction events arrive together; mark the row and read once on the next frame through HB.NextFrame. Lands in Indicators.lua:14 / :75. Effort: small. Only worth it if 01.10's numbers show it; our raid rows are tiles and the read is cheap.
7. **Skip-unchanged guards on hot tile paints.** Keep the last aggro level per row and return early (Party.lua:592); for UNIT_FLAGS only repaint when the dead/offline state actually changed (Party.lua:1636 routes UNIT_FLAGS to a full health paint for every flag change such as combat start). Effort: small.
8. **Cache the two colour objects for the hidden non-interruptible cast.** UnitKit.lua:502-503 creates two per cast start; make them once per bar colour. Effort: trivial. Their test names this exact waste (tests/test_uf_speed.lua:151-153).
9. **ToT poll only while shown.** Our 0.2 s ticker runs with no target (UnitFrames.lua:631). Run the poll from the ToT frame's own shown state. Effort: small; removes a global ticker.
10. **Private aura slots on raid tiles.** Only if boss private auras exist in this client's content (UNVERIFIED): lend one or two slot frames per tile to the client and change them only out of combat. Lands in a new small part or Dispels.lua. Effort: medium. Otherwise do nothing.
11. **Heal prediction calculator (overheal cap, shields).** Use the client's calculator so a heal never runs a whole frame long on a low-health unit and shields show. Lands in Indicators.lua. Effort: medium. We already clip with a holder (Indicators.lua:11-13), so value is low; adopt only if the owner asks for shields (05.11 may tell).
12. **Sample raid for styling.** Plain non-secure sample tiles built on first use, shown while the real header sits at alpha 0. Lands in Party.lua/Unlock. Effort: medium-high. Useful for Roundoff 08 (raid tiles B3) and 06.5; YAGNI unless the styling pass needs it.

Explicitly **not** worth adopting (their way is heavier than we need):
- Bare-then-dress tiles with spares (Group.lua:223-324, 448-483): exists because one of their tiles costs about 60 ms. Our rows are light and made once. Keep ours.
- The paint-mirroring for 3D models under secret alpha (UnitFrames.lua:6271-6313): only needed for models inside range-faded frames. Our range-faded rows have no models. Lesson to keep: never read alpha back from a row faded by a secret.
- Per-frame RegisterUnitEvent: cuts dispatch work, but brought lost-event bugs they had to patch with re-registration on roster and world entry. Our global routing is simpler and safe; change only if /hb cpu (01.10) shows unit events as a top cost.
- _initialAttribute copies for click-cast (ClickCast.lua:395-403): we never let a child be born in combat.
- Ghost bar, arrival animation, moments, heal looks, portrait shapes, per-size raid profiles, aura lists, text slots, plugin claims: look features, large code.

---

## 6. What HaploBox does better or has that they lack (keep)

- Team rows as a multibox tool: follow chain state, leader/healer marks, AWAY rows for team members outside the group, stale-row marking in combat (Party.lua:497-555, 570-590), team totals and stats strip.
- NAMELIST header in team order (Party.lua:1185-1189): stable row per toon.
- Direct-row fallback when the header template is missing or under-fills (Party.lua:1142-1170).
- Decurse bar with cures bound per mouse button before combat (Dispels.lua), cue hidden when the unit behind it changed in combat (Dispels.lua:259-269).
- Click-casting on Blizzard's frames with exact restore, Clique hand-over both ways, conflict report against Blizzard click bindings (ClickCast.lua:108-330).
- Reversible Blizzard frame parking with one combat + Edit Mode gate (UnitKit.lua:592-703); theirs is park-once and retry timers.
- Global unit-event routing never loses a registration on token reshuffles (see their bugs in section 7).
- Interrupt/failed flash uses the game's own cast-id test, including for hidden casts (UnitKit.lua:467-535).
- Buff watch with remembered buffs in combat, armed cast buttons out of combat (Auras.lua).
- Every part switchable, flat settings, about a sixth of the code.
- Touch points to Blizzard are tagged (`-- blizzard: <contract>`, e.g. Party.lua:1143, UnitKit.lua:592) for patch maintenance.

---

## 7. Their known problems in this area (do not inherit)

From CHANGELOG.md (line numbers), CONTRIBUTING.md and code comments:
- Tiles blank after a loading screen and left-click not targeting (CHANGELOG.md:262). Cause per code comment: members learned during loading send no event; fix redraws and re-registers every tile on world entry (Units.lua:869-883).
- Battleground tiles missing incoming heals after a slot move (CHANGELOG.md:569); fix re-registers unit events on same-token change (Units.lua:801-824). A direct cost of per-unit registration.
- Lua errors on party/raid after someone left, with reordered parts, and on re-sort (CHANGELOG.md:343, 1255). Tile with no unit must be guarded everywhere (e.g. UnitFrames.lua:4725-4726, 4397-4400).
- "Secret boolean" error from party/raid frames with a controller when joining or zoning (CHANGELOG.md:797); Blizzard's group buttons can answer IsMouseEnabled with a secret, so they turn the mouse off without asking (Blizzard.lua:49-55).
- Header anchors left behind after layout changes: holes and long columns until reload; fixed by clearing child points (Group.lua:611-630). We have the same guard (tests/test_header.lua:278).
- A shown header grouping without an order (Group.lua:510-523; test_group.lua:1113).
- Dispel icon showing debuffs nobody can dispel (CHANGELOG.md:372); a far member's debuff in three spots (CHANGELOG.md:181); dispellable debuffs missing when rows full (CHANGELOG.md:263); two icon sizes in battlegrounds (CHANGELOG.md:502). All container-filter edge cases.
- Fading whole frames as one picture was suspected in the open "nameplates vanish" bug and was turned off for a test (CHANGELOG.md:1367; CONTRIBUTING.md:99-115). Cause still unknown. Avoid flattening/buffered alpha on frames tied to secret alpha.
- 3D portrait errors in a group or during screen fades, wrong face in fights, last target's face kept (CHANGELOG.md:1489, 569, 177).
- Stutter from druid form bars on shift (CHANGELOG.md:178, 618); tile dressing stalls (Group.lua:448-453).
- Cast bar said Interrupted when the spell still went off (CHANGELOG.md:137); swing timer stuck full (CHANGELOG.md:304, 431).
- Controller + hidden raid manager: selection stuck on the hidden window (CHANGELOG.md:117); OnShow of Blizzard group frames run from addon code taints controller bindings (Blizzard.lua:57-67).
- Rule born from breakage: never hooksecurefunc a method on a game object in this client (CONTRIBUTING.md:60-62).
- Never load the game's aura container addon from addon code (Auras.lua:556, comment; body UNVERIFIED).
- 853 lines of settings upgrades (UF/Upgrade.lua) and a guard so a failing upgrade cannot stop the frames (test_group.lua:627): the cost of changing nested defaults after release.

---

## 8. Their tests for this area

Runner: LuaJIT against a fake client (tests/stub.lua, 6049 lines) with the real Blizzard secure header code fetched for tests (CONTRIBUTING.md:27-38). Counts are T.test occurrences.

| File | Tests | What it checks |
|---|---|---|
| tests/test_uf_speed.lua | 14 | Waste counters, each tied to a past fix: shell layouts per cast slide (:68, :90); lights made ahead and on one tween (:118); no new colour objects on a secret not-interruptible flag (:153) or ring/backdrop repaint (:172); range paint makes no garbage (:195); marker burst = one pass (:211); Blizzard frames re-parked once per frame (:227); status pass leaves settled icons (:244); target outline reuses its fade step (:280); raid crossing 10 with same setup resizes holder only (:307); leader tools untouched by no-op roster updates (:331); form predictions reuse a table (:357); a tile handed a new unit reads each aura row once (:376). Method: wrap a function and count calls. |
| tests/test_lag.lua | 8 | Idle OnUpdate inventory with allow-list (:14-25), Lua instruction budget per idle frame solo and in a fight (:26-27, :98-116), no ticker faster than 0.1 s (:169). |
| tests/test_group.lua | 51 | Engine: footprint math, nested angled tiles, samples lazy (:657), joins in combat (:831-873), bare/spare tiles (:886-978), click-cast reaches bare tiles (:1002), no old anchors (:1099), sort order safety (:1113), settings upgrades (:228-627). |
| tests/test_raid.lua | 79 | Header attributes, sorting, sizes 10/20/40, roster skip for unchanged player (:1256), heals once per frame (:1335), battleground slot move (:1407), empty tile stays quiet (:1512), combat-deferred changes (:706). |
| tests/test_party.lua | 51; test_party_pets/targets/casts | Party variants. Bodies not read. |
| tests/test_unitframes.lua | 166; test_units.lua 45 | Single frames. Bodies not read. |
| tests/test_castbar.lua | 114; test_swing.lua 76; test_interrupt_speed.lua 3 | Cast/swing; interrupt burst coalescing (:32-70). Bodies not read. |
| tests/test_clickcast.lua | 24; test_clickcast_sync.lua | Bindings and resync. Bodies not read. |
| tests/test_secrets.lua | 13 | Fake client secrecy from API docs (:26-79); source scans: no value from a secret API compared without a secret check (:128, :177, :247); UnitFrames.lua guards every nil compare (:199). |
| tests/test_guards.lua | 12 | Past breakages as lint: hooks on game objects need an allow-list entry (:248), no SetScript on a game frame's global name (:266), no bare pcall (:220). |
| tests/test_privateauras.lua 10, test_indicators.lua 21, test_auras.lua 31, test_auragroups.lua, test_aura_lists.lua, test_dots.lua, test_arena.lua, test_arrive.lua, test_combo.lua, test_druidbars.lua, test_heallook.lua, test_leader.lua, test_personal.lua | | Bodies not read. |

---

## 9. Open Roundoff boxes this area touches

| Box | Text (short) | Touches | Could their approach close it? |
|---|---|---|---|
| 01.10 (owner) | /hb cpu in a busy city, 30 s | Global unit events (UnitFrames.lua:592-594, Party.lua:1743-1748) are likely on that list | No (needs the owner's run). Their design predicts what to look for: unit events for units we do not show. |
| 01.11 (agent) | Cut the costliest handlers, then remove /hb cpu | Party.lua, UnitFrames.lua, Indicators.lua | Yes, as a menu: ideas 1, 6, 7, 9 (and per-unit registration only if the numbers demand it). |
| 05.10 (owner) | Team frame: row for a member outside the team; each row part's switch | Party.lua | No. Owner check; nothing of theirs applies. |
| 05.11 (owner) | Incoming heals segment, in and out of combat | Indicators.lua:14-25 | Partly. If the check shows a heal bar running too long or flicker in raids, ideas 6 and 11 are the fix for 05.12. |
| 05.12 (agent) | Fix what 05.x finds | as above | Depends on findings. |
| 06.4 (owner) | Dungeon with every part on, no blocked action | all secure frames | No. Their rule list (section 7) is a checklist of what blocks: header attributes, hit rects, RegisterForClicks, unit watch in combat. |
| 06.5 (owner) | Unlock mode with decurse bar off while someone joins/leaves | Dispels.lua:554-575 | Partly. Their split of real header (alpha 0) and plain sample buttons (Group.lua:730-808) is the robust pattern if 06.7 finds a problem; heavier than needed if it does not. |
| 08.2 / 08.3 | Styling pass: mark and build | styling-list.md A7, A8, B1-B4, B7, B8 (team frame, raid tiles, decurse bar, combo/druid mana, cast bars) | Not by technique. Their rule "one look through shared pieces" (CONTRIBUTING.md:64-74) matches "shared style first" in 08.3. Idea 12 (sample raid) would help the owner judge B3. |
| 10.3 (agent) | No temporary tool left (/hb cpu ...) | tests/test_cpu.lua | Yes: idea 3 replaces the probe with a permanent idle test. |

Boxes in 02, 03, 04, 09 do not touch unit frames.

---

## Open questions / UNVERIFIED list
- Client skips initialConfigFunction for a header child created in combat (their comment Group.lua:671-676).
- [group] / [group:raid] conditionals freeze at combat start (Group.lua:24-28; only their stub proves it).
- UnitInRange is short of 40 yd; UnitInRange reads group pets as out of range (UnitFrames.lua:6526-6528, 6495-6497).
- 60 ms per dressed tile (Group.lua:223-225).
- Whether private auras occur in WoW Forever content.
- Bodies of files listed as **(header)** at the top.
