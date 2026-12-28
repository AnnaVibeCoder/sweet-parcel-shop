--!strict
-- Runs each player's current order in their own shop. Clicks on the shelves and box,
-- and E at the computer, the cup of beads and the packing table, arrive on the server by themselves; everything else through checked remotes.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local OrderLogic = require(Shared.OrderLogic)
local Pets = require(Shared.Config.Pets)
local Styles = require(Shared.Config.Styles)
local Sweets = require(Shared.Config.Sweets)
local Types = require(Shared.Types)
local Unlocks = require(Shared.Unlocks)

local PetService = require(script.Parent.PetService)
local ProfileService = require(script.Parent.ProfileService)
local RateLimiter = require(script.Parent.RateLimiter)
local StudioBuilder = require(script.Parent.StudioBuilder)

type Session = {
	studio: StudioBuilder.Studio,
	order: Types.Order?,
	board: { Types.Order },
	streak: number,
}
type Action = (Session, Types.Order, { string }, { [string]: number }) -> ()

local OrderService = {}

local sessions: { [Player]: Session } = {}
local limiter = RateLimiter.new(6, 5)
local random = Random.new()

local function roll(low: number, high: number): number
	return random:NextInteger(low, high)
end

local function notify(player: Player, kind: Types.NoticeKind, text: string, coins: number?)
	local notice: Types.Notice = { kind = kind, text = text, coins = coins }
	Net.getRemote("Notice"):FireClient(player, notice)
end

-- What the player picked for this parcel, or else what they used last.
local function lookOf(equipped: { [string]: string }, order: Types.Order?): StudioBuilder.Look
	local rgb = Styles.equipped("Box", equipped).color
	return {
		box = Color3.fromRGB(rgb[1], rgb[2], rgb[3]),
		tissue = Styles.find(order and order.tissue or "") or Styles.equipped("Tissue", equipped),
		tape = Styles.find(order and order.tape or "") or Styles.equipped("Tape", equipped),
	}
end

local function show(player: Player, session: Session)
	local order = session.order
	local profile = ProfileService.get(player)
	if not profile then
		return
	end
	local look = lookOf(profile.equipped, order)
	if order then
		StudioBuilder.showOrder(session.studio, order, look)
	else
		StudioBuilder.showEmpty(session.studio, session.board, look)
	end
	local update: Types.OrderUpdate = {
		order = order,
		board = if order then nil else session.board,
		streak = session.streak,
	}
	Net.getRemote("OrderUpdate"):FireClient(player, update)
end

local function showHelpers(player: Player, session: Session)
	local profile = ProfileService.get(player)
	if profile and sessions[player] == session then
		local left = Unlocks.ordersLeft("Helpers", profile)
		StudioBuilder.showHelpers(session.studio, profile.helpers, left)
	end
end

-- Orders nobody picked stay on the board; only the gaps are filled.
local function openBoard(player: Player, session: Session)
	local profile = ProfileService.get(player)
	if profile and sessions[player] == session then
		session.order = nil
		while #session.board < GameConfig.BoardOrders do
			local id = HttpService:GenerateGUID(false)
			local unlocked = Sweets.unlockedKeys(profile.sweets)
			table.insert(session.board, OrderLogic.new(id, unlocked, profile.levels, roll))
		end
		show(player, session)
	end
end

local function isInOwnShop(player: Player, session: Session): boolean
	local character = player.Character
	if not character then
		return false
	end
	local offset = character:GetPivot().Position - session.studio.origin.Position
	return offset.Magnitude <= GameConfig.MaxActionDistance
end

-- Every action goes through here, so none can skip a check.
local function act(player: Player, action: Action)
	local session = sessions[player]
	local profile = ProfileService.get(player)
	if not session or not session.order or not profile then
		return
	end
	if not limiter.allow(player, os.clock()) or not isInOwnShop(player, session) then
		return
	end
	action(session, session.order, Sweets.unlockedKeys(profile.sweets), profile.levels)
