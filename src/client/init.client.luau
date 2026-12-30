--!strict
-- Builds the screens and connects them to the server. Only shows state; never decides it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)
local ShopTabs = require(ReplicatedStorage.Shared.Config.ShopTabs)
local OrderLogic = require(ReplicatedStorage.Shared.OrderLogic)
local Stock = require(ReplicatedStorage.Shared.Stock)
local Types = require(ReplicatedStorage.Shared.Types)
local Unlocks = require(ReplicatedStorage.Shared.Unlocks)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)

local BoardView = require(script.BoardView)
local CloseUp = require(script.CloseUp)
local CollectionView = require(script.CollectionView)
local ComputerClock = require(script.ComputerClock)
local DailyView = require(script.DailyView)
local HouseCamera = require(script.HouseCamera)
local HouseTour = require(script.HouseTour)
local HouseView = require(script.HouseView)
local HelperMotion = require(script.HelperMotion)
local CarryMotion = require(script.CarryMotion)
local HintsView = require(script.HintsView)
local MenuView = require(script.MenuView)
local OrderView = require(script.OrderView)
local PackView = require(script.PackView)
local PetalFall = require(script.PetalFall)
local PetMotion = require(script.PetMotion)
local PetView = require(script.PetView)
local RoomLight = require(script.RoomLight)
local ScoopView = require(script.ScoopView)
local SettingsView = require(script.SettingsView)
local ShopView = require(script.ShopView)
local Sounds = require(script.Sounds)
local StationHighlight = require(script.StationHighlight)
local Street = require(script.Street)
local Toast = require(script.Toast)
local TutorialView = require(script.TutorialView)
local UpgradeView = require(script.UpgradeView)
local Widgets = require(script.Widgets)

local DESIGN_HEIGHT = 640
local DESIGN_WIDTH = 1100
local GUIDE_SECONDS = 12 -- how long "Hire a helper! Tap here" stays, unless it is followed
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
end)
local packView = PackView.new(newCover("PackScreen"), serverTime, {
	wrap = function(styleKey: string)
		Net.getRemote("WrapRequest"):FireServer(styleKey)
	end,
	label = function(address: string)
		Net.getRemote("LabelRequest"):FireServer(address)
	end,
	buy = function(request: Types.BuyRequest)
		Net.getRemote("BuyRequest"):FireServer(request)
	end,
	closed = function()
		gui.Enabled = true
	end,
})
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
local houseView = HouseView.new(gui, Street.isFree, function(slot: number)
	HouseTour.show(Street.at(slot))
end, function(slot: number)
	Net.getRemote("HouseRequest"):FireServer(slot)
end)
-- Above the close-ups too, which hide the other screens.
local toastCover = newCover("Messages")
toastCover.DisplayOrder = 10
local toast = Toast.new(toastCover)

local function changeSetting(key: Types.SettingKey, isOn: boolean)
	local request: Types.SettingRequest = { key = key, isOn = isOn }
	Net.getRemote("SettingRequest"):FireServer(request)
end
local tutorialView = TutorialView.new(gui, function()
	changeSetting("Tutorial", false)
end)
local hintsView = HintsView.new(gui, function(isOn: boolean)
	changeSetting("Hints", isOn)
end)
local upgradeView = UpgradeView.new(gui, function(request: Types.BuyRequest)
	Net.getRemote("BuyRequest"):FireServer(request)
end)

local profileNow: Types.ProfileView? = nil
local hasHouse = false
-- The menu, and all it opens, waits until the player has picked a house, finished or skipped
-- the tutorial, and said whether they want hints.
local function isSettledIn(): boolean
	local own = profileNow
	return hasHouse and own ~= nil and own.tutorialDone and own.hints ~= ""
end

local settingsView: SettingsView.SettingsView
settingsView = SettingsView.new(gui, function(request: Types.SettingRequest)
	changeSetting(request.key, request.isOn)
end, function()
	settingsView.setOpen(not settingsView.isOpen())
end)

function openPet()
	if packView.isOpen() or scoopView.isOpen() then
		return
	end
	local left = if profileNow then Unlocks.ordersLeft("Pets", profileNow) else 0
	if left > 0 then
		toast.show({ kind = "Info", text = `Pets move in after {Unlocks.more(left)}!` })
		return
	end
	shopView.close()
	upgradeView.setOpen(false)
	collectionView.setOpen(false)
	dailyView.setOpen(false)
	boardView.setOpen(false)
	petView.setOpen(true)
end

-- Opens one screen and closes the others; choosing the open one again closes it.
local seenStock = -1
local stage: Types.Stage? = nil -- of the order, nil between two orders
local SHOP_TABS: { [string]: ShopView.Tab } = { Shop = "Fresh", Style = "Packing" }
local menuView: MenuView.MenuView
local function openItem(item: MenuView.Item)
	if scoopView.isOpen() or packView.isOpen() then
		return
	end
	if not isSettledIn() then
		if hasHouse then
			toast.show({ kind = "Info", text = "Finish your first parcel first!" })
		end
		return
	end
	local tab = SHOP_TABS[item]
	local showCollection = item == "Collection" and not collectionView.isOpen()
	local openUpgrades = item == "Upgrades" and not upgradeView.isOpen()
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
	upgradeView.setOpen(openUpgrades)
	settingsView.setOpen(false)
	if item == "Shop" then
		seenStock = Stock.period(serverTime())
		menuView.setNew("Shop", false)
	end
	menuView.guide(nil)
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

