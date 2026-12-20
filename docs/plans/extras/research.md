# Plan 12 research: buff watch, profession guides, seasonal event quests

Subject 00 findings, 2026-12-18. Evidence as path:line. Repo paths are relative to the HaploBox root; UI source is D:/repos/HaploBox-refs/clones/wow-ui-source-forever/Interface/AddOns; AddOns is the owner's installed World of Warcraft/_forever_/Interface/AddOns (read only).

## 1. Buff watch

### 1.1 What HaploBox has
- "Buffs everyone should have" (teamRequiredBuffs, Party.lua:35, option Party.lua:72-73): names matched by name (Auras.lua:105-112) in updateRow (Auras.lua:169-205); text only, red "no X, Y" on the team rows.
- readAuras(unit, filter) (Auras.lua:24-60), pcall and secret safe; buffsOf (Auras.lua:80-103) keeps the last out-of-combat list in combat, marked remembered, cleared on PLAYER_REGEN_ENABLED and GROUP_ROSTER_UPDATE (Auras.lua:422-428).
- The Team buffs / Team debuffs overview windows: one line per member with 16 px icons (Auras.lua:260-405; overviewLine :310, fillLine :334; movers :393-405; 1 s ticker :445-455; teamAuraShowOn Party.lua:37). Closest layout to the buff watch.
- Container-drawn aura rows: Kit.AuraRow and friends (UnitKit.lua:321-375), used by Buffs.lua:55-62.
- In-combat precedent: Dispels.lua:212-256 binds AddAuraSlot with candidateFilters per member out of combat (Dispels.lua:1-16).
- Spells by class by ID: Dispels.lua:56-80 with HB.SpellKnown (Core.lua:968-993); ranks per class in Training/*.lua (What's Training, MIT, vendored), e.g. Training/Mage.lua:7, :29, :101, :155.
- Team stats message S| (Core.lua:1085-1105, onStats :1123) already packs known spells as a bitmask (portals, Core.lua:1100-1104).
- Secure cast buttons: Supplies.lua:603-624 (combat state driver), Dispels.lua:434-458, Cast.lua:62.

### 1.2 Client
- Aura reads by index are SecretWhenUnitAuraRestricted (Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua:208-212, :324-328); by name or ID RequiresNonSecretAura (:245-249, :397-401, :456-460); UNIT_AURA payload secret when restricted (:645-648). C_Secrets.ShouldSpellAuraBeSecret(spellID) (SecretPredicateAPIDocumentation.lua:139-143).
- An aura container slot can be limited to spell IDs: candidateFilters.includeSpellIDs, allowed for helpful buffs on assistable units (Blizzard_AuraContainer/Blizzard_CustomAuraContainer.lua:79-88; set at :391, :470). So the game itself can draw "this buff is on" in combat for a list of spell IDs; addon code learns nothing. Unverified on Forever (probe).
- Spellbook: C_SpellBook.IsSpellKnown (SpellBookDocumentation.lua:738-750); ranks are separate spell IDs.
- Casting: SecureActionButtonTemplate, spell attribute by ID or name (Blizzard_FrameXML/SecureTemplates.lua:396-405); attributes only out of combat.

### 1.3 References
- Buffwatch, PallyPower: not installed, not in the refs.
- EllesmereUI (all rights reserved, license.txt:1-5): ideas only. Missing-buff icons per member counting every rank and a stronger buff of the same family; secure reminder icons for self-buffs.
- Decursive (GPL v3): ideas only (click a member square to cast).

### 1.4 Gaps and risks
- No buff family table (Frost/Ice/Mage Armor exclude each other; group and single versions); written by hand from spell IDs.
- Name matching breaks on other client languages; ID-based lists replace teamRequiredBuffs (no legacy until stable).
- Blessings: one per paladin per target; who cast it is secret in combat.
- Secure buttons cannot change in combat: a roster change in combat disarms them.

## 2. Profession guides

### 2.1 What HaploBox has
- Guide steps { kind, quests, titles, questID, title, level, place } (Guide.lua:148-149, :762-766), text from STEP_TEXT (Guide.lua:776-782); the guide window reads HB.Guide.Steps() (GuideWindow.lua:1-8, :77-111, :304-368); the zone pick on the quest log's Guide page (QuestLog.lua:198, :281); the arrow takes any step with a place.
- Trainers by profession: HB.TownServices.Places("trainer:<profession>"), 12 professions, English titles only (TownServices.lua:25-38, :54-57, :291-298).
- Vendors and sources: HB.QuestDB.ItemSale, ItemSources, Services (QuestDB.lua:411-443).
- Trainer visits recorded with skill requirement (Training.lua:84-130; HB.Training.Recipes :231).

### 2.2 Client
- Professions: GetProfessions / GetProfessionInfo (Blizzard_ProfessionsBook/Camelot/Blizzard_ProfessionsBook.lua:21, :55); ranks up to Artisan, cap 300 (a few recipes 310-320 with bonuses).
- C_TradeSkillUI.GetRecipeInfo: relativeDifficulty, maxTrivialLevel, numSkillUps, learned (TradeSkillUITypesDocumentation.lua:84-94, :388-402); unlearned recipes listed when shown (Blizzard_Professions.lua:847, :997). Readable only for the toon's own professions with that window open; yellow and green thresholds are not in the API.
- Reagents: GetRecipeSchematic (TradeSkillUIDocumentation.lua:753).

### 2.3 References and data
- What's Training (MIT, LICENSE:1-3): about 2,195 Forever recipes with learn skill, creates, source, cost, vendors (Crafting/Recipes/Camelot/*.lua). Adoptable with its notice, as Training/ already is. No yellow/green/grey.
- AtlasLoot Forever SkillData (GPLv2): orange/yellow/grey per recipe, private to its addon (no global); ideas only, not readable at runtime.
- Zygor (proprietary), TradeSkillMaster (all rights reserved), Wowhead_Looter (no licence): nothing.
- QuestieDB (runtime only): vendors, drops, teachesSpell; no reagents, no thresholds, no trainer lists.
- To write ourselves: per crafting profession a path of about 20-35 rows plus yellow/grey for each path recipe; gathering professions 6-10 zone bands each; about 550 rows in all, from our own play or what the client reports.

### 2.4 Risks
- Thresholds must come from our own observation; copying GPL or proprietary numbers breaks the MIT rule.
- Forever adds recipes (spell IDs 12xxxxx), so vanilla knowledge goes stale.
- Skill-ups in yellow and green are chance-based: counts are estimates.
- The hand-written guide data format (Questing 08.8) is not built; profession data must not fork it.

## 3. Seasonal event quests

### 3.1 What HaploBox has, and a defect
- QuestTargets.lua:186-190: NEEDS_EVENT = 2 (specialFlags bit 2) and EVENT_SORTS = {-22, -284, -364, -366, -369}, applied in gatesAllow (:251); option text QuestPins.lua:96; test tests/test_questpins.lua:96-100.
- Defect: specialFlags bit 2 is not a holiday flag. Of 192 quests with it, 181 are ordinary quests (escorts and scripted events: 25, 648, 863, 9260-9265...), hidden all year. And 48 of the 62 quests under -284 (Special) are not event quests (3861, the 78124-84402 library books, 60860, 60870, 97583).

### 3.2 QuestieDB data (installed, contract 6; counts from its baked rows, 6133 quests)
| zoneOrSort | Quests | Contents |
|---|---|---|
| -22 Seasonal | 74 | Winter Veil 36, Love is in the Air 21, Hallow's End 15, Harvest Festival 2 |
| -366 Lunar Festival | 72 | Lunar Festival |
| -364 Darkmoon Faire | 44 | Darkmoon Faire |
| -369 Midsummer | 16 | Midsummer |
| -284 Special | 62 | 14 Children's Week; 48 not events |
| other holiday sorts | 0 | -404 -402 -378 -376 -375 -374 -370 -41 -21 unused |

- Darkmoon Faire 7905 sits under Ironforge (1537) and 7926 under Orgrimmar (1637): a sort-only filter misses them.
- No other per-quest holiday link; NPCs have no event field and event givers have permanent spawns (13418, 15310, 15732; 14833 in both Elwynn and Mulgore). The holiday per quest under -22 and -284 needs a HaploBox table (quest IDs are facts; Questie's lists are GPL, ideas only).

### 3.3 Client calendar
- C_Calendar.OpenCalendar, then CALENDAR_UPDATE_EVENT_LIST (CalendarDocumentation.lua:821, :974); GetNumDayEvents, GetDayEvent (:544, SecretInChatMessagingLockdown :547), GetHolidayInfo (:657, :1145-1154). Titles are localized: match holidays on their texture fileID. Blizzard_Calendar is load on demand. SetMonth/SetAbsMonth change the shared calendar view. Darkmoon Faire hidden from GetDayEvent when the player's calendarShowDarkmoon filter is off (Camelot/CalendarFilterData.lua:5-12).
- Questie (GPL, ideas only) uses fixed dates for holidays and calendar textures 235446-235448 for the Darkmoon Faire, and flips the Darkmoon CVar (HaploBox will not).

## 4. Capability discovery (00.6, 2026-12-18) and harness gaps (00.7)
- Buffwatch Classic (CurseForge, WoWInterface): no licence stated; ideas only. Buffomat (github kvakvs/buffomat2), ForeverBuffChecker (CurseForge): ideas only unless a licence is checked first; nothing adopted.
- Profession levelling addons (Profplus, Classic Profession Guide, Guidelime and others): data partly from MIT and GPL sources mixed; none adopted (D011: our own records and play; What's Training's MIT recipe tables, D012).
- Holiday detection: calendar addons (Ultimate Calendar) and Questie read the calendar or fixed dates; no event quest list with a usable licence; HaploBox's own table (D003).
- Harness (tests/stubs.lua): C_SpellBook.IsSpellKnown (:235-241) and AddAuraSlot with candidateFilters (:609-612) exist; missing and to add with the subject that needs them: C_Calendar (OpenCalendar, GetNumDayEvents, GetDayEvent, GetHolidayInfo, CALENDAR_UPDATE_EVENT_LIST; 01.3), C_TradeSkillUI and GetProfessions/GetProfessionInfo (03.2), aura slot includeSpellIDs drawing (02.1, 02.6).

## 5. Owner questions
See manual-actions.md 00.9.

## 6. Gathering tooltips (2026-12-20)

WoW Forever has its own gathering numbers, so Classic tables do not apply as they are.

- **Herbs** (https://warcraft.wiki.gg/wiki/Forever_herbalism_techniques, edited 2026-11-20): four numbers per herb, required then +25, +65, +100 ("The yellow -> green skill-up transition has been increased by 15 points"). Required: Peacebloom 1, Silverleaf 1, Earthroot 15, Mageroyal 50, Briarthorn 70, Stranglekelp 85, Bruiseweed 100, Wild Steelbloom 115, Grave Moss 120, Kingsblood 125, Liferoot 150, Fadeleaf 160, Goldthorn 170, Khadgar's Whisker 185, Wintersbite 195, Firebloom 205, Purple Lotus 210, Arthas' Tears 220, Sungrass 230, Blindweed 235, Ghost Mushroom 245, Gromsblood 250, Golden Sansam 260, Dreamfoil 270, Mountain Silversage 280, Plaguebloom 285, Icecap 290, Black Lotus 300, Marefoil 300, Demonsage 300 (Forever). The same required skills in https://games.gg/world-of-warcraft/guides/wow-forever-herbalism-leveling-guide-1-300/ (2026-12-02). Rows are kept as published, including those off the pattern (Dreamfoil 270, 290, 340, 370; Peacebloom and Silverleaf 1, 25, 65, 100).
- **Ore veins** (https://www.method.gg/wow-forever/mining-in-wow-forever-leveling-guide-mining-items-enchants-trainers, 2026-11-20, "Ore Vein Difficulty"; https://warcraft.wiki.gg/wiki/Forever_mining_techniques, 2026-11-17): Copper Vein, Poor Copper Vein and Large Chunk of Amber 1, Tin Vein 65, Silver Vein 75, Iron Deposit 125, Gold Vein 155, Mithril Deposit 175, Truesilver Deposit 230, Dark Iron Deposit 230, Small Thorium Vein 245, Rich Thorium Vein 275, Heavy Thorium Vein 300. Steps: method.gg gives required, +25, +65, +100 per vein (Copper 1/25/65/100, Tin 65/90/130/165); the wiki's ore table gives +25, +50, +100 and says skill-ups work as in Classic. Taken: method.gg's per-vein rows as published (+65 green, matching the herb change); the steps it leaves out (Truesilver and Dark Iron grey, Small Thorium green and grey, Rich and Heavy Thorium past the need) are estimates by +25/+65/+100; 05.3 checks them in game. Veins in neither Forever source (Incendicite, Lesser Bloodstone, Indurium, the ooze-covered veins) keep the need Gathering nodes had for them, without steps, since absence from a guide does not show they left the game.
- **Skinning** (https://warcraft.wiki.gg/wiki/Forever_skinning_techniques, 2026-11-17): level 1-10 needs 1, level 11-20 (level - 10) x 10, level 21+ level x 5; any beast can be skinned; "works the same as it does in Classic", so steps +25, +50, +100 (Classic; from 0 when the need is 1); no Forever source gives the steps: estimates. A level the client hides (-1) gets no line.
- **Client:** objects and units reach TooltipDataProcessor.AddTooltipPostCall (Enum.TooltipDataType.Object, .Unit), as QuestTips.lua uses them; UnitCreatureType returns (name, id), Beast is id 1; HB.SkillRank gives the toon's skill with bonuses.
