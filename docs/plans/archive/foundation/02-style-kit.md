# 02 — Style kit

## Goal
One style layer that every HaploBox frame uses: fonts, colours (accent, class, quality), borders, backgrounds, status bar textures, pixel-perfect sizing and the tooltip look, in EllesmereUI's design language on Forever (concept/UI.webp). Modules ask the kit for a style instead of hard-coding one, so a change in the kit restyles everything. Tooltip styling is its own switch.

## Integration analysis
- **Owner's choices (2026-12-02):** Fira Sans; accent selectable between Teal #0CD29D (EllesmereUI's) and the character's class colour, Teal by default; tooltip styling on by default.
- **Existing code found:** colours in Party.lua's C table (also HB.THEME for Options and Auras); 50 font strings on GameFont* templates; four SetFont(GetFont(), size, flags) size tweaks (Party.lua, Auras.lua); WHITE8X8 bars; Media/ holds only icons.
- **Compared:** EllesmereUI (all rights reserved, ideas only) has an accent registry, a font list with licences per file, PixelPerfect, and a tooltip skin made of cosmetic hooks. Leatrix Plus restyles tooltips through hooks (GameTooltip_SetDefaultAnchor). Bagnon offers bag skins only. The best pattern is EllesmereUI's: one accent and one font choice for the whole UI, applied through hooks. HaploBox keeps it small: one shipped font plus the game font, two accents.
- **Forever source:** SharedTooltip_SetBackdropStyle (Blizzard_SharedXML/SharedTooltipTemplates.lua:47) re-applies the NineSlice layout and background on every show and hide. TooltipDataProcessor.AddTooltipPostCall adds content (S-6). GameTooltipHeaderText, GameTooltipText and GameTooltipTextSmall are shared Font objects that other UI also uses (Blizzard_Fonts_Shared/Shared/FontStyles.xml:314-320), so HaploBox never calls SetFont on them (codex #37).
- **Reuse/extend:** HB.THEME becomes the kit's colour table, so its callers keep working. HaploBox's own font objects copy the GameFont* objects and swap only the typeface, which keeps sizes and colours.
- **Integration point:** Style.lua is loaded right after Core.lua; it is core and always on. The tooltip look is the switchable module "tooltips".
- **Token list:** fonts normal and bold (Fira Sans Medium and Bold, or the game font); colours accent, bg, border, text, textDim plus the team frame's status colours; bar texture WHITE8X8; Pixel(frame); Border(frame, bg, border).
- **LibSharedMedia (D009):** not used. One shipped font is enough (KISS). Reading other addons' media can come with the options window in 03 if the owner asks.
- **Risk:** recolouring the tooltip NineSlice from a hook has to be checked in game (02.6). Fira Sans covers Latin Extended, so the Czech chat in the concept renders.

## Boxes
- [x] **02.1** (agent) Integration analysis with the comparison and the token list (font, colour, border, background, texture, spacing) the kit exposes; decide LibSharedMedia (LGPL v2.1) yes/no (D009).
- [x] **02.2** (agent) Style kit in core with media registration (bundled fonts/textures whose licences allow shipping) and pixel-perfect helpers; tests for token lookup and fallbacks.
- [x] **02.3** (agent) Team frame and other existing HaploBox frames use the kit with no visible change unless the owner picks another style.
- [x] **02.4** (agent) Tooltip look (border, background, font, class-coloured names) as a switchable part; hooks look and post-calls only, never replaces GameTooltip Set* (S-6, checked in the forever UI source); no secure-frame or combat taint.
- [x] **02.5** (agent) Docs: README style section; design-notes on how modules use the kit.
- [x] **02.6** (product-owner) In game: compare with concept/UI.webp; tooltips styled; no Lua errors or taint warnings.

## Hindsight checkpoint
> Run after all boxes are complete, before marking the subject DONE in §5, with the plan's Captain Hindsight prompt. Sections: Keep; Fix before closing; Record; Risk; Verdict.

- [x] Captain Hindsight review recorded

Captain Hindsight, 2026-12-02 (02.1-02.5; 02.6 open):
- Keep: one core kit that every frame asks; HaploBox's own font objects instead of SetFont on the game's; the accent is the owner's pick with a secret-safe fallback; tooltips are a cosmetic-only module with an allowlist; mutation checks for each test.
- Fix before closing: nothing in code or docs. 02.6 (owner, in game) is open.
- Record: D011 (style defaults), D009 (no LibSharedMedia); two lessons (multi-return collapse, reused tooltip lines).
- Risk: offline only so far. Fira Sans has to render in game, and the tooltip NineSlice recolour and edge textures must not taint or misplace. The visible change also has to match the concept (dark flat, thin edge, teal).
- Verdict: DO NOT CLOSE until 02.6.

Captain Hindsight, 2026-12-02, final: 02.6 done (look matches, tooltips including comparisons styled, font and accent switch live, gaps kept dark, no errors). Two in-game findings fixed with tests before close (comparison tooltips, background behind the gaps, plus the one-pixel edge at any scale). No fixes left. Verdict: CLOSE.
- [x] Verdict is `CLOSE`

## Progress log
> One line per slice: date · slice number · box IDs · what shipped · how verified · checkpoint commit/push status.

- 2026-12-02 · slice 1 · 02.1-02.3 · Integration analysis above, with the owner's choices. Style.lua (core) provides the colour tokens (HB.THEME is the same table), Accent (teal, or the class colour; falls back to teal when the class is unknown or secret), Font, SetFont (tracked, follows changes), Pixel and Border (background plus four one-pixel edges). It also makes HaploBox's copies of six GameFont* objects with only the typeface swapped. Fira Sans Medium and Bold 4.2 come from google/fonts, OFL 1.1, with the licence in Media/Fonts. New settings styleFont (fira, game) and styleAccent (teal, class), in a new Look section. Apply runs before modules start and again on a change, followed by the StyleChanged callback. All 50 template uses and the 4 size tweaks now go through the kit. Team frame names (class colours off), settings titles, section headers, the selected section and the quick settings edge and title use the accent; the team frame refreshes on StyleChanged. Tests +7 in test_style.lua: tokens, class accent with secret and unknown classes, fonts and the untouched game objects, game choice and unloadable file fallback, tracked strings, StyleChanged and refused values, pixel and border. Mutations: no fallback, no secret check and SetFont on a game object each fail one test · `python tests/run.py` 347/347 · checkpoint after navigator AGREE
- 2026-12-02 · slice 2 · 02.4-02.5 · Tooltips.lua is the module "tooltips", Tooltip look, on by default. It manages GameTooltip, ItemRefTooltip and ShoppingTooltip1/2 and hooks after SharedTooltip_SetBackdropStyle, on OnShow and through TooltipDataProcessor post-calls (all types, plus Unit for names); it never replaces a method (S-6). It sets the NineSlice centre to the kit bg, hides its border colour, draws the kit's one-pixel edge on the NineSlice and puts the kit font on each line string at that string's own size; an addon-owned weak table keeps, per line, the newest game font under ours and the face we set; the "game" choice restores it only while our face is still on, then forgets it (codex #41: the game reuses lines with other font objects); the shared Font objects are never touched (codex #37). Player names in the class colour, skipped for a secret unit or player flag (S-1). The unit health bar has a secure mixin and is left alone. StyleChanged restyles shown tooltips. Docs: README "Look" section, module table row, design-notes "Style kit". Tests +6 (test_tooltips.lua): styled look with sizes kept and no shared Font change, game-font restore, a reused line with a second game font, class colour and secret unit, module off, unmanaged tooltip. Mutations: no allowlist, no secret check, no restore and a fixed size each fail one test · `python tests/run.py` 355/355 · checkpoint after navigator AGREE
- 2026-12-02 · slice 3 · 02.6 findings (owner, in game) · Comparison tooltips next to a linked item (ItemRefShoppingTooltip1/2) were not styled: added to the list. The 3-pixel gaps between team frame rows and between a row and its status box date from v0.9.0, but the game world showed through them; the frame now has the kit's dark background with a one-pixel edge behind its rows. Font and accent switching work; no errors so far. Tests +2 (all five item tooltips styled; team frame background) · `python tests/run.py` 357/357 · checkpoint after navigator AGREE
- 2026-12-02 · slice 4 · 02.6 · Owner in game after e4398d7: linked-item comparison tooltips styled, team frame gaps kept as dark separators (owner's choice), no Lua errors or taint messages · owner report · subject closed
