-- A leader's fresh question to the team toons in its group, and their answers:
--   <kind>|?|<epoch>|<seq>|<payload>|<time>    leader -> group
--   <kind>|<epoch>|<seq>|<reply>               toon -> leader, addon whisper
-- epoch grows with every login of the leader, seq with every ask. A toon answers only its
-- leader, on a group channel, once per ask, and only an ask dated within a few seconds.
-- The leader keeps only answers to its open ask, from team toons in the group, while the
-- group and the leadership stay as they were; the first answer of each toon counts.
local HB = HaploBox

local PAST = 10    -- an ask older than this is not answered
local AHEAD = 5    -- nor one dated this far ahead
local MOST = 255   -- the longest addon message

local number = HB.WireNumber

-- A question of one message kind. def: epochKey (HaploBoxCharDB key of the login epoch),
-- window (seconds the leader waits), name (for a line in chat when an ask cannot go out),
-- answer(sender, payload) -> the reply text or nil (no answer), read(ask, reply) -> the
-- answer kept (nil: not a valid answer to this ask), done(ask) when the window ends.
-- An ask: { epoch, seq, at, group, open, payload, data, answers (name key -> what read
-- gave) }; the caller may keep fields of its own on it.
function HB.TeamAsk(kind, def)
	local A = {}
	local epoch, seq = 0, 0
	local answered = {}   -- "leader|epoch|seq" -> the ask's time, kept while it could still be answered
	local open            -- the ask in flight
	local leading = HB.LeadingKey

	local function onAsk(sender, e, s, payload, at, channel)
		if not HB.LeaderAsks(sender, channel) then return end
		local now = HB.ServerTime()
		if at > now + AHEAD or now - at > PAST then return end
		local key = HB.Norm(sender) .. "|" .. e .. "|" .. s
		if answered[key] then return end
		for k, t in pairs(answered) do
			if now - t > PAST then answered[k] = nil end
		end
		answered[key] = at
		local reply = def.answer(sender, payload)
		if reply then HB.Whisper(sender, kind .. "|" .. e .. "|" .. s .. "|" .. reply) end
	end

	local function onAnswer(sender, e, s, reply)
		local c = open
		if not (c and c.open and e == c.epoch and s == c.seq and HB.TeamMemberHere(sender)) then return end
		if leading() ~= c.group then
			open = nil
			return
		end
		local key = HB.Norm(sender)
		if c.answers[key] ~= nil then return end
		local v = def.read(c, reply)
		if v ~= nil then c.answers[key] = v end
	end

	local function finish(c)
		if open ~= c then return end
		open = nil
		if leading() == c.group then def.done(c) end
	end

	local function groupChanged()
		if open and leading() ~= open.group then open = nil end
	end

	local function onMessage(sender, msg, channel)
		local e, s, payload, at = msg:match("^" .. kind .. "|%?|(%d+)|(%d+)|(.+)|(%d+)$")
		if e then
			e, s, at = number(e), number(s), number(at)
			if e and s and at then onAsk(sender, e, s, payload, at, channel) end
			return
		end
		if channel ~= "WHISPER" then return end
		local reply
		e, s, reply = msg:match("^" .. kind .. "|(%d+)|(%d+)|(.+)$")
		e, s = number(e), number(s)
		if e and s then onAnswer(sender, e, s, reply) end
	end

	-- call from the module's OnEnable
	function A.Enable(module)
		epoch = HB.LoginEpoch(def.epochKey)
		module:RegisterComm(kind, onMessage)
		module:RegisterEvent("GROUP_ROSTER_UPDATE", groupChanged)
		module:RegisterEvent("PARTY_LEADER_CHANGED", groupChanged)
	end

	-- the leader asks; false when it cannot (not leading a group whose names can be read,
	-- or too long a message). The window opens when the ask actually goes out.
	function A.Ask(payload, data)
		local group = leading()
		if not group then return false end
		local c = { epoch = epoch, seq = seq + 1, payload = payload, data = data, at = HB.ServerTime(), group = group, answers = {} }
		local msg = kind .. "|?|" .. c.epoch .. "|" .. c.seq .. "|" .. payload .. "|" .. c.at
		if #msg > MOST then
			HB.print(def.name .. ": the question is too long to send")
			return false
		end
		seq = c.seq
		open = c
		HB.SendGroupChecked(msg, nil,
			function()
				c.open = true
				C_Timer.After(def.window, function() finish(c) end)
			end,
			-- an ask the toons would find too old is not sent
			function() return open == c and leading() == c.group and HB.ServerTime() - c.at < PAST end,
			function()
				if open == c then open = nil end
				HB.print(def.name .. ": the ask did not go out")
			end)
		return c
	end

	-- the ask in flight, or nil
	function A.Current() return open end

	-- forget the ask in flight: its answers are no longer wanted
	function A.Drop() open = nil end

	return A
end
