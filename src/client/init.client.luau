--!strict
-- Builds the screens and connects them to the server. Only shows state; never decides it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)
local ShopTabs = require(ReplicatedStorage.Shared.Config.ShopTabs)
local Stock = require(ReplicatedStorage.Shared.Stock)
local Types = require(ReplicatedStorage.Shared.Types)

local BoardView = require(script.BoardView)
local CloseUp = require(script.CloseUp)
local CollectionView = require(script.CollectionView)
local ComputerClock = require(script.ComputerClock)
local DailyView = require(script.DailyView)
local HouseCamera = require(script.HouseCamera)
local HouseView = require(script.HouseView)
local HelperMotion = require(script.HelperMotion)
local MenuView = require(script.MenuView)
local OrderView = require(script.OrderView)
local PetMotion = require(script.PetMotion)
local PetView = require(script.PetView)
local RoomLight = require(script.RoomLight)
local ScoopView = require(script.ScoopView)
local ShopView = require(script.ShopView)
local Sounds = require(script.Sounds)
local StationHighlight = require(script.StationHighlight)
local Street = require(script.Street)
local Toast = require(script.Toast)
local Widgets = require(script.Widgets)

local DESIGN_HEIGHT = 640
local DESIGN_WIDTH = 1100
local COMPUTER_SECONDS = 0.45 -- the camera flies to the computer before its screen opens

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "ParcelShop"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function serverTime(): number
	return Workspace:GetServerTimeNow()
end

-- These two cover everything, also behind Roblox's own buttons.
local function newCover(name: string): ScreenGui
	local cover = Instance.new("ScreenGui")
	cover.Name = name
	cover.ResetOnSpawn = false
	cover.IgnoreGuiInset = true
	cover.DisplayOrder = 5
	cover.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	cover.Parent = gui.Parent
	return cover
end

local openPet: () -> ()
local openCollection: () -> ()
local computerOpenings = 0 -- so that leaving also stops one that is on its way
local function onComputerOff()
	computerOpenings += 1
	CloseUp.stop()
end
local boardView = BoardView.new(newCover("ComputerScreen"), function(orderId: string)
	Net.getRemote("TakeRequest"):FireServer(orderId)
end, function(app: BoardView.App)
	if app == "Pet" then
		openPet()
	else
		openCollection()
	end
end, onComputerOff)
local scoopView = ScoopView.new(newCover("ScoopScreen"), function()
	Net.getRemote("ScoopRequest"):FireServer()
end, function()
	gui.Enabled = true
end)
local dailyView = DailyView.new(gui, serverTime, function()
	Net.getRemote("ClaimRequest"):FireServer()
end)
local orderView = OrderView.new(gui, function(index: number)
	Net.getRemote("SwapRequest"):FireServer(index)
end, function(address: string)
	Net.getRemote("LabelRequest"):FireServer(address)
end)
local shopView = ShopView.new(gui, serverTime, function(request: Types.BuyRequest)
	Net.getRemote("BuyRequest"):FireServer(request)
end, function(styleKey: string)
	Net.getRemote("EquipRequest"):FireServer(styleKey)
end, function()
	openPet()
end)
local collectionView = CollectionView.new(gui)
local petView = PetView.new(gui, serverTime, function(): boolean
	return player:GetAttribute("CanBuyRolls") == true -- set by the server
end, function()
	Net.getRemote("RollRequest"):FireServer()
end, function(look: string)
	Net.getRemote("PetRequest"):FireServer(look)
end)
local houseView = HouseView.new(gui, Street.isFree, Street.at, function(slot: number)
	Net.getRemote("HouseRequest"):FireServer(slot)
end)
local toast = Toast.new(gui)

function openPet()
	shopView.close()
	collectionView.setOpen(false)
	dailyView.setOpen(false)
	boardView.setOpen(false)
	petView.setOpen(true)
end

-- Opens one screen and closes the others; choosing the open one again closes it.
local seenStock = -1
local hasHouse = false -- the menu waits until the player has picked one
local SHOP_TABS: { [string]: ShopView.Tab } =
	{ Shop = "Fresh", Style = "Packing", Upgrades = "Upgrades" }
local menuView: MenuView.MenuView
local function openItem(item: MenuView.Item)
	if not hasHouse or scoopView.isOpen() then
		return
	end
	local tab = SHOP_TABS[item]
	local showCollection = item == "Collection" and not collectionView.isOpen()
	local openRewards = item == "Rewards" and not dailyView.isOpen()
	local isClosingShop = item == "Shop" and shopView.currentTab() ~= nil
	if tab and shopView.currentTab() ~= tab and not isClosingShop then
		shopView.openTab(tab)
	else
		shopView.close()
	end
	boardView.setOpen(false)
	petView.setOpen(false)
	collectionView.setOpen(showCollection)
	dailyView.setOpen(openRewards)
	if item == "Shop" then
		seenStock = Stock.period(serverTime())
		menuView.setNew("Shop", false)
	end
