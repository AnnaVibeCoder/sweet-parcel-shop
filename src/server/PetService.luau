--!strict
-- The pet bed: opening it with E, rolling the die, and choosing which pet is out.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Pets = require(Shared.Config.Pets)
local Types = require(Shared.Types)

local ProfileService = require(script.Parent.ProfileService)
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

-- Every request goes through here: rate limited, and only next to the player's own bed.
local function canUseBed(player: Player): boolean
	local studio, character = studios[player], player.Character
	if not studio or not character or not limiter.allow(player, os.clock()) then
		return false
	end
	local offset = character:GetPivot().Position - studio.petHome.Position
	if offset.Magnitude > GameConfig.PetBedDistance then
		notify(player, "Info", "Go back to the pet bed first!")
		return false
	end
	return true
end

-- Does nothing once the player has left.
local function refresh(player: Player)
	local studio, profile = studios[player], ProfileService.get(player)
	if studio and profile then
		StudioBuilder.showPet(studio, Pets.find(profile.activePet), player.UserId)
		studio.petPrompt.ActionText = if profile.petRolls == 0 then "Free pet roll!" else "Pets"
	end
end

-- shownPrice is what the player's button said. Yields.
function PetService.requestRoll(player: Player, shownPrice: number)
	if not canUseBed(player) then
		return
	end
	local pet = Pets.roll(function(low: number, high: number): number
		return random:NextInteger(low, high)
	end)
	local rolled, isNew = ProfileService.rollPet(player, pet.key, shownPrice)
	if not rolled then
		return
	end
	task.wait(GameConfig.PetRollSeconds) -- so the pet does not appear before the die stops
	refresh(player)
	if studios[player] then
		local text = if isNew then `You got a {pet.name}!` else `Another {pet.name}!`
		notify(player, "Shipped", text)
	end
end

-- Yields.
function PetService.requestChoose(player: Player, key: string)
	if canUseBed(player) and ProfileService.choosePet(player, key) then
		refresh(player)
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
		elseif canUseBed(player) then
			Net.getRemote("PetOpen"):FireClient(player)
		end
	end)
	refresh(player)
end

function PetService.removePlayer(player: Player)
	studios[player] = nil
	limiter.clear(player)
end

return PetService
