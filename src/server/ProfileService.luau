--!strict
-- Loads, changes and saves profiles. The save itself is the only authority: every change is
-- one atomic UpdateAsync, and memory just keeps a copy to show and read. So nothing is lost
-- if the server crashes, and two servers can never overwrite each other, without session locks.
-- Play tests in Studio use temporary profiles and never touch real saves.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Daily = require(Shared.Daily)
local GameConfig = require(Shared.Config.GameConfig)
local Helpers = require(Shared.Config.Helpers)
local Net = require(Shared.Net)
local Pets = require(Shared.Config.Pets)
local Stock = require(Shared.Stock)
local Styles = require(Shared.Config.Styles)
local Sweets = require(Shared.Config.Sweets)
local Types = require(Shared.Types)
local Unlocks = require(Shared.Unlocks)
local Upgrades = require(Shared.Config.Upgrades)

local Profile = require(script.Parent.Profile)

type Result = "Applied" | "Refused" | "Failed"

local STORE_NAME = "Profiles"
local ATTEMPTS = 5 -- waits 1, 2, 4, then 8 seconds between tries
local SHUTDOWN_WAIT = 25 -- Roblox stops the server after 30
local TEMPORARY = RunService:IsStudio()

local ProfileService = {}

local profiles: { [number]: Profile.Profile } = {} -- by UserId, for players in this server
local buying: { [number]: boolean } = {}
local pendingSaves = 0
-- Players whose time away has been paid. Until then, waiting time counts as away.
local isSettled: { [number]: boolean } = {}
local paying: { [number]: boolean } = {}

