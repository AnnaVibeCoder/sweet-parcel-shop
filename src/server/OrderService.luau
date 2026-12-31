--!strict
-- Runs each player's current order in their own shop. Clicks on the shelves and box,
-- and E at the computer, the cup of beads, the packing table and the mailbox, arrive on the server by themselves; everything else through checked remotes.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local Helpers = require(Shared.Config.Helpers)
local Net = require(Shared.Net)
local OrderLogic = require(Shared.OrderLogic)
local Pets = require(Shared.Config.Pets)
local Styles = require(Shared.Config.Styles)
local Sweets = require(Shared.Config.Sweets)
local Types = require(Shared.Types)
local Unlocks = require(Shared.Unlocks)
local Upgrades = require(Shared.Config.Upgrades)

local Carrier = require(script.Parent.Carrier)
local CustomerService = require(script.Parent.CustomerService)
local PetService = require(script.Parent.PetService)
local Profile = require(script.Parent.Profile)
local ProfileService = require(script.Parent.ProfileService)
local RateLimiter = require(script.Parent.RateLimiter)
local StudioBuilder = require(script.Parent.StudioBuilder)

type Session = {
	respawns: RBXScriptConnection?,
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

-- Puts what belongs in the player's hands there: treats on their way to the box, or the parcel.
local function showCarried(player: Player, order: Types.Order?, look: StudioBuilder.Look)
	local character = player.Character
	if not character then
		return
	end
	local held = if order then OrderLogic.held(order) else {}
	if order and order.stage == "Post" then
		Carrier.showParcel(character, order.customer, look.box, look.tape)
	elseif #held > 0 then
		Carrier.showTreats(character, held)
	else
		Carrier.clear(character)
	end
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
	showCarried(player, order, look)
	local update: Types.OrderUpdate = {
		order = order,
		board = if order then nil else session.board,
		streak = session.streak,
	}
	Net.getRemote("OrderUpdate"):FireClient(player, update)
end

local function showHelper(player: Player, session: Session)
	local profile = ProfileService.get(player)
	if profile and sessions[player] == session then
		StudioBuilder.showHelper(session.studio, profile.helpers)
	end
end

-- Orders nobody picked stay on the board; only the gaps are filled.
local function fillBoard(player: Player, session: Session, profile: Profile.Profile)
	for _, order in session.board do
		order.size = Upgrades.studio(profile.levels).treats -- as it will be when it is taken
	end
	local waiting: { [string]: boolean } = {}
	for _, order in session.board do
		waiting[order.customer] = true
	end
	while #session.board < Upgrades.studio(profile.levels).orders do
		local id = HttpService:GenerateGUID(false)
		local unlocked = Sweets.unlockedKeys(profile.sweets)
		local guests = CustomerService.guests(player, waiting)
		local order = OrderLogic.new(id, unlocked, profile.levels, roll, guests)
		waiting[order.customer] = true
		table.insert(session.board, order)
	end
end

local function openBoard(player: Player, session: Session)
	local profile = ProfileService.get(player)
	if profile and sessions[player] == session then
		session.order = nil
		fillBoard(player, session, profile)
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
	act(player, function(session, order, _, levels)
		local hands = Upgrades.hands(levels)
		local result = OrderLogic.gather(order, key, hands)
		if result == "Ok" then
			notify(player, "Pack", "Got it!")
		elseif result == "Full" then
			notify(player, "Info", "Your hands are full! Put them in the box.")
		elseif result == "Enough" then
			notify(player, "Info", "You already have enough of those!")
		elseif result == "Mistake" then
			notify(player, "Mistake", "This order doesn't need that one.")
		end
		if result == "Ok" or result == "Mistake" then
			show(player, session)
		end
	end)
end

-- Puts what the player carries into the box. When it is complete, shows the box close up: the
-- player picks paper, tape and label there.
local function useTable(player: Player)
	local session = sessions[player]
	if not session or not limiter.allow(player, os.clock()) then
		return
	end
	local order = session.order
	if not isInOwnShop(player, session) then
		notify(player, "Info", "Step inside your shop first!")
		return
	end
	if order and OrderLogic.putDown(order) == "Ok" then
		notify(player, "Pack", "Into the box!")
		show(player, session)
		if order.stage == "Gather" then
			return
		end
	end
	local stage = if order then order.stage else nil
	if not stage then
		notify(player, "Info", "Take an order at the computer first!")
	elseif stage == "Scoop" or stage == "Gather" then
		notify(player, "Info", "Find all the treats first!")
	elseif stage == "Post" then
		notify(player, "Info", "Post your parcel first! The mailbox is outside.")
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
		notify(player, "Info", "Pets can move in now! Visit the pet tower.")
	end
end

-- Yields while the coins are saved.
local function ship(player: Player, session: Session, order: Types.Order)
	local isPerfect = order.mistakes == 0
	session.streak = if isPerfect then session.streak + 1 else 0
	local profile = ProfileService.get(player)
	local levels = if profile then profile.levels else {}
	local petBonus = if profile then Pets.bonus(profile.petLook, profile.petOrders) else 0
	local coins = OrderLogic.payout(order, session.streak, levels, petBonus)
	local shippedBefore = if profile then profile.shipped else 0
	show(player, session)
	if ProfileService.rewardOrder(player, order.id, coins) then
		notify(player, "Shipped", if isPerfect then "Perfect parcel!" else "Shipped!", coins)
		PetService.refresh(player) -- it may have grown
		showHelper(player, session)
	else
		notify(player, "Mistake", "Your coins couldn't be saved. Please try again later.")
	end
	task.wait(GameConfig.NextOrderDelay)
	tellUnlocks(player, shippedBefore)
	openBoard(player, session)
end

-- The parcel flies into the mailbox, and the player gets paid. Yields.
local function useMailbox(player: Player)
	local session = sessions[player]
	local character = player.Character
	if not session or not character or not limiter.allow(player, os.clock()) then
		return
	end
	local mailbox = session.studio.mailbox
	local away = (character:GetPivot().Position - mailbox.slot.Position).Magnitude
	if away > GameConfig.MailboxDistance then
		return
	end
	local order = session.order
	if not order or OrderLogic.post(order) ~= "Ok" then
		notify(player, "Info", "Bring a packed parcel here to post it!")
		return
	end
	Carrier.post(character, mailbox.slot, session.studio.model)
	mailbox.hearts.Enabled = true
	ship(player, session, order)
	mailbox.hearts.Enabled = false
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
	act(player, function(session, order)
		local result = OrderLogic.label(order, address)
		if result == "Ok" then
			notify(player, "Wrap", "All packed! Take it to the mailbox outside.")
			show(player, session)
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
	-- A new body has empty hands.
	session.respawns = player.CharacterAdded:Connect(function(character: Model)
		character:WaitForChild("HumanoidRootPart", 10)
		local profile = ProfileService.get(player)
		if profile and sessions[player] == session and player.Character == character then
			showCarried(player, session.order, lookOf(profile.equipped, session.order))
		end
	end)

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
			{ click = studio.mailbox.click, prompt = studio.mailbox.prompt, use = useMailbox },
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
		StudioBuilder.showSize(session.studio, Upgrades.studio(profile.levels).deeper)
		StudioBuilder.paintHouse(session.studio, profile.equipped)
		showHelper(player, session)
		if not session.order then
			fillBoard(player, session, profile) -- a bigger Studio has room for more
		end
		show(player, session)
	end
end

-- Tells the player what they just bought.
function OrderService.celebrate(player: Player, request: Types.BuyRequest)
	local profile = ProfileService.get(player)
	if not profile then
		return
	end
	if request.kind == "Helper" then
		local isFirst = Helpers.hired(profile.helpers) == 1
		notify(
			player,
			"Shipped",
			if isFirst then "Your first helper! ✓" else "She works better now! ✓"
		)
	elseif request.kind == "Upgrade" and request.key == "Studio" then
		local gift = Styles.find(Upgrades.studio(profile.levels).gift or "")
		local level = Upgrades.level("Studio", profile.levels)
		local present = if gift then ` Gift: {gift.name}` else ""
		notify(player, "Shipped", `Your studio grew! Level {level}.{present}`)
	elseif request.kind == "Upgrade" then
		local isFirst = (profile.levels.Hands or 0) + (profile.levels.Income or 0) == 1
		notify(player, "Shipped", if isFirst then "Nice! First upgrade ✓" else "Upgraded! ✓")
	end
end

function OrderService.notify(player: Player, kind: Types.NoticeKind, text: string, coins: number?)
	notify(player, kind, text, coins)
end

function OrderService.removePlayer(player: Player)
	local session = sessions[player]
	if session and session.respawns then
		session.respawns:Disconnect()
	end
	sessions[player] = nil
	limiter.clear(player)
end

return OrderService