-- Leads a new player to the Upgrades once for each thing they should buy, between two orders.
local guided: { [string]: boolean } = {}
local guideEnds: number? = nil
local function showGuide()
	local own = profileNow
	local isFree = own ~= nil and isSettledIn() and not stage
	local isBusy = upgradeView.isOpen()
		or dailyView.isOpen()
		or petView.isOpen()
		or collectionView.isOpen()
		or settingsView.isOpen()
		or boardView.isOpen()
		or shopView.currentTab() ~= nil
	if not own or not isFree or isBusy then
		menuView.guide(nil)
		guideEnds = nil
		return
	end
	local wanted, text = UpgradeView.suggestion(own)
	if wanted and not guided[wanted] then
		guided[wanted] = true
		guideEnds = os.clock() + GUIDE_SECONDS
		menuView.guide(`{text} Tap here`)
	elseif not wanted or (guideEnds and os.clock() > guideEnds) then
		menuView.guide(nil)
		guideEnds = nil
	end
end

HelperMotion.start()
CarryMotion.start()
PetMotion.start(player.UserId, openPet)
HouseCamera.start()
PetalFall.start()

local function refreshBadges()
	local hasFresh = table.find(ShopTabs, "Fresh") ~= nil
	menuView.setNew("Shop", hasFresh and Stock.period(serverTime()) ~= seenStock)
	menuView.setNew("Rewards", dailyView.isReady())
	if profileNow then
		menuView.setCount("Upgrades", UpgradeView.affordable(profileNow))
	end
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

local function checkHouse()
	if not profileNow or hasHouse then
		return
	end
	local house = Street.ownedBy(player.UserId)
	hasHouse = house ~= nil
	houseView.setOpen(not hasHouse)
	if house then
		HouseTour.stop()
		lookAt(house)
	end
end

local order: Types.Order? = nil
local function handsNow(): number
	return Upgrades.hands(if profileNow then profileNow.levels else {})
end
local function showHints()
	local own = profileNow
	local isLearning = own ~= nil and not own.tutorialDone
	local wantsHints = own ~= nil and own.hints ~= "Off"
	local isBusy = scoopView.isOpen() or boardView.isOpen() or packView.isOpen()
	highlightStation(order, hasHouse and (isLearning or wantsHints) and not isBusy, handsNow())
end

-- Goes from the tutorial to the question about hints, and from there to the daily bonus.
local function showProgress()
	local own = profileNow
	if not own then
		return
	end
	tutorialView.setOpen(hasHouse and not own.tutorialDone)
	-- Not while the first parcel is still flying into the mailbox.
	local isSending = order ~= nil and order.stage == "Done"
	hintsView.setOpen(hasHouse and own.tutorialDone and own.hints == "" and not isSending)
	menuView.setOpen(isSettledIn())
	if isSettledIn() then
		dailyView.update(own)
		refreshBadges()
	end
	showHints()
end

local function showStage()
	showHints()
	local isCarrying = order ~= nil and #OrderLogic.held(order) > 0
	Street.showPrompts(player.UserId, stage, isCarrying)
end
Net.getRemote("OrderUpdate").OnClientEvent:Connect(function(state: Types.OrderUpdate)
	orderView.update(state)
	boardView.update(state.board)
	menuView.setStreak(state.streak)
	order = state.order
	stage = if state.order then state.order.stage else nil
	tutorialView.update(state.order, handsNow())
	scoopView.update(state.order)
	packView.update(state.order)
	showStage()
	checkHouse()
	showProgress()
end)

Net.getRemote("BoardOpen").OnClientEvent:Connect(function()
	shopView.close()
	upgradeView.setOpen(false)
	settingsView.setOpen(false)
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
		upgradeView.setOpen(false)
		settingsView.setOpen(false)
		collectionView.setOpen(false)
		dailyView.setOpen(false)
		petView.setOpen(false)
		scoopView.open(house)
		gui.Enabled = not scoopView.isOpen()
		showStage()
	end
end)

Net.getRemote("PackOpen").OnClientEvent:Connect(function()
	local house = Street.ownedBy(player.UserId)
	if house and not packView.isOpen() then
		shopView.close()
		upgradeView.setOpen(false)
		settingsView.setOpen(false)
		collectionView.setOpen(false)
		dailyView.setOpen(false)
		petView.setOpen(false)
		packView.open(house)
		gui.Enabled = not packView.isOpen()
		showStage()
	end
end)

Net.getRemote("PetOpen").OnClientEvent:Connect(openPet)

Net.getRemote("ProfileUpdate").OnClientEvent:Connect(function(profile: Types.ProfileView)
	shopView.update(profile)
	profileNow = profile
	settingsView.update(profile)
	upgradeView.update(profile)
	packView.setProfile(profile)
	Sounds.setOn(not profile.soundOff)
	checkHouse()
	showProgress()
	petView.update(profile)
	menuView.update(profile)
	boardView.setCoins(profile.coins)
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
	local hadHouse = hasHouse
	checkHouse()
	if hasHouse and not hadHouse then
		showProgress()
	end
	boardView.tick()
	ComputerClock.tick()
	showStage()
	if isSettledIn() then
		refreshBadges()
	end
	showGuide()
end
