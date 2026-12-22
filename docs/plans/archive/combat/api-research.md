# Combat API research for HaploBox on WoW Forever (Interface 16001, 12.1 engine)

Read-only research, 2026-12-02. No HaploBox files changed.

Sources and versions
- Blizzard UI source: D:/repos/HaploBox-refs/clones/wow-ui-source-forever, HEAD d9c22e32cb240afb82bb2ecefbb78ef935333f59 "1.60.1 (71139)", 2026-11-25. Paths below are relative to its Interface/AddOns/.
- Decursive HEAD 4a5201ef (2026-11-30), toc "## Interface-Forever: 16001" (Decursive.toc:4). Forever detection: Dcr_DIAG.lua:703 (`DC.FOREVER = tocversion >= 16000 and tocversion < 20000`), :715 (`DC.RESTRICTED_AURAS = DC.FOREVER or DC.MN`), so all its 12.1 restricted-aura code paths run on Forever.
- Clique v5.1.8 and GTFO installed under _forever_ (both list 16001 in their toc). Water-Dispenser toc lists 16001.
- Doc flag meanings come from Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua (line numbers cited per flag).

Key vocabulary (SecretPredicatesDocumentation.lua)
- SecretWhenUnitAuraRestricted (:80-82): secret while Combat, Encounter, ChallengeMode or PvPMatch restriction is active; per-spell never/always-secret flags override.
- SecretWhenInCombat (:95-97): secret while the Combat restriction is active.
- SecretWhenUnitHealthMaxRestricted (:125-127): secret when the unit is not player-controlled.
- SecretWhenUnitThreatStateRestricted (:160-162) / ThreatValuesRestricted (:165-167): single-token or player/pet/ally-vs-target queries are "generally not secret".
- SecretInChatMessagingLockdown (:65-67): encounter, challenge mode, PvP match, or a communication-restricted map (dungeon/raid).
- RequiresUnitAuraAccess (:48-51), RequiresNonSecretAura (:28-30, returns nothing instead of erroring).
- "SecretArguments = AllowedWhenTainted" means addon code may pass a secret into the call (the display sinks). "AllowedWhenUntainted" means only secure code may pass secrets; tainted addon code passing a secret errors.

---

## 1. AuraContainer / CustomAuraContainerTemplate / SetAuraSlotCandidateFilters (includeDispelTypes)

Verdict: VERIFIED (source + Forever-flavoured working addon).

Evidence
- Template: Blizzard_AuraContainer/Blizzard_CustomAuraContainer.xml:5 `<AuraContainer name="CustomAuraContainerTemplate" virtual="true">` inside `<ScopedModifier useForbiddenObjectTable="true" allowUntaintedCreation="true">` (:4); toc loads Lua in the secure env and XML globally so addons can instantiate it (Blizzard_AuraContainer.toc, "UseSecureEnvironment: 1" plus comment).
- API (CustomAuraContainerSharedMixin, Blizzard_CustomAuraContainer.lua): AddAuraGroup :286, AddAuraSlot(slotKey, filterString, options) :417, GetAuraSlotFrame :441, SetAuraSlotEnabled :452, SetAuraSlotFilterString :459, SetAuraSlotCandidateFilters(slotKey, candidateFilters) :470, SetAuraSlotSortMethod :480, SetAuraProcessingPolicy :555. SetUnit(unitToken): Blizzard_AuraContainer.lua:40.
- candidateFilters fields (validator ValidateCandidateFilters :72-141): includeSpellIDs / excludeSpellIDs (maps; spell-ID matching only allowed for helpful auras on assistable units and harmful auras on non-assistable units, otherwise an includeSpellIDs filter rejects everything, :82-93 and Blizzard_AuraContainerUtil.lua:52-75, :95-112), includeDispelTypes / excludeDispelTypes (maps of dispel names such as "Magic", :95-104), maxDuration, processedAuraType, and booleans isFromPlayerOrPlayerPet, isRoleAura, isPriorityAura, isStealable, nameplateShowAll, nameplateShowPersonal, canApplyAura, isBossAura, isBossOrRoleAura (:128-141).
- Filtering happens inside secure code against `auraData.dispelName` (Blizzard_AuraContainerUtil.lua:117-127), so addon code never sees the secret value.
- Filter strings: AuraUtil.AuraFilters in Blizzard_FrameXMLUtil/AuraUtil.lua:270-288, incl. "RAID" (harmful auras the player can dispel, :274), "RAID_PLAYER_DISPELLABLE" (:284), "DISPELLABLE" (:287). Validated by AuraUtil.IsValidFilterString :298.
- Dispel display on buttons: CustomAuraButtonSharedMixin:AddDispelTypeTexture(texture, options) Blizzard_CustomAuraButton.lua:112, SetDispelTypeText :139, SetDurationCooldown :159, SetDurationBar :224, SetIcon :243. Options struct CustomAuraButtonDispelTypeTextureOptions (Blizzard_APIDocumentationGenerated/AuraContainerUtilDocumentation.lua:289-303: showWhenHarmful, showWithoutDispelType, stealableFilter, style, customDispelAssetMap, customDispelColorMap, customDispelColorCurve). Styles enum: AuraContainerSharedDocumentation.lua:18-30 (Border, BorderWithIcon, Icon, PreserveAsset, CustomAsset). Colour via curve calls C_UnitAuras.GetAuraDispelTypeColor in secure code (Blizzard_CustomAuraButton.lua:493-495).
- SecureGroupHeaderTemplate can attach one per child: attribute "auraContainerTemplate" makes `newChild.AuraContainer = CreateFrame("AuraContainer", nil, newChild, <template>)` (Blizzard_RestrictedAddOnEnvironment/SecureGroupHeaders.lua:111-112).

