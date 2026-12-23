> Study notes of 2026-12-23, read from source at DaylightUI 3.0.4 (75b146e8) and HaploBox df8bada. Nothing here was run or checked in the game; lines marked UNVERIFIED were inferred. Techniques are described in our own words; DaylightUI is all rights reserved and none of its code, art or layouts is reproduced.

# Nameplates, buffs, procs, combat text: DaylightUI 3.0.4 against HaploBox

Read-only study, 2026-12-23. THEIRS = D:/repos/DaylightUI (all rights reserved: nothing below is copied; techniques are restated, only file:line and identifiers are cited). OURS = the HaploBox tree. Client source = D:/repos/HaploBox-refs/clones/wow-ui-source-forever.

Paths under THEIRS are relative to D:/repos/DaylightUI, under OURS to the HaploBox tree.

**What was read in full:** THEIRS Nameplates/Manager.lua, Auras.lua, Defaults.lua, Range.lua, Module.lua; DamageText.lua; CombatText/Feed.lua; Procs/Game.lua; Buffs/Core.lua, Auras.lua, Private.lua; CONTRIBUTING.md. OURS Buffs.lua, BuffFamilies.lua, Alerts.lua.
**Read in part (header, function list, the sections cited):** THEIRS Plate.lua (3942 lines: 1-300, 852-932, 1100-1200, 1326-1364, 3610-3942), Cast.lua, Combo/Power/Minion heads, Options.lua 1-70, Dots.lua 1-130, PlateReport.lua 1-80, Threat/Interrupt/PrivateAuras/Taint/Watchdog heads, Buffs/Bar.lua (1-140, 274-456, 1531-1630, 1723-1895), Procs/Engine.lua (1-200, 480-704), Alerts/Data/Flares heads, CHANGELOG.md by grep. OURS Auras.lua, InteractGlow.lua, EnemyPlayers.lua, Hazards.lua, UnitKit.lua (aura row, hide helpers), Indicators.lua 1-45.
**Not read (anything said about them is UNVERIFIED):** THEIRS Plate.Create/Layout/PlaceSpots bodies, Body.lua, Sample.lua, most of Options.lua, Flares.lua body, the Reminder* files beyond the head, the Dots matching algorithm body, PlateReport body, test bodies (only names and headers were read).

---

## 1. Inventory: what THEIRS does

Size of the area: Nameplates module about 10 600 lines (13 files), Buffs about 10 800 (25 files), Procs about 2 700 (9 files), CombatText 1 211, DamageText 269, PlateReport 1 217, Dots + DotsDraw 1 644. Tests for the area: about 17 000 lines.

### 1.1 Nameplates (DaylightUI_Nameplates/)

| Feature | Where |
|---|---|
| Own plate per game plate, taken from a pool of 40 built at login; released when the unit goes | Manager.lua:28-95, 331-389, 458-479 |
| The game's own plate frame parked on a hidden frame with its events off; widget container and soft-target icon kept visible | Manager.lua:111-156 |
| Giving a parked frame back with its load-time and per-unit events | Manager.lua:112-118, 183-219 |
| Own click area per game plate (bar plus name), handed to the game as hit-test points | Manager.lua:232-274, 318-327, 987-999 |
| Own stacking-bounds frame per game plate, pinned for good, carries an invisible fill | Manager.lua:282-308; Plate.lua:891-919 |
| Forbidden-plate handling: check, refuse, abandon, never touch again | Manager.lua:63-67, 329-361, 391-417 |
| Resync after death, resurrection, loading screen; recheck of friend/foe one second later | Manager.lua:685-733 |
| Game CVars it owns: max distance, min/max/selected scale pinned to 1, name-only friendly players, friendly plates off in instances (saved and restored), stacking bitfield, hit-test insets, plate size | Manager.lua:856-999 |
| Health bar with secret-safe value, range set only on max-health events | Plate.lua:1100-1122 |
| Incoming heals and absorbs through the client's heal prediction calculator, clamped to missing health | Plate.lua:1124-1185 |
| Execute range band, line, pulse, icon; lit by a curve the client evaluates on secret health | Plate.lua:1191-1200, 1330-1360; Defaults.lua:110-121 |
| "Hurt" friendly bars: alpha from a full-health curve | Plate.lua:263-300 |
| Threat colour on bar, border or glow; threat %; size by threat state; off-tank colour | Plate.lua:1726-1780, 1939-2011 (function list); Defaults.lua:67-80, 230-234; Threat.lua:1-50 |
| Special bar colours: enemy player, boss, rare, quest mob, caster | Plate.lua:1588-1605; Defaults.lua:211-218 |
| Name, guild or NPC title line, level, elite dragon, raid marker (own sprite sheet), faction and PvP crest, class icon, party mark, short names | Plate.lua:2211-2740 (function list); Defaults.lua:52-66, 187-198, 227-229 |
| Quest mark, objective count, objective icon; read from the unit tooltip, throttled | Plate.lua:3238-3385; Manager.lua:618-664 |
| Target mark: outline, glow, arrows, animated light; target and "others" size groups; dim others | Plate.lua:3387-3610; Manager.lua:481-541; Defaults.lua:22-41 |
| Group focus mark (the enemy most of the group targets), by GUID, 0.2 s debounce | Manager.lua:543-616 |
| Mouseover highlight with a watcher frame that hides itself | Manager.lua:817-854 |
| Mob's target name by the plate | Plate.lua:1857-1937; Defaults.lua:81-84 |
| Out-of-range fade by class attack list, 0.2 s ticker only while on | Range.lua:1-140 |
| Cast bar: timer driven by the client's duration object, shared time ticker, interrupt animation, "kicked by", cast target, interrupt-ready mark, friendly casts by setting | Cast.lua:13-28, 162-228, 410-453, 589-638; Interrupt.lua:1-50 |
| Auras by five client aura containers per plate: own debuffs, crowd control, big defensive, purgeable buffs, own buffs on friends | Auras.lua:85-94, 297-326, 548-563 |
| Combo points on the target plate, power bar, minion and totem badges | Combo.lua:1-40; Power.lua:1-40; Minion.lua:1-50 |
| DoT damage-left shade and "will die" skull | Plate.lua:1560-1572; Dots.lua:1-130; Manager.lua:1001-1023 |
| Free placement of every piece on "spots" round the bar, with a live options preview and design mode | Plate.lua:2414-3050; Options.lua:25-53; Sample.lua (not read) |
| Plugin API: plates and their cast bars exposed as paintable parts | Plate.lua:3916-3942; Cast.lua:640-653 |
| Diagnostics: platefps, platedebug, platecheck, plateprobe, platefix (stepwise undo with a report), flatoff | Manager.lua:1160-1527; PlateReport.lua:15-24 and the rest |

