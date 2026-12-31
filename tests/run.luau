--!strict
-- Rule, server and screen tests. Run from the project folder: lune run tests/run

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Daily = require("../src/shared/Daily")
local FakeRoblox = require("./FakeRoblox")
local Format = require("../src/shared/Format")
local GameConfig = require("../src/shared/Config/GameConfig")
local Helpers = require("../src/shared/Config/Helpers")
local Houses = require("../src/shared/Config/Houses")
local Net = require("../src/shared/Net")
local OrderLogic = require("../src/shared/OrderLogic")
local Pets = require("../src/shared/Config/Pets")
local Profile = require("../src/server/Profile")
local Stock = require("../src/shared/Stock")
local Styles = require("../src/shared/Config/Styles")
local Sweets = require("../src/shared/Config/Sweets")
local Unlocks = require("../src/shared/Unlocks")
local Upgrades = require("../src/shared/Config/Upgrades")

local passed, failed = 0, 0

local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`PASS  {name}`)
	else
		failed += 1
		print(`FAIL  {name}\n      {problem}`)
	end
end

local function equal(actual: any, expected: any)
	if actual ~= expected then
		error(`expected {expected}, got {actual}`, 2)
	end
end

local STARTERS = Sweets.unlockedKeys({})

local function lowest(low: number, _: number): number
	return low
end
local function highest(_: number, high: number): number
	return high
end

local function scooped(levels: { [string]: number }): any
	local order = OrderLogic.new("a", STARTERS, levels, highest)
	equal(OrderLogic.scoop(order, STARTERS, levels, highest), "Ok")
	return order
end

-- Shops have no shelf for the treats at the moment; this gives them a plain one for a test.
local function addShelves(load: any)
	local builder = load("src/server/StudioBuilder")
	local build = builder.build
	builder.build = function(origin: any, ...: any): any
		local studio = build(origin, ...)
		equal(next(studio.shelves), nil)
		local rack = roblox.Instance.new("Model")
		rack.Name = "Shelves"
		rack.Parent = studio.model
		for index, sweet in Sweets.List do
			local display = roblox.Instance.new("Folder")
			display.Name = sweet.key
			display.Parent = rack
			studio.shelves[sweet.key] = {
				click = roblox.Instance.new("ClickDetector"),
				label = roblox.Instance.new("TextLabel"),
				coin = roblox.Instance.new("ImageLabel"),
				display = display,
				base = origin * roblox.CFrame.new(index * 3 - 12, 4, -20),
			}
		end
		return studio
	end
end

