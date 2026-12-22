# Lessons (Foundation plan run notes)

Append as they happen. Durable ones move to docs/lessons.md at the gate.

- 2026-12-02: Blizzard's UI source has a `forever` branch (Gethe/wow-ui-source) that matches the installed client build; check Forever behaviour there instead of retail docs or memory.
- 2026-12-02 · 01.3 cast/spellmacros (codex #24): a feature that depends on another module must ask whether that module is running now (HB.GetModule(id).enabled), not HB.IsModuleOn(id), which is the choice saved for the next /reload. A pending switch otherwise offers actions whose frames do not exist yet, or hides working ones too early.
- 2026-12-02 · 01.3 Share (codex #18): a "reload" test must not advance time past what the case needs; a default 5-second wait hid a wall-clock regression in share ids. Pin the clock (reloadUI(0) plus a same-second assertion) when the behaviour depends on time.
- 2026-12-02 · 02 style kit (codex #39): in Lua 5.1, `a and obj:Method()` keeps only the first return value. Read multi-value APIs such as GetFont in a separate if block, and give test stubs non-default sizes and flags so the loss shows.
- 2026-12-02 · 02 tooltips (codex #41): the game reuses tooltip line strings with other font objects. A restore cache must record the newest base face whenever the face on the line is not ours, restore only while ours is still applied, and then forget the record.
- 2026-12-02 · A mouse-enabled frame (a drag header) at the same frame level as a sibling button can take the button's clicks; templates such as UIPanelCloseButton hid this by sitting higher. Put small buttons on the frame that takes the mouse, or raise them. (subject 03)
- 2026-12-02 · One-pixel border textures on frames at fractional positions lose a side to pixel-grid snapping; draw them with SetSnapToPixelGrid(false) and SetTexelSnappingBias(0). (subject 03)
- 2026-12-02 · WoW sends one OnKeyDown per key press and no repeats while the key is held; a held-key action needs its own timer (OnUpdate) that stops on OnKeyUp. (subject 04)
- 2026-12-02 · When a change removes a control, list everything else that control's frame carries before asking the owner (the drag bar also held Send team). (subject 04)
- 2026-12-02 · Every toon of the team is its own game account, so anything saved (profiles, settings) exists only on the toon where it was made; plan how it reaches the others from the start. (subject 05)
- 2026-12-02 · The priest's class colour is white; a "class colour" test on a priest looks like no colour. Pick a coloured class or teal for visual checks. (subject 05)