### 1.2 Buffs (DaylightUI_Buffs/)

| Feature | Where |
|---|---|
| Buff bar and debuff bar as client aura containers, one aura group per category filtered by spell ID | Bar.lua:274-332, 385-449 |
| Categories by class, consumable, world, weapon, other; learned from caster class; user overrides | Classify.lua:1-40; Categories.lua, Data.lua (not read); Core.lua:187-203 |
| Consolidate a category to one icon with a popout | Bar.lua:413-415, 1118-1300 (function list) |
| Weapon enchants drawn by the container's item-enchantment slots | Bar.lua:534-562; Auras.lua:178-234 |
| Sort soonest or longest first, by the container | Bar.lua:155-156, 497 |
| Debuff filters: all or dispellable, boss only, max duration, hide list | Auras.lua:126-165; Bar.lua:451-456 |
| Dispel-type edge colour chosen by the client | Bar.lua:89-96 |
| Expiring timer colour and pulse from a colour curve on time left | Feel.lua:1-45 |
| Slide-in and lift-away motion, fade engine, attach to the info panel | Feel.lua; Bar.lua:219-258, 1306 |
| Shift-click a buff to recategorise, via a "shield" button that only takes the mouse while Shift is down | Bar.lua:98-150, 1093-1116 |
| Hide the game's buff and debuff frames, with gamepad and Edit Mode cases | Bar.lua:1531-1623 |
| Private (boss) auras in own slots when the game's debuff frame is hidden | Private.lua:1-70; PrivateAuras.lua:1-40 |
| Missing-buff reminders: raid buffs, own buffs, consumables, click to cast, per place and per fight state | Reminder.lua:1-60; ReminderSelf/Items/Row/Picker (not read); Core.lua:125-161 |

### 1.3 Procs (DaylightUI_Procs/)

| Feature | Where |
|---|---|
| Proc detection without aura data: spell usable, instant, faster, free, cooldown reset, the game's overlay event, own casts | Engine.lua:1-10, 142-200, 289-386 (function list) |
| Overpower through a dodge window read from combo points | Engine.lua:124-135, 649-658 |
| Buff-only procs shown by the client itself through an aura-container slot | Game.lua:1-11, 112-124, 173-196 |
| Stack display by one slot per stack count with an application bar | Game.lua:43-51, 94-99 |
| Twelve painted flare designs, lanes so two procs never overlap, flipbook animation | Data.lua:15-54; Flares.lua:1-50 |
| Per-proc settings stored as differences from defaults | Alerts.lua:1-56 |
| Turns the game's own activation overlay off while it draws the same proc, restores it at logout | Engine.lua:481-515 |

### 1.4 Combat text and damage text (core)

| Feature | Where |
|---|---|
| Own scrolling combat text from COMBAT_TEXT_UPDATE, three movable streams, 17 message kinds with switches | CombatText/Kinds.lua:16-63; Feed.lua:44-98, 284-322 |
| Spell-school colour by pairing UNIT_COMBAT with the text event in the same frame | Feed.lua:100-132, 284-309 |
| Low health and low mana warning with alpha from a curve on the secret percent | Feed.lua:189-233 |
| Keeps the game's floating-text CVar on, at most three tries a session | Feed.lua:262-282 |
| Game damage numbers: only CVars and font; presets; a sample animation in options | DamageText.lua:1-154, 156-269 |

---

## 2. How THEIRS does it

### 2.1 Architecture and event flow (nameplates)

