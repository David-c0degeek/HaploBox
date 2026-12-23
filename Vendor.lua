-- Vendor and trainer: at a vendor, sell your grey items (not those on your keep list)
-- and repair, from guild funds first when the guild allows it; accept a summon once you
-- are out of combat and can teleport; a Train all button at trainers. Each has its own
-- switch; hold Shift when the vendor opens to sell and repair nothing.
local HB = HaploBox

local M = HB.NewModule("vendor", {
	shortTitle = "Vendors & summons",
	title = "Vendor, summon and trainer",
	help = "Sells grey items, repairs, accepts summons and adds Train all at trainers.",
	default = false,
	defaults = { vendorSell = true, vendorRepair = true, vendorGuildRepair = true, vendorKeep = "",
		autoSummon = false, trainAll = true },
	options = {
		vendor = {
			{ "vendorSell", "toggle", "Sell grey items at vendors", help = "Your grey (poor) items with a sell price are sold when you open a vendor; hold Shift to keep them this time." },
			{ "vendorKeep", "text", "Grey items never sold (item IDs, comma separated)", help = "For example 2589, 4306." },
			{ "vendorRepair", "toggle", "Repair at vendors", help = "Everything is repaired when you open a vendor that repairs; hold Shift to skip it." },
			{ "vendorGuildRepair", "toggle", "Repair from guild funds first", help = "When your guild lets you and has the money; else your own money." },
			{ "autoSummon", "toggle", "Accept summons", help = "A summon is accepted as soon as you are out of combat and able to teleport, from anyone who summons you." },
			{ "trainAll", "toggle", "Train all button at trainers", help = "Learns every skill the trainer has for you that you can afford. A new profession is left to the game's own Train button, which asks first; a pet trainer gets no button." },
		},
	},
})

local TICK = 0.2   -- one item sold per tick, as the game's own vendor clicks would
local queue, session, pending, sold, earned = {}, 0, nil, 0, 0

-- the slot's item when it is a grey item worth selling now (not kept, not locked, no
-- quest item and in no equipment set), else nil
local function sellable(bag, slot, keep)
	local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
	if ok and type(info) == "table" and info.quality == 0 and not info.hasNoValue and not info.isLocked
		and type(info.itemID) == "number" and not keep[info.itemID] and not HB.SlotProtected(bag, slot) then
		return info
	end
end

local function slotItem(bag, slot)
	return HB.ReadField(HB.Call(C_Container.GetContainerItemInfo, bag, slot), "itemID", "number")
end

