-- Meter probe: a temporary read-only check of what the client gives addons in combat
-- (damage meter sessions and threat), so the meter windows are built on what really
-- works. /hb meterprobe shows a small frame; /hb meterprobe print writes the same to
-- chat. Nothing is sent, saved or acted on. To be removed once the meters are built.
local HB = HaploBox

local M = HB.NewModule("meterprobe", { title = "Meter probe (temporary)" })

local function secret(v) return issecretvalue and issecretvalue(v) or false end
-- a plain word for any value: never concatenates a secret
local function word(v)
	if secret(v) then return "secret" end
	if v == nil then return "nil" end
	return tostring(v)
end

local TYPES = { { "damage", 0 }, { "healing", 2 }, { "deaths", 9 } }
local UNITS = { "player", "party1", "party2", "party3", "party4" }

-- One report as rows: each row { text = plain format, args = values to show }.
-- In the frame the values go through SetFormattedText (secrets display); in chat they
-- become words.
local function rows()
	local out = {}
	local function row(fmt, ...) out[#out + 1] = { fmt = fmt, args = { n = select("#", ...), ... } } end
	local DMx = C_DamageMeter
	if not DMx then
		row("damage meter: unavailable (no C_DamageMeter)")
	else
		local ok, avail, reason = pcall(DMx.IsDamageMeterAvailable)
		if not ok then row("damage meter: IsDamageMeterAvailable failed")
		else row("damage meter available: %s, reason: %s", avail, reason) end
		for _, t in ipairs(TYPES) do
			-- each meter on its own: a field that throws ends only its own lines
			local okT = pcall(function()
			local okS, s = pcall(DMx.GetCombatSessionFromType, 1, t[2])
			if not okS then
				row(t[1] .. ": cannot read the session")
			elseif type(s) ~= "table" then
				row(t[1] .. ": no session (" .. word(s) .. ")")
			else
				local src = s.combatSources
				local okN, n = pcall(function() return #src end)
				if type(src) ~= "table" or not okN then
					row(t[1] .. ": sources cannot be inspected")
				elseif secret(n) then
					row(t[1] .. ": sources %s (count secret)", n)
				elseif n == 0 then
					row(t[1] .. ": empty (0 sources)")
				else
					row(t[1] .. ": " .. n .. " sources, total %s" .. (secret(s.totalAmount) and " (secret)" or ""), s.totalAmount)
					for i = 1, math.min(5, n) do
						local e = src[i]
						if type(e) ~= "table" then
							row("  " .. i .. ": cannot be inspected")
						else
							local flags = (secret(e.name) and " name-secret" or "") .. (secret(e.totalAmount) and " total-secret" or "")
								.. (secret(e.amountPerSecond) and " ps-secret" or "") .. (e.isLocalPlayer == true and " me" or "")
							row("  " .. i .. ": %s %s (%s/s) " .. word(e.classFilename) .. flags, e.name, e.totalAmount, e.amountPerSecond)
						end
					end
				end
			end
			end)
			if not okT then row(t[1] .. ": cannot be inspected (a field could not be read)") end
		end
	end
	if not UnitDetailedThreatSituation then
		row("threat: unavailable")
	else
		for _, u in ipairs(UNITS) do
			if UnitExists and UnitExists(u) then
				local ok, tanking, status, scaled, raw, value = pcall(UnitDetailedThreatSituation, u, "target")
				if not ok then
					row("threat " .. u .. ": call failed")
				elseif not secret(tanking) and not secret(status) and tanking == nil and status == nil then
					row("threat " .. u .. ": nothing (no target or no threat)")
				else
					local flags = (secret(status) and " status-secret" or "") .. (secret(scaled) and " pct-secret" or "") .. (secret(value) and " value-secret" or "")
					row("threat " .. u .. ": tanking %s status %s %s%% value %s" .. flags, tanking, status, scaled, value)
				end
			end
		end
	end
	local RA, T = C_RestrictedActions, Enum and Enum.AddOnRestrictionType
	if RA and RA.GetAddOnRestrictionState and T then
		local parts = {}
		for _, k in ipairs({ "Combat", "Encounter", "Map", "Chat" }) do
			local ok, st = pcall(RA.GetAddOnRestrictionState, T[k])
			parts[#parts + 1] = k .. " " .. (ok and word(st) or "?")
		end
		row("restrictions (0 off, 1 starting, 2 on): " .. table.concat(parts, ", "))
	end
	row("in combat: " .. word(InCombatLockdown()))
	return out
end

-- chat: the format with each value as a word
local function plain(r)
	local words = {}
	for i = 1, r.args.n do words[i] = word(r.args[i]) end
	local ok, s = pcall(string.format, r.fmt, unpack(words, 1, r.args.n))
	return ok and s or r.fmt
end

local frame, lines, ticker = nil, {}, nil
local function paint()
	local list = rows()
	for i, r in ipairs(list) do
		local fs = lines[i]
		if not fs then
			fs = frame:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
			fs:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 13)
			fs:SetJustifyH("LEFT")
			lines[i] = fs
		end
		-- secrets go to the sink as they are; plain values (booleans, nil) as words
		local args = {}
		for j = 1, r.args.n do
			local v = r.args[j]
			if secret(v) then args[j] = v else args[j] = word(v) end   -- never a truth test on v
		end
		local ok = pcall(fs.SetFormattedText, fs, r.fmt, unpack(args, 1, r.args.n))
		if not ok then fs:SetText(r.fmt:gsub("%%[sd%%]", "?") .. "  (display error)") end
		fs:Show()
	end
	for i = #list + 1, #lines do lines[i]:Hide() end
	frame:SetHeight(16 + #list * 13)
end

local function toggle()
	if not frame then
		frame = CreateFrame("Frame", "HaploBoxMeterProbe", UIParent)
		frame:SetSize(460, 200)
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 150)
		frame:SetMovable(true)
		frame:EnableMouse(true)
		frame:RegisterForDrag("LeftButton")
		frame:SetScript("OnDragStart", frame.StartMoving)
		frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
		HB.Style.Border(frame, "bg", "border")
		frame:Hide()
	end
	if frame:IsShown() then
		frame:Hide()
		if ticker and ticker.Cancel then ticker:Cancel() end
		ticker = nil
	else
		frame:Show()
		paint()
		ticker = C_Timer.NewTicker(1, paint)
	end
end

local function command(rest)
	if tostring(rest or ""):match("^%s*print") then
		for _, r in ipairs(rows()) do HB.print(plain(r)) end
	else
		toggle()
	end
end
HB.MeterProbeRows, HB.MeterProbePlain = rows, plain
HB.MeterProbeLines = function() return lines end

function M:OnEnable()
	self:RegisterSlash("meterprobe", command, "[print] - temporary: what the damage meter and threat show (run it in a fight)")
end