- **One manager, pooled plates.** Manager owns unit-to-plate (byUnit) and a spare list. 40 plates, 40 click frames and 40 stacking frames are built at login out of combat (Manager.lua:1010-1012). A plate is on a game plate only while that plate has a unit. The stated reason: the game recycles its plates and one that later carries a protected unit turns everything parented to it forbidden for good (Manager.lua:1-9, 69-77).
- **Events.** NAME_PLATE_UNIT_ADDED and _REMOVED drive Added/Removed (Manager.lua:1042-1043). Each plate is a frame that registers its own unit events with RegisterUnitEvent on install and drops them all on uninstall (Plate.lua:3801-3812, 3867). One table maps event to a kind of update (Plate.lua:3708-3724) and one handler dispatches (Plate.lua:3728-3788).
- **One script hook on a game frame.** A HookScript on NamePlateDriverFrame's OnEvent runs right after the game hands a plate its unit frame, to park that frame again, and after the game's options update, to put size and click area back (Manager.lua:1044-1057). They chose a script post-hook over hooksecurefunc on the driver's method, and say why (Manager.lua:1044-1047, CONTRIBUTING.md "Don't hook the game's frames").
- **Two-phase first paint.** A new plate paints bar, colour, name, target mark and cast at once, and defers level, title line, quest mark and raid marker to one batched pass on the next frame, so a camera turn in a crowd does not read forty tooltips in one frame (Plate.lua:3622-3702).
- **Tooltip read once.** The title line and the quest mark share one tooltip read per plate per pass (Plate.lua:3613-3620).

### 2.2 Secure frames and taint avoidance

- Plates are plain frames, never secure. Clicks go to the game's plate; the addon only gives the game a frame to use as hit-test area (Manager.lua:318-327) and only when the plate says it may (CanChangeHitTestPoints).
- Every touch of a game plate is guarded by a forbidden check under pcall (Manager.lua:63-67) and most calls go through DUI.SafeCall (Core.lua:443).
- A plate that silently makes its children forbidden is detected by probing GetEffectiveScale under pcall after attach, and the game's own plate is then left in place for that unit (Manager.lua:349-361, 391-399).
- CVar writes are skipped when the value is already right, because each write runs CVAR_UPDATE handlers across the whole UI (Manager.lua:856-865). All of them wait for combat to end through DUI.AfterCombat with a key, so only the newest request per key runs (Manager.lua:869-873 and each Apply*).
- A CVar the nameplate driver caches is "forgotten, never written": their note says an addon-written value stays tainted in the driver's cached copy until reload (DaylightUI_QoL/Defaults.lua:53-56). The client side is verified: Blizzard_NamePlates.lua:4 marks SoftTargetIconInteract cachable and :217, :225 read it through the cache; CvarUtil.lua:132-138 writes the cache from the CVAR_UPDATE handler and :150-153 carries the client's own warning that a tainted cached value taints every later read. Whether an addon's SetTempCVar makes that handler run tainted is UNVERIFIED (it is their claim plus the client's comment).
- /dui taint scans chosen game tables and frames with issecurevariable for keys written by the addon (Taint.lua:1-50). Watchdog names another addon that undid a setup, also with issecurevariable (Watchdog.lua:27-35).

### 2.3 Secret values

- One helper returns a call's first value or nil when it errors or is secret (Plate.lua:181-188). Everything compared in Lua goes through it; everything else is passed whole to a widget.
- Health, max health, power, absorbs and heals go straight into status bars (Plate.lua:1102-1110, 1176-1183).
- Thresholds on secret health are done by the client: a curve object maps the health percent to 1 or 0 and the result is used as an alpha (execute band Plate.lua:1340-1360; hurt bar Plate.lua:290-292; low-health warning Feed.lua:189-233; buff timer colour Feel.lua:18-40).
- Cast bars use the client's duration object and SetTimerDuration; the time text reads the remaining time and prints it even when secret (Cast.lua:175-193, 425-439).
- The interrupt-ready mark is a hidden status bar whose range is the cast's start and end and whose value is the interrupt's ready time, so Lua never does the arithmetic (Interrupt.lua:1-12).
- Auras are never read on plates. Five containers per plate with filter strings do the choosing (Auras.lua:85-94). Their notes record two limits found in game: candidate filters by spell ID read aura data and match nothing on hostile units in PvP, so the purgeable row uses only a filter string (Auras.lua:89-92); the client's big-defensive filter tags nothing on this client, so that slot uses a spell list for players and "not dispellable, at most 60 s" for mobs (Auras.lua:44-83, 530-546).
- Combat text: every value of the event info is secret even out of combat, so there is no merging, no small-hit filter, no size by amount (Kinds.lua:4-7; Feed.lua:4-8).
- Group focus uses GUIDs and simply shows nothing where GUIDs are secret (Manager.lua:543-556).

### 2.4 Combat lockdown and restrictions

- DUI.AfterCombat(fn, key) for protected or CVar work (Core.lua:776). DUI.Restricted and DUI.AfterRestrictions(fn, key) for the wider set of restriction states, built on the client's restriction events (Core.lua:800-835).
- Aura buttons made by the client lock once their initialiser returns while auras are secret. So every texture is made inside the initialiser and later restyling is queued until restrictions lift (Nameplates/Auras.lua:246-289; Procs/Game.lua:8-11, 158-167).
- A big pull never builds plates mid-fight because the pool exists; a plate needed beyond 40 is built bare (Manager.lua:26-31, 71-77).

### 2.5 Idle cost and throttling

