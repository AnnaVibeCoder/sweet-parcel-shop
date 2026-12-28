--!strict
-- What a player's save holds and how it may change. No Roblox APIs, so tests can run it.
-- Changes return false, leaving the profile alone, when they are not allowed.

-- "" until the player has been asked. The same as in Types.
export type HintChoice = "" | "On" | "Off"

export type Profile = {
	revision: number,
	coins: number,
	shipped: number,
	levels: { [string]: number },
	sweets: { [string]: boolean },
	styles: { [string]: boolean },
	equipped: { [string]: string }, -- style kind to style key
	helpers: { [string]: boolean },
	helpersPaidAt: number, -- server time up to which helpers have been paid
	petLook: string, -- "" for none
	petName: string,
	petRecent: { string },
	petRolls: number,
	petFreeAt: number, -- server time of the last free roll, 0 for never
	petOrders: number,
	petFinds: { [string]: boolean },
	lastClaim: number, -- calendar day of the last daily bonus, 0 for never
	lastBonusDay: number, -- which of the 7 it was
	tutorialDone: boolean, -- finished or skipped
	hints: HintChoice,
	soundOff: boolean,
	recentPurchases: { string }, -- Robux purchases already given, so none is given twice
	recentOrders: { string }, -- already paid, so a retried save cannot pay twice
}

local REMEMBERED_ORDERS = 20
local REMEMBERED_PURCHASES = 50
-- Upgrades that no longer exist, and what each level cost. Players get those coins back.
local OLD_UPGRADES: { [string]: { number } } = {
	Scoop = { 200, 700, 2000 },
	Swaps = { 120, 500, 1500 },
	Paper = { 150, 350, 800, 1600, 3000 },
	Luck = { 100, 300, 700, 1500 },
}

local Profile = {}

local function count(value: any): number
	return if type(value) == "number"
			and value >= 0
			and value < math.huge
		then math.floor(value)
		else 0
end

local function ownedSet(raw: any): { [string]: boolean }
	local set = {}
	for key, owned in if type(raw) == "table" then raw else {} do
		set[key] = owned == true or nil
	end
	return set
end

local function textList(raw: any): { string }
	local list = {}
	for _, text in if type(raw) == "table" then raw else {} do
		if type(text) == "string" then
			table.insert(list, text)
		end
	end
	return list
end