end

-- Shows the cup close up. The player stirs it there, and then asks for the beads.
local function useCup(player: Player)
	local session = sessions[player]
	if not session or not limiter.allow(player, os.clock()) then
		return
	end
	if not isInOwnShop(player, session) then
		notify(player, "Info", "Step inside your shop first!")
	elseif not session.order then
		notify(player, "Info", "Take an order at the computer first!")
	elseif session.order.stage ~= "Scoop" then
		notify(player, "Info", "You already have your beads!")
	else
		Net.getRemote("ScoopOpen"):FireClient(player)
	end
end

function OrderService.requestScoop(player: Player)
	act(player, function(session, order, unlocked, levels)
		if OrderLogic.scoop(order, unlocked, levels, roll) == "Ok" then
			notify(player, "Scoop", "Beads scooped! Pick the matching treats.")
			show(player, session)
		end
	end)
end

local function gather(player: Player, key: string)
	act(player, function(session, order)
		local result = OrderLogic.gather(order, key)
		if result == "Ok" then
			notify(player, "Pack", "Packed!")
		elseif result == "Mistake" then
			notify(player, "Mistake", "This order doesn't need that one.")
		end
		if result ~= "Refused" then
			show(player, session)
		end
	end)
end

-- Shows the box close up. The player picks paper, tape and label there.
local function useTable(player: Player)
	local session = sessions[player]
	if not session or not limiter.allow(player, os.clock()) then
		return
	end
	local stage = if session.order then session.order.stage else nil
	if not isInOwnShop(player, session) then
		notify(player, "Info", "Step inside your shop first!")
	elseif not stage then
		notify(player, "Info", "Take an order at the computer first!")
	elseif stage == "Scoop" or stage == "Gather" then
		notify(player, "Info", "Find all the treats first!")
	elseif stage ~= "Done" then
		Net.getRemote("PackOpen"):FireClient(player)
	end
end

-- Puts in the paper or puts on the tape, whichever is next. Yields if the player's choice is
-- new, because it is saved for next time.
function OrderService.requestWrap(player: Player, key: string)
	act(player, function(session, order)
		local profile = ProfileService.get(player)
		local style = Styles.find(key)
		local kind: Types.StyleKind = if order.stage == "Tissue" then "Tissue" else "Tape"
		if not profile or not style or style.kind ~= kind then
			return
		end
		if not Styles.isOwned(style, profile.styles) or OrderLogic.wrap(order) ~= "Ok" then
			return
		end
		if kind == "Tissue" then
			order.tissue = key
		else
			order.tape = key
		end
		notify(player, "Wrap", if kind == "Tape" then "Taped shut!" else "Paper tucked in!")
		show(player, session)
		if Styles.equipped(kind, profile.equipped) ~= style then
			ProfileService.equip(player, key)
		end
	end)
end

-- Tells the player when something opens with the order they just shipped.
local function tellUnlocks(player: Player, shippedBefore: number)
	local profile = ProfileService.get(player)
	if not profile or profile.shipped == shippedBefore then
		return
	end
	local function opened(feature: Unlocks.Feature): boolean
		return profile.shipped == GameConfig.UnlockOrders[feature]
	end
	if opened("Helpers") and next(profile.helpers) == nil then
		notify(player, "Info", "You can hire a helper now! Open Upgrades.")
	elseif opened("Pets") and profile.petLook == "" then
		notify(player, "Info", "Pets can move in now! Visit the pet perch.")
	end
end