- CONTRIBUTING: nothing runs every frame while idle; tests/test_lag.lua counts OnUpdate frames and Lua work per idle frame against a budget (test_lag.lua:1-8, 98-130).
- OnUpdate frames hide themselves when they have nothing to do: the hover watcher (Manager.lua:818-831), the shared cast time ticker at 0.05 s (Cast.lua:162-208).
- Debounces: quest marks 0.2 s with a full pass only when the log count or a completion signature changed (Manager.lua:618-664); group focus 0.2 s (Manager.lua:548-606); threat recolour once per frame and only when the group key changed (Manager.lua:1113-1136).
- Event filters: threat list updates repaint only when the threat colour changed (Plate.lua:3754-3761); UNIT_FLAGS repaints only when a flag signature changed (Plate.lua:3764-3769); the DoT skull is fed on health events only while something of it shows (Plate.lua:1117-1119).
- Layout is skipped for a plate already laid out for the same generation, kind and size group (Plate.lua:925-929); a style change triggers a refresh only when a signature string of everything plates draw from changed (Manager.lua:755-815).
- Size groups are a few fixed scales, after a release where frame rate sank over a session from ever-new scales (Manager.lua:496-502; CHANGELOG.md:2921).
- Power and cast events are registered only while the bar is wanted (Power.lua:5-7; Plate.lua:3814-3826).
- Buffs: a UNIT_AURA that only refreshed existing auras reads nothing; real changes are batched to the next frame; nothing is read in combat (Bar.lua:1729-1765).
- Procs: event-driven, plus a 0.2 s poll only in combat or while a flare is up (Engine.lua:519-526, 615).

### 2.6 Settings, defaults, options

- One defaults table per module (Nameplates/Defaults.lua:17-258, about 230 keys, friendly plates as a sub-table). Read with a module table cached in ns.cfg and refreshed on every change (Module.lua:14-35).
- Options are data rows in cards (Options.lua:37-53; Options/Registry.lua header). A row has type, key, label, desc, and optional disabled/hidden functions of a getter.
- Changing a default never reaches existing profiles without asking (CONTRIBUTING.md, Settings). Procs stores only differences from each proc's default so later default changes reach untouched users (Alerts.lua:1-56).
- Feature defaults that were turned off after cost was seen: "others" size group, execute range, bar animation on plates, threat (Defaults.lua:24, 67, 110, 255-256; CHANGELOG.md:2624).

---

## 3. OURS

**HaploBox has no nameplates of its own.** There is no nameplate module, no plate pool, no plate cast bar or plate auras. The game's plates stay. Three parts touch them:

| Part | What it does to plates | Where |
|---|---|---|
| Interact glow | Finds the soft-interact object's game plate, anchors a UIParent-parented glow frame to it, sets nine soft-target and plate CVars as temporary values, sets the game plate frame's alpha to 0 while its own label shows and re-hides it from a hook on CompactUnitFrame_UpdateCenterStatusIcon | InteractGlow.lua:96-143, 361-369, 553-573, 743-760, 840-866, 885-925 |
| Enemy players | Tracks plate tokens to read enemy players; a "KOS" font string parented to UIParent and anchored above the game plate | EnemyPlayers.lua:54, 637-664, 958-959 |
| Rares | Scans nameplate1..40 tokens | Rares.lua:82 |

Equivalents by subject:

| Subject | OURS | Difference from THEIRS |
|---|---|---|
| Own buffs and debuffs | Buffs.lua (186 lines) builds two windows through Kit.AuraRow, which creates a client aura container with one group each (UnitKit.lua:318-342). Button look in UnitKit.lua:251-292: border, icon, the game's duration text, stack count, dispel tint the client applies, right-click cancel | Same core technique in about 290 lines against their 10 800. No categories, no consolidate, no sort choice (numeric 0, 0 passed at UnitKit.lua:330), no weapon-enchant slots, no private-aura slots, no expiring cue, no fade. Icon size needs /reload (Buffs.lua:44-49) |
| Hiding the game's buff frames | Kit.HideBlizzard: UnregisterAllEvents, reparent to a hidden frame, post-hook on SetParent to re-hide a frame later (UnitKit.lua:605-619, 697-703); waits for combat and Edit Mode to end | THEIRS keeps the frames' events and hides with Hide plus a script hook on OnShow, and keeps gamepad browsing working (Bar.lua:1531-1623). Ours is shorter; ours also stops the debuff frame's events, which is where the game carries private-aura anchors (their note, Private.lua:1-6) |
| Team buffs | BuffFamilies.lua (families with every rank and group version, bit flags in team stats) and Auras.lua (HoT icons on rows, buff watch, debuff overview; ReadAuras returns nil when anything is secret, Auras.lua:29-70; buffs remembered from before combat) | THEIRS Reminder covers the player's own missing buffs, weapons and consumables and casts on click; ours covers a multibox team and sends requests to followers. Different goals |
| Dispels | Dispels.lua uses aura-container slots and a colour curve (Dispels.lua:136, 221, 250; design-notes.md:431-435) | Same technique as their Procs/Game.lua and Feel.lua |
| Hazards | Hazards.lua registers C_UnitAuras.AddAuraSound per hazard spell while no restriction is active, by reading restriction states (Hazards.lua:35-67, 139-155) | THEIRS has no hazard sounds in this area |
| Leader alerts | Alerts.lua: follow lost, relayed cast errors, bags full, ammo low, level-up | Multibox only; no counterpart |
| Enemy players and guild KOS sync | EnemyPlayers.lua, EnemyGuild.lua | No counterpart |
| Incoming heals | Indicators.lua:14-25: UnitGetIncomingHeals and max health passed whole into a bar; a clipping holder cuts what runs past full | THEIRS uses the heal prediction calculator with clamp modes and also draws absorbs (Plate.lua:1134-1185) |
| Cast bars | UnitKit cast driver: plain times when readable, else the client's duration into a timer bar (UnitKit.lua:379-420, 489-490) | Comparable. THEIRS ignores the not-interruptible flag on purpose (Cast.lua:1-4) |
| Procs | None (no hit for the overlay events or spell-usable reads in OURS) | Missing in ours |
| Scrolling combat text, damage number settings | None (no hit for COMBAT_TEXT_UPDATE, UNIT_COMBAT, WorldTextScale) | Missing in ours |
| Threat | Row aggro from UnitThreatSituation (Party.lua:596), threat meter (Meters.lua:123-124) | Not on plates |
| Options declaration | Rows as tuples in NewModule options, grouped by settings page (Buffs.lua:20-27; InteractGlow.lua:23-61) | Comparable and shorter; theirs adds desc, disabled, hidden, search |
| Combat deferral | Kit.WhenSafe(key, fn) waits for combat and Edit Mode (UnitKit.lua:691-695) | Same idea as DUI.AfterCombat with keys |