end
menuView = MenuView.new(gui, openItem)
function openCollection()
	openItem("Collection")
end

UserInputService.InputBegan:Connect(function(input: InputObject, isTaken: boolean)
	local item = MenuView.Keys[input.KeyCode.Name]
	if item and not isTaken then -- taken while typing in chat
		openItem(item)
	end
end)

HelperMotion.start()
PetMotion.start(player.UserId, openPet)
HouseCamera.start()

local function refreshBadges()
	local hasFresh = table.find(ShopTabs, "Fresh") ~= nil
	menuView.setNew("Shop", hasFresh and Stock.period(serverTime()) ~= seenStock)
	menuView.setNew("Rewards", dailyView.isReady())
end
local highlightStation = StationHighlight.new(player.UserId, gui.Parent :: Instance)

local function fitScreen()
	local size = gui.AbsoluteSize
	if size.X > 0 and size.Y > 0 then
		Widgets.setScale(math.min(1, size.X / DESIGN_WIDTH, size.Y / DESIGN_HEIGHT))
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScreen)
fitScreen()

-- Turns the camera towards the player's house; it keeps looking that way by itself.
local function lookAt(house: Instance)
	local camera = Workspace.CurrentCamera
	local floor = house:FindFirstChild("Floor", true)
	if camera and floor and floor:IsA("BasePart") then
		local from = camera.CFrame.Position
		local away = floor.Position * Vector3.new(1, 0, 1) -- the garden's middle is 0, 0, 0
		camera.CFrame = CFrame.lookAt(from, from + away.Unit - Vector3.new(0, 0.15, 0))
	end
end

-- The daily bonus waits until the player has picked a house.
local profileNow: Types.ProfileView? = nil
local function checkHouse()
	if not profileNow or hasHouse then
		return
	end
	local house = Street.ownedBy(player.UserId)
	hasHouse = house ~= nil
	houseView.setOpen(not hasHouse)
	if house then
		lookAt(house)
		dailyView.update(profileNow)
		refreshBadges()
	end
end

local stage: Types.Stage? = nil
local function showStage()
	highlightStation(stage, scoopView.isOpen())
	Street.showPrompts(player.UserId, stage)
end
Net.getRemote("OrderUpdate").OnClientEvent:Connect(function(state: Types.OrderUpdate)
	orderView.update(state)
	boardView.update(state.board)
	menuView.setStreak(state.streak)
	stage = if state.order then state.order.stage else nil
	scoopView.update(state.order)
	showStage()
	checkHouse()
end)

Net.getRemote("BoardOpen").OnClientEvent:Connect(function()
	shopView.close()
	collectionView.setOpen(false)
	dailyView.setOpen(false)
	petView.setOpen(false)
	local house = Street.ownedBy(player.UserId)
	local display = house and house:FindFirstChild("Display", true)
	if boardView.isOpen() or not display or not display:IsA("BasePart") then
		return
	end
	computerOpenings += 1
	local mine = computerOpenings
	CloseUp.show(display.CFrame * CFrame.new(0, 0, 3.4))
	task.delay(COMPUTER_SECONDS, function()
		if mine ~= computerOpenings then
			return
		end
		if stage then -- an order was taken in the meantime
			onComputerOff()
		else
			boardView.tick()
			boardView.setOpen(true)
		end
	end)
end)

Net.getRemote("ScoopOpen").OnClientEvent:Connect(function()
	local house = Street.ownedBy(player.UserId)
	if house and stage == "Scoop" and not scoopView.isOpen() then
		shopView.close()
		collectionView.setOpen(false)
		dailyView.setOpen(false)
		petView.setOpen(false)
		scoopView.open(house)
		gui.Enabled = not scoopView.isOpen()
		showStage()
	end
end)

Net.getRemote("PetOpen").OnClientEvent:Connect(openPet)

Net.getRemote("ProfileUpdate").OnClientEvent:Connect(function(profile: Types.ProfileView)
	shopView.update(profile)
	profileNow = profile
	checkHouse()
	if hasHouse then
		dailyView.update(profile)
	end
	collectionView.update(profile)
	petView.update(profile)
	menuView.update(profile)
	boardView.setCoins(profile.coins)
	refreshBadges()
	RoomLight.show(profile.equipped)
end)

Net.getRemote("Notice").OnClientEvent:Connect(function(notice: Types.Notice)
	toast.show(notice)
	Sounds.play(notice.kind)
end)

while true do
	task.wait(1)
	shopView.tick()
	dailyView.tick()
	petView.tick()
	checkHouse()
	boardView.tick()
	ComputerClock.tick()
	showStage()
	refreshBadges()
end
