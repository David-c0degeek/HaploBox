# 02 — Style kit

## Goal
One style layer that every HaploBox frame uses: fonts, colours (accent, class, quality), borders, backgrounds, status bar textures, pixel-perfect sizing and the tooltip look, in EllesmereUI's design language on Forever (concept/UI.webp). Modules ask the kit for a style instead of hard-coding one, so a change in the kit restyles everything. Tooltip styling is its own switch.

## Integration analysis
TBD before 02.1. Starting points: D:/repos/HaploBox-refs/index/ellesmereui/core.md (fonts, accent registry, pixel-perfect, Forever border kinds, UICore primitives) and ui.md (Blizzard skin, tooltips); HaploBox's current look in Party.lua (bars, class colours :189), Indicators.lua, Media/. Compare with other installed addons that style frames or tooltips (Leatrix Plus tooltip options, Bagnon skins) per §6.20. Fonts and textures must be ones HaploBox may ship (licence check per asset).

## Boxes
- [ ] **02.1** (agent) Integration analysis with the comparison and the token list (font, colour, border, background, texture, spacing) the kit exposes; decide LibSharedMedia (LGPL v2.1) yes/no (D009).
- [ ] **02.2** (agent) Style kit in core with media registration (bundled fonts/textures whose licences allow shipping) and pixel-perfect helpers; tests for token lookup and fallbacks.
- [ ] **02.3** (agent) Team frame and other existing HaploBox frames use the kit with no visible change unless the owner picks another style.
- [ ] **02.4** (agent) Tooltip look (border, background, font, class-coloured names) as a switchable part; hooks look and post-calls only, never replaces GameTooltip Set* (S-6, checked in the forever UI source); no secure-frame or combat taint.
- [ ] **02.5** (agent) Docs: README style section; design-notes on how modules use the kit.
- [ ] **02.6** (product-owner) In game: compare with concept/UI.webp; tooltips styled; no Lua errors or taint warnings.

## Hindsight checkpoint
> Run after all boxes are complete, before marking the subject DONE in §5, with the plan's Captain Hindsight prompt. Sections: Keep; Fix before closing; Record; Risk; Verdict.

- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
> One line per slice: date · slice number · box IDs · what shipped · how verified · checkpoint commit/push status.
