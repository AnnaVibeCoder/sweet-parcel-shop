--!strict
-- Starts the services and connects remotes to them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)

local ItemModels = require(script.ItemModels)
local CustomerService = require(script.CustomerService)
local OrderService = require(script.OrderService)
local PetService = require(script.PetService)
local ProfileService = require(script.ProfileService)
local PurchaseService = require(script.PurchaseService)
local RateLimiter = require(script.RateLimiter)
local StudioService = require(script.StudioService)

local HELPER_CHECK_SECONDS = 5 -- they are only paid once a minute has passed

-- Buying, equipping and claiming share this.
local buyLimiter = RateLimiter.new(3, 2)
local settingLimiter = RateLimiter.new(4, 2)

-- One of every treat, for the pictures in the shop. Clients cannot see ServerStorage.
local function shareTreats()
	local folder = Instance.new("Folder")
	folder.Name = "TreatPictures"
	for _, sweet in Sweets.List do
		ItemModels.build(sweet.key, CFrame.new(), 1, folder).Name = sweet.key
	end
	folder.Parent = ReplicatedStorage
end

Net.createRemotes()
shareTreats()
ProfileService.start()
PurchaseService.start(PetService.givePaidRoll)
StudioService.start()

-- The player's shop opens once their save has loaded and they have picked a house.
Net.getRemote("HouseRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local slot = Net.parseHouse(payload)
	if not slot or not buyLimiter.allow(player, os.clock()) or not ProfileService.get(player) then
		return
	end
	if StudioService.has(player) then
		return
	end
	local studio = StudioService.choose(player, slot)
	if studio then
		OrderService.addPlayer(player, studio)
		PetService.addPlayer(player, studio)
		OrderService.notify(player, "Info", "Welcome home! Your name is on the sign.")
	else
		OrderService.notify(player, "Mistake", "Somebody just took that house. Pick another!")
	end
end)

-- Take, scoop, swap, wrap and label requests are rate limited inside OrderService, together with clicks.
Net.getRemote("SwapRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local index = Net.parseSwap(payload)
	if index then
		OrderService.requestSwap(player, index)
	end
end)

Net.getRemote("WrapRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local key = Net.parseWrap(payload)
	if key then
		OrderService.requestWrap(player, key)
	end
end)

Net.getRemote("LabelRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local address = Net.parseLabel(payload)
	if address then
		OrderService.requestLabel(player, address)
	end
end)

Net.getRemote("BuyRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local request = Net.parseBuy(payload)
	if request and buyLimiter.allow(player, os.clock()) then
		if ProfileService.buy(player, request, Workspace:GetServerTimeNow()) then
			OrderService.refreshShop(player)
			OrderService.celebrate(player, request)
		end
	end
end)

Net.getRemote("SettingRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local request = Net.parseSetting(payload)
	if request and settingLimiter.allow(player, os.clock()) then
		ProfileService.changeSetting(player, request)
	end
end)

Net.getRemote("EquipRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local key = Net.parseEquip(payload)
	if key and buyLimiter.allow(player, os.clock()) and ProfileService.equip(player, key) then
		OrderService.refreshShop(player)
	end
end)

Net.getRemote("TakeRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local id = Net.parseTake(payload)
	if id then
		OrderService.requestTake(player, id)
	end
end)

Net.getRemote("ScoopRequest").OnServerEvent:Connect(function(player: Player)
	OrderService.requestScoop(player)
end)

-- PetService limits these itself.
Net.getRemote("RollRequest").OnServerEvent:Connect(function(player: Player)
	PetService.requestRoll(player, Workspace:GetServerTimeNow())
end)

Net.getRemote("PetRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local key = Net.parsePet(payload)
	if key then
		PetService.requestChoose(player, key)
	end
end)

Net.getRemote("ClaimRequest").OnServerEvent:Connect(function(player: Player)
	if buyLimiter.allow(player, os.clock()) then
		local day, coins = ProfileService.claimDaily(player, Workspace:GetServerTimeNow())
		if day then
			OrderService.notify(player, "Shipped", `Day {day} bonus!`, coins)
		end
	end
end)

-- Yields. Only time away gets a message; normal pay just makes the coin counter jump.
local function payHelpers(player: Player)
	local coins, wasAway = ProfileService.payHelpers(player, Workspace:GetServerTimeNow())
	if coins > 0 and wasAway then
		OrderService.notify(player, "Shipped", "Welcome back! Your helper earned", coins)
	end
end

local function addPlayer(player: Player)
	task.spawn(CustomerService.addPlayer, player)
	local loaded = ProfileService.load(player)
	if player.Parent ~= Players then
		return -- left while loading
	end
	if loaded then
		task.spawn(PurchaseService.addPlayer, player)
		payHelpers(player)
	else
		player:Kick("Your shop couldn't be loaded. Nothing was lost. Please rejoin in a minute.")
	end
end

Players.PlayerAdded:Connect(addPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(addPlayer, player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	OrderService.removePlayer(player)
	CustomerService.removePlayer(player)
	PetService.removePlayer(player)
	StudioService.removePlayer(player)
	ProfileService.removePlayer(player)
	buyLimiter.clear(player)
	settingLimiter.clear(player)
end)

while true do
	task.wait(HELPER_CHECK_SECONDS)
	for _, player in Players:GetPlayers() do
		task.spawn(payHelpers, player)
	end
end