How Decursive does it (the pattern to copy, GPLv3: learn, do not paste)
- Per micro-unit frame: `CreateFrame("AuraContainer", nil, self.Frame, "CustomAuraContainerTemplate")` (Dcr_DebuffsFrame.lua:1154).
- One slot per cure priority (7..1) with filter "HARMFUL" and `candidateFilters = { includeDispelTypes = {Magic=true,...}, excludeSpellIDs = ... }`, empty includeDispelTypes hides the slot (:1263-1278). A separate "HELPFUL" slot with includeSpellIDs for stealth buffs (:1236-1251).
- All button styling happens in the `initializeFrame` callback: a full-size colour texture registered with `ab:AddDispelTypeTexture(border, {style = PreserveAsset, customDispelColorCurve = dsCurve, showWhenHarmful = true, showWithoutDispelType = false})` (:1197-1228). Comment at :1210-1212: "AuraButtons become inaccessible to addon code while auras are secret. Configure the display completely inside Blizzard's initializeFrame callback and update only the container later." Buttons get EnableMouse(false).
- Out-of-combat updates only call `SetAuraSlotCandidateFilters` (:1455-1472). Filters built per priority in Dcr_opt.lua:2280-2345 (D:GetAuraCandidateFiltersByPrio / D:SetColorCurve).
- c:SetUnit(Unit); c:SetShown(true); c:SetEnabled(true) (:1281-1283).