test("an order runs from scoop to post", function()
	local order = scooped({})
	equal(#order.candies, 3)
	equal(OrderLogic.putDown(order), "Refused")
	for _, candy in order.candies do
		equal(OrderLogic.gather(order, candy.key, 3), "Ok")
	end
	equal(order.stage, "Gather") -- still in the hands
	equal(OrderLogic.putDown(order), "Ok")
	equal(order.stage, "Tissue")
	equal(OrderLogic.wrap(order), "Ok")
	equal(OrderLogic.wrap(order), "Ok")
	equal(OrderLogic.wrap(order), "Refused")
	equal(OrderLogic.post(order), "Refused")
	equal(OrderLogic.label(order, order.customer), "Ok")
	equal(order.stage, "Post")
	equal(OrderLogic.post(order), "Ok")
	equal(OrderLogic.post(order), "Refused") -- paid only once
	equal(order.stage, "Done")
	equal(order.mistakes, 0)
end)

test("hands hold only so many treats, and extra ones are no mistake", function()
	local order = scooped({ Studio = 2 }) -- five of the same
	equal(#order.candies, 5)
	local key = order.candies[1].key
	for _ = 1, 3 do
		equal(OrderLogic.gather(order, key, 3), "Ok")
		equal(OrderLogic.mustPutDown(order, 3), #OrderLogic.held(order) == 3)
	end
	equal(OrderLogic.gather(order, key, 3), "Full")
	equal(OrderLogic.gather(order, key, 4), "Ok")
	equal(OrderLogic.putDown(order), "Ok")
	equal(order.stage, "Gather")
	equal(#OrderLogic.held(order), 0)
	equal(OrderLogic.gather(order, key, 3), "Ok")
	equal(OrderLogic.mustPutDown(order, 3), true) -- it was the last one
	equal(OrderLogic.gather(order, key, 3), "Enough")
	equal(order.mistakes, 0)
	equal(OrderLogic.putDown(order), "Ok")
	equal(order.stage, "Tissue")
end)

test("the studio decides how far the other upgrades go", function()
	equal(#Upgrades.Studios, 5)
	for _, upgrade in Upgrades.List do
		if upgrade.caps then
			equal(#upgrade.caps, #Upgrades.Studios)
			equal(upgrade.caps[#upgrade.caps], #upgrade.prices + 1) -- all of it can be bought
		end
	end
	for level, studio in Upgrades.Studios do
		local levels = { Studio = level - 1 }
		equal(Upgrades.level("Studio", levels), level)
		assert(studio.treats <= 6, "OrderView has 6 rows")
		assert(studio.orders <= 4, "the computer has room for 4 orders")
		equal(studio.gift == nil, level == 1)
		assert(not studio.gift or Styles.find(studio.gift), `level {level} has no such gift`)
	end
	equal(Upgrades.pay({}), 1)
	equal(Upgrades.pay({ Income = 2 }), 4)
	equal(Upgrades.pay({ Income = 99 }), 20)
	equal(Upgrades.hands({}), 3)
	equal(Upgrades.mustExpand("Hands", {}), true)
	equal(Upgrades.mustExpand("Hands", { Studio = 1 }), false)
	equal(Upgrades.mustExpand("Income", { Income = 1 }), false)
	equal(Upgrades.mustExpand("Income", { Income = 2 }), true)
	equal(Upgrades.mustExpand("Studio", { Studio = 3 }), false)
	equal(Upgrades.nextPrice("Studio", { Studio = 4 }), nil)
	equal(Upgrades.mustExpandToHire(0, {}), false)
	equal(Upgrades.mustExpandToHire(1, {}), true)
end)

test("old upgrades are paid back once, and expanding brings a gift", function()
	local raw = { coins = 10, levels = { Scoop = 2, Paper = 1, Income = 1 } }
	local profile = Profile.read(raw)
	equal(profile.coins, 10 + 200 + 700 + 150)
	equal(profile.levels.Scoop, nil)
	equal(profile.levels.Income, 1)
	equal(Profile.read(raw).coins, 1060)
	equal(Profile.read(profile).coins, 1060) -- saved: nothing left to pay back
	equal(Profile.expand(profile, 0, 2000, "MintTissue", 80), false)
	equal(Profile.expand(profile, 0, 600, "MintTissue", 80), true)
	equal(profile.levels.Studio, 1)
	equal(profile.styles.MintTissue, true)
	equal(profile.coins, 460)
	equal(Profile.expand(profile, 0, 100, "MintTissue", 80), false) -- a retried save
	equal(Profile.expand(profile, 1, 100, "MintTissue", 80), true)
	equal(profile.coins, 440) -- owned already, so its price instead
end)

test("steps cannot be skipped or repeated", function()
	local order = OrderLogic.new("a", STARTERS, {}, highest)
	equal(OrderLogic.gather(order, STARTERS[1], 3), "Refused")
	equal(OrderLogic.wrap(order), "Refused")
	equal(OrderLogic.label(order, order.customer), "Refused")
	OrderLogic.scoop(order, STARTERS, {}, highest)
	equal(OrderLogic.scoop(order, STARTERS, {}, highest), "Refused")
	equal(OrderLogic.wrap(order), "Refused")
end)

test("wrong treats and wrong labels count as mistakes", function()
	local order = scooped({}) -- every candy is the last starter
	equal(OrderLogic.gather(order, STARTERS[1], 3), "Mistake")
	order.stage = "Label"
	equal(OrderLogic.label(order, "Somebody Else"), "Refused")
	for _, address in order.addresses do
		if address ~= order.customer then
			equal(OrderLogic.label(order, address), "Mistake")
		end
	end
	equal(order.mistakes, 3)
	equal(order.stage, "Label")
end)

test("swaps change the colour, run out, and stop once packing starts", function()
	local order = scooped({ Studio = 2 })
	local before = order.candies[1].key
	equal(OrderLogic.swap(order, 1, STARTERS, {}, highest), "Ok")
	assert(order.candies[1].key ~= before, "the swap gave the same colour")
	equal(OrderLogic.swap(order, 99, STARTERS, {}, highest), "Refused")
	OrderLogic.gather(order, order.candies[2].key, 3)
	equal(OrderLogic.swap(order, 1, STARTERS, {}, highest), "Refused")

	local other = scooped({})
	equal(OrderLogic.swap(other, 1, STARTERS, {}, highest), "Ok")
	equal(OrderLogic.swap(other, 1, STARTERS, {}, highest), "Refused")
end)

test("pay adds treats, wishes, gold, streak and income", function()
	local order = scooped({}) -- three Lemon Tarts, which the customer also loves
	equal(order.wish, "Tart")
	equal(OrderLogic.payout(order, 0, {}, 0), 64) -- 10 + 3 * 12 * 1.5
	equal(OrderLogic.payout(order, 2, {}, 0), 70) -- +10%
	equal(OrderLogic.payout(order, 99, { Income = 1 }, 0), 160) -- +25%, twice
	order.wish = "Macaron"
	order.candies[1].golden = true
	equal(OrderLogic.payout(order, 0, {}, 0), 70) -- 10 + 36 + 12 + 12
end)

test("golden candy appears on low rolls only", function()
	local order = OrderLogic.new("a", STARTERS, {}, lowest)
	OrderLogic.scoop(order, STARTERS, {}, lowest)
	equal(order.candies[1].golden, true)
	equal(scooped({}).candies[1].golden, false)
end)

test("configs are complete and orders fit on screen", function()
	equal(#STARTERS, 3)
	local seen = {}
	for _, item in Sweets.List do
		assert(not seen[item.key], `{item.key} is listed twice`)
		seen[item.key] = true
	end
end)

test("saves survive missing and broken data", function()
	equal(Profile.read(nil).coins, 0)
	local profile =
		Profile.read({ coins = -5, levels = "bad", sweets = { Cake = 1 }, shipped = 0 / 0 })
	equal(profile.coins, 0)
	equal(profile.shipped, 0)
	equal(profile.sweets.Cake, nil)
	equal(Profile.read({ coins = 12, levels = { Income = 2 } }).levels.Income, 2)
end)

test("settings are saved, and old players are not taught again", function()
	local new = Profile.read(nil)
	equal(new.tutorialDone, false)
	equal(new.hints, "")
	equal(new.soundOff, false)
	equal(Profile.changeSetting(new, "Tutorial", true), false)
	equal(Profile.changeSetting(new, "Tutorial", false), true)
	equal(Profile.changeSetting(new, "Tutorial", false), false)
	equal(new.tutorialDone, true)
	equal(Profile.changeSetting(new, "Hints", false), true)
	equal(new.hints, "Off")
	equal(Profile.changeSetting(new, "Hints", false), false)
	equal(Profile.changeSetting(new, "Sound", false), true)
	equal(Profile.changeSetting(new, "coins", true), false)
	local again = Profile.read(new)
	equal(again.tutorialDone, true)
	equal(again.hints, "Off")
	equal(again.soundOff, true)
	equal(Profile.read({ hints = "Maybe", soundOff = 1 }).hints, "")
	equal(Profile.read({ shipped = 3 }).tutorialDone, true)
	local learner = Profile.read(nil)
	Profile.addReward(learner, "a", 1)
	equal(learner.tutorialDone, true) -- the first parcel ends it
end)

test("helpers and pets open after enough orders, and stay open", function()
	local own = Profile.read(nil)
	equal(Unlocks.ordersLeft("Helpers", own), 15)
	equal(Unlocks.ordersLeft("Pets", own), 10)
	own.shipped = 5
	equal(Unlocks.more(Unlocks.ordersLeft("Pets", own)), "5 more orders")
	own.shipped = 14
	equal(Unlocks.more(Unlocks.ordersLeft("Helpers", own)), "1 more order")
	own.shipped = 15
	equal(Unlocks.ordersLeft("Helpers", own), 0)
	own.shipped = 0
	own.helpers.Ginger = true
	own.petLook = "Cat:Vanilla:Button:Chatty:Calm"
	equal(Unlocks.ordersLeft("Helpers", own), 0)
	equal(Unlocks.ordersLeft("Pets", own), 0)
end)

test("orders pay once and purchases need enough coins", function()
	local profile = Profile.read(nil)
	equal(Profile.addReward(profile, "a", 100), true)
	equal(Profile.addReward(profile, "a", 100), false)
	equal(profile.coins, 100)
	equal(Profile.buyLevel(profile, "Luck", 0, 101), false)
	equal(Profile.buyLevel(profile, "Luck", 0, 60), true)
	equal(Profile.buyLevel(profile, "Luck", 0, 10), false)
	equal(Profile.unlockSweet(profile, "Donut", 40), true)
	equal(Profile.unlockSweet(profile, "Donut", 0), false)
	equal(profile.coins, 0)
end)

test("bad remote payloads are refused", function()
	for _, bad in { 0, 1.5, 0 / 0, math.huge, "1", {}, true } :: { any } do
		equal(Net.parseSwap(bad), nil)
		equal(Net.parseHouse(bad), nil)
	end
	equal(Net.parseSwap(2), 2)
	equal(Net.parseHouse(#Houses), #Houses)
	equal(Net.parseHouse(#Houses + 1), nil)
	equal(Net.parseLabel(string.rep("a", 65)), nil)
	equal(Net.parseBuy("Luck"), nil)
	equal(Net.parseBuy({ kind = "Free", key = "Luck", price = 5 }), nil)
	for _, price in { "5", -1, 0 / 0, math.huge } :: { any } do
		equal(Net.parseBuy({ kind = "Sweet", key = "Cake", price = price }), nil)
	end
	equal((Net.parseBuy({ kind = "Style", key = "GoldBox", price = 5 }) :: any).kind, "Style")
	for _, bad in
		{ "Hints", {}, { key = "coins", isOn = true }, { key = "Hints", isOn = 1 } } :: { any }
	do
		equal(Net.parseSetting(bad), nil)
	end
	equal((Net.parseSetting({ key = "Hints", isOn = false }) :: any).isOn, false)
end)

test("every kind of style has a free look, and paper and tape have several", function()
	for _, kind in { "Box", "Tissue", "Tape", "Room", "Roof", "Wall" } :: { any } do
		local free = 0
		for _, style in Styles.List do
			if style.kind == kind then
				free += if style.price == 0 then 1 else 0
				equal(style.light ~= nil, kind == "Room")
			end
		end
		equal(free, if kind == "Tissue" or kind == "Tape" then 3 else 1)
		equal(Styles.equipped(kind, { [kind] = "Nonsense" }).price, 0)
	end
	equal(Styles.equipped("Box", { Box = "MintTissue" }).key, "KraftBox")
end)

test("Fresh deals agree, change, never repeat, and favour common finds", function()
	local counts: { [string]: number } = {}
	local last, changes = "", 0
	for period = 5_994_000, 5_996_999 do
		local seen: { [string]: boolean } = {}
		local offers = Stock.offers(period)
		equal(#offers, GameConfig.FreshOffers)
		for index, offer in offers do
			assert(not seen[offer.key], "the same deal twice")
			seen[offer.key] = true
			counts[offer.key] = (counts[offer.key] or 0) + 1
			equal(Stock.offers(period)[index].key, offer.key)
		end
		local all = `{offers[1].key} {offers[2].key} {offers[3].key}`
		changes += if all ~= last then 1 else 0
		last = all
	end
	assert(changes > 2900, `only {changes} changes`)
	assert(counts.GoldBox > 50, "Legendary finds never turn up")
	assert(counts.BlushBox > counts.SkyBox and counts.SkyBox > counts.GoldBox, "wrong rarity order")
	equal(Stock.secondsLeft(GameConfig.FreshSeconds * 7), GameConfig.FreshSeconds)
end)

test("big coin amounts are shortened, never rounded up", function()
	equal(Format.short(0), "0")
	equal(Format.short(9999), "9999")
	equal(Format.short(10000), "10K")
	equal(Format.short(12345), "12.34K")
	equal(Format.short(999999), "999.99K")
	equal(Format.short(2230000), "2.23M")
	equal(Format.short(1000000000), "1B")
end)

test("the board gives rare orders sometimes, and they pay more", function()
	local counts = { Common = 0, Rare = 0, Legendary = 0 }
	for number = 1, 100 do
		local function roll(low: number, high: number): number
			return if high == 100 then number else low
		end
		counts[OrderLogic.new("a", STARTERS, {}, roll).rarity] += 1
	end
	equal(counts.Common, GameConfig.OrderChance.Common)
	equal(counts.Rare, GameConfig.OrderChance.Rare)
	equal(counts.Legendary, GameConfig.OrderChance.Legendary)

	local order = scooped({})
	equal(order.rarity, "Common")
	order.rarity = "Legendary"
	equal(OrderLogic.payout(order, 0, {}, 0), 320) -- 5 x 64
end)

test("taking an order uses today's upgrades and works once", function()
	local board = {
		OrderLogic.new("a", STARTERS, {}, highest),
		OrderLogic.new("b", STARTERS, {}, highest),
	}
	equal(OrderLogic.take(board, "zzz", {}), nil)
	local order = OrderLogic.take(board, "b", { Studio = 2 })
	assert(order, "the order was refused")
	equal(order.size, 5)
	equal(order.swapsLeft, 2)
	equal(#board, 1)
	equal(OrderLogic.take(board, "b", {}), nil)
end)

test("the daily bonus counts up, pays once a day, and restarts", function()
	equal(Daily.ready(0, 0, 20000), 1)
	equal(Daily.ready(20000, 1, 20000), nil)
	equal(Daily.ready(20000, 1, 20001), 2)
	equal(Daily.ready(20000, 1, 20002), 1)
	equal(Daily.ready(20000, 7, 20001), 1)
	equal(Daily.ready(20000, 1, 19999), nil)
	local profile = Profile.read(nil)
	equal(Profile.claimDaily(profile, 20000, 1, 50), true)
	equal(Profile.claimDaily(profile, 20000, 1, 50), false)
	equal(profile.coins, 50)
	equal(Profile.read(profile).lastBonusDay, 1)
end)

test("helpers earn by the minute, less while away, and never twice", function()
	local function pay(profile: any, now: number, isAway: boolean): number
		return Profile.payHelpers(profile, function(owned, paidAt, levels)
			return Helpers.earned(owned, paidAt, now, isAway, Upgrades.pay(levels))
		end)
	end
	local profile = Profile.read({ coins = 2000 })
	equal(pay(profile, 9_000_000, false), 0) -- nobody hired
	equal(Profile.hire(profile, "Ginger", 400, 1000.5), true)
	equal(Profile.hire(profile, "Ginger", 400, 1000.5), false)
	equal(pay(profile, 1059, false), 0)
	equal(pay(profile, 1125, false), 8)
	equal(profile.helpersPaidAt, 1120) -- the 5 spare seconds are kept
	equal(pay(profile, 1125, false), 0)
	equal(Profile.hire(profile, "Mochi", 1500, 1130), true)
	equal(profile.helpersPaidAt, 1120)
	equal(profile.coins, 108)

	equal(pay(profile, 1120 + 600, true), 60) -- 10 minutes x 12, halved
	profile.levels.Income = 1 -- everything twice
	equal(pay(profile, 1720 + 7 * 86400, true), 2160) -- stops at 3 hours
	equal(pay(profile, 500, true), 0) -- a clock running behind
	equal(pay(Profile.read(profile), 1720 + 7 * 86400, true), 0)
end)

test("pets have four traits with fair odds, and the first roll is free", function()
	equal(#Pets.Slots, 4)
	for _, slot in Pets.Slots do
		local total, keys = 0, {}
		for _, trait in Pets.Traits[slot] do
			total += trait.chance
			assert(not keys[trait.key], `{trait.key} is listed twice`)
			keys[trait.key] = true
		end
		equal(total, 100)
	end
	equal(Pets.roll(lowest), "Cat:Vanilla:Button:Chatty:Calm")
	equal(Pets.roll(highest), "Dog:Stardust:Starry:Heroic:Lucky")
	local counts = {}
	for number = 1, 100 do
		local pet = Pets.read(Pets.roll(function(_, high)
			return if high == 100 then number else 1
		end)) :: any
		counts[pet.Eyes.key] = (counts[pet.Eyes.key] or 0) + 1
	end
	for _, eyes in Pets.Eyes do
		equal(counts[eyes.key], eyes.chance)
	end
	for _, bad in { "", "Cat", "Fox:Vanilla:Button:Chatty:Calm", "Cat:Vanilla:Button:Chatty:Nope" } do
		equal(Pets.read(bad), nil)
	end
	equal(#Pets.roll(highest) <= 64, true) -- Net refuses longer texts
end)

test("rolled looks wait to be chosen, and pets grow with orders", function()
	local function rolled(look: string): any
		return { look = look, name = "Waffles", finds = { look }, keep = 3 }
	end
	local profile = Profile.read({ coins = 100 })
	Profile.addReward(profile, "before", 0)
	equal(profile.petOrders, 0) -- nobody to grow yet
	equal(Pets.freeRollIn(profile.petFreeAt, 5000), 0)
	equal(Profile.freeRoll(profile, rolled("A"), 0, 5000.5), true)
	equal(Profile.freeRoll(profile, rolled("A"), 0, 5000.5), false) -- a retried save
	equal(profile.petLook, "A") -- the first one moves right in
	equal(profile.petName, "Waffles")
	local sixDays = 6 * 86400
	equal(Pets.freeRollIn(profile.petFreeAt, 5000), sixDays)
	equal(Pets.freeRollIn(profile.petFreeAt, 5000 + sixDays - 1), 1)
	equal(Pets.freeRollIn(profile.petFreeAt, 5000 + sixDays), 0)
	for _, look in { "B", "C", "D" } do
		equal(Profile.paidRoll(profile, rolled(look), `purchase {look}`), true)
	end
	equal(Profile.paidRoll(profile, rolled("X"), "purchase D"), false) -- already given
	equal(profile.petFreeAt, 5000) -- buying does not move the free roll
	equal(Profile.freeRoll(profile, rolled("E"), 5000, 5000 + sixDays), true)
	equal(profile.petLook, "A")
	equal(table.concat(profile.petRecent, " "), "E D C")
	equal(Profile.choosePet(profile, "B"), false) -- too long ago
	equal(Profile.choosePet(profile, "D"), true)
	Profile.addReward(profile, "after", 0)

	local saved = Profile.read(profile)
	equal(saved.petLook, "D")
	equal(table.concat(saved.petRecent, " "), "A E C")
	equal(saved.petFinds.B, true)
	equal(saved.petRolls, 5)
	equal(saved.petOrders, 1)
	equal(saved.coins, 100)
	equal(#saved.recentPurchases, 3)
	equal(saved.petFreeAt, 5000 + sixDays)

	local level, nextLevel = Pets.level(8)
	equal(level.name, "Junior")
	equal((nextLevel :: any).name, "Teen")
	equal(select(2, Pets.level(1000)), nil)
	equal(Pets.bonus("", 1000), 0)
	equal(Pets.bonus("Cat:Vanilla:Button:Chatty:Calm", 8), 0.1)
	equal(OrderLogic.payout(scooped({}), 0, {}, 0.1), 70)
end)

-- A moment when none of these keys are on the Fresh shelf.
local function quietTime(keys: { string }): number
	for period = 1, 1000 do
		local clear = true
		for _, offer in Stock.offers(period) do
			clear = clear and not table.find(keys, offer.key)
		end
		if clear then
			return period * GameConfig.FreshSeconds
		end
	end
	error("no quiet moment")
end

-- The real server modules, with a pretend player clicking through a whole order.
test("the server runs a whole order and refuses other players", function()
	local sent: { [string]: any } = {}
	local nextId, opened, scoopsOpened = 0, 0, 0
	local attributes: { [string]: any } = {}
	local player: any = {
		UserId = 1,
		DisplayName = "Tester",
		GetAttribute = function(_, name)
			return attributes[name]
		end,
		SetAttribute = function(_, name, value)
			attributes[name] = value
		end,
	}
	local market: any = { prompts = {}, restricted = false }
	market.PromptProductPurchase = function(_, _, productId)
		table.insert(market.prompts, productId)
	end
	local other: any = { UserId = 2, DisplayName = "Visitor" }
	local position = roblox.CFrame.new(0, 3, 7)
	player.CharacterAdded = FakeRoblox.signal()
	local root = roblox.Instance.new("Part")
	root.Name = "HumanoidRootPart"
	local body = roblox.Instance.new("Model")
	root.Parent = body
	player.Character = {
		GetPivot = function()
			return position
		end,
		PivotTo = function() end,
		FindFirstChild = function(_, name)
			return body:FindFirstChild(name)
		end,
	}
	local workspace = roblox.Instance.new("Folder")
	local load = FakeRoblox.newLoader({
		DataStoreService = {},
		MarketplaceService = market,
		PolicyService = {
			GetPolicyInfoForPlayerAsync = function()
				return { ArePaidRandomItemsRestricted = market.restricted }
			end,
		},
		HttpService = {
			GenerateGUID = function()
				nextId += 1
				return `order{nextId}`
			end,
		},
		Players = {
			GetPlayerByUserId = function()
				return player
			end,
			GetPlayers = function()
				return { player, { UserId = 88, DisplayName = "Neighbour" } }
			end,
		},
		RunService = {
			IsStudio = function()
				return true
			end,
		},
		Workspace = workspace,
		task = { wait = function() end },
	})
	local net = load("src/shared/Net")
	net.getRemote = function(name: string)
		return {
			FireClient = function(_, _, payload: any)
				sent[name] = payload
				opened += if name == "BoardOpen" then 1 else 0
				scoopsOpened += if name == "ScoopOpen" then 1 else 0
			end,
		}
	end
	addShelves(load)
	local orders = load("src/server/OrderService")
	local profiles = load("src/server/ProfileService")
	local studios = load("src/server/StudioService")

	studios.start()
	equal(#workspace:GetChildren(), 1 + #Houses) -- the garden and the empty houses
	equal(studios.has(player), false)
	equal(studios.choose(player, #Houses + 1), nil)
	local studio = studios.choose(player, 2)
	equal(studios.has(player), true)
	equal(studios.choose(player, 3), nil) -- one house each
	equal(studios.choose(other, 2), nil) -- taken
	equal(studio.model:GetAttribute("Slot"), 2)
	-- A spot in the shop, however the house is turned.
	local function inShop(x: number, z: number): any
		return studio.origin * roblox.CFrame.new(x, 3, z)
	end
	-- Spawns in the garden, 62 studs from the middle, too far away to work.
	local inGarden = player.RespawnLocation.CFrame
	equal(math.round(inGarden.Position.Magnitude), 62)
	-- Straight ahead of the spawn is the middle of the house.
	local ahead = (inGarden * roblox.CFrame.new(0, 0, -64)).Position - studio.origin.Position
	equal(math.round(ahead.Magnitude), 0)
	position = inShop(0, 7)
	equal(profiles.load(player), true)
	orders.addPlayer(player, studio)
	equal(sent.OrderUpdate.order, nil)
	equal(#sent.OrderUpdate.board, 3)
	assert(studio.computer.screen.Text ~= "", "the computer screen is blank")
	studio.computer.click.MouseClick:Fire(other)
	equal(opened, 0)
	position = inGarden
	studio.computer.click.MouseClick:Fire(player)
	equal(opened, 0)
	position = inShop(0, 7)
	studio.computer.click.MouseClick:Fire(player)
	equal(opened, 1)
	-- E does the same as a click, with the same checks.
	local press = studio.computer.prompt.Triggered
	press:Fire(other)
	equal(opened, 1)
	position = inGarden
	press:Fire(player)
	equal(opened, 1)
	position = inShop(0, 7)
	press:Fire(player)
	equal(opened, 2)
	task.wait(0.6) -- the server limits how fast anyone can act
	orders.requestScoop(player) -- no order yet
	equal(sent.OrderUpdate.order, nil)
	studio.scoop.prompt.Triggered:Fire(player)
	equal(scoopsOpened, 0)
	orders.requestTake(player, "nonsense")
	equal(sent.OrderUpdate.order, nil)
	orders.requestTake(player, "order2")
	equal(sent.OrderUpdate.order.stage, "Scoop")
	equal(sent.OrderUpdate.board, nil)
	equal(studio.computer.screen.Text, "Packing...")
	task.wait(0.6) -- the server limits how fast anyone can act
	studio.computer.click.MouseClick:Fire(player)
	studio.computer.prompt.Triggered:Fire(player)
	equal(opened, 2)
	orders.requestTake(player, "order1") -- one at a time
	equal(sent.OrderUpdate.order.id, "order2")

	studio.scoop.prompt.Triggered:Fire(other)
	studio.scoop.click.MouseClick:Fire(other)
	equal(scoopsOpened, 0)
	studio.scoop.prompt.Triggered:Fire(player)
	equal(scoopsOpened, 1)
	task.wait(0.6) -- the server limits how fast anyone can act
	orders.requestScoop(other)
	equal(sent.OrderUpdate.order.stage, "Scoop")
	position = roblox.CFrame.new(500, 3, 0)
	orders.requestScoop(player)
	equal(sent.OrderUpdate.order.stage, "Scoop")
	position = inShop(0, 7)

	orders.requestScoop(player)
	local order = sent.OrderUpdate.order
	equal(order.stage, "Gather")
	equal(#studio.tray:GetChildren(), 3)
	for _, candy in order.candies do
		studio.shelves[candy.key].click.MouseClick:Fire(player)
		task.wait(0.25) -- the server limits how fast anyone can act
	end
	equal(order.stage, "Gather")
	equal(#studio.contents:GetChildren(), 0)
	equal(#OrderLogic.held(order), 3)
	local carried = body:FindFirstChild("Carried")
	equal(#carried:GetChildren(), 4) -- a plate with three treats
	equal(carried:FindFirstChild("Plate").Anchored, false)
	-- The box opens the packing screen; paper and tape must be the player's own.
	local packs = 0
	local plainRemote = net.getRemote
	net.getRemote = function(name: string)
		packs += if name == "PackOpen" then 1 else 0
		return plainRemote(name)
	end
	studio.parcelClick.MouseClick:Fire(other)
	equal(packs, 0)
	studio.parcelPrompt.Triggered:Fire(player) -- puts them down, and the box is complete
	equal(packs, 1)
	equal(order.stage, "Tissue")
	equal(#studio.contents:GetChildren(), 3)
	equal(body:FindFirstChild("Carried"), nil)
	net.getRemote = plainRemote
	task.wait(0.8)
	for _, wrong in { "nonsense", "MintTape", "MintTissue" } do -- a tape, and one to buy
		orders.requestWrap(player, wrong)
		equal(order.stage, "Tissue")
	end
	task.wait(0.8)
	orders.requestWrap(player, "PeachTissue")
	equal(order.stage, "Tape")
	equal(sent.ProfileUpdate.equipped.Tissue, "PeachTissue") -- remembered for next time
	assert(studio.contents:FindFirstChild("Tissue"), "there is no paper in the box")
	orders.requestWrap(player, "MintTape")
	equal(order.stage, "Label")
	equal(order.tape, "MintTape")
	equal(#studio.contents:GetChildren(), 4) -- lid, tape and its two ends
	task.wait(0.5)
	orders.requestLabel(player, order.customer)
	equal(order.stage, "Post")
	equal(sent.ProfileUpdate.shipped, 0) -- nobody is paid before it is posted
	assert(body:FindFirstChild("Carried"):FindFirstChild("Lid"), "the parcel is not in the hands")
	equal(#studio.contents:GetChildren(), 0) -- and no longer on the table
	body:FindFirstChild("Carried"):Destroy()
	player.CharacterAdded:Fire({ WaitForChild = function() end }) -- somebody's old body
	equal(body:FindFirstChild("Carried"), nil)
	player.Character.WaitForChild = function() end
	player.CharacterAdded:Fire(player.Character) -- a new body gets the parcel again
	assert(body:FindFirstChild("Carried"), "the parcel is lost with the old body")
	local atMailbox = studio.origin * roblox.CFrame.new(-4, 3, 41)
	studio.mailbox.prompt.Triggered:Fire(player) -- from inside the shop
	equal(order.stage, "Post")
	position = atMailbox
	studio.mailbox.prompt.Triggered:Fire(other)
	equal(order.stage, "Post")
	task.wait(0.5)
	studio.mailbox.click.MouseClick:Fire(player)
	equal(order.stage, "Done")
	equal(body:FindFirstChild("Carried"), nil)
	equal(studio.mailbox.hearts.Enabled, false)
	position = inShop(0, 7)
	assert(sent.ProfileUpdate.coins > GameConfig.StudioTestCoins, "no coins were paid")
	equal(sent.ProfileUpdate.shipped, 1)
	equal(sent.OrderUpdate.order, nil) -- back to the board, with the gap filled
	equal(#sent.OrderUpdate.board, 3)
	equal(sent.OrderUpdate.board[1].id, "order1")
	equal(sent.OrderUpdate.streak, 1)

	local coins = sent.ProfileUpdate.coins
	local claimedDay, bonus = profiles.claimDaily(player, 20000 * 86400)
	equal(claimedDay, 1)
	equal(sent.ProfileUpdate.coins, coins + bonus)
	equal(profiles.claimDaily(player, 20000 * 86400 + 5), nil)
	coins += bonus
	local quiet = quietTime({ "Donut", "Cake", "BlushBox" })
	local donut = { kind = "Sweet", key = "Donut", price = 150 }
	equal(profiles.buy(player, { kind = "Sweet", key = "Donut", price = 112 }, quiet), false)
	equal(profiles.buy(player, donut, quiet), true)
	equal(sent.ProfileUpdate.coins, coins - 150)
	equal(profiles.buy(player, donut, quiet), false)
	equal(profiles.buy(player, { kind = "Sweet", key = "Cake", price = 3500 }, quiet), false)

	-- Buying a look puts it on; equipping needs owning.
	equal(profiles.equip(player, "BlushBox"), false)
	equal(profiles.buy(player, { kind = "Style", key = "BlushBox", price = 120 }, quiet), true)
	equal(sent.ProfileUpdate.coins, coins - 270)
	equal(sent.ProfileUpdate.equipped.Box, "BlushBox")
	orders.refreshShop(player)
	local function boxGreen(): number
		return math.floor(studio.parcel:FindFirstChild("card", true).Color.G * 255 + 0.5)
	end
	equal(boxGreen(), 170)
	equal(profiles.equip(player, "KraftBox"), true)
	orders.refreshShop(player)
	equal(boxGreen(), 165)

	-- Paint covers the house's own colour, and the original brings it back.
	local function roofGreen(): number
		local roof = studio.model:FindFirstChild("Shell"):FindFirstChild("Roof")
		return math.floor(roof.Color.G * 255 + 0.5)
	end
	equal(roofGreen(), Houses[2].roof[2])
	profiles.get(player).styles.GoldRoof = true
	equal(profiles.equip(player, "GoldRoof"), true)
	orders.refreshShop(player)
	equal(roofGreen(), 195)
	equal(profiles.equip(player, "OriginalRoof"), true)
	orders.refreshShop(player)
	equal(roofGreen(), Houses[2].roof[2])

	-- Upgrades: Income goes to level 3, and then the Studio must grow. That brings a gift.
	local function upgrade(key: string, price: number): boolean
		return profiles.buy(player, { kind = "Upgrade", key = key, price = price }, quiet)
	end
	local ownCoins = profiles.get(player).coins
	profiles.get(player).coins = 10000
	equal(upgrade("Hands", 400), false)
	equal(upgrade("Income", 39), false)
	equal(upgrade("Income", 40), true)
	equal(upgrade("Income", 250), true)
	equal(upgrade("Income", 1200), false)
	equal(upgrade("Studio", 600), true)
	orders.celebrate(player, { kind = "Upgrade", key = "Studio", price = 600 })
	equal(sent.Notice.text, "Your studio grew! Level 2. Gift: Mint Tissue")
	equal(sent.ProfileUpdate.styles.MintTissue, true)
	equal(#sent.OrderUpdate.board, 3)
	orders.refreshShop(player)
	equal(#sent.OrderUpdate.board, 4) -- one more order, right away
	equal(studio.depth, Upgrades.Studios[2].deeper) -- there is a room behind the shelves now
	equal(sent.OrderUpdate.board[1].size, 4)
	equal(upgrade("Income", 1200), true)
	equal(upgrade("Hands", 400), true)
	equal(sent.ProfileUpdate.coins, 10000 - 40 - 250 - 600 - 1200 - 400)
	profiles.get(player).coins = ownCoins
	profiles.get(player).levels = {}
	profiles.get(player).styles.MintTissue = nil

	-- Her packing table is there from the start. Hiring brings the girl, who is paid once a minute.
	local beforeHire = profiles.get(player).coins
	local place = studio.helperPlace
	assert(place:FindFirstChild("Blocker"), "no table for the helper")
	equal(place:FindFirstChild("Helper"), nil)
	profiles.get(player).coins += 1000
	local ginger = { kind = "Helper", key = "Ginger", price = 150 }
	equal(profiles.buy(player, ginger, 5000), false) -- only one order shipped
	profiles.get(player).shipped = 15
	orders.refreshShop(player)
	equal(place:FindFirstChild("Helper"), nil) -- not before she is hired
	equal(profiles.buy(player, { kind = "Helper", key = "Ginger", price = 149 }, 5000), false)
	equal(profiles.payHelpers(player, 5000), 0)
	equal(profiles.buy(player, ginger, 5000), true)
	orders.refreshShop(player)
	local things = #place:GetChildren()
	orders.refreshShop(player)
	equal(#place:GetChildren(), things) -- only one of her
	local girl = place:FindFirstChild("Helper")
	assert(girl:FindFirstChild("GirlArmLeft") and girl:FindFirstChild("GirlArmRight"), "no arms")
	equal(profiles.payHelpers(player, 5059), 0)
	local paid, wasAway = profiles.payHelpers(player, 5061)
	equal(paid, 4)
	equal(wasAway, false)
	equal(sent.ProfileUpdate.coins, beforeHire + 854)

	-- The perch opens with E, only up close, and only for its owner.
	local pets = load("src/server/PetService")
	local petsOpened = 0
	local getRemote = net.getRemote
	net.getRemote = function(name: string)
		petsOpened += if name == "PetOpen" then 1 else 0
		return getRemote(name)
	end
	local function petLook(): string?
		local model = studio.pet:FindFirstChild("Pet")
		return if model then model:GetAttribute("Look") else nil
	end
	pets.addPlayer(player, studio)
	profiles.get(player).shipped = 5
	pets.refresh(player)
	equal(studio.petPrompt.ActionText, "Opens after 5 more orders")
	studio.petPrompt.Triggered:Fire(player)
	equal(petsOpened, 0)
	equal(sent.Notice.text, "Pets move in after 5 more orders!")
	pets.requestRoll(player, 1_000_000)
	equal(sent.ProfileUpdate.petRolls, 0)
	profiles.get(player).shipped = 10
	pets.refresh(player)
	equal(studio.petPrompt.ActionText, "Free pet roll!")
	task.wait(1)

	-- Settings are saved like everything else.
	equal(profiles.changeSetting(player, { key = "Hints", isOn = false }), true)
	equal(sent.ProfileUpdate.hints, "Off")
	equal(profiles.changeSetting(player, { key = "Sound", isOn = false }), true)
	equal(sent.ProfileUpdate.soundOff, true)
	equal(sent.ProfileUpdate.tutorialDone, true)
	equal(petLook(), nil)
	studio.petPrompt.Triggered:Fire(other)
	equal(petsOpened, 0)
	equal(sent.Notice.text, "This is Tester's pet bed!")
	local start = 1_000_000
	pets.requestRoll(other, start) -- has no shop
	equal(sent.ProfileUpdate.petRolls, 0)
	studio.petPrompt.Triggered:Fire(player)
	equal(petsOpened, 1)
	pets.requestRoll(player, start)
	local firstLook = sent.ProfileUpdate.petLook
	equal(sent.ProfileUpdate.petRolls, 1)
	equal(petLook(), firstLook)
	equal(studio.petPrompt.ObjectText, sent.ProfileUpdate.petName)

	-- Later rolls: bought where that is allowed, or free after six days.
	local purchases = load("src/server/PurchaseService")
	purchases.start(pets.givePaidRoll)
	task.wait(1)
	pets.requestRoll(player, start + 60)
	equal(#market.prompts, 0) -- no product yet
	load("src/shared/Config/GameConfig").PetRollProductId = 777
	market.restricted = true
	purchases.addPlayer(player)
	pets.requestRoll(player, start + 60)
	equal(#market.prompts, 0) -- not allowed for this player
	market.restricted = false
	purchases.addPlayer(player)
	task.wait(1)
	pets.requestRoll(player, start + 60)
	equal(#market.prompts, 1)
	equal(market.prompts[1], 777)
	equal(sent.ProfileUpdate.petRolls, 1) -- nothing before it is paid
	local function receipt(productId: number, purchaseId: string): string
		local info = { PlayerId = 1, ProductId = productId, PurchaseId = purchaseId }
		return market.ProcessReceipt(info).Name
	end
	equal(receipt(778, "p0"), "NotProcessedYet")
	equal(sent.ProfileUpdate.petRolls, 1)
	equal(receipt(777, "p1"), "PurchaseGranted")
	equal(receipt(777, "p1"), "PurchaseGranted") -- Roblox may ask twice
	equal(sent.ProfileUpdate.petRolls, 2)
	equal(petLook(), firstLook) -- until the new look is chosen
	task.wait(1)
	pets.requestRoll(player, start + 6 * 86400)
	equal(sent.ProfileUpdate.petRolls, 3)
	equal(#market.prompts, 1)
	pets.requestChoose(player, "Cat:Stardust:Starry:Heroic:Lucky") -- never rolled
	equal(petLook(), firstLook)
	local secondLook = sent.ProfileUpdate.petRecent[1]
	pets.requestChoose(player, secondLook)
	equal(petLook(), secondLook)
	equal(sent.ProfileUpdate.petRecent[1], firstLook)
	local builder = load("src/server/StudioBuilder")
	for _, species in { "Cat", "Dog" } do
		for _, coat in Pets.Coats do
			for _, eyes in Pets.Eyes do
				local look = `{species}:{coat.key}:{eyes.key}:Chatty:Calm`
				builder.showPet(studio, look, "Waffles", 24)
				equal(petLook(), look)
			end
		end
	end

	-- A Fresh deal really charges the lower price.
	local deal, dealTime
	for period = 1, 1000 do
		for _, offer in Stock.offers(period) do
			if offer.key == "MintTissue" then
				deal, dealTime = offer, period * GameConfig.FreshSeconds
			end
		end
	end
	local before = profiles.get(player).coins
	equal(profiles.buy(player, deal, dealTime), true)
	equal(sent.ProfileUpdate.coins, before - 60)
	equal(studio.shelves.Donut.label.Text, "Blueberry Donut")
	equal(studio.shelves.Cake.label.Text, "Locked: 3500")
	equal(studio.shelves.Cake.coin.Visible, true)
	equal(studio.shelves.Donut.coin.Visible, false)

	-- Nothing near the front may block clicks, except the low rails.
	for _, part in studio.model:FindFirstChild("Shell"):GetDescendants() do
		if part:IsA("BasePart") then
			equal(part.CanQuery or part.CanCollide, false)
		end
	end
	local guest: any = { UserId = 11, DisplayName = "Guest" }
	studios.removePlayer(player)
	assert(studios.choose(guest, 2), "the free house was not given out")
	studios.removePlayer(guest)
	equal(#workspace:GetChildren(), 1 + #Houses)
	for _, child in workspace:GetChildren() do
		equal(child:GetAttribute("OwnerId"), nil)
		equal(child.Name == "Garden", child:GetAttribute("Slot") == nil)
	end
end)

test("the screens show orders and send the right requests", function()
	local delayed: { () -> () } = {}
	local load = FakeRoblox.newLoader({
		TweenService = {
			Create = function()
				return { Play = function() end, Cancel = function() end }
			end,
		},
		task = {
			delay = function(_, action, ...)
				local arguments = { ... }
				table.insert(delayed, function()
					action(table.unpack(arguments))
				end)
			end,
		},
	})
	local parent = roblox.Instance.new("ScreenGui")
	local swapped, bought, equipped
	local petOpens = 0
	local time = quietTime({ "Donut", "Cake" })
	local orderView = load("src/client/OrderView").new(parent, function(index)
		swapped = index
	end)
	-- The shop with nothing in it, and then with every tab.
	local tabs = load("src/shared/Config/ShopTabs")
	table.clear(tabs)
	local emptyScreen = roblox.Instance.new("ScreenGui")
	local emptyShop = load("src/client/ShopView").new(emptyScreen, function()
		return time
	end, error, error, error)
	emptyShop.update({ coins = 160 })
	emptyShop.openTab("Fresh")
	emptyShop.tick()
	equal(emptyScreen:FindFirstChild("Row1", true), nil)
	equal((emptyScreen:FindFirstChild("TabBar", true) :: any).Visible, false)
	equal((emptyScreen:FindFirstChild("Balance", true) :: any).Text, "160")
	for _, name in { "Fresh", "Treats", "Packing", "Room", "House", "Pets" } do
		table.insert(tabs, name)
	end
	local shopView = load("src/client/ShopView").new(parent, function()
		return time
	end, function(request)
		bought = request
	end, function(key)
		equipped = key
	end, function()
		petOpens += 1
	end)
	load("src/client/Toast").new(parent).show({ kind = "Shipped", text = "Hi", coins = 5 })
	equal((parent:FindFirstChild("Toast") :: any):FindFirstChild("Text").Text, "Hi +5")
	load("src/client/Widgets").setScale(0.5)

	local function find(name: string): any
		return assert(parent:FindFirstChild(name, true), `no {name} on screen`)
	end
	local order = scooped({})
	local taken
	local app
	local timesOff = 0
	local boardView = load("src/client/BoardView").new(parent, function(id)
		taken = id
	end, function(name)
		app = name
	end, function()
		timesOff += 1
	end)
	boardView.update({ order, OrderLogic.new("b", STARTERS, {}, lowest) })
	equal(find("OrderBoard").Visible, false) -- waits for the computer
	boardView.setOpen(true)
	equal(find("OrderBoard").Visible, true)
	equal(find("Offer3").Visible, false)
	equal(find("Offer2"):FindFirstChild("Rarity").Text, "Legendary")
	equal(find("Offer2"):FindFirstChild("Pay").Text, "pays 5x")
	equal(find("Badge").Text, "2")
	find("PetApp").Activated:Fire()
	equal(app, "Pet")
	equal(find("OrderBoard").Visible, false)
	equal(timesOff, 1)
	boardView.setOpen(true)
	find("Off").Activated:Fire()
	equal(boardView.isOpen(), false)
	boardView.setOpen(true)
	find("Offer2"):FindFirstChild("Take").Activated:Fire()
	equal(taken, "b")
	boardView.update(nil)
	equal(find("OrderBoard").Visible, false)
	boardView.update(nil)
	equal(timesOff, 3)

	local taken2 = true
	local chosenHouse
	local looks = {}
	local houseView = load("src/client/HouseView").new(parent, function(slot)
		return slot ~= 1 and (slot ~= 2 or not taken2)
	end, function(slot)
		table.insert(looks, slot)
	end, function(slot)
		chosenHouse = slot
	end)
	local function inPanel(name: string): any -- other screens have a Next too
		return find("HousePanel"):FindFirstChild(name)
	end
	local function choose(): any
		return inPanel("Choose")
	end
	houseView.setOpen(true)
	equal(looks[#looks], 3) -- the first free one
	equal(inPanel("Name").Text, Houses[3].name)
	inPanel("Previous").Activated:Fire()
	equal(looks[#looks], 2)
	equal(choose().Text, "Taken")
	choose().Activated:Fire()
	equal(chosenHouse, nil)
	taken2 = false
	houseView.setOpen(true) -- once a second; it stays at the same house
	equal(looks[#looks], 2)
	choose().Activated:Fire()
	equal(chosenHouse, 2)
	-- Around the ring in both directions, and straight to one by its colour.
	inPanel("Previous").Activated:Fire()
	inPanel("Previous").Activated:Fire()
	equal(looks[#looks], #Houses)
	inPanel("Next").Activated:Fire()
	equal(looks[#looks], 1)
	for slot in Houses do
		inPanel(`House{slot}`).Activated:Fire()
		equal(looks[#looks], slot)
		for other in Houses do
			local ring = inPanel(`House{other}`):FindFirstChildOfClass("UIStroke")
			equal(ring.Enabled, other == slot)
		end
	end
	houseView.setOpen(false)
	equal(find("HousePanel").Visible, false)
	equal(find("HouseTitle").Visible, false)

	local claims = 0
	local dailyTime = 20001 * 86400
	local dailyView = load("src/client/DailyView").new(parent, function()
		return dailyTime
	end, function()
		claims += 1
	end)
	local ownDaily: any = { lastClaim = 20000, lastBonusDay = 1 }
	dailyView.update(ownDaily)
	equal(find("DailyPanel").Visible, true)
	equal(find("Claim").Text, "Claim 75 coins!")
	equal(find("Day1"):FindFirstChild("Check").Visible, true)
	equal(find("Day2"):FindFirstChild("Check").Visible, false)
	equal(find("Day2"):FindFirstChild("Today").Visible, true)
	equal(find("Day7"):FindFirstChild("Amount").Text, "500")
	find("Claim").Activated:Fire()
	find("Claim").Activated:Fire()
	equal(claims, 1)
	dailyView.update({ lastClaim = 20001, lastBonusDay = 2 })
	equal(find("DailyPanel").Visible, false)
	equal(find("Day2"):FindFirstChild("Check").Visible, true)
	equal(find("Claim").Active, false)
	equal(find("Claim").Text, "Next gift in 1d 0h")
	dailyTime += 86400 - 90
	dailyView.setOpen(true)
	equal(find("Claim").Text, "Next gift in 2m")
	dailyView.setOpen(false)
	dailyTime += 90
	dailyView.tick()
	equal(find("DailyPanel").Visible, true)
	dailyView.setOpen(false)
	dailyView.tick() -- it stays closed once dismissed
	equal(dailyView.isOpen(), false)
	equal(dailyView.isReady(), true)

	local opened
	local menu = load("src/client/MenuView").new(parent, function(item)
		opened = item
	end)
	local menuProfile: any = {
		coins = 2230000,
		levels = { Paper = 2 },
		sweets = {},
		styles = { GoldBox = true },
		helpers = { Coco = true },
		petLook = "Cat:Vanilla:Button:Chatty:Calm",
		petOrders = 8,
		petFinds = { Vanilla = true, Button = true },
	}
	for _, name in { "Shop", "Style", "Upgrades", "Collection", "Rewards", "CoinBar" } do
		local picture = find("Menu"):FindFirstChild(name):FindFirstChild("Picture")
		assert(string.match(picture.Image, "^rbxassetid://%d+$"), `{name} has no picture`)
	end
	menu.update(menuProfile)
	menu.setStreak(2)
	equal(find("Coins").Text, "2.23M")
	equal(find("Menu"):FindFirstChild("Bonus", true).Text, "+20%")
	equal(find("Gain").Visible, false)
	menuProfile.coins += 35
	menu.update(menuProfile)
	equal(find("Gain").Text, "+35")
	find("Menu"):FindFirstChild("Collection").Activated:Fire()
	equal(opened, "Collection")
	menu.setNew("Shop", true)
	equal(find("Menu"):FindFirstChild("Shop"):FindFirstChild("New").Visible, true)
	-- Everything but the Upgrades button goes dark, until the player follows.
	local upgradesButton = find("Menu"):FindFirstChild("Upgrades")
	local dark = find("Menu"):FindFirstChild("Dim")
	equal(dark.Visible, false)
	menu.guide("Hire a helper! Tap here")
	equal(find("Menu"):FindFirstChild("Words", true).Text, "Hire a helper! Tap here")
	equal(dark.Visible, true)
	equal(dark.Active, false)
	assert(upgradesButton.ZIndex > dark.ZIndex, "the button is dark too")
	assert(find("Menu"):FindFirstChild("Shop").ZIndex < dark.ZIndex, "the shop is not dark")
	menu.guide(nil)
	equal(dark.Visible, false)

	local collection = load("src/client/CollectionView").new(parent)
	collection.setOpen(true)
	equal(find("CollectionPanel").Visible, true)
	assert(
		string.find(find("CollectionPanel"):FindFirstChild("Empty").Text, "coming soon", 1, true)
	)
	collection.setOpen(false)

	local rolls, used = 0, nil
	local petTime, mayBuy = 1_000_000, false
	local petView = load("src/client/PetView").new(parent, function()
		return petTime
	end, function()
		return mayBuy
	end, function()
		rolls += 1
	end, function(look)
		used = look
	end)
	local function pets(look: string, recent: { string }, count: number): any
		return {
			petLook = look,
			petName = "Waffles",
			petRecent = recent,
			petRolls = count,
			petFreeAt = if count == 0 then 0 else 1_000_000,
			petOrders = 12,
		}
	end
	local function runTimers()
		while #delayed > 0 do
			table.remove(delayed, 1)()
		end
	end
	local first = "Cat:Vanilla:Button:Chatty:Calm"
	local second = "Dog:Stardust:Dozy:Shy:Lucky"
	petView.setOpen(true)
	petView.update(pets("", {}, 0))
	equal(find("Roll").Text, "Roll for free")
	equal(find("Use").Active, false)
	table.clear(delayed)
	find("Roll").Activated:Fire()
	find("Roll").Activated:Fire() -- still asking
	equal(rolls, 1)
	petView.update(pets(first, {}, 1))
	equal(find("CoatCard"):FindFirstChild("Icon").Text, "?") -- no peeking
	runTimers()
	equal(find("PetPanel"):FindFirstChild("Title").Text, "Waffles")
	equal(find("CoatCard"):FindFirstChild("Name").Text, "Vanilla")
	equal(find("CoatCard"):FindFirstChild("Rarity").Text, "Common")
	equal(find("Count").Text, "12 / 24")
	equal(find("Use").Text, "Your look")
	equal(find("Roll").Text, "Free in 6d 0h") -- this player may not buy
	equal(find("Roll").Active, false)

	mayBuy = true
	petTime += 3600
	petView.tick()
	equal(find("Roll").Text, "Roll: 25 Robux")
	equal(find("PetPanel"):FindFirstChild("Hint").Text, "Next free roll in 5d 23h")
	find("DetailsButton").Activated:Fire()
	equal(find("Details").Visible, true)
	equal(find("Coat8").Text, "Stardust: 3%")
	find("Details"):FindFirstChild("X").Activated:Fire()
	find("Roll").Activated:Fire()
	equal(rolls, 2)
	runTimers() -- the player closed the purchase window
	equal(find("Roll").Active, true)
	petView.update(pets(first, { second }, 2)) -- bought after all
	runTimers()
	equal(find("CoatCard"):FindFirstChild("Name").Text, "Stardust")
	equal(find("StarCard"):FindFirstChild("Rarity").Text, "Legendary")
	equal(find("Look2"):FindFirstChild("Tag").Text, "New")
	find("Look1").Activated:Fire()
	equal(find("CoatCard"):FindFirstChild("Name").Text, "Vanilla")
	equal(find("Use").Active, false)
	find("Look3").Activated:Fire() -- empty
	equal(find("CoatCard"):FindFirstChild("Name").Text, "Vanilla")
	find("Look2").Activated:Fire()
	find("Use").Activated:Fire()
	equal(used, second)
	petTime += 6 * 86400
	petView.tick()
	equal(find("Roll").Text, "Roll for free")
	petView.update(pets(second, { first }, 2))
	equal(find("Use").Text, "Your look")

	orderView.update({ order = nil, board = {}, streak = 0 })
	equal(find("Candy1").Visible, false)
	orderView.update({ order = order, streak = 0 })
	equal(find("OrderCard").Visible, true)
	equal(find("Candy3").Visible, true)
	equal(find("Candy4").Visible, false)
	find("Candy2"):FindFirstChild("Swap").Activated:Fire()
	equal(swapped, 2)

	local function buttonFor(title: string): any
		for _, row in find("List"):GetChildren() do
			if row:IsA("Frame") and row.Visible then
				if row:FindFirstChild("Title").Text == title then
					return row:FindFirstChild("Button")
				end
			end
		end
		error(`{title} is not listed`)
	end
	shopView.update({
		coins = 160,
		shipped = 0,
		levels = {},
		sweets = {},
		styles = { SkyBox = true },
		helpers = { Ginger = true },
		equipped = { Box = "SkyBox" },
		petLook = "Dog:Stardust:Starry:Heroic:Lucky",
		petName = "Waffles",
		petOrders = 8,
	})
	equal(find("Balance").Text, "160")
	shopView.openTab("Fresh")
	equal(shopView.currentTab(), "Fresh")
	find("Treats").Activated:Fire()
	equal(buttonFor("Strawberry Macaron").Text, "Unlocked")
	buttonFor("Blueberry Donut").Activated:Fire()
	equal(bought.key, "Donut")
	equal(bought.price, 150)
	bought = nil
	buttonFor("Blueberry Donut").Activated:Fire() -- still waiting for the server
	buttonFor("Starlight Cake").Activated:Fire() -- cannot afford it
	equal(bought, nil)
	find("Packing").Activated:Fire()
	equal(buttonFor("Blue Sky Box").Text, "Using")
	buttonFor("Kraft Box").Activated:Fire()
	equal(equipped, "KraftBox")
	find("ShopPanel"):FindFirstChild("House").Activated:Fire()
	equal(buttonFor("Original Roof").Text, "Using")
	equal(buttonFor("Lilac Walls").Text, "450")
	find("Room").Activated:Fire()
	equal(buttonFor("Morning Sun").Text, "Using")
	-- The player's own dog, a cat and a dog; each opens the pet screen.
	find("ShopPanel"):FindFirstChild("Pets").Activated:Fire()
	equal(find("Row1"):FindFirstChild("Detail").Text, "Your pet · +10% coins")
	for _, title in { "Waffles", "Cats", "Dogs" } do
		buttonFor(title).Activated:Fire()
	end
	equal(petOpens, 3)
	assert(find("Row3"):FindFirstChild("Picture"):FindFirstChild("Pet"), "the dog has no picture")
	find("Fresh").Activated:Fire()
	equal(find("Row1"):FindFirstChild("Deal").Visible, true)
	equal(find("Intro").Text, "25% off! New finds in 5:00")
	equal(find("Row3").Visible, true)
	equal(find("Row4").Visible, false)
	time += GameConfig.FreshSeconds + 1
	shopView.tick()
	equal(find("Intro").Text, "25% off! New finds in 4:59")
end)

test("the tutorial, the hints question, the gear and the upgrades work", function()
	local load = FakeRoblox.newLoader({ TweenService = {}, task = {} })
	local parent = roblox.Instance.new("ScreenGui")
	local function find(name: string): any
		return assert(parent:FindFirstChild(name, true), `no {name} on screen`)
	end

	local skips = 0
	local tutorial = load("src/client/TutorialView").new(parent, function()
		skips += 1
	end)
	local function says(): string
		return find("Tutorial"):FindFirstChild("Text").Text
	end
	equal(find("Tutorial").Visible, false)
	tutorial.setOpen(true)
	equal(find("Skip").Visible, true)
	equal(find("Tutorial"):FindFirstChild("Step").Text, "Step 1 of 7")
	local order = scooped({})
	tutorial.update(order, 3)
	assert(string.find(says(), "0 / 3", 1, true), says())
	OrderLogic.gather(order, order.candies[1].key, 3)
	tutorial.update(order, 3)
	assert(string.find(says(), "1 / 3", 1, true), says())
	tutorial.update(order, 1)
	assert(string.find(says(), "packing table", 1, true), says())
	order.stage = "Post"
	tutorial.update(order, 3)
	assert(string.find(says(), "mailbox", 1, true), says())
	order.stage = "Label"
	tutorial.update(order, 3)
	assert(string.find(says(), order.customer, 1, true), says())
	find("Skip"):FindFirstChild("Button").Activated:Fire()
	equal(skips, 1)

	local choice: boolean?
	local hints = load("src/client/HintsView").new(parent, function(isOn)
		choice = isOn
	end)
	hints.setOpen(true)
	find("NoHints"):FindFirstChild("Choose").Activated:Fire()
	equal(choice, false)
	equal(find("HintsPanel").Visible, false)
	find("WithHints"):FindFirstChild("Choose").Activated:Fire()
	equal(choice, true)

	local asked: any
	local gears = 0
	local settings = load("src/client/SettingsView").new(parent, function(request)
		asked = request
	end, function()
		gears += 1
	end)
	find("Gear"):FindFirstChild("Button").Activated:Fire()
	equal(gears, 1)
	settings.update({ hints = "On", soundOff = true })
	equal(find("HintsRow"):FindFirstChild("Switch").Text, "On")
	equal(find("SoundRow"):FindFirstChild("Switch").Text, "Off")
	find("HintsRow"):FindFirstChild("Switch").Activated:Fire()
	equal(asked.key, "Hints")
	equal(asked.isOn, false)
	find("SoundRow"):FindFirstChild("Switch").Activated:Fire()
	equal(asked.key, "Sound")
	equal(asked.isOn, true)

	local bought: any
	local upgradeView = load("src/client/UpgradeView")
	local upgrades = upgradeView.new(parent, function(request)
		bought = request
	end)
	local own: any = { coins = 45, shipped = 14, levels = {}, helpers = {}, petLook = "" }
	local function card(name: string, part: string): any
		return find(`{name}Card`):FindFirstChild(part, true)
	end
	upgrades.update(own)
	equal(card("Hands", "Change").Text, "3 → 4 treats in hand")
	equal(card("Hands", "Buy").Text, "Expand first")
	equal(card("Income", "Change").Text, "Pay ×1 → ×2")
	equal(card("Income", "Price").Text, "40")
	equal(card("Income", "Buy").Active, true)
	equal(card("Studio", "Change").Text, "61 × 48 → 61 × 60\n+1 order  +1 treat")
	equal(card("Studio", "Buy").Active, false) -- costs 600
	equal(card("Studio", "Price").Visible, true)
	equal(card("Helper", "Buy").Text, "1 more order")
	card("Helper", "Buy").Activated:Fire()
	equal(bought, nil)
	equal(upgradeView.affordable(own), 1)
	equal(find("Pointer").Visible, false)

	-- It points at the first helper, and then at the first Income.
	own.shipped, own.coins = 15, 150
	upgrades.update(own)
	equal(find("Words").Text, "Hire a helper!")
	equal(find("UpgradePanel"):FindFirstChild("Dim").Visible, true)
	equal(card("Helper", "Glow").Enabled, true)
	equal(card("Income", "Glow").Enabled, false)
	assert(
		find("HelperCard").ZIndex > find("UpgradePanel"):FindFirstChild("Dim").ZIndex,
		"too dark"
	)
	equal(card("Helper", "Change").Text, "0 → 4 coins / min")
	card("Helper", "Buy").Activated:Fire()
	equal(bought.key, "Ginger")
	equal(bought.price, 150)
	own.helpers.Ginger = true
	upgrades.update(own)
	equal(find("Words").Text, "Buy this one!")
	equal(card("Helper", "Buy").Text, "Expand first")
	equal(card("Helper", "Level").Text, "Lvl 2")
	card("Income", "Buy").Activated:Fire()
	equal(bought.key, "Income")
	own.levels.Income = 1
	upgrades.update(own)
	equal(find("UpgradePanel"):FindFirstChild("Dim").Visible, false)
	equal(find("IncomeCard").ZIndex, 1)
	equal(find("Pointer").Visible, false)
	equal(card("Helper", "Change").Text, "8 → 24 coins / min") -- twice as much now

	-- The bar fills with the coins for the next Studio, and gifts wait at the levels ahead.
	own.coins = 300
	upgrades.update(own)
	local half = find("Fill").Size.X.Offset
	own.coins, own.levels.Studio = 0, 1
	upgrades.update(own)
	equal(math.round(find("Fill").Size.X.Offset / half), 2)
	equal(find("Gift2").Visible, false)
	equal(find("Gift3").Visible, true)
	equal(find("Circle2").Text, "2")
	own.levels.Studio, own.levels.Hands = 4, 3
	own.helpers.Mochi, own.helpers.Coco = true, true
	upgrades.update(own)
	equal(card("Studio", "Buy").Text, "Maxed")
	equal(card("Hands", "Change").Text, "6 treats in hand")
	equal(card("Helper", "Buy").Text, "Maxed")
end)

test("packing goes from paper to tape to label, and sells locked papers", function()
	local frames, keys = FakeRoblox.signal(), FakeRoblox.signal()
	local workspace = roblox.Instance.new("Folder")
	local load = FakeRoblox.newLoader({
		Players = {},
		ProximityPromptService = {},
		RunService = { RenderStepped = frames },
		UserInputService = { InputBegan = keys },
		Workspace = workspace,
		task = {},
	})
	local closeUp = load("src/client/CloseUp")
	local shots = 0
	closeUp.show = function()
		shots += 1
	end
	closeUp.stop = function() end
	local builder = load("src/server/StudioBuilder")
	local studio = builder.build(roblox.CFrame.new(), 1, "Ann", workspace)
	local parent = roblox.Instance.new("ScreenGui")
	local wrapped, labelled, bought
	local closes = 0
	local time = quietTime({ "MintTissue" })
	local view = load("src/client/PackView").new(parent, function()
		return time
	end, {
		wrap = function(key)
			wrapped = key
		end,
		label = function(address)
			labelled = address
		end,
		buy = function(request)
			bought = request
		end,
		closed = function()
			closes += 1
		end,
	})
	local function find(name: string): any
		return assert(parent:FindFirstChild(name, true), `no {name} on screen`)
	end
	local own: any = { coins = 100, styles = {}, equipped = {} }
	local order = scooped({})
	view.setProfile(own)
	view.update(order)
	view.open(studio.model)
	equal(view.isOpen(), false) -- the treats come first
	order.stage = "Tissue"
	view.update(order)
	view.open(studio.model)
	equal(shots, 1)
	equal(parent.Enabled, true)
	equal(find("TissueRow").Visible, true)
	equal(find("TapeRow").Visible, false)
	local preview = workspace:FindFirstChild("PackPreview")
	local function paperGreen(): number
		return math.round(preview:FindFirstChild("Tissue").Color.G * 255)
	end
	equal(paperGreen(), 170)
	local go = find("Next"):FindFirstChild("Button")
	find("StarryTissue").Activated:Fire()
	equal(paperGreen(), 85) -- shown before it is bought
	equal(go.Text, "Buy 600")
	equal(go.Active, false)
	find("MintTissue").Activated:Fire()
	equal(go.Text, "Buy 80")
	go.Activated:Fire()
	equal(bought.key, "MintTissue")
	equal(bought.price, 80)
	equal(wrapped, nil)
	own.styles.MintTissue = true
	view.setProfile(own)
	equal(go.Text, "Next")
	go.Activated:Fire()
	go.Activated:Fire() -- still waiting for the server
	equal(wrapped, "MintTissue")

	order.stage = "Tape"
	view.update(order)
	equal(find("TapeRow").Visible, true)
	equal(preview:FindFirstChild("Tissue"), nil)
	find("LemonTape").Activated:Fire()
	-- The real lid can arrive just before the news that the box is taped.
	local lid: any = roblox.Instance.new("Part")
	lid.Name = "RealLid"
	lid.Parent = studio.contents
	frames:Fire(1)
	equal(lid.LocalTransparencyModifier, 1)
	go.Activated:Fire()
	equal(wrapped, "LemonTape")
	order.stage = "Label"
	view.update(order)
	equal(lid.LocalTransparencyModifier, 0)
	equal(find("Next").Visible, false)
	find("Label1").Activated:Fire()
	equal(labelled, order.addresses[1])
	view.update(order) -- the wrong one: try again
	equal(find("Label2").Active, true)
	order.stage = "Post"
	view.update(order)
	equal(view.isOpen(), true)
	assert(preview:FindFirstChild("Tag"), "the finished parcel has no name tag")
	view.update(nil)
	equal(view.isOpen(), false)
	equal(parent.Enabled, false)
	equal(closes, 1)
end)

test("hints point at the next thing to use, and at the right treat", function()
	local workspace = roblox.Instance.new("Folder")
	local character = roblox.Instance.new("Model")
	local root = roblox.Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = roblox.CFrame.new(0, 3, 0)
	root.Parent = character
	local load = FakeRoblox.newLoader({
		Players = { LocalPlayer = { Character = character } },
		TweenService = {
			Create = function()
				return { Play = function() end }
			end,
		},
		Workspace = workspace,
		task = {},
	})
	addShelves(load)
	local builder = load("src/server/StudioBuilder")
	local studio = builder.build(roblox.CFrame.new(), 1, "Ann", roblox.Instance.new("Folder"))
	builder.showShelves(studio, {})
	local target = load("src/client/StationHighlight").target
	local function pointsAt(order: any): string
		local thing, part = target(studio.model, order, 3)
		assert((thing == nil) == (part == nil), "an outline without an arrow")
		return if thing then thing.Name else "nothing"
	end
	equal(pointsAt(nil), "Computer")
	equal(pointsAt({ stage = "Scoop", candies = {} }), "Cup")
	equal(pointsAt({ stage = "Tissue", candies = {} }), "Parcel")
	equal(pointsAt({ stage = "Tape", candies = {} }), "Parcel")
	equal(pointsAt({ stage = "Label", candies = {} }), "Parcel")
	equal(pointsAt({ stage = "Post", candies = {} }), "Mailbox")
	equal(pointsAt({ stage = "Done", candies = {} }), "nothing")
	local order = scooped({})
	order.candies[1].key, order.candies[1].packed = STARTERS[1], true
	order.candies[2].key = STARTERS[2]
	local treat = target(studio.model, order, 3)
	equal(treat.Parent, studio.shelves[STARTERS[2]].display)
	order.candies[2].held = true
	equal(pointsAt(order) == "Parcel", false)
	order.candies[3].held = true
	equal(pointsAt(order), "Parcel")

	studio.model:SetAttribute("Slot", 1)
	studio.model:SetAttribute("OwnerId", 7)
	studio.model.Parent = workspace
	local gui = roblox.Instance.new("ScreenGui")
	local show = load("src/client/StationHighlight").new(7, gui)
	local arrow = gui:FindFirstChild("NextArrow")
	local path = workspace:FindFirstChild("HintPath", true)
	show(nil, true, 3)
	equal(arrow.Enabled, true)
	equal(path.Enabled, true)
	equal(path.Attachment0.Parent, root)
	-- To the mailbox: first through the door, and from the yard straight there.
	local goal = workspace:FindFirstChild("HintPathEnd")
	local parcel: any = { stage = "Post", candies = {} }
	show(parcel, true, 3)
	equal(goal.CFrame.X, studio.model:FindFirstChild("Doorway").CFrame.X)
	root.CFrame = roblox.CFrame.new(0, 3, 30)
	show(parcel, true, 3)
	assert(math.abs(goal.CFrame.X + 8.2) < 0.1, "the path does not lead to the mailbox")
	show(nil, false, 3) -- hints are off
	equal(arrow.Enabled, false)
	equal(path.Enabled, false)
	equal(workspace:FindFirstChild("Highlight").Enabled, false)
end)

test("stirring in circles fills the ring, and jumping about does not", function()
	local Stir = require("../src/shared/Stir")
	local progress, angle, steps = 0, 0, 0
	while progress < 1 and steps < 1000 do
		progress = Stir.move(progress, angle, angle + 0.2)
		angle += 0.2
		steps += 1
	end
	assert(angle > 2 * math.pi and angle < 5 * math.pi, `it took {angle} radians`)
	assert(Stir.move(0, 0, math.pi) < 0.1, "one jump across the cup counted as stirring")
	assert(Stir.move(0, 0.1, -0.1) > 0, "the other way round does not count")
	-- From just under half a circle to just over it is a small step.
	assert(math.abs(Stir.between(3.1, -3.1)) < 0.1, "the angle jumps on the left of the cup")
	equal(Stir.move(1, 0, 1), 1)
	equal(Stir.hold(0.9, 10), 1)
end)

test("the cup holds only colors the player can scoop, and beads land in the tray", function()
	local load = FakeRoblox.newLoader({ Workspace = roblox.Instance.new("Folder") })
	local parent = roblox.Instance.new("Folder")
	local builder = load("src/server/StudioBuilder")
	local studio = builder.build(roblox.CFrame.new(5, 0, 9), 1, "Ann", parent)
	local layout = load("src/shared/ScoopLayout")
	local function colorCount(owned: any): number
		builder.showShelves(studio, owned)
		local seen, count = {}, 0
		for _, bead in studio.scoop.beads do
			local key = tostring(bead.Color)
			count += if seen[key] then 0 else 1
			seen[key] = true
		end
		return count
	end
	equal(colorCount({}), 3)
	equal(colorCount({ Donut = true }), 4)
	local most = 6 -- in the biggest Studio
	for index = 1, most do
		local offset = layout.trayBead(index) - layout.TRAY
		assert(math.abs(offset.X) < 1.8 and math.abs(offset.Z) < 0.95, `bead {index} misses`)
	end
	-- Nothing of the station or the desk reaches through a wall or up to the ceiling.
	local room = load("src/server/HouseBuilder").Room
	for _, name in { "ScoopStation", "Cup", "Desk", "Computer" } do
		for _, part in studio.model:FindFirstChild(name):GetDescendants() do
			if part:IsA("BasePart") then
				local at = studio.origin:PointToObjectSpace(part.CFrame.Position)
				local isIn = math.abs(at.X) < room.halfWidth and math.abs(at.Z) < room.halfDepth
				assert(isIn and at.Y > 0 and at.Y < 14, `{name}'s {part.Name} is at {at}`)
			end
		end
	end
end)

test("detailed treats stand where they are put and never catch clicks", function()
	local items = FakeRoblox.newLoader({})("src/server/ItemModels")
	local parent = roblox.Instance.new("Folder")
	for _, sweet in Sweets.List do
		local key = sweet.key
		local model = items.build(key, roblox.CFrame.new(5, 10, -3), 2, parent)
		equal(model.Parent, parent)
		local bottom = math.huge
		for _, part in model:GetChildren() do
			local at = part.CFrame.Position
			bottom = math.min(bottom, at.Y - part.Size.Y / 2)
			assert(math.abs(at.X - 5) < 0.5 and math.abs(at.Z + 3) < 0.5, `{part.Name} is off`)
			equal(part.CanQuery or part.CanCollide or not part.Anchored, false)
		end
		assert(math.abs(bottom - 10) < 0.01, `{key} floats or sinks`)
	end
end)

test("friends and players order parcels, and nobody waits for two", function()
	local guests = {
		{ userId = 5, name = "Ada", kind = "Friend" },
		{ userId = 6, name = "Ben", kind = "Player" },
	}
	for low = 1, 3 do
		local order = OrderLogic.new("a", STARTERS, {}, function(from, to)
			return math.clamp(low, from, to)
		end, guests :: any)
		equal(order.customer, "Ada")
		equal(order.guest, guests[1])
		equal(#order.addresses, 3)
		assert(table.find(order.addresses, "Ada") and table.find(order.addresses, "Ben"), "names")
	end
	equal(OrderLogic.new("b", STARTERS, {}, lowest, {}).guest, nil)

	local me = { UserId = 1, DisplayName = "Me" }
	local page = 1
	local pages = { { { Id = 5, DisplayName = "Ada" } }, { { Id = 7, DisplayName = "Cleo" } } }
	local service = FakeRoblox.newLoader({
		Players = {
			GetPlayers = function()
				return {
					me,
					{ UserId = 5, DisplayName = "Ada" },
					{ UserId = 6, DisplayName = "Ben" },
				}
			end,
			GetFriendsAsync = function()
				return setmetatable({
					GetCurrentPage = function()
						return pages[page]
					end,
					AdvanceToNextPageAsync = function()
						page += 1
					end,
				}, {
					__index = function(_, name)
						return name == "IsFinished" and page == #pages
					end,
				})
			end,
		},
		task = { wait = function() end },
	})("src/server/CustomerService")
	service.addPlayer(me)
	local waiting, kinds = {}, {}
	for _ = 1, 3 do
		local guest = service.guests(me, waiting)[1]
		assert(not waiting[guest.name], "one person waits for two parcels")
		waiting[guest.name], kinds[guest.name] = true, guest.kind
	end
	equal(kinds.Ada, "Friend") -- also when she plays here
	equal(kinds.Cleo, "Friend")
	equal(kinds.Ben, "Player")
	equal(#service.guests(me, waiting), 0) -- then customers are made up
	service.removePlayer(me)
end)

test("every house has its own packing table, and all of its models exist", function()
	local load = FakeRoblox.newLoader({ Workspace = roblox.Instance.new("Folder") })
	local benches = load("src/shared/Config/Workbenches")
	local models = load("src/shared/ShopModels")
	local names = {}
	for slot, house in Houses do
		local theme = benches[house.topping]
		assert(theme and not names[theme.name], `{house.name} has no table of its own`)
		names[theme.name] = true
		local colored = { WorkTable = theme.table }
		for _, thing in theme.things do
			local model = models.find(thing.model)
			assert(model, `there is no model of a {thing.model}`)
			for part in thing.colors or {} do
				assert(model:FindFirstChild(part), `{thing.model} has no {part}`)
			end
		end
		for part in colored.WorkTable do
			assert(models.find("WorkTable"):FindFirstChild(part), `the table has no {part}`)
		end
		local parent = roblox.Instance.new("Model")
		load("src/server/WorkbenchBuilder").build(parent, roblox.CFrame.new(), slot)
		for _, part in parent:GetDescendants() do
			if part:IsA("BasePart") then
				equal(part.CanQuery, false) -- never in the way of a click
				assert(part.CFrame.Z - part.Size.Z / 2 > -3.85, `{part.Name} is in the wall`)
			end
		end
	end
end)

test("the detailed roof and arches turn and change colour with the house", function()
	local builder = FakeRoblox.newLoader({})("src/server/HouseBuilder")
	local parent = roblox.Instance.new("Folder")
	local red, blue = roblox.Color3.new(0.5, 0, 0), roblox.Color3.new(0, 0, 0.5)
	local origin = roblox.CFrame.new(64, 0, 0) * roblox.CFrame.Angles(0, math.rad(-90), 0)
	local house = builder.build(parent, origin, "Test", { roof = red, wall = blue, door = blue })
	local shell = parent:FindFirstChild("Shell")
	equal(math.round(shell:FindFirstChild("TilesDark").Color.R * 1000), 485)
	equal(shell:FindFirstChild("ArchWall").Color, blue)
	equal(shell:FindFirstChild("Door_door").Color, blue)
	builder.paint(house, { roof = blue, wall = red, door = red })
	equal(shell:FindFirstChild("Door_door").Color, red)
	equal(shell:FindFirstChild("ArchWall").Color, red)
	-- The front faces the garden, so the window frames are nearer to it than the house is.
	assert(shell:FindFirstChild("Trim").CFrame.X < 45, "the frames are on the wrong side")
	-- They grow with the house: the arches reach from the floor to the wall above the door.
	local arch, frontWall = 0, 0
	for _, part in shell:GetChildren() do
		local top = part.CFrame.Y + part.Size.Y / 2
		if part.Name == "ArchWall" then
			arch = math.max(arch, top)
		elseif part.Name == "FrontWall" and top < builder.Room.height - 0.1 then
			frontWall = math.max(frontWall, top)
		end
	end
	assert(math.abs(arch - frontWall) < 0.2, `the arches end at {arch}, the wall at {frontWall}`)
end)

test("the garden's benches face the fountain, and trees stand on the lawn", function()
	local parent = roblox.Instance.new("Folder")
	FakeRoblox.newLoader({})("src/server/GardenBuilder").build(parent)
	local benches, trees = 0, 0
	for _, item in parent:FindFirstChild("Garden"):GetChildren() do
		if item.Name == "BenchBack" then
			benches += 1
			-- The back is further from the middle than the seat is.
			assert(item.CFrame.Position.Magnitude > 15, "a bench faces away from the fountain")
		elseif item.Name == "Tree" then
			trees += 1
			local bark = item:FindFirstChild("bark")
			local foot = bark.CFrame.Y - bark.Size.Y / 2
			assert(foot > -0.3 and foot < 0.4, `a tree stands at {foot}`)
		end
	end
	equal(benches, #Houses)
	equal(trees, 2 * #Houses)
	-- Grass grows all over the lawn, but never on a path.
	local stones = 0
	for _, item in parent:FindFirstChild("Garden"):GetChildren() do
		stones += if item.Name == "StonePath" then 1 else 0
	end
	equal(stones, 6 * #Houses) -- from the ring around the fountain to every door
	assert(parent:FindFirstChild("Garden"):FindFirstChild("StoneRing"), "no stones at the fountain")
	local step = 2 * math.pi / #Houses
	local patches = parent:FindFirstChild("Garden"):FindFirstChild("Grass"):GetChildren()
	assert(#patches > 100 and #patches < 450, `there are {#patches} patches of grass`)
	for _, patch in patches do
		for _, part in patch:GetChildren() do
			equal(part.CanCollide or part.CanQuery, false)
		end
		local at = patch:FindFirstChild("grass").CFrame.Position
		for index = 1, #Houses do
			local ahead = roblox.CFrame.Angles(0, step * index, 0):PointToObjectSpace(at)
			local isOnPath = ahead.Z < 0 and math.abs(ahead.X) < 4.8 + 2.4
			assert(not isOnPath, "grass grows on a path")
		end
	end
end)

test("pets walk around the shop without going through the furniture", function()
	local load = FakeRoblox.newLoader({ Workspace = roblox.Instance.new("Folder") })
	local parent = roblox.Instance.new("Folder")
	local origin = roblox.CFrame.new()
	local studio = load("src/server/StudioBuilder").build(origin, 1, "Test", parent)
	local path = load("src/shared/PetPath").new(studio.petHome)
	assert((path.at(1).Position - studio.petHome.Position).Magnitude < 0.01, "it is not at home")
	equal(path.isAtHome(1), true)
	local solid = {}
	for _, part in studio.model:GetDescendants() do
		local isFloor = part.Name == "Floor" or part.Parent.Name == "Perch"
		if part:IsA("BasePart") and part.CanCollide and not isFloor then
			table.insert(solid, part)
		end
	end
	local before = path.at(0).Position
	local furthest = 0
	for tick = 1, 1500 do
		local at = path.at(tick / 10).Position
		assert((at - before).Magnitude < 2, `the pet jumps at {tick / 10} seconds`)
		assert(at.Y > -0.01 and at.Y < 4, `the pet is at height {at.Y}`)
		before = at
		furthest = math.max(furthest, (at - studio.petHome.Position).Magnitude)
		for _, part in solid do
			local spot = part.CFrame:PointToObjectSpace(at + roblox.Vector3.new(0, 0.5, 0))
			local half = part.Size / 2 + roblox.Vector3.new(0.6, 0.6, 0.6)
			local isIn = math.abs(spot.X) < half.X
				and math.abs(spot.Y) < half.Y
				and math.abs(spot.Z) < half.Z
			assert(not isIn, `the pet walks through {part.Name} at {tick / 10} seconds`)
		end
	end
	assert(furthest > 25, "the pet stays near its perch")
end)

test("the whole shop is near enough to work in, and the garden is not", function()
	local load = FakeRoblox.newLoader({})
	local room = load("src/server/HouseBuilder").Room
	local reach = load("src/shared/Config/GameConfig").MaxActionDistance
	local corner = math.sqrt(room.halfWidth ^ 2 + room.halfDepth ^ 2)
	assert(reach > corner and reach < corner + 3, `the corner is {corner} studs away`)
end)

test("the desk, the pet tower and the working corner stand apart, clear of the door", function()
	local load = FakeRoblox.newLoader({ Workspace = roblox.Instance.new("Folder") })
	local parent = roblox.Instance.new("Folder")
	local studio = load("src/server/StudioBuilder").build(roblox.CFrame.new(), 1, "Ann", parent)
	local room = load("src/server/HouseBuilder").Room
	local places: { { name: string, low: any, high: any } } = {}
	local function add(name: string, part: any)
		local at, half = part.CFrame, part.Size / 2
		local x = math.abs(at.RightVector.X) * half.X + math.abs(at.LookVector.X) * half.Z
		local z = math.abs(at.RightVector.Z) * half.X + math.abs(at.LookVector.Z) * half.Z
		-- Upright discs lie on their side.
		x += math.abs(at.UpVector.X) * half.Y
		z += math.abs(at.UpVector.Z) * half.Y
		local reach = roblox.Vector3.new(x, 0, z)
		table.insert(places, { name = name, low = at.Position - reach, high = at.Position + reach })
	end
	for _, name in { "PackingTable", "Counter", "Parcel" } do
		local found = studio.model:FindFirstChild(name, true)
		if found:IsA("BasePart") then
			add(name, found)
		end
	end
	for _, part in studio.model:FindFirstChild("Desk"):GetChildren() do
		if part:IsA("BasePart") and part.CanCollide then
			add("Desk", part)
		end
	end
	for _, part in studio.model:GetDescendants() do
		if part.Name == "PostParcel" then
			add("Gift", part)
		elseif
			part.Name == "Blocker"
			and part.Parent.Name ~= "Perch"
			and part.Parent ~= studio.helperPlace
		then
			add("Furniture", part)
		end
	end
	-- However many levels she has, there is one helper with one table.
	local builder = load("src/server/StudioBuilder")
	builder.showHelper(studio, { Ginger = true, Mochi = true, Coco = true })
	local things = #studio.helperPlace:GetChildren()
	builder.showHelper(studio, { Ginger = true, Mochi = true, Coco = true })
	equal(#studio.helperPlace:GetChildren(), things)
	add("Worker", studio.helperPlace:FindFirstChild("Blocker"))
	add("Tower", studio.model:FindFirstChild("Perch"):FindFirstChild("Blocker"))
	assert(#places >= 14, "something is missing")
	local isLeft = { Desk = true, Tower = true, PackingTable = true, Parcel = true }
	local isAtTheBack = { PackingTable = true, Parcel = true }
	for index, place in places do
		local low, high = place.low, place.high
		assert(low.X > 9 or high.X < -9, `{place.name} stands in the way of the door`)
		if place.name ~= "Furniture" and place.name ~= "Worker" then
			equal(high.X < 0, isLeft[place.name] == true)
			equal(high.Z < -8, isAtTheBack[place.name] == true)
			assert(low.Z > -6 or isAtTheBack[place.name], `{place.name} is too far from the door`)
		end
		assert(high.X < room.halfWidth + 0.1, `{place.name} is in the right wall`)
		assert(low.X > -room.halfWidth - 0.1, `{place.name} is in the left wall`)
		assert(place.high.Z < room.halfDepth + 0.1, `{place.name} is in the front wall`)
		for other = index + 1, #places do
			local b = places[other]
			local isApart = place.high.X <= b.low.X
				or b.high.X <= place.low.X
				or place.high.Z <= b.low.Z
				or b.high.Z <= place.low.Z
			assert(place.name == b.name or isApart, `{place.name} and {b.name} overlap`)
		end
	end
end)

test("nothing solid hides the view through the side windows", function()
	local load = FakeRoblox.newLoader({ Workspace = roblox.Instance.new("Folder") })
	local parent = roblox.Instance.new("Folder")
	local origin = roblox.CFrame.new()
	load("src/server/StudioBuilder").build(origin, 1, "Test", parent)
	local windows = load("src/server/HouseBuilder").SideWindows
	local y = (windows.low + windows.high) / 2 + 1.5 -- beside the bars, above the flowers
	local glass = 0
	for _, part in parent:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			for _, z in windows.middles do
				for _, side in { -1, 1 } do
					-- The spot on the ray from the middle of the room that is nearest to this part.
					local x = side * math.clamp(side * part.CFrame.X, 20, 40)
					local spot = part.CFrame:PointToObjectSpace(roblox.Vector3.new(x, y, z + 1.5))
					local half = part.Size / 2
					local isHit = math.abs(spot.X) < half.X
						and math.abs(spot.Y) < half.Y
						and math.abs(spot.Z) < half.Z
					if isHit and part.Name == "Glass" then
						glass += 1
						equal(part.CanCollide, true)
					else
						assert(not isHit, `{part.Name} hides the view`)
					end
				end
			end
		end
	end
	equal(glass, #windows.middles * 2)
end)

test("every house has a mailbox of its own, with a topping on the icing", function()
	local load = FakeRoblox.newLoader({ Workspace = roblox.Instance.new("Folder") })
	local toppings, colors = {}, {}
	for slot, house in Houses do
		equal(toppings[house.topping], nil)
		toppings[house.topping] = true
		local parent = roblox.Instance.new("Folder")
		load("src/server/MailboxBuilder").build(parent, roblox.CFrame.new(), slot)
		local mailbox: any = parent:FindFirstChild("Mailbox")
		local body = mailbox:FindFirstChild("pink").Color:ToHex()
		equal(colors[body], nil)
		colors[body] = true
		equal(mailbox:FindFirstChild("cherry"), nil)
		local top, count = 0, 0
		for _, part in mailbox:GetChildren() do
			count += 1
			equal(part.CanCollide, false)
			equal(part.CanQuery, false) -- or it would catch the click on the mailbox
			local at = part.CFrame.Position
			top = math.max(top, at.Y)
			local isWide = math.abs(at.X) > 1.4 or math.abs(at.Z) > 1.4
			assert(not isWide, `{part.Name} of {house.topping} sticks out`)
		end
		assert(top > 5.5 and top < 7.4, `the topping of {house.topping} ends at {top}`)
		assert(count < 60, `the mailbox of {house.topping} has {count} parts`)
	end
end)

test("the houses, their fences and the garden do not stand in each other", function()
	local workspace = roblox.Instance.new("Folder")
	local load = FakeRoblox.newLoader({ Workspace = workspace })
	load("src/server/StudioService").start()
	local function edges(part: any): (any, any)
		local at = part.CFrame
		local half = at.RightVector * part.Size.X / 2
		local up, forward = at.UpVector * part.Size.Y / 2, at.LookVector * part.Size.Z / 2
		local reach = roblox.Vector3.new(
			math.abs(half.X) + math.abs(up.X) + math.abs(forward.X),
			0,
			math.abs(half.Z) + math.abs(up.Z) + math.abs(forward.Z)
		)
		return at.Position - reach, at.Position + reach
	end
	-- Seen from above, for parts turned any way: they are apart if some side separates them.
	local function overlap(a: any, b: any): boolean
		local function reach(part: any, way: any): number
			local at, size = part.CFrame, part.Size
			return math.abs(at.RightVector:Dot(way)) * size.X / 2
				+ math.abs(at.UpVector:Dot(way)) * size.Y / 2
				+ math.abs(at.LookVector:Dot(way)) * size.Z / 2
		end
		local between = b.CFrame.Position - a.CFrame.Position
		for _, part in { a, b } do
			for _, axis in { part.CFrame.RightVector, part.CFrame.UpVector, part.CFrame.LookVector } do
				local flat = roblox.Vector3.new(axis.X, 0, axis.Z)
				if flat.Magnitude > 0.1 then
					local way = flat.Unit
					if math.abs(between:Dot(way)) >= reach(a, way) + reach(b, way) then
						return false
					end
				end
			end
		end
		return true
	end
	local houses, beds = {}, {}
	for _, child in workspace:GetChildren() do
		if child.Name == "Garden" then
			for _, item in child:GetDescendants() do
				if item.Name == "FlowerBed" then
					table.insert(beds, item:FindFirstChild("stone"))
				end
			end
		else
			table.insert(houses, child)
		end
	end
	equal(#houses, 8)
	for _, house in houses do
		-- One mailbox each, also while nobody lives there, but nothing to press.
		local own = house:FindFirstChild("Mailbox")
		assert(own and own:FindFirstChild("Mailbox"), "an empty house has no mailbox")
		equal(own:FindFirstChild("Wall").CanCollide, true)
		equal(own:FindFirstChildWhichIsA("ProximityPrompt", true), nil)
		equal(own:FindFirstChildWhichIsA("ClickDetector", true), nil)
	end
	equal(#beds, 8 * (4 + 4)) -- in the garden, and between the houses
	-- The mailbox stands beside the path, clear of the flowers and the gate.
	local distance = load("src/server/GardenBuilder").HOUSE_DISTANCE
	local yard = roblox.Instance.new("Folder")
	local at = roblox.CFrame.new(0, 0, -distance)
	local studio = load("src/server/StudioBuilder").build(at, 1, "Ann", yard)
	local mailbox = studio.model:FindFirstChild("Mailbox"):FindFirstChild("ClickTarget")
	local low, high = edges(mailbox)
	assert(low.X > 5.5 or high.X < -5.5, "the mailbox is on the path")
	for _, bed in beds do
		assert(not overlap(mailbox, bed), "the mailbox is in a flower bed")
	end
	for _, part in studio.model:FindFirstChild("Fence"):GetChildren() do
		assert(not overlap(mailbox, part), "the mailbox is in the fence")
	end
	for index, bed in beds do
		local bottom = bed.CFrame.Y - bed.Size.Y / 2
		assert(bottom > -0.5 and bottom < 0.1, `a flower bed lies at {bottom}`)
		for other = index + 1, #beds do
			assert(not overlap(bed, beds[other]), "two flower beds touch")
		end
	end
	for index, house in houses do
		for _, picket in house:FindFirstChild("Fence"):GetChildren() do
			for _, bed in beds do
				assert(not overlap(picket, bed), "a flower bed is in a fence")
			end
		end
		for _, bed in beds do
			local roof = house:FindFirstChild("Shell"):FindFirstChild("TilesDark")
			assert(not overlap(roof, bed), "a flower bed is under a roof")
		end
		for other = index + 1, #houses do
			for _, name in { "Roof", "Eave" } do
				local a = house:FindFirstChild("Shell"):FindFirstChild(name)
				local b = houses[other]:FindFirstChild("Shell"):FindFirstChild(name)
				assert(not overlap(a, b), "two houses touch")
			end
		end
	end
end)

test("the camera stays on the player's side of the walls, and looks through the door", function()
	local workspace = roblox.Instance.new("Folder")
	local load =
		FakeRoblox.newLoader({ Workspace = workspace, Players = {}, RunService = {}, task = {} })
	-- The door faces +Z, 64 studs from the middle. All places here are for a floor 53.2 studs wide,
	-- and grow with the house.
	local origin = roblox.CFrame.new(0, 0, -64)
	local black = roblox.Color3.new()
	local colors = { roof = black, wall = black, door = black }
	load("src/server/HouseBuilder").build(workspace, origin, "Test", colors)
	local floors = { workspace:FindFirstChild("Room"):FindFirstChild("Floor") }
	local scale = floors[1].Size.X / 53.2
	local function real(at: any): any
		return origin.Position + (at - origin.Position) * scale
	end
	local function camera(fromZ: number, to: any, fromX: number?): any
		local from = roblox.Vector3.new(fromX or 0, 5, fromZ)
		local houseCamera = load("src/client/HouseCamera")
		return from + (to - from) * houseCamera.freeShare(floors, real(from), real(to))
	end
	local stopped = camera(-20, roblox.Vector3.new(0, 12, -60))
	assert(stopped.Z > -40.3 and stopped.Z < -39, `the camera stopped at {stopped.Z}`)
	local lantern = camera(-20, roblox.Vector3.new(9, 12, -41))
	assert(lantern.Z > -40.3, `the camera is at a lantern, at {lantern.Z}`)
	local above = camera(-20, roblox.Vector3.new(0, 25, -45))
	assert(above.Z > -39, `the camera is inside the big gable, at {above.Z}`)
	equal(camera(-20, roblox.Vector3.new(0, 12, 10)).Z, 10)
	-- With their back against the front wall, and looking at it from there.
	local beside = camera(-42, roblox.Vector3.new(15, 12, -60), 15)
	assert(beside.Z > -42.1, "the camera is in the shop")
	equal(camera(-42, roblox.Vector3.new(0, 6, -30)).Z, -30)
	-- Through the open door, both ways.
	equal(camera(-42, roblox.Vector3.new(0, 9, -55)).Z, -55)
	equal(camera(-48, roblox.Vector3.new(0, 7, -35)).Z, -35)
	-- Inside: under the ceiling, and behind the front, side and back walls.
	local ceiling = workspace:FindFirstChild("Shell"):FindFirstChild("Ceiling")
	local under = camera(-64, roblox.Vector3.new(0, 40, -55))
	local bottom = (ceiling.CFrame.Y - ceiling.Size.Y / 2) / scale
	assert(under.Y < bottom - 0.5, `the camera is at {under.Y}`)
	assert(camera(-64, roblox.Vector3.new(15, 12, -30), 15).Z < -44.6, "it left by the front")
	assert(camera(-64, roblox.Vector3.new(40, 8, -64)).X < 25, "it left by the side")
	assert(camera(-64, roblox.Vector3.new(0, 8, -100)).Z > -79.5, "it is in the awning")
	equal(camera(-64, roblox.Vector3.new(0, 10, -54)).Z, -54)
	local roomAt = load("src/client/HouseCamera").roomAt
	equal(roomAt(floors, real(roblox.Vector3.new(0, 10, -60))), floors[1])
	equal(roomAt(floors, real(roblox.Vector3.new(0, 10, -40))), nil)
end)

test("the house tour shows a whole house, above the trees and between the buttons", function()
	local workspace = roblox.Instance.new("Folder")
	local steps, stops = {}, 0
	local load = FakeRoblox.newLoader({
		Workspace = workspace,
		Players = {},
		ProximityPromptService = {},
		RunService = {
			BindToRenderStep = function(_, name, _, step)
				steps[name] = step
			end,
			UnbindFromRenderStep = function(_, name)
				steps[name] = nil
			end,
		},
	})
	load("src/server/StudioService").start()
	local closeUp = load("src/client/CloseUp")
	closeUp.show = function() end
	closeUp.stop = function()
		stops += 1
	end
	local tour = load("src/client/HouseTour")
	tour.stop() -- before it began
	tour.show(nil) -- not there yet
	equal(stops, 0)
	equal(next(steps), nil)
	local street = load("src/client/Street")
	local screen = 16 / 9
	-- Where a point is on the screen: -1 to 1, from left to right and from bottom to top.
	local function onScreen(view: any, point: any, aspect: number): (number, number)
		local seen = view:PointToObjectSpace(point)
		local reach = -seen.Z * math.tan(math.rad(25)) -- half of CloseUp's field of view
		return seen.X / reach / aspect, seen.Y / reach
	end
	for slot in Houses do
		local house = street.at(slot)
		tour.show(house)
		local floor = house:FindFirstChild("Room"):FindFirstChild("Floor")
		for _, aspect in { screen, 4 / 3, 0.6 } do
			for seconds = 0, 16, 2 do
				local view = tour.view(floor.CFrame, floor.Size.X, aspect, seconds)
				assert(view.Position.Y > 30, "the camera is in the trees")
				for _, name in { "Shell", "Fence" } do
					for _, part in house:FindFirstChild(name):GetChildren() do
						local x, y = onScreen(view, part.CFrame.Position, aspect)
						assert(math.abs(x) < 1, `{part.Name} is beside the screen, at {x}`)
						assert(y < 0.62, `{part.Name} is behind the title, at {y}`)
						assert(y > -0.52, `{part.Name} is behind the buttons, at {y}`)
					end
				end
			end
		end
	end
	assert(steps.HouseTour, "the camera does not move")
	tour.stop()
	equal(steps.HouseTour, nil)
	equal(stops, 1)
end)

test("petals sway down from a tree, land on the grass, and vanish", function()
	local fall = FakeRoblox.newLoader({ RunService = {}, Workspace = {} })("src/client/PetalFall")
	local petal = {
		from = roblox.Vector3.new(3, 9, 4),
		sway = 1,
		phase = 2,
		drift = roblox.Vector3.new(0.3, 0, 0.1),
	}
	local before = petal.from
	local landedAt
	for tick = 0, 200 do
		local place, faded = fall.at(petal, tick / 10)
		if not place then
			break
		end
		local at = place.Position
		assert(at.Y <= before.Y + 0.001 and at.Y > 0.2, `the petal is at height {at.Y}`)
		assert((at - before).Magnitude < 0.6, "the petal jumps")
		assert(landedAt or faded == 0, "the petal vanishes in the air")
		if at.Y < 0.23 then
			landedAt = landedAt or tick / 10
			assert(
				tick / 10 - landedAt < 0.1 or (at - before).Magnitude < 0.01,
				"it slides on the ground"
			)
		end
		before = at
	end
	assert(landedAt and landedAt > 4 and landedAt < 7, "it does not fall gently")
	equal(fall.at(petal, 20), nil)
end)

test("the shop grows backwards with the Studio, and nothing is in the way", function()
	local workspace = roblox.Instance.new("Folder")
	local load = FakeRoblox.newLoader({
		Workspace = workspace,
		Players = {},
		RunService = {},
		task = {},
	})
	local studios = load("src/server/StudioService")
	studios.start()
	local builder = load("src/server/StudioBuilder")
	local room = load("src/server/HouseBuilder").Room
	equal(
		Upgrades.sizes({}),
		`{math.round(room.halfWidth * 2)} × {math.round(room.halfDepth * 2)}`
	)
	local all = {}
	for slot = 1, 2 do
		local player: any = { UserId = slot, DisplayName = "Ann" }
		all[slot] = studios.choose(player, slot)
	end
	local studio = all[1]
	local back = studio.back
	local wall = studio.model:FindFirstChild("Room"):FindFirstChild("BackWall")
	local floor = studio.model:FindFirstChild("Room"):FindFirstChild("Floor")
	local atFirst = #back:GetChildren()
	equal(wall.CanCollide, true)
	local wallZ = -room.halfDepth
	-- The eight corners of a part, from the middle of the floor.
	local function corners(part: any, origin: any): { any }
		local list = {}
		local at = origin:ToObjectSpace(part.CFrame)
		for x = -1, 1, 2 do
			for y = -1, 1, 2 do
				for z = -1, 1, 2 do
					local half = part.Size / 2
					table.insert(list, at * roblox.Vector3.new(x * half.X, y * half.Y, z * half.Z))
				end
			end
		end
		return list
	end
	local before = 0
	for level = 2, #Upgrades.Studios do
		local depth = Upgrades.Studios[level].deeper
		assert(depth > before, "the studio does not grow")
		before = depth
		for _, one in all do
			builder.showSize(one, depth)
			builder.paintHouse(one, {})
		end
		equal(wall.CanCollide, false)
		equal(floor:GetAttribute("Deeper"), depth)
		local lowest = 0
		for _, part in back:GetDescendants() do
			if part:IsA("BasePart") then
				equal(part.CanQuery, false) -- never in the way of a click
				for _, corner in corners(part, studio.origin) do
					assert(corner.Z > wallZ - depth - 6, `{part.Name} sticks out at the back`)
					assert(math.abs(corner.X) < 37, `{part.Name} sticks out at the side`)
					lowest = math.min(lowest, corner.Z)
					local isUnderEave = corner.Z > -29 and corner.Z < wallZ - 1.8
					assert(not isUnderEave or corner.Y < 23, `{part.Name} is in the big roof`)
				end
			end
		end
		assert(lowest < wallZ - depth, "the room is not as deep as it should be")
		-- People can walk in on both sides of the shelves, and all the way to the back.
		for _, side in { -1, 1 } do
			for step = 0, depth + 6 do
				local spot = roblox.Vector3.new(side * 22.5, 2.5, wallZ + 6 - step)
				for _, part in studio.model:GetDescendants() do
					if part:IsA("BasePart") and part.CanCollide then
						local at = (studio.origin:ToObjectSpace(part.CFrame)):PointToObjectSpace(
							spot
						)
						local half = part.Size / 2 + roblox.Vector3.new(1, 1, 1)
						local isIn = math.abs(at.X) < half.X
							and math.abs(at.Y) < half.Y
							and math.abs(at.Z) < half.Z
						local isWay = step < depth + 4
						assert(not isIn or not isWay, `{part.Name} stands in the way at {step}`)
					end
				end
			end
		end
	end
	-- Two neighbours of the largest size, and the trees between them.
	local function near(part: any, other: any): boolean
		for _, corner in corners(part, other.origin) do
			if math.abs(corner.X) < 36 and corner.Z < wallZ and corner.Z > wallZ - before - 5 then
				return true
			end
		end
		return false
	end
	for _, part in all[1].back:GetDescendants() do
		if part:IsA("BasePart") then
			assert(not near(part, all[2]), "two grown shops touch")
		end
	end
	for _, item in workspace:FindFirstChild("Garden"):GetDescendants() do
		if item.Name == "TrunkWall" or item.Name == "stone" and item.Parent.Name == "FlowerBed" then
			assert(not near(item, studio), "a grown shop stands in the garden")
		end
	end
	-- The camera stays in the room behind, follows the player around the shelves, and stays out
	-- when the player is outside.
	local camera = load("src/client/HouseCamera")
	local function share(from: any, to: any): number
		return camera.freeShare({ floor }, studio.origin * from, studio.origin * to)
	end
	local V = roblox.Vector3.new
	equal(camera.roomAt({ floor }, studio.origin * V(0, 5, wallZ - 20)), floor)
	equal(share(V(0, 5, wallZ - 12), V(0, 9, wallZ - 24)), 1)
	assert(share(V(0, 5, wallZ - 30), V(0, 9, wallZ - 60)) < 0.5, "the camera is behind the house")
	assert(share(V(0, 5, wallZ - 12), V(0, 9, wallZ + 8)) < 0.8, "the camera is in the shelves")
	equal(share(V(23, 5, wallZ - 8), V(23, 9, wallZ + 8)), 1)
	equal(share(V(23, 5, wallZ + 2), V(23, 9, wallZ + 14)), 1)
	assert(share(V(60, 5, wallZ - 15), V(10, 8, wallZ - 15)) < 0.6, "it looks in through the wall")
	-- And back to the beginning.
	builder.showSize(studio, 0)
	equal(#back:GetChildren(), atFirst)
	equal(wall.CanCollide, true)
	equal(wall.Transparency, 0)
end)

test("only the owner sees the E buttons in a shop", function()
	local workspace = roblox.Instance.new("Folder")
	local load = FakeRoblox.newLoader({ Workspace = workspace, task = {} })
	local studio = load("src/server/StudioBuilder").build(roblox.CFrame.new(), 1, "Ann", workspace)
	studio.model:SetAttribute("Slot", 1)
	studio.model:SetAttribute("OwnerId", 7)
	local street = load("src/client/Street")
	street.showPrompts(8, nil, false)
	equal(studio.petPrompt.Enabled, false)
	equal(studio.computer.prompt.Enabled, false)
	street.showPrompts(7, nil, false)
	equal(studio.petPrompt.Enabled, true)
	equal(studio.computer.prompt.Enabled, true)
	equal(studio.scoop.prompt.Enabled, false)
	street.showPrompts(7, "Scoop", false)
	equal(studio.scoop.prompt.Enabled, true)
	equal(studio.petPrompt.Enabled, true)
	equal(studio.computer.prompt.Enabled, false)
	equal(studio.parcelPrompt.Enabled, false)
	street.showPrompts(7, "Gather", false)
	equal(studio.parcelPrompt.Enabled, false)
	street.showPrompts(7, "Gather", true)
	equal(studio.parcelPrompt.Enabled, true)
	equal(studio.mailbox.prompt.Enabled, false)
	street.showPrompts(7, "Post", false)
	equal(studio.mailbox.prompt.Enabled, true)
	equal(studio.parcelPrompt.Enabled, false)
	street.showPrompts(7, "Tape", false)
	equal(studio.parcelPrompt.Enabled, true)
	equal(studio.scoop.prompt.Enabled, false)
end)

-- In Roblox, server, client and shared code live in different places, so a path from one
-- folder into another works in these tests but not in the game.
test("no script reaches into another top folder by path", function()
	local function check(folder: string)
		for _, name in fs.readDir(folder) do
			local path = `{folder}/{name}`
			if fs.isDir(path) then
				check(path)
			else
				for target in string.gmatch(fs.readFile(path), 'require%("([^"]+)"%)') do
					local inShared = string.find(folder, "^src/shared") ~= nil
					local leaves = string.find(target, "^%.%./") and folder == "src/shared"
					assert(inShared and not leaves, `{path} requires {target}`)
				end
			end
		end
	end
	check("src")
end)

-- Rojo silently ignores some properties, so check the place it really builds.
test("the helper fetches treats, packs them, and never walks through anything", function()
	local load = FakeRoblox.newLoader({ Workspace = roblox.Instance.new("Folder") })
	local parent = roblox.Instance.new("Folder")
	local builder = load("src/server/StudioBuilder")
	local origin = roblox.CFrame.new(9, 0, 4) * roblox.CFrame.Angles(0, 1, 0)
	local studio = builder.build(origin, 1, "Test", parent)
	builder.showHelper(studio, { Ginger = true })
	local path = load("src/shared/HelperPath")
	local place = studio.helperPlace
	local girl = place:FindFirstChild("Helper")
	local start = path.at(path.ROUND - 1)
	equal(start.task, "Pack")
	assert(
		((origin * start.place).Position - girl.WorldPivot.Position).Magnitude < 0.01,
		"not home"
	)
	assert((origin * start.place).LookVector:Dot(girl.WorldPivot.LookVector) > 0.999, "turned away")
	-- She looks at her table.
	local desk = place:FindFirstChild("Blocker").CFrame.Position
	local look = (origin * start.place):PointToObjectSpace(desk)
	assert(look.Z > 1.5 and math.abs(look.X) < 0.1, `her table is at {look}`)

	local taken = 0
	local before = path.at(0)
	local solid = {}
	for _, part in studio.model:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and part.Name ~= "Floor" then
			table.insert(solid, part)
		end
	end
	for tick = 0, path.ROUND * 20 - 1 do
		local now = path.at(tick / 20)
		local at = (origin * now.place).Position
		assert((now.place.Position - before.place.Position).Magnitude < 0.6, "she jumps")
		if now.carried > before.carried then
			taken += 1
			equal(now.carried, taken)
		end
		before = now
		for _, part in solid do
			local spot = part.CFrame:PointToObjectSpace(at + roblox.Vector3.new(0, 1, 0))
			local half = part.Size / 2 + roblox.Vector3.new(0.6, 0.6, 0.6)
			local isIn = math.abs(spot.X) < half.X
				and math.abs(spot.Y) < half.Y
				and math.abs(spot.Z) < half.Z
			assert(not isIn, `she walks through {part.Name} at {tick / 20} seconds`)
		end
	end
	equal(taken, 3)
	equal(before.carried, 0) -- all in the parcel

	-- Everything she carries is numbered, so that clients can show it piece by piece.
	local numbers = 0
	for _, item in girl:FindFirstChild("Load"):GetChildren() do
		numbers += item:GetAttribute("Number") or 0
	end
	equal(numbers, 1 + 2 + 3)

	-- Her arms stay at the shoulders.
	local models = load("src/shared/HelperModels")
	local feet = roblox.CFrame.new(5, 0, -3) * roblox.CFrame.Angles(0, 1, 0)
	for tick = 0, path.ROUND * 10 do
		for name, at in models.arms(feet, path.at(tick / 10), tick / 10) do
			local side = if name == "GirlArmLeft" then -1 else 1
			local shoulder = roblox.Vector3.new(0.66 * side, 3.12, 0)
			local gap = (at:PointToWorldSpace(shoulder) - feet:PointToWorldSpace(shoulder)).Magnitude
			assert(gap < 0.001, "an arm comes off")
		end
	end
end)

test("the main script only calls what its windows offer", function()
	local main = fs.readFile("src/client/init.client.luau")
	local checked = 0
	for name, method in string.gmatch(main, "%f[%w](%l%w+View)%.(%a+)") do
		local file = string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2)
		local source = fs.readFile(`src/client/{file}.luau`)
		-- The type at the top of the file, which lists what the window can do.
		local offers = string.match(source, `export type {file} = (%b\{\})`) or ""
		assert(string.find(offers, `%f[%w]{method}: `), `{file} has no {method}`)
		checked += 1
	end
	assert(checked > 40, "the calls were not found")
end)

test("the built place has its ground just under the shop floors", function()
	local result = process.exec("rojo", { "build", "-o", "verify.rbxlx" })
	assert(result.ok, result.stderr)
	local place = roblox.deserializePlace(fs.readFile("verify.rbxlx"))
	fs.removeFile("verify.rbxlx")
	local ground = place:GetService("Workspace"):FindFirstChild("Ground") :: any
	local top = ground.CFrame.Y + ground.Size.Y / 2
	assert(top < 0 and top > -1, `the ground's top is at {top}`)
	local parent = roblox.Instance.new("Folder")
	FakeRoblox.newLoader({})("src/server/GardenBuilder").build(parent)
	local lawn = (parent :: any):FindFirstChild("Lawn", true).Color
	for _, channel in { "R", "G", "B" } do
		local gap = math.abs(ground.Color[channel] - lawn[channel])
		assert(gap < 0.01, "the lawn and the ground around it have different colours")
	end
	equal(ground.Material, (parent :: any):FindFirstChild("Lawn", true).Material)
end)

print(`\n{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