-- the grey items to sell, as { bag, slot, itemID }
local function junk()
	local out, keep = {}, HB.IdSet(HB.db.vendorKeep)
	if not (C_Container and C_Container.GetContainerItemInfo) then return out end
	for _, bag in ipairs(HB.BagContainers()) do
		for slot = 1, HB.ContainerSlots(bag) or 0 do
			local info = sellable(bag, slot, keep)
			if info then out[#out + 1] = { bag, slot, info.itemID } end
		end
	end
	return out
end

-- the last sale counts once its slot no longer holds the item (the vendor took it);
-- false when it still does (refused, or waiting on a confirmation)
local function settle()
	local took = true
	if pending then
		took = slotItem(pending.bag, pending.slot) ~= pending.id
		if took then sold, earned = sold + 1, earned + pending.value end
	end
	pending = nil
	return took
end

local function stopSelling()
	settle()
	queue, session = {}, session + 1
	if sold > 0 then HB.print("sold " .. sold .. " grey item" .. (sold == 1 and "" or "s") .. " for " .. HB.FormatMoney(earned)) end
	sold, earned = 0, 0
end

local function sellNext(mine)
	if mine ~= session then return end   -- a vendor closed since
	-- the last sale not taken, or selling switched off: nothing more is sold this time
	if not settle() or not HB.db.vendorSell then
		stopSelling()
		return
	end
	local keep = HB.IdSet(HB.db.vendorKeep)
	while #queue > 0 do
		local item = table.remove(queue, 1)
		local info = sellable(item[1], item[2], keep)
		-- the slot still holds the same grey item: anything moved in its place is left alone
		if info and info.itemID == item[3] then
			-- an item of the quest class stays, and one whose price or class cannot be read
			local _, _, _, _, price, classID = HB.ItemInfo(info.itemID)
			if price and classID and classID ~= HB.QUEST_CLASS then
				pending = { bag = item[1], slot = item[2], id = info.itemID, value = price * (info.stackCount or 1) }
				pcall(C_Container.UseContainerItem, item[1], item[2])
				C_Timer.After(TICK, function() sellNext(mine) end)
				return
			end
		end
	end
	stopSelling()
end

local function repair()
	if not (CanMerchantRepair and CanMerchantRepair()) then return end
	local cost, can = GetRepairAllCost()
	if not can or not cost or cost <= 0 then return end
	if HB.db.vendorGuildRepair and CanGuildBankRepair and CanGuildBankRepair() then
		local allowed = GetGuildBankWithdrawMoney and GetGuildBankWithdrawMoney() or 0
		local bank = GetGuildBankMoney and GetGuildBankMoney() or 0
		if (allowed == -1 or allowed >= cost) and bank >= cost then
			RepairAllItems(true)
			HB.print("repaired for " .. HB.FormatMoney(cost) .. " (guild)")
			return
		end
	end
	if GetMoney() >= cost then
		RepairAllItems(false)
		HB.print("repaired for " .. HB.FormatMoney(cost))
	else
		HB.print("not enough money to repair (" .. HB.FormatMoney(cost) .. ")")
	end
end

local function onMerchantShow()
	if IsShiftKeyDown() then return end
	if HB.db.vendorRepair then repair() end
	if HB.db.vendorSell then
		stopSelling()
		queue = junk()
		if #queue > 0 then sellNext(session) end
	end
end

-- ---------------------------------------------------------------- summon
local function acceptSummon()
	if not HB.db.autoSummon then return end
	local S = C_SummonInfo
	if not (S and S.ConfirmSummon) then return end
	local left = S.GetSummonConfirmTimeLeft and S.GetSummonConfirmTimeLeft() or 0
	if left <= 0 then return end
	if UnitAffectingCombat("player") then
		HB.AfterCombat("summon", acceptSummon)
		return
	end
	if PlayerCanTeleport and not PlayerCanTeleport() then   -- mounted, flying, casting: ask again shortly
		C_Timer.After(1, acceptSummon)
		return
	end
	S.ConfirmSummon()
	if StaticPopup_Hide then StaticPopup_Hide("CONFIRM_SUMMON") end
end

-- ---------------------------------------------------------------- trainer
local trainButton

-- a pet trainer's lines cost training points, not money
local function petTrainer()
	local kinds = Enum.TrainerType
	return kinds ~= nil and HB.Call(C_Trainer and C_Trainer.GetTrainerType) == kinds.Pet
end

-- Buys the available lines the money covers. Left to the game's own button: a line that
-- starts a new profession (the game asks before it takes a profession slot; the cost's
-- second value says so), and a line whose cost or whose mark cannot be read.
local function trainAll()
	if petTrainer() then return end
	local money, cost, n, left = GetMoney(), 0, 0, 0
	for i = 1, GetNumTrainerServices() or 0 do
		local _, kind = GetTrainerServiceInfo(i)
		if kind == "available" then
			local ok, price, profession = HB.PCall(GetTrainerServiceCost, i)
			if not ok or HB.Readable(price, "number") == nil or HB.secret(profession) or profession then
				left = left + 1
			elseif cost + price <= money then
				BuyTrainerService(i)
				cost, n = cost + price, n + 1
			end
		end
	end
	if n > 0 then HB.print("learned " .. n .. " skill" .. (n == 1 and "" or "s") .. " for " .. HB.FormatMoney(cost)) end
	if left > 0 then HB.print(left .. " left to the Train button: a new profession, or a cost that cannot be read") end
end

-- blizzard: trainer-window
local function onTrainerShow()
	local frame, train = _G.ClassTrainerFrame, _G.ClassTrainerTrainButton
	if not (frame and train) then return end
	if not trainButton then
		trainButton = HB.UI.Button(frame, "Train all", 90, 22)
		trainButton:SetPoint("RIGHT", train, "LEFT", -4, 0)
		trainButton:SetScript("OnClick", trainAll)
	end
	trainButton:SetShown(HB.db.trainAll == true and not petTrainer())
end

function HB.Test.TrainButton() return trainButton end

function M:OnEnable()
	self:RegisterEvent("MERCHANT_SHOW", onMerchantShow)
	self:RegisterEvent("MERCHANT_CLOSED", stopSelling)
	self:RegisterEvent("UI_ERROR_MESSAGE", function() if #queue > 0 or pending then stopSelling() end end)
	self:RegisterEvent("CONFIRM_SUMMON", acceptSummon)
	self:RegisterEvent("TRAINER_SHOW", onTrainerShow)
end