Combat restrictions / gotchas
- Result is display only: the addon knows "this slot's texture is showing" only visually; no Lua readback of which type is present (buttons are forbidden/inaccessible while auras are secret).
- Configure everything before combat; SetUnit / SetAuraSlotCandidateFilters / AddAuraSlot during combat are untested here (they are secure-env inbound calls; behaviour in lockdown is not documented). Decursive only changes filters from its out-of-combat attribute-update path.
- Clicks still go through the unit button underneath (Decursive's "DcrMicroUnitTemplateSecure"), so "which spell to cast" must be decided by priority/slot design, not by reading the aura.
- includeSpellIDs on harmful auras of friendly units is rejected unless the spell is NeverSecret (CanApplyIdentityCandidateFilters). Use dispel-type filters, not spell IDs, for debuffs on party members.

In-game check needed: yes. Confirm on Forever that (a) slots show for Magic/Curse/Poison/Disease debuffs on party members in combat, (b) SetAuraSlotCandidateFilters out of combat does not taint the unit button, (c) whether calling it in combat is blocked.

---

## 2. C_UnitAuras.GetAuraDispelTypeColor, C_CurveUtil colour curves, dispel type IDs

Verdict: VERIFIED for API existence and signature; dispel-type x values UNVERIFIED in Blizzard source (taken from Decursive).

Evidence
- Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua:264-284: `C_UnitAuras.GetAuraDispelTypeColor(auraInstanceUnit, auraInstanceID, curve) -> dispelTypeColor (ColorMixin)`. Flags: RequiresUnitAuraAccess, RequiresValidUnitAuraInstance, SecretWhenUnitAuraRestricted, SecretWhenCurveSecret, SecretArguments = "AllowedWhenUntainted". Doc: "remaps it to a color via a curve, with the dispel type ID used as the 'x' value."
- Blizzard_APIDocumentationGenerated/CurveUtilDocumentation.lua:11 CreateColorCurve(), :21 CreateCurve(), :31 EvaluateColorFromBoolean(bool, colorIfTrue, colorIfFalse) (AllowedWhenTainted, "Evaluates a potentially-secret boolean"), :49 EvaluateColorValueFromBoolean, :67 EvaluateGameCurve.
- Colour curve object: Blizzard_APIDocumentationGenerated/LuaColorCurveObjectAPIDocumentation.lua: AddPoint :11, ClearPoints :23, Copy :32, Evaluate(x) :47 (ConstSecretAccessor), EvaluateUnpacked :64, GetPoints :115, SetPoints :140. Curve types: LuaCurveObjectConstantsDocumentation.lua:6-17 (Linear 0, Step 1, Cosine 2, Cubic 3).
- Dispel type x values as used by Decursive (DCR_init.lua:125-145 DC.DTtoBT): None 0, Magic 1, Curse 2, Disease 3, Poison 4, Bleed 11 (BTtoDT also maps 9 to Bleed). Decursive builds a Step curve (DCR_init.lua:1548-1551), AddPoint(0, normalColor) then AddPoint(typeX, colorForPrio) per type (Dcr_opt.lua:2355-2363).
- Dispel names (strings for includeDispelTypes / customDispelColorMap): "Magic", "Curse", "Disease", "Poison", "Bleed", "None" (Blizzard_FrameXMLUtil/AuraUtil.lua DEBUFF_DISPLAY_INFO, :9 for Bleed; Blizzard_CustomAuraButton.lua:480-482 uses auraData.dispelName or "None").

Secret handling
- In combat (auras restricted) the returned colour is secret. Tainted addon code may only pass it to sinks that accept secrets (Texture:SetVertexColor / SetColorTexture are not confirmed here; Region:SetVertexColorFromBoolean exists, SimpleRegionAPIDocumentation.lua:205). Decursive avoids calling it directly while restricted: `auraInstanceID and (not D:AurasRestricted()) and C_UnitAuras.GetAuraDispelTypeColor(...)` (Decursive.lua:590) and otherwise relies on the AuraContainer's built-in curve path (section 1).
- Getting an auraInstanceID itself needs C_UnitAuras.GetUnitAuraInstanceIDs / GetAuraDataByIndex; in combat their fields (dispelName, spellId) are secret.

Can a unit's debuff dispel types be known in combat? Not as Lua values. Options:
1. AuraContainer slots with includeDispelTypes (display only, section 1).
2. "RAID"/"RAID_PLAYER_DISPELLABLE" filter strings on the slot let Blizzard decide "the player can dispel this".
3. Out of combat, auras are readable normally (HaploBox Auras.lua:33-34 already uses GetAuraDataByIndex with pcall).

In-game check needed: confirm the x values 1-4 on Forever (Decursive's values are empirical; no Blizzard enum for them was found in the source), and whether Texture:SetVertexColor accepts a secret ColorMixin from tainted code.

---

## 3. Unit health, range and threat in combat

Verdict: VERIFIED (docs + Blizzard CompactUnitFrame + EllesmereUI Forever usage).

UnitHealth
- Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1526-1541: `UnitHealth(unit, usePredicted = true) -> number`, SecretReturns = true (treat as always potentially secret for addon code), unit type UnitTokenPvPRestrictedForAddOns.
- UnitHealthMax :1472-1486, SecretWhenUnitHealthMaxRestricted (secret only when the unit is not player-controlled, so party members' max HP is normally plain).
- UnitHealthPercent(unit, usePredicted, curve) :1506-1524, "can be scaled via a curve for display purposes", SecretReturns. EllesmereUI uses `UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)` and colour curves (EllesmereUIRaidFrames/EUI_RaidFrames_Colors.lua:49-50, :559-577).
- StatusBar: Blizzard_APIDocumentationGenerated/SimpleStatusBarAPIDocumentation.lua SetMinMaxValues :229-238 and SetValue :355-363 are "AllowedWhenTainted" with SecretArgumentsAddAspect BarValue, so passing secret health/max is allowed; afterwards GetValue/GetMinMaxValues return secrets (:162-164, :38-40). SetStatusBarColor :282-285 accepts secret colours.
- Blizzard's own pattern: CompactUnitFrame_UpdateHealth passes UnitHealth straight to healthBar:SetValue (Blizzard_UnitFrame/Shared/CompactUnitFrame.lua:724-737).
- HaploBox Party.lua:498-511 already does this correctly (SetMinMaxValues/SetValue with raw values, then percent text via plain math only if not secret, else UnitHealthPercent into SetFormattedText inside pcall).
- What you cannot do: compare, threshold ("below 50%"), sort by health, or decide heal targets in Lua from secret health. FontString:SetFormattedText with a secret number works for display (Party.lua pattern, EllesmereUI).

Range
- UnitInRange(unit) -> inRange, checkedRange: UnitDocumentation.lua:1700-1715, SecretReturns. Use Region/Frame:SetAlphaFromBoolean(value, alphaIfTrue, alphaIfFalse) (SimpleRegionAPIDocumentation.lua:134-145, SimpleFrameAPIDocumentation.lua:1145; AllowedWhenTainted). EllesmereUI: `b:SetAlphaFromBoolean(UnitInRange(unit), ca, oor*ca)` (EUI_RaidFrames_PetFrames.lua:267; Visibility.lua:127-150). HaploBox Party.lua:549-560 already handles this.
- C_Spell.IsSpellInRange(spell, unit) -> bool|nil: SpellDocumentation.lua:948-963, no secret flag; EllesmereUI uses it for rez/friendly range and treats nil as unknown (EUI_RaidFrames_Visibility.lua:120-140; BossFrames.lua:113-119 checks issecretvalue first anyway).
- UnitIsConnected :1855 and UnitIsDeadOrGhost :1931 carry no secret flags.

Threat
- UnitThreatSituation(unit, mobUnit?) -> number|nil: UnitDocumentation.lua:3279-3294, SecretWhenUnitThreatStateRestricted; single-token and player/ally-vs-target queries "generally not secret" (SecretPredicates :160-162).
- UnitDetailedThreatSituation(unit, mobUnit) -> isTanking, status, scaledPercentage, rawPercentage, rawThreat: :1086-1106, MayReturnNothing, SecretWhenUnitThreatValuesRestricted (:165-167).
- Blizzard CompactUnitFrame uses both (CompactUnitFrame.lua:569, :616, :626, :979, :1010). EllesmereUI reads UnitThreatSituation(unit) and drops a secret status to nil (EllesmereUIRaidFrames.lua:1236-1239).
- Event UnitThreatSituationUpdate (UnitDocumentation.lua:4900).

Gotchas: always guard with issecretvalue before comparing (rule S-1); compound tokens (e.g. "party1target") are more likely secret on restricted maps (SecretWhenUnitComparisonRestricted :120-122).

In-game check needed: confirm which of UnitHealth/UnitThreatSituation actually come back secret for party members out of instances on Forever (docs say "may"; real secrecy depends on restriction state).

---

## 4. Secure templates, click casting, bindings

Verdict: VERIFIED (SecureGroupHeaderTemplate, SecureActionButtonTemplate, SecureUnitButtonTemplate, SetOverrideBindingClick, C_ClickBindings, ClickCastFrames via Clique). Global SetBindingClick: UNVERIFIED in Blizzard source (not in the generated docs; only the restricted-handle method exists in source).

Evidence
- Blizzard_RestrictedAddOnEnvironment/SecureGroupHeaders.xml:5 SecureGroupHeaderTemplate, :15 SecurePartyHeaderTemplate (showParty), :22 SecureRaidGroupHeaderTemplate (showRaid), pet headers below. Logic in SecureGroupHeaders.lua: "initialConfigFunction" :115, "template"/"templateType" :168-169, showSolo :270, groupBy :399, auraContainerTemplate :111-112.
- Blizzard_FrameXML/SecureTemplates.xml:4 SecureActionButtonTemplate (mixin SecureActionButtonMixin), :21 SecureUnitButtonTemplate.
- Attribute resolution: SecureTemplates.lua:70-93 SecureButton_GetModifierPrefix (order "alt-ctrl-shift-", or a "modifiers" attribute), :101-117 button suffix (LeftButton 1, RightButton 2, MiddleButton 3, Button4..31 as numbers, else "-name"), :119-138 SecureButton_GetModifiedAttribute (lookup prefix..name..suffix with "*" wildcards, "useparent-<name>" fallback). So "shift-type1", "*type2", "ctrl-spell1" all work.
- Action types: SECURE_ACTIONS table in SecureTemplates.lua: menu :262, togglemenu :269, actionbar :322, action :341, pet :370, flyout :379, multispell :387, spell :396, toy :407, item :418, macro :450, cancelaura :471, stop :499, target :506, focus :521, assist :526, maintank :545, mainassist :551, click :557, attribute :566, raidtarget :582, worldmarker :605.
- Key down vs up: SecureActionButton_ShouldUseOnKeyDown reads attribute "useOnKeyDown", else CVar ActionButtonUseKeyDown (SecureTemplates.lua:793-799); clickAction = (down and useOnKeyDown) or (not down and not useOnKeyDown) (:810-811). Register the button for both "AnyDown","AnyUp" or the click is silently ignored for one CVar setting.
- C_ClickBindings: Blizzard_APIDocumentationGenerated/ClickBindingsDocumentation.lua: CanSpellBeClickBound :11, ExecuteBinding :26 (HasRestrictions), GetBindingType :39, GetEffectiveInteractionButton :55, GetProfileInfo :71. SecureUnitButton_OnClick (SecureTemplates.lua:842-870) first asks C_ClickBindings.GetBindingType(button, modifiers) and, for Spell/Macro/PetAction bindings, executes Blizzard's click binding and RETURNS before reading the frame's own "type" attributes (:847-855). Interaction bindings remap the button (:860-862); a "target"/"menu" type with no matching interaction binding is suppressed (:864-870).
- SetOverrideBindingClick: used by Blizzard (Blizzard_GamepadSharedUtility/InputBindingStack/InputButtonBinding.lua:28) and wrapped for restricted snippets as HANDLE:SetBindingClick(priority, key, name, button) (Blizzard_RestrictedAddOnEnvironment/RestrictedFrames.lua:545-561). Clique uses the restricted form `self:SetBindingClick(true, key, clickableButton, button)` (Clique/core/attributes.lua:16).
- ClickCastFrames contract (Clique, not Blizzard): Clique replaces the global with a metatable; assigning `ClickCastFrames[frame] = true` registers, nil/false unregisters (Clique/core/core.lua:134-150); Clique also exposes ClickCastHeader (core.lua:156) for secure header registration. HaploBox already does `ClickCastFrames = ClickCastFrames or {}; ClickCastFrames[r] = true` (Party.lua:343-344), which works whether Clique loads before or after.
- Clique flags a conflict when Blizzard click bindings move Target off LeftButton or OpenContextMenu off RightButton (Clique/core/utils.lua:497-521) and warns when bindings share the Self Cast modifier (:539-554).

Combat restrictions
- SetAttribute, Show/Hide, SetPoint on protected frames and creating secure children are blocked in combat (InCombatLockdown, RestrictedActionsDocumentation.lua:45). Configure buttons out of combat or via restricted snippets (SecureHandler templates).
- If a unit button uses SecureUnitButtonTemplate and the user has Blizzard click bindings for Spell/Macro on that click, Blizzard's binding wins over HaploBox's "type"/"spell" attributes (see above). SecureActionButtonTemplate buttons do not run that click-binding branch (it is in SecureUnitButton_OnClick only).

In-game check needed: confirm useOnKeyDown behaviour with HaploBox's RegisterForClicks; confirm global SetBindingClick exists on Forever (`type(SetBindingClick)`); Clique coexistence with HaploBox rows created by a SecureGroupHeader.

---

## 5. C_UnitAuras.AddAuraSound / RemoveAuraSound / AddPrivateAuraAppliedSound

Verdict: VERIFIED.

Evidence
- Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua:11-27 `C_UnitAuras.AddAuraSound(trigger, sound) -> auraSoundID|nil`, HasRestrictions = true. Doc: sound stops after five seconds; throttleSeconds must be 0-5.
- Trigger enum Enum.UnitAuraSoundTrigger: Added 0, ApplicationsIncreased 1, Removed 2 (UnitAuraConstantsDocumentation.lua:6-16).
- UnitAuraSoundInfo (UnitConstantsDocumentation.lua:43-54): unitToken (string, required), spellID (number, required), soundFileName or soundFileID, outputChannel, throttleSeconds (invalid value rejects the registration).
- RemoveAuraSound(auraSoundID): UnitAuraDocumentation.lua:533-541.
- AddPrivateAuraAppliedSound is deprecated: Blizzard_Deprecated/Shared/Deprecated_12_1_0.lua:22-26 maps it to AddAuraSound(Enum.UnitAuraSoundTrigger.Added, sound) and RemovePrivateAuraAppliedSound to RemoveAuraSound, and only when CVar loadDeprecationFallbacks is on (:4-6). Do not use it.

Scope and restrictions
- Registration is per (unit token, exact spell ID). Decursive: "AddAuraSound requires an exact public spell ID (no API to register a sound by type...)" (Dcr_12_1_Sounds.lua:60). For Forever it ships a large Magic spell list (from Wowhead forever dispel-type filter) and registers unit x spell x sound (:91-130, :300-316, :342-357 with pcall).
- HasRestrictions: both working addons only register while no restriction is active. Decursive reschedules if D:AurasRestricted() (Dcr_12_1_Sounds.lua:326-330). GTFO checks Combat, Encounter, ChallengeMode, PvPMatch via GetAddOnRestrictionState and retries on ADDON_RESTRICTION_STATE_CHANGED -> Inactive (GTFO_Retail.lua:18-24, :306-322, :325-340); it notes the Map restriction "reports false positives" (:23).
- Playback happens client-side in combat after registration; no Lua callback.
- Unit tokens are fixed at registration: party roster changes require re-registration out of combat.

In-game check needed: how many registrations Forever tolerates (Decursive registers hundreds), and whether "party1".."party4" tokens follow roster changes.

---

## 6. C_DamageMeter

Verdict: VERIFIED (docs; used by Details, EllesmereUIDamageMeters on Forever). Blizzard's own meter UI load on Forever is UNVERIFIED (Blizzard_DamageMeter.toc: "AllowLoadGameType: standard, camelot").

Evidence: Blizzard_APIDocumentationGenerated/DamageMeterDocumentation.lua
- GetAvailableCombatSessions() -> {sessionID, name, durationSeconds} :11-19 (no secret flag).
- GetCombatSessionFromID(sessionID, DamageMeterType) :21-37 and GetCombatSessionFromType(DamageMeterSessionType, DamageMeterType) :39-55 -> DamageMeterCombatSession; both SecretWhenInCombat.
- GetCombatSessionSourceFromID(sessionID, type, sourceGUID?, sourceCreatureID?) :57-75 and ...FromType :77-95 -> {combatSpells, maxAmount, totalAmount}; SecretWhenInCombat.
- GetSessionDurationSeconds(sessionType) :97-111; IsDamageMeterAvailable() -> isAvailable, failureReason :113-122; ResetAllCombatSessions() :124-127.
- Events: DAMAGE_METER_COMBAT_SESSION_UPDATED (type, sessionID) :133-142, DAMAGE_METER_CURRENT_SESSION_UPDATED :144-148, DAMAGE_METER_RESET :150-154.
- Structures: DamageMeterCombatSource :194-212 (sourceGUID and name ConditionalSecret, classFilename/isLocalPlayer/deathRecapID/classification NeverSecret, specIconID SecretValue, totalAmount, amountPerSecond, deathTimeSeconds); DamageMeterCombatSpell :215-228; DamageMeterCombatSpellUnitDetails :231-243.
- Enums (DamageMeterConstantsDocumentation.lua): DamageMeterSessionType Overall 0, Current 1, Expired 2 (:35-45); DamageMeterType DamageDone 0, Dps 1, HealingDone 2, Hps 3, Absorbs 4, Interrupts 5, Dispels 6, DamageTaken 7, AvoidableDamageTaken 8, Deaths 9, EnemyDamageTaken 10 (:95-113).
- Users: Details boot.lua:297-310, :404; core/parser_nocleu1.lua:3053-3057; EllesmereUIDamageMeters EUI_DamageMeters_Format.lua:346-347, :422-423 (Deaths type), :446-459, :641-667 (pcall around every call); EUI_DamageMeters_State.lua:431-443.
- Blizzard's own entry rendering passes totals to StatusBar SetMinMaxValues/SetValue and text (Blizzard_DamageMeter/DamageMeterEntry.lua:184-197, :482-484), i.e. display sinks.

Secret handling: in combat the session tables' numbers (and possibly names/GUIDs) are secret: display via StatusBar/FontString only, no sorting/comparison/arithmetic until combat ends; then re-read for plain values. Deaths: use DamageMeterType.Deaths (deathTimeSeconds, deathRecapID).

In-game check needed: IsDamageMeterAvailable() on Forever and the failureReason; whether combatSources order is already sorted (so no Lua sort needed in combat).

---

## 7. C_RestrictedActions.GetAddOnRestrictionState, ADDON_RESTRICTION_STATE_CHANGED, addon messages in encounters

Verdict: VERIFIED.

Evidence
- Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua: CheckAllowProtectedFunctions(object, silent) :11-27, GetAddOnRestrictionState(type) -> state :29-43, InCombatLockdown :45-53, IsAddOnRestrictionActive(type) :55-69 ("always return false during dispatch of ADDON_RESTRICTION_STATE_CHANGED"). Events ADDON_ACTION_BLOCKED :75, ADDON_ACTION_FORBIDDEN :86, ADDON_RESTRICTION_STATE_CHANGED(type, state) :97-107 (fired before a restriction becomes active and after it ends), MACRO_ACTION_BLOCKED :109.
- Enums (RestrictedActionsConstantsDocumentation.lua): AddOnRestrictionState Inactive 0, Activating 1, Active 2 (:6-17); AddOnRestrictionType Combat 0, Encounter 1, ChallengeMode 2, PvPMatch 3, Map 4, Chat 5 (:19-33).
- Usage on Forever: Decursive Dcr_Events.lua:380-440 (reads all types at load, tracks via the event; observation "S_Active is never fired, only S_Activating", and setting the *Forced CVars does not fire the event); GTFO_Retail.lua:18-24, :306-340.
- Addon messages: C_ChatInfo.SendAddonMessage(prefix, message, chatType?, target?) -> Enum.SendAddonMessageResult (ChatInfoDocumentation.lua:516-533, SecretArguments = "NotAllowed"); result AddOnMessageLockdown = 11 (ChatConstantsDocumentation.lua:147-168). C_ChatInfo.InChatMessagingLockdown() :293-301; AreOutgoingAddonChatMessagesRestricted() :11-19 (realm-level). Received/related chat values are SecretInChatMessagingLockdown (encounter, challenge mode, PvP match, or a communication-restricted map such as a dungeon or raid, SecretPredicates :65-67).

Gotchas
- Treat "Activating" as already restricted (Decursive tests ~= Inactive; GTFO too).
- Inside dungeons/raids comms may be blocked for the whole instance (Map/Chat), not only during a boss pull. HaploBox rule S-3 already requires handling result 11.
- GTFO says the Map type reports false positives on Forever.

In-game check needed: which types turn on in Forever dungeons (Map? Chat?) and whether SendAddonMessage returns 11 inside an instance out of combat.

---

## 8. Trade: container pickup, ClickTradeButton, TRADE_SHOW, "NPC" unit

Verdict: VERIFIED for C_Container functions, TRADE_SHOW, "NPC" token and ClickTradeButton (Blizzard UI + Water-Dispenser on 16001). AcceptTrade is not used: accepting a trade stays the player's own click on the Blizzard Trade button.

Evidence
- Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua: C_Container.PickupContainerItem(containerIndex, slotIndex) :420-429, SplitContainerItem(containerIndex, slotIndex, amount) :572-582, UseContainerItem(containerIndex, slotIndex, unitToken?, bankType?, reagentBankOpen) :584-596, GetContainerItemInfo :192, GetContainerNumSlots :313. None flagged HasRestrictions. The global PickupContainerItem is not used anywhere in the Forever UI source; use C_Container.
- Blizzard_APIDocumentationGenerated/TradeInfoDocumentation.lua: C_TradeInfo.AddTradeMoney :11, PickupTradeMoney :17, SetTradeMoney :28 (all HasRestrictions); events TRADE_SHOW :141-143, TRADE_CLOSED :76, TRADE_UPDATE :157, TRADE_ACCEPT_UPDATE(playerAccepted, targetAccepted) :65-72, TRADE_PLAYER_ITEM_CHANGED :94, TRADE_TARGET_ITEM_CHANGED :147, TRADE_REQUEST(name) :125.
- Blizzard trade frame (Blizzard_UIPanels_Game/Mainline/TradeFrame.lua): registers TRADE_SHOW :7; partner shown via "NPC" unit token: SetPortraitTexture(..., "NPC") :75, GetUnitName("NPC") :77, :92; ClickTradeButton(slot) when the cursor holds an item :249-254; TradeFrame.xml: ClickTradeButton(id) on click/drag :144-151, ClickTargetTradeButton :99, AcceptTrade on the Trade button :422.
- ClickTradeButton/AcceptTrade/ClickTargetTradeButton are legacy globals not present in the generated docs.
- Water-Dispenser (16001): auto-fills from the TRADE_SHOW handler with no hardware click (Features/Dispenser.lua:780-797 -> FillTrade); uses ClearCursor + ClickTradeButton(i) (:93-97), C_Container.PickupContainerItem for merges (Features/Bag-Moves.lua:107-118) and C_Container.SplitContainerItem (:225); notes ClickTradeButton is a server round trip and the bag slot locks before the ack (Dispenser.lua:31-38); refuses to act in combat (ClearTrade/PrintCombatBlocked :45-86); captures UnitName("NPC") at TRADE_SHOW because it is gone by close (Features/Core.lua:20). It never calls AcceptTrade.

Gotchas: cursor state is not reliable in the same frame after SplitContainerItem (Bag-Moves.lua:211-222); one item per ClickTradeButton; wait for BAG_UPDATE/TRADE_PLAYER_ITEM_CHANGED rather than assuming success. Trades do not run in combat.

In-game check needed: none for accept (out of scope). 04.3 checks one placement per click with the real trade window.

---

## 9. Vanilla dispel spells on Forever

Verdict: Spell IDs VERIFIED from Decursive's classic table (used on Forever because DC.WOWC includes DC.FOREVER, Dcr_DIAG.lua:704; table reassigned under `if DC.WOWC then` DCR_init.lua:1991, IDs at :2043-2066, types at :522-631). Not present in Blizzard UI source. Rank coverage on Forever: in-game check.

| Class | Spell | ID | Removes (Decursive Types) | Evidence |
|---|---|---|---|---|
| Priest | Dispel Magic (R1) | 527 | Magic (friendly), enemy Magic | DCR_init.lua:2052, :572-576 |
| Priest | Dispel Magic (R2) | 988 | Magic, enemy Magic | :2066, :578-582 (rank 1 not detected once rank 2 is learned) |
| Priest | Cure Disease | 528 | Disease | :2056, :596-600 |
| Priest | Abolish Disease | 552 | Disease | :2054, :590-594 |
| Paladin | Purify | 1152 | Poison, Disease | :2053, :584-588 |
| Paladin | Cleanse | 4987 | Magic, Disease, Poison | :2049, :547-551 |
| Druid | Remove Curse | 2782 | Curse | :2043 (DSI key SPELL_REMOVE_CURSE_DRUID; the comment at :524 points to 475 but the ID is 2782) |
| Druid | Cure Poison | 8946 | Poison | :2061, :621-625 |
| Druid | Abolish Poison | 2893 | Poison | :2055, :608-612 |
| Shaman | Cure Poison | 526 | Poison | :2060, :615-619 |
| Shaman | Cure Disease | 2870 | Disease | :2058, :602-606 |
| Mage | Remove Lesser Curse | 475 | Curse | :2044 (key SPELL_REMOVE_CURSE_MAGE) |
| Warlock (Felhunter) | Devour Magic | 19505 | Magic, enemy Magic (pet spell) | :2062, :627-631 (Pet = true) |
| Shaman (offensive) | Purge | 370 | enemy Magic | :2048 |

Also present in Decursive for classic: Remove Greater Curse 412113 (Season of Discovery only, :2045-2047, probably not on Forever); Mage Polymorph 118 / Warlock Fear 5782 for Charmed units.
Notes: SpellMacros / secure buttons should cast by spell name (rank-less) or highest known ID via spellbook, since ranks differ (Devour Magic has several ranks; 19505 is rank 1). Devour Magic needs the pet action ("pet" action type or /cast via pet bar), not a player spell attribute.

In-game check needed: C_Spell.DoesSpellExist / IsSpellKnown for each ID on Forever; confirm Felhunter Devour Magic can be cast on a party member through a secure button.

---

## Biggest risks
1. No Lua-readable dispel info in combat: dispel targeting must be built from AuraContainer slots (display) + per-priority secure click buttons; any "auto-decide who to dispel" logic in Lua cannot work in combat.
2. Secret health: heal-priority or threshold logic (lowest HP, below X%) cannot run in combat; only display.
3. Blizzard click bindings override SecureUnitButtonTemplate attributes for bound Spell/Macro clicks (SecureTemplates.lua:847-855); use SecureActionButtonTemplate for HaploBox's own casting rows or detect conflicts like Clique does.
4. AddAuraSound needs exact spell IDs and an unrestricted state; roster changes in combat leave stale registrations.
5. Addon comms may be blocked for the whole time inside a dungeon/raid (Map/Chat restriction), not only in boss fights.
6. Dispel-type curve x values (1 Magic, 2 Curse, 3 Disease, 4 Poison) come from Decursive, not from a Blizzard enum.
