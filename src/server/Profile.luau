--!strict
-- What a player's save holds and how it may change. No Roblox APIs, so tests can run it.
-- Changes return false, leaving the profile alone, when they are not allowed.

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
	pets: { [string]: boolean },
	activePet: string, -- "" for none
	petRolls: number,
	lastClaim: number, -- calendar day of the last daily bonus, 0 for never
	lastBonusDay: number, -- which of the 7 it was
	recentOrders: { string }, -- already paid, so a retried save cannot pay twice
}

local REMEMBERED_ORDERS = 20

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

-- Makes a safe copy of whatever the save contained, filling in anything missing.
function Profile.read(raw: any): Profile
	local data = if type(raw) == "table" then raw else {}
	local levels, equipped, recentOrders = {}, {}, {}
	for key, level in if type(data.levels) == "table" then data.levels else {} do
		levels[key] = count(level)
	end
	for kind, key in if type(data.equipped) == "table" then data.equipped else {} do
		equipped[kind] = if type(key) == "string" then key else nil
	end
	for _, id in if type(data.recentOrders) == "table" then data.recentOrders else {} do
		table.insert(recentOrders, id)
	end
	return {
		revision = count(data.revision),
		coins = count(data.coins),
		shipped = count(data.shipped),
		levels = levels,
		sweets = ownedSet(data.sweets),
		styles = ownedSet(data.styles),
		equipped = equipped,
		helpers = ownedSet(data.helpers),
		helpersPaidAt = count(data.helpersPaidAt),
		pets = ownedSet(data.pets),
		activePet = if type(data.activePet) == "string" then data.activePet else "",
		petRolls = count(data.petRolls),
		lastClaim = count(data.lastClaim),
		lastBonusDay = count(data.lastBonusDay),
		recentOrders = recentOrders,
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
export type EarnedRule = (owned: { [string]: boolean }, paidAt: number) -> (number, number)

-- Pays what helpers earned since last time. Safe to retry: paid time is never paid again.
-- Returns the coins, 0 if nothing was due.
function Profile.payHelpers(profile: Profile, earned: EarnedRule): number
	if next(profile.helpers) == nil then
		return 0
	end
	local coins, paidAt = earned(profile.helpers, profile.helpersPaidAt)
	profile.helpersPaidAt = paidAt
	profile.coins += coins
	return coins
end

-- fromRolls stops a retried save from paying for two rolls. The new pet comes out at once.
function Profile.rollPet(profile: Profile, key: string, fromRolls: number, price: number): boolean
	if profile.petRolls ~= fromRolls or profile.coins < price then
		return false
	end
	profile.coins -= price
	profile.petRolls += 1
	profile.pets[key] = true
	profile.activePet = key
	return true
end

function Profile.choosePet(profile: Profile, key: string): boolean
	if not profile.pets[key] or profile.activePet == key then
		return false
	end
	profile.activePet = key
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

-- The caller checks that the player owns it.
function Profile.equip(profile: Profile, kind: string, key: string): boolean
	if profile.equipped[kind] == key then
		return false
	end
	profile.equipped[kind] = key
	return true
end

return Profile
