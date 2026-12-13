# Pre-Mortem Record (Own windows plan)

> Durable, plan-scoped bridge between Pre-Mortem, implementation, and Captain Hindsight. Kept with the disposable plan until sign-off; durable lessons graduate to the roadmap.
>
> **History rule.** Prediction fields describe what was believed before implementation. Once implementation begins they are not rewritten; Hindsight appends calibration instead.

## Prediction register

**Scope and date.** Pre-mortem of 2026-12-12 for the whole plan, box 00.11, run before any code. It builds on the research (research.md) and on the Window look plan's PM-1 to PM-5 (docs/plans/windowlook/pre-mortem.md). Those still bind every window that keeps its skin.

**Failed future.** The owner switches the first own windows on, and:
- pressing C opens ours, but the game's character window is half open behind it;
- the next game window opens pushed to the middle, and Esc needs two presses;
- in combat the spellbook gives "Interface action blocked", or the game's book opens over ours;
- the Training page, click binding mode and Train all are quietly gone;
- weeks later a quest whose reward is a currency choice cannot be finished in our dialog.

| ID | Predicted severity | Failure | Cause | Basis | Predicted detection | Guardrail | Resolution | Plan refs |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | The takeover leaves the game's window half open. After our window takes over, the game's window is still open but unseen, or flashes for a frame. The panel manager keeps its slot, so the next game window (merchant, a skinned one) opens pushed aside. Esc needs two presses; the micro button stays lit | The game opens its windows with ShowUIPanel from its own Toggle functions and events. Hiding the frame from our hook calls Hide on a UIPanel from addon code, which the manager does not see. Calling HideUIPanel from addon code can taint the manager's layout. Parking the frame (the Bags way) works for plain frames, not for panels the manager places | `[evidence: research §2 "The panel manager"; Blizzard_UIParentPanelManager/Mainline/UIPanelWindows.lua (CharacterFrame area left)]`; `[inference]` for how the manager reacts to a hidden or parked panel | In production (the harness stubs do not model the panel manager) | One takeover method per opening kind (Toggle function, game event, interaction manager), proven by an in-game probe before any window is built on it. The probe reports the panel slots (`GetUIPanel`), the number of Esc presses, the micro button, and the taint log in and out of combat. The chosen method is one helper that every own window uses. Tests per kind check that the game's window never shows | Pending | 01.1, 01.2, 01.3, 01.7, D003 |
| PM-2 | High | A window used in combat breaks. Opening the spellbook, the character window or collections in combat gives "Interface action blocked", or nothing opens. A spell in our book casts nothing in combat. Or the game's protected spellbook opens over ours, because it cannot be hidden then | A secure action button makes its parent window protected: the window can no longer be shown, hidden or moved in combat. PlayerSpellsFrame and CollectionsJournal are protected, so keeping them from showing in combat is refused | `[evidence: Window look probe PlayerSpellsFrame:IsProtected() true, false; Window look 00.10 CollectionsJournal:IsProtected() true; research §2 "Protected and restricted"]` | In production | No secure child in a window that we show or hide in combat. Secure buttons live on a layer of their own, set up out of combat. Each window with secure actions records in a decision what combat does: view only, or casting as set up before combat. Harness tests run with combat lockdown. Our key bindings open our window (override bindings set out of combat), so the game's Toggle is not called for them. A protected game window is never hidden in combat. The owner checks each window in combat | Pending | 01.3, 03.1, 03.2, 03.6, 05.4, 05.6 |
| PM-3 | High | A feature quietly vanishes. After the switch, a feature drawn on or hooked into a game window is gone: Training and Spell Macros pages, click binding mode, Train all, auto gossip, TSM's mailing and vendoring screens, Questie's marks in the gossip. Or the game's window opens over ours because another addon opens it | Those features hook the game's frame or its functions, and our window never calls those hooks. Another addon may call ShowUIPanel or the game's Toggle itself | `[evidence: research §2 "HaploBox parts that touch these windows"; roadmap: TSM, Nova and Wowhead stay]`; `[inference]` for third-party hooks | Silent (nothing errors) | Each window's Integration analysis lists every HaploBox part and every add-on in the owner's AddOns folder that names the window's global or hooks it. Each is moved to our window, kept on the game's window, or our window yields to it (as the auction house yields to TSM). One test per HaploBox feature on the own window. The owner check names each feature | Pending | 01.3, 03.4, 07.1, 07.2, 07.3, 07.4, each subject's Integration analysis |
| PM-4 | Medium | A rare case cannot be done. Weeks later a rare path does nothing or shows wrong in our window: a quest reward that is a currency choice, a gossip with its own art kit, a paragon reputation, a merchant item with an extended cost, a gear set tied to a spec. The player cannot finish it, because the game's window is gone | The window is rebuilt from the game's code, and our tests model our own reading of the game functions, so rare branches are missed | `[evidence: research §1: QuestInfo.lua's reward cases (1419 lines); MerchantFrame's extended cost and refund confirms]` | In production, late | Every own window has a "game window" button, and Shift while opening, that open the game's own window that one time. Each window's boxes start with a parity list taken from the game's source (each feature in its research row). Each item is ticked, or named "game window only" in the README. Each window has its own switch | Pending | 01.3, 02.2, 07.2, 07.3, each window box |
| PM-5 | Medium | The plan stalls part way. After a few windows, both the skin and our own window need upkeep, replaced windows keep dead skin specs, and patch work doubles | About 50 windows, several of them L or XL. P030 says "all of them in the end" | `[evidence: research §1 sizes]` | Silent (slow drift) | The plan covers only the order the owner confirms (00.9). Windows with a "keep skinned" verdict stay in Window look by decision until a later plan. When a window is replaced, its skin spec, contract paths and tests go in the same change (no old path). Each subject closes with Hindsight | Pending | 00.9, D002, plan §6.29, 01.3, 03.5, 05.5, 06.3, each window box |