-- Yields while the coins are saved.
local function ship(
	player: Player,
	session: Session,
	order: Types.Order,
	levels: { [string]: number }
)
	local isPerfect = order.mistakes == 0
	session.streak = if isPerfect then session.streak + 1 else 0
	local profile = ProfileService.get(player)
	local petBonus = if profile then Pets.bonus(profile.petLook, profile.petOrders) else 0
	local coins = OrderLogic.payout(order, session.streak, levels, petBonus)
	local shippedBefore = if profile then profile.shipped else 0
	show(player, session)
	if ProfileService.rewardOrder(player, order.id, coins) then
		notify(player, "Shipped", if isPerfect then "Perfect parcel!" else "Shipped!", coins)
		PetService.refresh(player) -- it may have grown
		showHelpers(player, session)
	else
		notify(player, "Mistake", "Your coins couldn't be saved. Please try again later.")
	end
	task.wait(GameConfig.NextOrderDelay)
	tellUnlocks(player, shippedBefore)
	openBoard(player, session)
end

local function useComputer(player: Player)
	local session = sessions[player]
	if not session or not limiter.allow(player, os.clock()) then
		return
	end
	if not isInOwnShop(player, session) then
		notify(player, "Info", "Step inside your shop first!")
		return
	end
	if session.order then
		notify(player, "Info", "Finish this parcel first!")
	else
		Net.getRemote("BoardOpen"):FireClient(player)
	end
end

function OrderService.requestTake(player: Player, id: string)
	local session = sessions[player]
	local profile = ProfileService.get(player)
	if not session or session.order or not profile then
		return
	end
	if not limiter.allow(player, os.clock()) or not isInOwnShop(player, session) then
		return
	end
	local order = OrderLogic.take(session.board, id, profile.levels)
	if order then
		session.order = order
		show(player, session)
	end
end

function OrderService.requestSwap(player: Player, index: number)
	act(player, function(session, order, unlocked, levels)
		if OrderLogic.swap(order, index, unlocked, levels, roll) == "Ok" then
			notify(player, "Scoop", "Swapped for a new candy!")
			show(player, session)
		end
	end)
end

function OrderService.requestLabel(player: Player, address: string)
	act(player, function(session, order, _, levels)
		local result = OrderLogic.label(order, address)
		if result == "Ok" then
			ship(player, session, order, levels)
		elseif result == "Mistake" then
			notify(player, "Mistake", "Wrong name! Check the order card.")
			show(player, session)
		end
	end)
end

-- Call after the player's save has loaded.
function OrderService.addPlayer(player: Player, studio: StudioBuilder.Studio)
	local session: Session = { studio = studio, order = nil, board = {}, streak = 0 }
	sessions[player] = session

	-- These connections end when the shop is destroyed.
	local function onOwnerClick(click: ClickDetector, action: (Player) -> ())
		click.MouseClick:Connect(function(clicker: Player)
			if clicker == player then
				action(player)
			end
		end)
	end
	for _, station in
		{
			{ click = studio.computer.click, prompt = studio.computer.prompt, use = useComputer },
			{ click = studio.scoop.click, prompt = studio.scoop.prompt, use = useCup },
			{ click = studio.parcelClick, prompt = studio.parcelPrompt, use = useTable },
		}
	do
		onOwnerClick(station.click, station.use)
		station.prompt.Triggered:Connect(function(visitor: Player)
			if visitor == player then
				station.use(player)
			end
		end)
	end
	for key, shelf in studio.shelves do
		onOwnerClick(shelf.click, function()
			gather(player, key)
		end)
	end

	OrderService.refreshShop(player)
	openBoard(player, session)
end

-- Call after the player buys or equips something.
function OrderService.refreshShop(player: Player)
	local session = sessions[player]
	local profile = ProfileService.get(player)
	if session and profile then
		StudioBuilder.showShelves(session.studio, profile.sweets)
		StudioBuilder.paintHouse(session.studio, profile.equipped)
		showHelpers(player, session)
		show(player, session)
	end
end

function OrderService.notify(player: Player, kind: Types.NoticeKind, text: string, coins: number?)
	notify(player, kind, text, coins)
end

function OrderService.removePlayer(player: Player)
	sessions[player] = nil
	limiter.clear(player)
end

return OrderService