---

## 4. Verdict table

| Feature | Verdict | Reason and evidence |
|---|---|---|
| Own nameplates | Missing in ours | No module; README and grep show only glow, KOS mark and rare scan touch plates |
| Plate auras (own debuffs, CC, purgeable, defensives) | Missing in ours | Nameplates/Auras.lua:85-94 |
| Plate cast bars with interrupt cue | Missing in ours | Cast.lua |
| Threat on plates | Missing in ours | Plate.lua:1726-2011 |
| Quest marks on plates | Missing in ours | Plate.lua:3238-3385 |
| Execute band on secret health | Missing in ours | Plate.lua:1340-1360 |
| DoT damage-left estimate | Missing in ours; heavy | Dots.lua is 1 440 lines of rhythm matching with per-language tooltip patterns (Dots.lua:58-130) |
| Own buff and debuff windows | Equal on the core; theirs richer, ours far smaller | Same container API: Bar.lua:276 against UnitKit.lua:320 |
| Buff categories and consolidate | Missing in ours | Bar.lua:385-449 |
| Weapon enchants on the buff window | Missing in ours | Bar.lua:534-562; no "enchant" in OURS Buffs.lua, UnitKit.lua, UnitFrames.lua. Whether the hidden BuffFrame was the only place they showed is UNVERIFIED |
| Private-aura slots when the debuff frame is hidden | Missing in ours | Private.lua:1-70; OURS Buffs.lua:36, 151 hides DebuffFrame. Whether classic content uses private auras is UNVERIFIED |
| Hiding the game's buff frames | Equal; different trade | Ours: UnitKit.lua:605-619. Theirs: Bar.lua:1580-1623, keeps gamepad use |
| Missing-buff reminder for the player | Theirs better for solo play | Reminder.lua:1-13 |
| Team buff watch with casts by followers | Ours better; missing in theirs | Auras.lua:1-8, 317-430; BuffFamilies.lua |
| Dispel cue through container slots | Equal | Dispels.lua:221 against Procs/Game.lua:187 |
| Hazard sounds played by the client | Missing in theirs | Hazards.lua:1-6, 139-155 |
| Leader alerts, enemy players, guild KOS sync | Missing in theirs | Alerts.lua, EnemyPlayers.lua, EnemyGuild.lua |
| Interact glow | Missing in theirs: removed in 1.7.3 as the suspected cause of vanishing plates | CHANGELOG.md:1682, 1749; DaylightUI_QoL/Defaults.lua:46-56 |
| Proc alerts | Missing in ours | Engine.lua, Game.lua |
| Scrolling combat text | Missing in ours | CombatText/ |
| Damage-number CVars and font | Missing in ours | DamageText.lua:18-40 |
| Incoming heal bar | Theirs better | Calculator clamps to missing health and adds absorbs (Plate.lua:1134-1185); ours clips with a holder and has no absorbs (Indicators.lua:11-25) |
| Restriction handling | Equal | Core.lua:800-835 against Hazards.lua:44-67 and UnitKit.lua:691-695. Ours has it in Hazards only, not as a shared helper |
| Idle-cost test | Theirs better | test_lag.lua runs every module idle for 2 s and fails on new OnUpdate work; ours has a temporary /hb cpu (tests/test_cpu.lua, roundoff 01.10) |
| Taint self-check | Missing in ours | Taint.lua:1-50 |
| Plate diagnostics | Missing in ours, and not needed without own plates | Manager.lua:1160-1527 |

---

## 5. Ideas worth adopting, ranked by value against effort