## Assumptions

| Assumption | If false | How we know |
|---|---|---|
| Our own window (not protected, no secure child) can be shown and hidden in combat | Every own window has to be opened before combat | Research §2; Bags' own windows already open in combat (in-game use since the Inventory plan) |
| An override key binding set out of combat stays in force in combat | Keys open the game's window in combat | Probe 01.2 |
| The game's window can be kept from showing out of combat without taint | PM-1 has no clean fix, and the plan needs another entry design | Probe 01.2 |

## Verdict

PROCEED WITH GUARDRAILS. The approach is sound, but the takeover (PM-1) and combat (PM-2) must be proven in game on cheap windows before anything large is built on them.

## Captain Hindsight calibration

| ID | Outcome | Observed impact | Actual detection | Mitigation effectiveness | Severity calibration | Notes |
|---|---|---|---|---|---|---|
| PM-1 (subject 02) | Inconclusive | None yet: the keys go to ours by override bindings of the game's own commands, the game's tabs pass or switch through ShowSubFrame; tests show the game's frame not shown in the harness; the panel slot result is pending (the harness does not model the panel manager) | Not yet; the override-binding click behind U was verified on Forever | Override bindings and the probe's chosen method (01.2) | High holds | The owner's 02.6 check |
| PM-3 (subject 02) | Prevented Prediction | The game window's OnShow and OnHide side effects were listed and each recorded as not needed with why; DataBars' watched faction is set through the game function | Before merge | Effective | High holds | 02.6 names watching a faction |
| PM-4 (subject 02) | Inconclusive | Parity lists from the Camelot files; game-window-only and not-built items named in the README (the gear page until 04, View renown, the sort and legacy filters, the currency filter and transferable tip, the PvP badge art and reward ring; the currency tab pulse was added at this checkpoint) | Not yet | Parity lists done; the game window button covers the rest | Medium holds | 02.6 compares each tab with the game's |
| PM-5 (subject 02) | Prevented Prediction | No skin entry to retire: the CharacterFrame spec is a shared shell kept until 04 by plan §6.29 | Before merge | Effective | Medium holds | Retires with 04 (superseded by D013: the CharacterFrame spec stays whole, plan §6.29) |
| PM-2 (subject 03) | Inconclusive | None yet: the harness (protected-frame stubs, combat lockdown) passes; nothing has run in the client | Before merge for the cases the stubs model (Codex found the deferred onShow and the hidden layer's sync) | Layer of its own, combat decision D011, key buttons: effective in the harness | High holds: a wrong guess only shows in the client | Horizon is the owner's 03.6 check |
| PM-3 (subject 03) | Prevented Prediction | Training, Spell Macros and click binding were moved to our book and kept on the game's; review caught two quiet leaks (parts that were switched off attached to our book; binding mode surviving the book being switched off) | Before merge (Codex review of 03.4) | Effective: the per-feature tests on both books caught what the design missed | High holds: both leaks would have been silent | The owner's 03.6 check names each feature |
| PM-4 (subject 03) | Inconclusive | A parity list from Forever's Camelot book; game-window-only items named in the README | Not yet | Parity list done; the game-window button covers the rest | Medium holds | 03.6 |
| PM-5 (subject 03) | Prevented Prediction | The spellbook's Window look entries, contract names and pins went in 03.5, in the same subject | Before merge | Effective | Medium holds | |

## Misses

| ID | Failure | Why missed | Future lesson |
|---|---|---|---|
