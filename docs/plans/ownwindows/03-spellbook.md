# 03 - Spellbook

## Goal
HaploBox's own spellbook:
- spell, pet and general pages, with flyouts;
- drag a spell to a bar;
- cast from the book;
- the HaploBox pages and modes that live on the game's book today.

## Integration analysis
- **Secure buttons:** Cast.lua, Lead.lua and Supplies.lua already make secure buttons out of combat. The secure layer kit (03.1) follows their pattern and is shared with toys (05) and gear use (04).
- **HaploBox parts on the game's book:**
  - SpellbookPages.lua: tabs and pages, used by TrainingTab.lua and SpellMacros.lua.
  - ClickBind.lua: binding mode, drawn over the book.
  - WindowLook.lua: the spells group.
  Each moves to our book (03.4). With our book switched off, they stay on the game's.
- **Combat:** PlayerSpellsFrame is protected (Window look probe). A secure button makes its parent protected. Combat: D011 (casting as set before combat, everything else frozen until it ends).
- **The game's spells window also holds talents:** until subject 06, the talents tab opens the game's window.
- **Reference:** VoltorDev/retail-style-spellbook (MIT, a Forever spellbook replacement; research §3). It uses secure spell buttons in its own book, opens through an override binding on the book key, and keeps page, tab and search fixed in combat; casting in combat, pet autocast and flyouts are not yet verified in the client by its author. Read it before 03.1 and 03.2; code adapted from it keeps its licence in Licenses/.
- **Risks:** PM-2, PM-3, PM-4.

## Boxes
- [x] **03.1** (agent) Secure action layer kit: secure buttons (type spell, item or toy) on a layer of their own, never children of a window we show in combat, set up and moved only out of combat, and kept over their rows when the window moves or scrolls out of combat; tests with combat lockdown (PM-2).
- [x] **03.2** (agent) Spellbook window: spell, pet and general pages; flyouts; ranks; drag (`PickupSpellBookItem`); cast from the book out of combat; tooltips; search. Combat as D011: casting as set before combat, page, tab, search and rank changes refused or queued until it ends (HB.SecureLayer's Locked). For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [x] **03.3** (agent) Talents entry: until subject 06, the talents tab and the talent key open the game's window, which keeps its Window look skin.
- [ ] **03.4** (agent) HaploBox parts on our book: SpellbookPages (Training, Spell Macros), ClickBind's binding mode; tests for each on our book and, with our book off, on the game's (PM-3).
- [ ] **03.5** (agent) Window look: the PlayerSpellsFrame spec loses its SpellBookFrame entries with their contract paths and tests; its shell and talent entries stay until 06 (plan §6.29).
- [ ] **03.6** (product-owner) In game: P and the micro button open ours. Casting, dragging, flyouts and pet spells work. Training and Spell Macros pages and click binding mode work. Combat behaves as the decision says, with no blocked action. No taint (manual-actions.md 03.6).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
- 2026-12-12, 1, 03.1: SecureLayer.lua (HB.SecureLayer.New(window, name)): the window goes under a protected layer on UIParent that holds the secure buttons, so the window stays insecure; Set(region, attrs, clip), Clear, Dirty, Sync, Locked; buttons lie over their rows by screen position (Unlock.RectOf), only while a row is wholly inside its clip frame; the row's OnEnter, OnLeave, OnDragStart and PostClick run from its button; a secure close button over the window's close and a secure toggle button (name .. "Toggle") for a key binding (replaced in 03.2 by layer:KeyButton). In combat nothing changes: set, clear and layout wait (HB.AfterCombat), Show and Hide of the window do nothing, Esc leaves it (out of UISpecialFrames from PLAYER_REGEN_DISABLED), no drag starts (Unlock.DragBy), a drag held at PLAYER_REGEN_DISABLED ends as a drop (Unlock.EndDrag) and the buttons follow before lockdown, and Unlock.PlaceWindow and Unlock.Window's show refresh (onShow) wait, both run at its end before the buttons follow; Set keeps a copy of the attributes it was given. The test stubs now model protected frames (a secure template's frame and its parents: Show, Hide, SetPoint, SetAttribute and the like error in combat outside restricted code and the client's state drivers) and show and hide a frame's children with it. Not yet used by a window: the spellbook (03.2) is its first caller. tests/test_secure_layer.lua 8 tests. Owner check (03.6): PLAYER_REGEN_DISABLED comes before lockdown on Forever, and positions read from a window whose layer is hidden.
- 2026-12-12, 2, 03.2: OwnSpellbook.lua (switch owSpellbook, off in code). Parity list from Forever's Camelot book (Blizzard_PlayerSpells base and Camelot overrides): built are the tabs (one per skill line, the pet's), pages and the wheel, items (icon with the shapeshift texture, name, rank or Passive, level or Trainable, unlearned faded, cooldown, pet autocast mark), the game's three filters on its own CVars, search over every tab by name, rank and description, clicks through HB.SecureLayer (each rank casts its spellID, pet autocast on the right button, flyouts, Alt self-cast; Shift and Ctrl link, Name(Rank) into a focused macro, or pick up), drag, tooltips, keys (TOGGLESPELLBOOK, TOGGLEPETBOOK) and the game's ways in (its spellbook page; the talents page stays the game's). Game window only, named in the README: the unassigned-bar glow and bar marks, empty bar grids while open, minimize, round passive art and trainable FX, level-link padlock, glyphs, assisted-combat glow, outfits tab, search preview and sections, opening at a given spell. OwnWindows: def.secure builds the window as soon as it is on (out of combat, else after it), fills its first page while hidden, and binds its keys only then; the keys are the layer's key buttons (HB.SecureLayer KeyButton: in combat the restricted click shows or hides the layer, out of combat the window's own key handling), which replaced the layer's single toggle. A hidden layer syncs its buttons at once on Dirty (no frames run while hidden), so a closed book is placed and ready before its keys are bound; a key that switches an open book between the spellbook and the pet's book refills it. tests/test_own_spellbook.lua 13 tests. Window look entries stay until 03.5; SpellbookPages and ClickBind stay on the game's book until 03.4.
- 2026-12-12, 3, 03.3: no code change: the talents page passes to the game (def.passes on PlayerSpellsFrame's active tab), TOGGLETALENTS is not among our bindings, and an open book of ours closes when the game's talents show; WindowLook keeps the PlayerSpellsFrame spec, which OwnSpellbook never touches. A test pins it (tests/test_own_spellbook.lua 14 tests).