1. **Stop writing the CVar the nameplate driver caches (SoftTargetIconInteract), or prove it is harmless.** OURS sets it to "0" as a temporary value (InteractGlow.lua:109, 133, 138). The client caches it for plates (Blizzard_NamePlates.lua:4, 217, 225) and warns that a tainted cached value taints later reads (CvarUtil.lua:150-153). THEIRS decided to never write it (DaylightUI_QoL/Defaults.lua:53-56). First step is a one-line in-game check: issecurevariable(CVarCallbackRegistry.cvarValueCache, "SoftTargetIconInteract") with the part on. If it reports HaploBox, drop that key from wanted() and hide the icon another way (the glow already hides the game's plate frame under its label). Lands in InteractGlow.lua. Removes code (one key, and it leaves the GAMEPAD table one entry shorter). Effort: minutes for the check, small for the change.

2. **Add the vanishing-plates lesson to the Interact glow check (box 05.8).** Their object glow set the same family of CVars (SoftTargetInteract, arc, range, IconGameObject, NameplateInteract, nameplateGameObjectMaxDistance) and was removed as the suspected cause of all plates vanishing until reload. Ours also sets the game plate frame's alpha to 0 and re-applies it from a hook (InteractGlow.lua:564-573, 862-866). The game recycles plate frames; restoreNative runs on release (InteractGlow.lua:731-732) and only when alpha still reads 0. The check to add: after a long session with the part on, do plates and speech bubbles still show, also after dragging a spell or chat tab, a loading screen, a flight (the triggers their changelog names: CHANGELOG.md:1010, 1282). No code unless it fails. Lands in docs/plans/roundoff/manual-actions.md.

3. **A small taint self-check for the close-out.** Rebuild as: walk a short list of game tables and the game frames HaploBox touches, ask issecurevariable for each key, print the ones attributed to HaploBox. Their version is about 150 lines (Taint.lua); ours needs perhaps 40 as a /hb command or a Desk check. It answers "no blocked action" (boxes 06.4, 10.8) before a fight does. Lands in Errors.lua. Adds code. KISS: only the tables and frames we really write to.

4. **Incoming heals through the client's heal prediction calculator.** Create one calculator per row, set the incoming-heal clamp to missing health, fill it with UnitGetDetailedHealPrediction, pass its result to the bar; fall back to UnitGetIncomingHeals. The clipping holder and its re-parenting of the health background (Indicators.lua:36-45) could then go. Verify the API names against the client documentation first. Lands in Indicators.lua. Likely removes a little code. Touches box 05.11. Absorb bars are a separate, optional step (YAGNI until asked).

5. **Use the named sort enums in Kit.AuraRow.** OURS passes sortMethod = 0, sortDirection = 0 (UnitKit.lua:330); THEIRS uses the client's AuraContainerSortMethod and AuraContainerSortDirection tables (Bar.lua:420-421). Named values survive an enum renumbering and make the touch point traceable. Lands in UnitKit.lua. Same line count.

6. **Weapon enchants on the buff window.** The container has item-enchantment slots (AddItemEnchantment with a hide-permanent option, layout placed before the aura groups: their use at Bar.lua:534-562; client file Blizzard_AuraContainerEnchantments.lua). About 15 lines in Kit.AuraRow behind a group option. Worth it only if poisons, oils and shaman imbues are in fact lost when the part hides BuffFrame: check in game first. Lands in UnitKit.lua and Buffs.lua. Adds code.

7. **Private-aura slots under the debuff window.** Only if classic content on this client uses private auras (UNVERIFIED). Technique: a few plain 1x1 frames lent to the client with C_UnitAuras.AddPrivateAuraAnchor, added and removed out of combat (PrivateAuras.lua:1-10). About 30 lines in Buffs.lua. Do not build until a boss debuff is seen missing.

8. **Curve-driven alpha for thresholds on secret health.** Already used by OURS for colours (Dispels.lua:136). The same trick gives a "low health" cue on team rows in combat without reading health (their Feed.lua:189-233, Plate.lua:1340-1360). Adopt only when a feature needs it; noted here as the known-good pattern.

9. **An idle-cost test instead of a temporary probe.** Their test_lag.lua loads everything, runs idle frames and fails when a new frame runs OnUpdate or the work per idle frame passes a budget. OURS has the temporary /hb cpu (roundoff 01.10, 01.11, 10.3). A reduced version in tests/ (count frames with an OnUpdate script that are shown while idle, with an allow-list) would outlive the probe. Lands in tests/. Adds a test, lets the probe go as planned.

10. **Skip CVar writes that would not change the value.** Their SetCVar wrapper compares first because each write fires CVAR_UPDATE across the UI (Manager.lua:856-865). OURS already compares in holdCVars (InteractGlow.lua:132). Nothing to do; listed so it is not re-derived.

**Not worth adopting (KISS):**
- Own nameplates. Their module is 10 600 lines, has an open unexplained bug after at least six fix attempts, and needs a 1 200-line diagnostics tool. HaploBox's goal list does not include it; if it ever does, the smallest safe subset is listed in section 7.
- Buff categories, consolidate popout, Shift-click recategorise, cursor-to-button mapping by re-running the layout algorithm (Bar.lua:11-16, 882-977). Far heavier than a buff window needs.
- DoT damage-left tracking: 1 440 lines of heuristics with per-language tooltip patterns.
- Painted proc flares and scrolling combat text: large art and animation systems. If procs are ever wanted, the cheap core is the list of read-only signals in Engine.lua:1-10 plus a glow on our own action button.
- The plugin paint API hooks threaded through every paint path.

---

## 6. What HaploBox does better or has that they lack (keep)

- **No own nameplates means none of their plate failure modes.** Their open issue is in CONTRIBUTING.md; ours cannot have it except through Interact glow (see section 5, items 1 and 2).
- **Buff windows in about 290 lines** on the same client container (Buffs.lua plus UnitKit.lua:246-377) against about 3 000 lines for their bar alone.
- **Hazard sounds played by the client itself** through AddAuraSound, registered only while restrictions allow, with a per-follower key so a reused party token is registered again (Hazards.lua:112-155). They have nothing like it.
- **Team features**: buff families as bit flags in team stats, buff watch that remembers pre-combat buffs and marks them as remembered (Auras.lua:6-8, 81-118), leader alerts with a fixed code table so a follower's text is never printed raw (Alerts.lua:33-47, 98-104), enemy sightings shared in the team, guild KOS sync with bounded message sizes (EnemyGuild.lua:13-21).
- **Whole-list secrecy rule in ReadAuras**: one secret field makes the whole read "unknown" instead of a partly filled list (Auras.lua:34-54). Simpler to reason about than their per-field nil.
- **Touch-point tags** ("blizzard: name" comments at every game contract, for example InteractGlow.lua:95, 114, 123; UnitKit.lua:320) tie each use to the client source for patch days. Their equivalent is a tool (tools/api.lua) plus comments.
- **Temporary CVars with give-back** (SetTempCVar, RemoveTempCVar at logout, prior value kept: InteractGlow.lua:124-156) against their saved-variable bookkeeping of the player's old values (Manager.lua:910-931; Engine.lua:500-515). Ours leaves nothing in the config file.
- **KOS mark never parented to a game plate**: a UIParent font string anchored to the plate, checked with Skins.AnchorSafe (EnemyPlayers.lua:643-660). This already follows the rule their manager learned the hard way (nothing of ours stays on a recycled plate).

---

## 7. Their known problems in this area (do not inherit)

**Open: every nameplate vanishes until reload; cause unknown** (CONTRIBUTING.md "Open issue"). Fix attempts in the changelog, newest first:
- 2.2.2: vanishing after dragging a spell or chat tab; platefix added (CHANGELOG.md:1010).
- 1.9.6: after loading screens, flights, cinematics (CHANGELOG.md:1282).
- 1.9.4: whole-frame fade buffers suspected and switched off as a test (CHANGELOG.md:1367).
- 1.8.2, 1.8.1: "another fix"; enemy stacking forced on because reports came with it off (CHANGELOG.md:1600, 1618).
- 1.7.3: object glow removed as the suspected cause (CHANGELOG.md:1682); 1.7.1 had already switched it off for ore and herbs (CHANGELOG.md:1749).
What they have ruled in or out so far is listed in CONTRIBUTING.md: fade buffers left on frames (fixed, not shown to be the cause), events not restored on frames given back (fixed), stacking frames and buffers (inconclusive). In the broken state the game's plates exist at alpha 1 and nothing drawn on them shows, even a fresh texture (Manager.lua:1329-1331). **Relevance to us:** the one suspect they removed outright is the feature HaploBox has (Interact glow), with the same CVars. That it was the cause is NOT established: the bug was reported again in five later versions.

Other recorded problems and their fixes:
- A frame parented to a game plate that later carries a protected unit becomes forbidden for good; so nothing of theirs stays on a plate without a unit (Manager.lua:1-9).
- A stacking or click frame that travelled with the addon plate left the old game plate pointing at a frame now elsewhere; fixed by one frame per game plate, pinned (Manager.lua:221-231, 276-281; CHANGELOG.md:1532).
- The game measures the stacking frame by what is drawn in it, so it needs a fill (Manager.lua:276-292).
- The game's options update puts its own plate size and click area back; they re-apply after it (Manager.lua:419-433).
- Hooking the game's own methods broke protected calls (CONTRIBUTING.md; Manager.lua:1044-1047).
- Building 40 plates in one frame froze the game; now four per frame (Manager.lua:43-47).
- Frame rate sank over a session from ever-new plate scales; fixed with a few fixed sizes (CHANGELOG.md:2921).
- Friendly players' full plates in a city cost about a fifth of the frame rate; fixed with the game's name-only CVar (Manager.lua:887-890).
- More than 40 plates: only the first 40 were restyled until tokens 1 to 150 were scanned (CHANGELOG.md:648; Manager.lua:29-31). OURS Rares.lua:82 scans tokens 1 to 40 only: the same limit, worth a look.
- The not-interruptible flag is wrong for many casts on this client, so they stopped showing it (Cast.lua:1-4; CHANGELOG.md:3276).
- The client's big-defensive aura filter tags nothing here; spell-ID candidate filters match nothing on hostile units in PvP; permanent passives showed as defensives until a duration cap (Auras.lua:44-92; CHANGELOG.md:575, 829).
- UNIT_THREAT_SITUATION_UPDATE names the player-side unit, not the mob, so plates use the threat-list event (Plate.lua:3718-3721).
- A texture's vertex alpha and SetAlpha are one number; a clear colour followed by SetAlpha(1) turned cast bars white (Cast.lua:92-94; CHANGELOG.md:1933).
- Odd-sized flipbook images drew as green boxes on some clients (Flares.lua:33-34; CHANGELOG.md:742).
- Rogue poisons drawn twice because the enchant type differs on this client (Buffs/Auras.lua:178-193; CHANGELOG.md:2101).
- Buffs bounced in again on every refresh, and on looting (CHANGELOG.md:1171, 1312).
- Combat text went silent when the game's floating-text CVar was off; their re-enable is capped at three tries (Feed.lua:262-282; CHANGELOG.md:2090).
- Overpower lit for other players' dodges and for warriors without the spell (CHANGELOG.md:305, 403, 451).
- DoT estimate misread non-English tooltips (CHANGELOG.md:540).
- A marked guess in shipped code: that the client replays a non-looping animation group each time the buff shows (Game.lua:81-84).

---

## 8. Their tests for this area

Runner: LuaJIT against a stub of the game (tests/stub.lua); tools/affected.py picks tests for changed files (CONTRIBUTING.md). Test names read; bodies not.

| File | Lines, tests | What it checks (from names) |
|---|---|---|
| tests/test_nameplates.lua | 2 985, 118 | Scale rules, forbidden plates left alone, friendly cast timing, target outline geometry, names on/off, threat pulse, quest mark, defensive placement, range CVar after combat, a reused plate starts clean, colours, combo pips, bar ends |
| tests/test_nameplates_late.lua | 3 494, 123 | Raid marker, quest re-read after accept, no locked aura button touched in a battleground, stacking frames built at login, totem badges, dim others, platecheck/plateprobe/platefix steps, faction crest, plate size written only on change, a channel without a display name |
| tests/test_nameplates_tickets.lua | 478, 13 | Player-reported cases: soft targets turning attackable, PvP crest, objects with friendly plates off, big-defensive slot rules, more than 40 plates |
| tests/test_buffs*.lua (13 files) | about 7 000 | Timer warm-up, lift-away, look, scale upgrade, detach, hiding the game's frames, weapon enchants, preview, filters, ordering; reminders for giver and receiver, "unknown is never missing", battleground raid with secret names, click to cast, controller mode |
| tests/test_procs.lua | 808, 33 | Engine signals, 0.3 s grace, secret answers change nothing, cost tied to a missing aura, stacks from cost |
| tests/test_procs_aura.lua | 342, 17 | Container slots, filters by the client's rule, restyle waits for restrictions, no container available |
| tests/test_procs_look.lua, _options, _data | about 1 250 | Mirroring, lanes, tint, animations, options rows |
| tests/test_combattext.lua | 520, 29 | Every message type passes while secret, stream routing, no overlap, frame reuse, CVar re-enable without a loop |
| tests/test_damagetext.lua | 340 | CVar presets and restore (names not sampled) |
| tests/test_dots.lua, test_dots_frames.lua | 1 691 | Rhythm matching, secret GUID, meter learning, draw on target frame and plates |
| tests/test_lag.lua | 283, 11 | Idle per-frame work with every module on, solo and in a fight; no ticker faster than 0.1 s |
| tests/test_guards.lua | 522, 12 | Source scan for patterns that broke the game: method hooks need an allow-list entry, no SetScript on game frames, no new bare pcall (per-file pcall budgets in tests/guards_allow.lua:197-201) |
| tests/test_hygiene.lua | 635, 20 | No debug code shipped, shared widgets only, strings localised |

OURS for the area: tests/test_buffs.lua (15), test_auras.lua (39), test_bufffamilies.lua (5), test_interactglow.lua (24, including the alpha re-hide at :13, :423), test_enemies.lua (49), test_enemyguild.lua (32), test_hazards.lua (15), test_dispels.lua (34). No idle-cost test; no source-pattern guard for hooks (tests/run.py lint and bindings checks were not read).

---

## 9. Open Roundoff boxes this area touches

| Box | Subject | Could their approach close it? |
|---|---|---|
| 05.8 | Interact glow: remaining checks, "still glowing after a long session", "nothing left changed after switching off and /reload" | No, but it changes what to check. Add: plates and speech bubbles still show after a long session, a spell drag, a loading screen and a flight; and the issecurevariable check on the cached CVar (section 5, items 1 and 2). Their removal list of CVars (DaylightUI_QoL/Defaults.lua:50-56) is the list to compare after switch-off |
| 05.12 | Fix what 05.x finds | Item 1 of section 5 would land here if the check fails |
| 05.11 | Incoming heals in and out of combat | Partly: the calculator with clamp modes is the secret-safe way they ship (Plate.lua:1134-1185). Ours may already pass; if the in-combat check fails or the bar overruns, adopt item 4 |
| 05.6 | Buff watch: leader sends, popup, Accept, Undo | No. Team feature with no counterpart. Their rule "a buff that cannot be read never shows as missing" (Reminder.lua:9-13) matches ours |
| 05.7, 05.14 | Enemy players window, skull toggle | No counterpart. One related fact: plate tokens run to 150 on this client (Manager.lua:29-31); EnemyPlayers tracks tokens from events so it is not capped, Rares.lua:82 is |
| 01.10, 01.11 | /hb cpu in a busy city; cut costly handlers | Partly: their measurements name the usual plate-related costs (quest tooltip reads, threat-list and UNIT_FLAGS bursts, UNIT_AURA refreshes: section 2.5). For ours, the handlers on NAME_PLATE_UNIT_ADDED in InteractGlow.lua:885-892 and EnemyPlayers.lua:958 run per plate in a city and are the first to look at. Their /dui platefps reads C_AddOnProfiler the same way /hb cpu does |
| 10.3 | No temporary tool left | Item 9 (idle-cost test) would replace /hb cpu's purpose |
| 06.4, 10.8 | A dungeon and a full play session with no blocked action | Partly: the taint self-check (item 3) finds taint before combat does |
| 10.5 | Touch-point check against the client source | Supports it: the cached-CVar finding is a touch point to record (Blizzard_NamePlates.lua:4; CvarUtil.lua:132-153). Item 5 (named enums) makes the aura-container touch point checkable |
| 08.2, 08.3 (styling-list B43, A9) | Interact glow name and icon; window layers | No. Their plate look is theirs and may not be copied |

No open box asks for nameplates, procs or combat text; none should be added from this study alone.
