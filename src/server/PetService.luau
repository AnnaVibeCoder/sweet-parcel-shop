--!strict
-- The player's pet: opening its screen with E, rolling a look, and choosing which look to keep.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Pets = require(Shared.Config.Pets)
local Types = require(Shared.Types)
local Unlocks = require(Shared.Unlocks)

local Profile = require(script.Parent.Profile)
local ProfileService = require(script.Parent.ProfileService)
local PurchaseService = require(script.Parent.PurchaseService)
local RateLimiter = require(script.Parent.RateLimiter)
local StudioBuilder = require(script.Parent.StudioBuilder)

local PetService = {}

local studios: { [Player]: StudioBuilder.Studio } = {}
local limiter = RateLimiter.new(3, 2)
local random = Random.new()

local function notify(player: Player, kind: Types.NoticeKind, text: string)
	local notice: Types.Notice = { kind = kind, text = text }
	Net.getRemote("Notice"):FireClient(player, notice)
end

-- Every request goes through here: rate limited, and only for players with a shop. The screen
-- also opens from the shop menu and from the walking pet, so it does not matter where they are.
local function canUsePet(player: Player): boolean
	return studios[player] ~= nil and limiter.allow(player, os.clock())
end

-- Orders the player still has to ship before pets open.
local function ordersLeft(player: Player): number
	local profile = ProfileService.get(player)
	return if profile then Unlocks.ordersLeft("Pets", profile) else 0
end

-- Redraws the pet. Does nothing once the player has left.
function PetService.refresh(player: Player)
	local studio, profile = studios[player], ProfileService.get(player)
	if studio and profile then
		StudioBuilder.showPet(studio, profile.petLook, profile.petName, profile.petOrders)
		local hasPet = profile.petLook ~= ""
		local left = Unlocks.ordersLeft("Pets", profile)
		studio.petPrompt.ActionText = if hasPet
			then "See your pet"
			elseif left > 0 then `Opens after {Unlocks.more(left)}`
			else "Free pet roll!"
		studio.petPrompt.ObjectText = if hasPet then profile.petName else "Pet tower"
	end
end

local function newRoll(): Profile.PetRoll
	local look = Pets.roll(function(low: number, high: number): number
		return random:NextInteger(low, high)
	end)
	local pet = Pets.read(look) :: Pets.Look
	return {
		look = look,
		name = Pets.Names[random:NextInteger(1, #Pets.Names)],
		finds = { pet.Coat.key, pet.Eyes.key },
		keep = GameConfig.PetRecent,
	}
end

-- Uses the free roll if it is ready, and otherwise offers to buy one. Yields.
function PetService.requestRoll(player: Player, now: number)
	local profile = ProfileService.get(player)
	if not profile or not canUsePet(player) or ordersLeft(player) > 0 then
		return
	end
	if Pets.freeRollIn(profile.petFreeAt, now) == 0 then
		if ProfileService.freeRoll(player, newRoll(), now) then
			task.wait(GameConfig.PetRollSeconds) -- so a first pet does not appear too early
			PetService.refresh(player)
		end
	elseif PurchaseService.canBuyRolls(player) then
		PurchaseService.promptRoll(player)
	end
end

-- See PurchaseService.start. Yields.
function PetService.givePaidRoll(player: Player, purchaseId: string): boolean
	return ProfileService.paidRoll(player, newRoll(), purchaseId)
end

-- Yields.
function PetService.requestChoose(player: Player, look: string)
	if canUsePet(player) and ProfileService.choosePet(player, look) then
		PetService.refresh(player)
		notify(player, "Info", "What a lovely new look!")
	end
end

-- Call after the player's save has loaded.
function PetService.addPlayer(player: Player, studio: StudioBuilder.Studio)
	studios[player] = studio
	-- Ends when the shop is destroyed.
	studio.petPrompt.Triggered:Connect(function(visitor: Player)
		if visitor ~= player then
			if limiter.allow(visitor, os.clock()) then
				notify(visitor, "Info", `This is {player.DisplayName}'s pet bed!`)
			end
		elseif canUsePet(player) then
			local left = ordersLeft(player)
			if left > 0 then
				notify(player, "Info", `Pets move in after {Unlocks.more(left)}!`)
				return
			end
			Net.getRemote("PetOpen"):FireClient(player)
		end
	end)
	PetService.refresh(player)
end

function PetService.removePlayer(player: Player)
	studios[player] = nil
	limiter.clear(player)
end

return PetService