local function send(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	local profile = profiles[userId]
	if player and profile then
		local view: Types.ProfileView = {
			coins = profile.coins,
			shipped = profile.shipped,
			levels = profile.levels,
			sweets = profile.sweets,
			styles = profile.styles,
			equipped = profile.equipped,
			helpers = profile.helpers,
			petLook = profile.petLook,
			petName = profile.petName,
			petRecent = profile.petRecent,
			petRolls = profile.petRolls,
			petFreeAt = profile.petFreeAt,
			petOrders = profile.petOrders,
			petFinds = profile.petFinds,
			lastClaim = profile.lastClaim,
			lastBonusDay = profile.lastBonusDay,
			tutorialDone = profile.tutorialDone,
			hints = profile.hints,
			soundOff = profile.soundOff,
		}
		Net.getRemote("ProfileUpdate"):FireClient(player, view)
	end
end

local function remember(userId: number, profile: Profile.Profile)
	local known = profiles[userId]
	if Players:GetPlayerByUserId(userId) and (not known or profile.revision >= known.revision) then
		profiles[userId] = profile
		send(userId)
	end
end

-- Runs request until it works. Yields.
local function withRetries(what: string, userId: number, request: () -> ()): boolean
	for attempt = 1, ATTEMPTS do
		local ok, problem = pcall(request)
		if ok then
			return true
		end
		warn(`[SweetParcel] {what} failed for {userId} (try {attempt}): {problem}`)
		if attempt < ATTEMPTS then
			task.wait(2 ^ (attempt - 1))
		end
	end
	return false
end

-- Applies one change to a player's save. Yields. The player may already have left.
-- change can run more than once, so it must only touch the profile it is given.
local function transact(userId: number, change: (Profile.Profile) -> boolean): Result
	if TEMPORARY then
		local profile = Profile.read(profiles[userId])
		if not change(profile) then
			return "Refused"
		end
		profile.revision += 1
		remember(userId, profile)
		return "Applied"
	end

	local latest: Profile.Profile? = nil
	local applied = false
	pendingSaves += 1
	local saved = withRetries("saving", userId, function()
		local store = DataStoreService:GetDataStore(STORE_NAME)
		store:UpdateAsync(tostring(userId), function(raw: any)
			local profile = Profile.read(raw)
			applied = change(profile)
			latest = profile
			if not applied then
				return nil -- leaves the save as it is
			end
			profile.revision += 1
			return profile, { userId } -- lets Roblox find the data for erasure requests
		end)
	end)
	pendingSaves -= 1

	if not saved then
		return "Failed"
	end
	if latest then
		remember(userId, latest)
	end
	return if applied then "Applied" else "Refused"
end

function ProfileService.start()
	game:BindToClose(function()
		local deadline = os.clock() + SHUTDOWN_WAIT
		while pendingSaves > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

-- Yields. False if the save could not be read or the player left.
function ProfileService.load(player: Player): boolean
	local userId = player.UserId
	if TEMPORARY then
		local profile = Profile.read(nil)
		profile.coins = GameConfig.StudioTestCoins
		remember(userId, profile)
	else
		withRetries("loading", userId, function()
			local raw = DataStoreService:GetDataStore(STORE_NAME):GetAsync(tostring(userId))
			remember(userId, Profile.read(raw))
		end)
	end
	return profiles[userId] ~= nil
end

function ProfileService.removePlayer(player: Player)
	profiles[player.UserId] = nil
	buying[player.UserId] = nil
	isSettled[player.UserId] = nil
	paying[player.UserId] = nil
end

-- nil until the save has loaded. Read only.
function ProfileService.get(player: Player): Profile.Profile?
	return profiles[player.UserId]
end

-- Yields. False if the coins could not be saved.
function ProfileService.rewardOrder(player: Player, orderId: string, coins: number): boolean
	return transact(player.UserId, function(profile)
		return Profile.addReward(profile, orderId, coins)
	end) ~= "Failed"
end

-- Pays the player's helpers if a full minute has passed. Yields. Returns the coins and
-- whether they were earned while the player was away.
function ProfileService.payHelpers(player: Player, now: number): (number, boolean)
	local userId = player.UserId
	local profile = profiles[userId]
	local isAway = not isSettled[userId]
	if not profile or paying[userId] then
		return 0, isAway
	end
	local function earned(
		owned: { [string]: boolean },
		paidAt: number,
		levels: { [string]: number }
	): (number, number)
		return Helpers.earned(owned, paidAt, now, isAway, Upgrades.pay(levels))
	end
	-- Look before saving: most of the time there is nothing to pay yet.
	if earned(profile.helpers, profile.helpersPaidAt, profile.levels) == 0 then
		isSettled[userId] = true
		return 0, isAway
	end
	paying[userId] = true
	local coins = 0
	local result = transact(userId, function(current)
		coins = Profile.payHelpers(current, earned)
		return coins > 0
	end)
	paying[userId] = nil
	if result == "Failed" then
		return 0, isAway -- still unpaid, so the next try covers this time too
	end
	if profiles[userId] then
		isSettled[userId] = true
	end
	return coins, isAway
end

local function purchaseFor(
	profile: Profile.Profile,
	request: Types.BuyRequest,
	now: number
): ((Profile.Profile) -> boolean)?
	local key = request.key
	if request.kind == "Upgrade" then
		local upgrade = Upgrades.find(key)
		local price = upgrade and Upgrades.nextPrice(upgrade.key, profile.levels)
		if not upgrade or not price or price > request.price then
			return nil
		end
		if Upgrades.mustExpand(upgrade.key, profile.levels) then
			return nil
		end
		local level = profile.levels[key] or 0
		if upgrade.key ~= "Studio" then
			return function(current)
				return Profile.buyLevel(current, key, level, price)
			end
		end
		local gift = Upgrades.Studios[level + 2].gift
		local style = Styles.find(gift or "")
		return function(current)
			return Profile.expand(current, level, price, gift, if style then style.price else 0)
		end
	end
	if request.kind == "Sweet" then
		local sweet = Sweets.find(key)
		if not sweet or Sweets.isUnlocked(sweet, profile.sweets) then
			return nil
		end
		local price = Stock.price("Sweet", key, sweet.price, now)
		return if price <= request.price
			then function(current)
				return Profile.unlockSweet(current, key, price)
			end
			else nil
	end
	if request.kind == "Helper" then
		local helper = Helpers.find(key)
		if not helper or profile.helpers[key] or helper.price > request.price then
			return nil
		end
		if
			Unlocks.ordersLeft("Helpers", profile) > 0
			or Upgrades.mustExpandToHire(Helpers.hired(profile.helpers), profile.levels)
		then
			return nil
		end
		return function(current)
			return Profile.hire(current, key, helper.price, now)
		end
	end
	local style = Styles.find(key)
	if not style or Styles.isOwned(style, profile.styles) then
		return nil
	end
	local price = Stock.price("Style", key, style.price, now)
	return if price <= request.price
		then function(current)
			return Profile.unlockStyle(current, key, price)
				and Profile.equip(current, style.kind, key)
		end
		else nil
end

-- One shop change at a time per player. Yields. True if it was made.
local function change(
	player: Player,
	prepare: (Profile.Profile) -> ((Profile.Profile) -> boolean)?
): boolean
	local userId = player.UserId
	local profile = profiles[userId]
	if not profile or buying[userId] then
		return false
	end
	local apply = prepare(profile)
	if not apply then
		send(userId) -- so the shop button wakes up again
		return false
	end
	buying[userId] = true
	local result = transact(userId, apply)
	buying[userId] = nil
	send(userId) -- even if refused, so the shop button wakes up again
	return result == "Applied"
end

-- Prices and levels come from here, never from the client. Yields. True if bought.
function ProfileService.buy(player: Player, request: Types.BuyRequest, now: number): boolean
	return change(player, function(profile)
		return purchaseFor(profile, request, now)
	end)
end

-- Yields. Returns the bonus day and its coins, or nil if there was nothing to claim.
function ProfileService.claimDaily(player: Player, now: number): (number?, number?)
	local today = Daily.today(now)
	local day: number? = nil
	local claimed = change(player, function(profile)
		local ready = Daily.ready(profile.lastClaim, profile.lastBonusDay, today)
		day = ready
		return if ready
			then function(current)
				return Profile.claimDaily(current, today, ready, GameConfig.DailyCoins[ready])
			end
			else nil
	end)
	if claimed and day then
		return day, GameConfig.DailyCoins[day]
	end
	return nil, nil
end

-- Yields. True if the player had a free roll and it was used.
function ProfileService.freeRoll(player: Player, roll: Profile.PetRoll, now: number): boolean
	return change(player, function(profile)
		local lastFreeAt = profile.petFreeAt
		return if Pets.freeRollIn(lastFreeAt, now) == 0
			then function(current)
				return Profile.freeRoll(current, roll, lastFreeAt, now)
			end
			else nil
	end)
end

-- Yields. True once the roll is safely saved, also if it already was. Never refused because
-- something else is being saved: the player has paid.
function ProfileService.paidRoll(player: Player, roll: Profile.PetRoll, purchaseId: string): boolean
	return transact(player.UserId, function(profile)
		return Profile.paidRoll(profile, roll, purchaseId)
	end) ~= "Failed"
end

-- Yields. True if the pet changed its look.
function ProfileService.choosePet(player: Player, look: string): boolean
	return change(player, function()
		return function(current)
			return Profile.choosePet(current, look)
		end
	end)
end

-- Yields. True if the setting changed.
function ProfileService.changeSetting(player: Player, request: Types.SettingRequest): boolean
	return change(player, function()
		return function(current)
			return Profile.changeSetting(current, request.key, request.isOn)
		end
	end)
end

-- Yields. True if the look changed.
function ProfileService.equip(player: Player, key: string): boolean
	return change(player, function(profile)
		local style = Styles.find(key)
		if not style or not Styles.isOwned(style, profile.styles) then
			return nil
		end
		return function(current)
			return Profile.equip(current, style.kind, key)
		end
	end)
end

return ProfileService
