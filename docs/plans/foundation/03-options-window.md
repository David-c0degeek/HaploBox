# 03 — Options window

## Goal
An EllesmereUI-style options window used from the start for every HaploBox setting: a sidebar of module groups with an enable state per module, one page per module built from the module's own settings items, search across all settings, styled with the kit. The Blizzard Settings entry and /hb options open it. The quick settings popup stays.

## Integration analysis
TBD before 03.1. Starting points: ellesmereui/core.md (panel layout: sidebar, header, tabs, content scroll, footer; widgets Toggle, slider, dropdown, colour swatch; global search; page cache); HaploBox Options.lua (SECTIONS, item kinds toggle/cycle/scale/text/action, who labels, HB.SetOption, quick popup); 01's registry. Compare with Leatrix Plus and Bagnon config panels per §6.20.

## Boxes
- [ ] **03.1** (agent) Integration analysis and widget list (reuse Options.lua item kinds; add slider, dropdown, colour only when a setting needs them).
- [ ] **03.2** (agent) Window with sidebar, module pages from the registry, enable toggles with /reload prompt, styled with the kit; tests for page building and that every setting reachable today is reachable in the window.
- [ ] **03.3** (agent) Search across all settings; tests.
- [ ] **03.4** (agent) Blizzard Settings entry, /hb options [module] and the quick popup open or share the same data; old settings page removed only when nothing is lost.
- [ ] **03.5** (agent) README options section and screenshots list updated.
- [ ] **03.6** (product-owner) In game: every setting found and working; look matches the style kit.

## Hindsight checkpoint
> Run after all boxes are complete, before marking the subject DONE in §5, with the plan's Captain Hindsight prompt. Sections: Keep; Fix before closing; Record; Risk; Verdict.

- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
> One line per slice: date · slice number · box IDs · what shipped · how verified · checkpoint commit/push status.
