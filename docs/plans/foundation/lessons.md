# Lessons (Foundation plan run notes)

Append as they happen. Durable ones move to docs/lessons.md at the gate.

- 2026-12-02: Blizzard's UI source has a `forever` branch (Gethe/wow-ui-source) that matches the installed client build; check Forever behaviour there instead of retail docs or memory.
- 2026-12-02 · 01.3 cast/spellmacros (codex #24): a feature that depends on another module must ask whether that module is running now (HB.GetModule(id).enabled), not HB.IsModuleOn(id), which is the choice saved for the next /reload. A pending switch otherwise offers actions whose frames do not exist yet, or hides working ones too early.
- 2026-12-02 · 01.3 Share (codex #18): a "reload" test must not advance time past what the case needs; a default 5-second wait hid a wall-clock regression in share ids. Pin the clock (reloadUI(0) plus a same-second assertion) when the behaviour depends on time.
- 2026-12-02 · 02 style kit (codex #39): in Lua 5.1, `a and obj:Method()` keeps only the first return value. Read multi-value APIs such as GetFont in a separate if block, and give test stubs non-default sizes and flags so the loss shows.
- 2026-12-02 · 02 tooltips (codex #41): the game reuses tooltip line strings with other font objects. A restore cache must record the newest base face whenever the face on the line is not ours, restore only while ours is still applied, and then forget the record.
