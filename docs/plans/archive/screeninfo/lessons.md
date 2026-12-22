# Lessons (Screen info plan run notes)

Append as they happen. Durable ones move to the roadmap's Program lessons at the gate.

- 2026-12-07 (00): Describe a game prompt from the client source before asking the owner about it. The loot question called Leatrix's sell and mail confirmations "bind-on-pickup" prompts; the client source shows they end a trade window and a refund (GameDialogDefs.lua:2213-2219, :2802-2812), so the owner's first answer was given on a wrong description and had to be asked again.
- 2026-12-07: The secure "click" action passes a click on only to a button without access constraints (SecureTemplates.lua:557-563); the game's micro buttons have them on Forever, so a "click" proxy does nothing. A "/click <name>" macro reaches them. Check a secure delegation path in game before building a part on it.
- 2026-12-07: Another addon that moves the same game frame (Leatrix Plus's Enhance minimap re-anchors `Minimap`) undoes a takeover silently; ask the owner to turn the overlap off before the game check.
- 2026-12-07: A row laid out from text widths moves when a live value (frame rate, latency) gains a digit; reserve each live value's widest likely text when laying it out, and test the row with the widest values. Found by the owner twice, not by the tests, which used fixed values.
- 2026-12-07: Ask what "hide the game's X" covers before scoping it: the owner meant every game action bar, not only those a HaploBox bar replaces; likewise "compact" money meant a choice, all coins by default.
- 2026-12-08: When restyling a game frame, list its visible children (scroll bar and its steppers, the tab strip's overflow arrow, its buttons) and check every HaploBox addition (background, copy button) against each; the owner found three such gaps on the chat window (CH-MISS-2).
- 2026-12-08: A saved position moved to another screen size must keep its distance to an anchor (edge or centre) when the frames keep their size; scaling it by the screen ratio put a bar on top of the centred main bars in the smaller multibox window (D022).
- 2026-12-08: Take a new decision ID from the whole log, not from the row above: the log is not in number order, and D012 and D013 were each given twice.