-- Takes the old upgrades out, and returns what they had cost. Until the save is written again it
-- still holds them, so reading it twice gives the same coins, not twice as many.
local function takeOldUpgrades(levels: { [string]: number }): number
	local coins = 0
	for key, prices in OLD_UPGRADES do
		for index = 1, math.min(#prices, levels[key] or 0) do
			coins += prices[index]
		end
		levels[key] = nil
	end
	return coins
end

-- Makes a safe copy of whatever the save contained, filling in anything missing.
function Profile.read(raw: any): Profile
	local data = if type(raw) == "table" then raw else {}
	local levels, equipped = {}, {}
	for key, level in if type(data.levels) == "table" then data.levels else {} do
		levels[key] = count(level)
	end
	for kind, key in if type(data.equipped) == "table" then data.equipped else {} do
		equipped[kind] = if type(key) == "string" then key else nil
	end
	local refund = takeOldUpgrades(levels)
	return {
		revision = count(data.revision),
		coins = count(data.coins) + refund,
		shipped = count(data.shipped),
		levels = levels,
		sweets = ownedSet(data.sweets),
		styles = ownedSet(data.styles),
		equipped = equipped,
		helpers = ownedSet(data.helpers),
		helpersPaidAt = count(data.helpersPaidAt),
		petLook = if type(data.petLook) == "string" then data.petLook else "",
		petName = if type(data.petName) == "string" then data.petName else "",
		petRecent = textList(data.petRecent),
		petRolls = count(data.petRolls),
		petFreeAt = count(data.petFreeAt),
		petOrders = count(data.petOrders),
		petFinds = ownedSet(data.petFinds),
		lastClaim = count(data.lastClaim),
		lastBonusDay = count(data.lastBonusDay),
		-- Saves from before the tutorial: whoever has shipped something knows how to play.
		tutorialDone = data.tutorialDone == true or count(data.shipped) > 0,
		hints = if data.hints == "On" or data.hints == "Off" then data.hints else "",
		soundOff = data.soundOff == true,
		recentPurchases = textList(data.recentPurchases),
		recentOrders = textList(data.recentOrders),
	}
end

function Profile.addReward(profile: Profile, orderId: string, coins: number): boolean
	if table.find(profile.recentOrders, orderId) then
		return false
	end
	table.insert(profile.recentOrders, orderId)
	if #profile.recentOrders > REMEMBERED_ORDERS then
		table.remove(profile.recentOrders, 1)
	end
	profile.coins += coins
	profile.shipped += 1
	profile.tutorialDone = true -- it lasts until the first parcel
	if profile.petLook ~= "" then
		profile.petOrders += 1
	end
	return true
end

-- fromLevel stops a retried save from buying two levels.
function Profile.buyLevel(profile: Profile, key: string, fromLevel: number, price: number): boolean
	if (profile.levels[key] or 0) ~= fromLevel or profile.coins < price then
		return false
	end
	profile.coins -= price
	profile.levels[key] = fromLevel + 1
	return true
end

-- Buys a level of the Studio, with the gift that comes with it: a style, or what it costs for a
-- player who already has it.
function Profile.expand(
	profile: Profile,
	fromLevel: number,
	price: number,
	gift: string?,
	giftPrice: number
): boolean
	if not Profile.buyLevel(profile, "Studio", fromLevel, price) then
		return false
	end
	if gift and not profile.styles[gift] then
		profile.styles[gift] = true
	else
		profile.coins += giftPrice
	end
	return true
end

local function unlock(
	profile: Profile,
	owned: { [string]: boolean },
	key: string,
	price: number
): boolean
	if owned[key] or profile.coins < price then
		return false
	end
	profile.coins -= price
	owned[key] = true
	return true
end

function Profile.unlockSweet(profile: Profile, key: string, price: number): boolean
	return unlock(profile, profile.sweets, key, price)
end

function Profile.unlockStyle(profile: Profile, key: string, price: number): boolean
	return unlock(profile, profile.styles, key, price)
end

-- The clock starts with the first helper, so nobody is paid for time before that.
function Profile.hire(profile: Profile, key: string, price: number, now: number): boolean
	local isFirst = next(profile.helpers) == nil
	if not unlock(profile, profile.helpers, key, price) then
		return false
	end
	if isFirst then
		profile.helpersPaidAt = math.floor(now)
	end
	return true
end

-- Works out coins and the new paidAt from who is hired and the old paidAt; see Helpers.earned.
export type EarnedRule = (
	owned: { [string]: boolean },
	paidAt: number,
	levels: { [string]: number }
) -> (number, number)

-- Pays what helpers earned since last time. Safe to retry: paid time is never paid again.
-- Returns the coins, 0 if nothing was due.
function Profile.payHelpers(profile: Profile, earned: EarnedRule): number
	if next(profile.helpers) == nil then
		return 0
	end
	local coins, paidAt = earned(profile.helpers, profile.helpersPaidAt, profile.levels)
	profile.helpersPaidAt = paidAt
	profile.coins += coins
	return coins
end

local function rememberLook(profile: Profile, look: string, limit: number)
	table.insert(profile.petRecent, 1, look)
	while #profile.petRecent > limit do
		table.remove(profile.petRecent)
	end
end

export type PetRoll = {
	look: string,
	name: string, -- only used for the first pet
	finds: { string }, -- keys of the traits to remember in the collection
	keep: number, -- how many looks to remember
}

-- The first pet moves in at once; later looks wait until the player chooses them.
local function addRoll(profile: Profile, roll: PetRoll)
	profile.petRolls += 1
	for _, key in roll.finds do
		profile.petFinds[key] = true
	end
	if profile.petLook == "" then
		profile.petLook = roll.look
		profile.petName = roll.name
	else
		rememberLook(profile, roll.look, roll.keep)
	end
end

-- lastFreeAt is what the player had when it was allowed, so a retried save cannot roll twice.
function Profile.freeRoll(profile: Profile, roll: PetRoll, lastFreeAt: number, now: number): boolean
	if profile.petFreeAt ~= lastFreeAt then
		return false
	end
	profile.petFreeAt = math.floor(now)
	addRoll(profile, roll)
	return true
end

-- False only if this purchase was already given.
function Profile.paidRoll(profile: Profile, roll: PetRoll, purchaseId: string): boolean
	if table.find(profile.recentPurchases, purchaseId) then
		return false
	end
	table.insert(profile.recentPurchases, purchaseId)
	if #profile.recentPurchases > REMEMBERED_PURCHASES then
		table.remove(profile.recentPurchases, 1)
	end
	addRoll(profile, roll)
	return true
end

-- Swaps the pet's look with one rolled lately.
function Profile.choosePet(profile: Profile, look: string): boolean
	local index = table.find(profile.petRecent, look)
	if not index then
		return false
	end
	table.remove(profile.petRecent, index)
	rememberLook(profile, profile.petLook, #profile.petRecent + 1)
	profile.petLook = look
	return true
end

-- Refused if this save already claimed on that calendar day.
function Profile.claimDaily(
	profile: Profile,
	today: number,
	bonusDay: number,
	coins: number
): boolean
	if profile.lastClaim >= today then
		return false
	end
	profile.lastClaim = today
	profile.lastBonusDay = bonusDay
	profile.coins += coins
	return true
end

-- key is a Types.SettingKey. The tutorial can be skipped, but not started again.
function Profile.changeSetting(profile: Profile, key: string, isOn: boolean): boolean
	if key == "Tutorial" then
		if isOn or profile.tutorialDone then
			return false
		end
		profile.tutorialDone = true
	elseif key == "Hints" then
		local choice: HintChoice = if isOn then "On" else "Off"
		if profile.hints == choice then
			return false
		end
		profile.hints = choice
	elseif key == "Sound" then
		if profile.soundOff == not isOn then
			return false
		end
		profile.soundOff = not isOn
	else
		return false
	end
	return true
end

-- The caller checks that the player owns it.
function Profile.equip(profile: Profile, kind: string, key: string): boolean
	if profile.equipped[kind] == key then
		return false
	end
	profile.equipped[kind] = key
	return true
end

return Profile
