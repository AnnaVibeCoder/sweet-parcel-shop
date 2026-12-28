--!strict
-- Packing, close up, one step at a time: pick the paper, pick the tape, pick the label. What the
-- player picks is shown on the box right away; the server decides whether it counts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CloseUp = require(script.Parent.CloseUp)
local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local ParcelModels = require(ReplicatedStorage.Shared.ParcelModels)
local Stock = require(ReplicatedStorage.Shared.Stock)
local Styles = require(ReplicatedStorage.Shared.Config.Styles)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type PackView = {
	open: (house: Instance) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	update: (Types.Order?) -> (),
	setProfile: (Types.ProfileView) -> (),
}
export type Actions = {
	wrap: (styleKey: string) -> (),
	label: (address: string) -> (),
	buy: (Types.BuyRequest) -> (),
	closed: () -> (),
}

type Swatch = { style: Styles.Style, button: TextButton, stroke: UIStroke, lock: TextLabel }

local STEPS: { { stage: Types.Stage, name: string } } = {
	{ stage = "Tissue", name = "Paper" },
	{ stage = "Tape", name = "Tape" },
	{ stage = "Label", name = "Label" },
}
local KINDS: { [Types.Stage]: Types.StyleKind } = { Tissue = "Tissue", Tape = "Tape" }
local LABEL_CHOICES = 3
local SWATCH, SWATCH_GAP = 62, 12
local LID_SECONDS, LID_FALL = 0.45, 2.6 -- the lid comes down from this many studs
local TAPE_SECONDS = 0.4
local WAIT_SECONDS = 3 -- then the player may try again
local DONE_SECONDS = 1.5
local NEXT_KEYS = { Enum.KeyCode.E, Enum.KeyCode.ButtonX }
local MINT = Color3.fromRGB(150, 226, 196)
local WHITE = Color3.fromRGB(255, 255, 255)

local PackView = {}

local function toColor(rgb: Types.Color): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function makeCircle(target: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = target
end

-- The papers or tapes to pick from: free ones first, then from cheap to expensive.
function PackView.choices(kind: Types.StyleKind): { Styles.Style }
	local list = {}
	for index, style in Styles.List do
		if style.kind == kind then
			table.insert(list, { style = style, rank = style.price * 1000 + index })
		end
	end
	table.sort(list, function(a, b)
		return a.rank < b.rank
	end)
	local styles = {}
	for index, entry in list do
		styles[index] = entry.style
	end
	return styles
end

local function buildSwatches(
	kind: Types.StyleKind,
	parent: Instance,
	onPick: (Styles.Style) -> ()
): (Frame, { Swatch })
	local styles = PackView.choices(kind)
	local row = Instance.new("Frame")
	row.Name = `{kind}Row`
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.new(0.5, 0, 0, 38)
	row.Size = UDim2.fromOffset(#styles * (SWATCH + SWATCH_GAP) - SWATCH_GAP, SWATCH)
	row.BackgroundTransparency = 1
	row.Parent = parent
	local swatches = {}
	for index, style in styles do
		local button = Widgets.button(
			style.key,
			UDim2.fromOffset((index - 1) * (SWATCH + SWATCH_GAP), 0),
			UDim2.fromOffset(SWATCH, SWATCH),
			row,
			30
		)
		local corner = button:FindFirstChildWhichIsA("UICorner") :: UICorner
		corner.CornerRadius = UDim.new(0.5, 0)
		button.BackgroundColor3 = toColor(style.color)
		button.Text = style.pattern or ""
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = button
		local lock =
			Widgets.label("Lock", UDim2.new(1, -20, 0, -6), UDim2.fromOffset(26, 26), button, 14)
		lock.BackgroundTransparency = 0
		lock.BackgroundColor3 = Color3.fromRGB(135, 90, 235)
		lock.TextColor3 = WHITE
		lock.TextXAlignment = Enum.TextXAlignment.Center
		lock.Text = "🔒"
		makeCircle(lock)
		button.Activated:Connect(function()
			onPick(style)
		end)
		table.insert(swatches, { style = style, button = button, stroke = stroke, lock = lock })
	end
	return row, swatches
end

-- now must follow the server's clock, or the prices of Fresh deals would not match.
function PackView.new(parent: ScreenGui, now: () -> number, actions: Actions): PackView
	parent.Enabled = false

	-- Along the top: who it is for, and the three steps.
	local header = Widgets.panel(
		"Header",
		Vector2.new(0.5, 0),
		UDim2.new(0.5, 0, 0, 72), -- under the short messages
		UDim2.fromOffset(430, 78),
		parent
	)
	local customer =
		Widgets.label("Customer", UDim2.fromOffset(12, 6), UDim2.new(1, -24, 0, 28), header, 20)
	customer.Font = Enum.Font.FredokaOne
	customer.TextXAlignment = Enum.TextXAlignment.Center
	local pills: { TextLabel } = {}
	for index in STEPS do
		local at = UDim2.fromOffset(14 + (index - 1) * 136, 38)
		local pill = Widgets.label(`Step{index}`, at, UDim2.fromOffset(130, 30), header, 16)
		pill.BackgroundTransparency = 0
		pill.Font = Enum.Font.GothamBold
		pill.TextXAlignment = Enum.TextXAlignment.Center
		makeCircle(pill)
		pills[index] = pill
	end

	-- Along the bottom: the papers or tapes, or the labels.
	local tray = Widgets.panel(
		"Choices",
		Vector2.new(0.5, 1),
		UDim2.new(0.5, 0, 1, -18),
		UDim2.fromOffset(520, 114),
		parent
	)
	local title =
		Widgets.label("Title", UDim2.fromOffset(12, 6), UDim2.new(1, -24, 0, 26), tray, 18)
	title.Font = Enum.Font.FredokaOne
	title.TextXAlignment = Enum.TextXAlignment.Center

	local function button(
		name: string,
		anchor: Vector2,
		at: UDim2,
		size: UDim2
	): (Frame, TextButton)
		local panel = Widgets.panel(name, anchor, at, size, parent)
		local new = Widgets.button("Button", UDim2.new(), UDim2.fromScale(1, 1), panel, 24)
		new.Font = Enum.Font.FredokaOne
		return panel, new
	end
	local leavePanel, leave =
		button("Leave", Vector2.new(0, 1), UDim2.new(0, 20, 1, -20), UDim2.fromOffset(120, 48))
	leave.Text = "Leave"
	leave.BackgroundColor3 = Widgets.Colors.Panel
	leave.TextColor3 = Widgets.Colors.Text
	local nextPanel, nextButton =
		button("Next", Vector2.new(1, 1), UDim2.new(1, -24, 1, -20), UDim2.fromOffset(200, 84))
	nextButton.TextSize = 34
	local coin = CoinIcon.new(nextButton, UDim2.fromOffset(12, 20), 44)

	local profile: Types.ProfileView? = nil
	local order: Types.Order? = nil
	local house: Instance? = nil -- nil while closed
	local shownStage: Types.Stage? = nil
	local stageTime, pickTime, waitTime = 0, 0, 0
	local isWaiting = false -- for the server
	local picked: { [string]: Styles.Style } = {} -- by kind, for this parcel
	local loop: RBXScriptConnection? = nil
	local preview = Instance.new("Folder")
	preview.Name = "PackPreview"

	local function currentStage(): Types.Stage?
		return if order then order.stage else nil
	end

	local function currentKind(): Types.StyleKind?
		local stage = currentStage()
		return if stage then KINDS[stage] else nil
	end

	local function pickedStyle(kind: Types.StyleKind): Styles.Style
		return picked[kind] or Styles.equipped(kind, if profile then profile.equipped else {})
	end

	local function isOwned(style: Styles.Style): boolean
		return Styles.isOwned(style, if profile then profile.styles else {})
	end

	-- The middle of the bottom of the player's own box.
	local function findBase(): CFrame?
		local parcel = house and house:FindFirstChild("Parcel")
		local bottom = parcel and parcel:FindFirstChild("Bottom")
		return if bottom and bottom:IsA("BasePart")
			then bottom.CFrame * CFrame.new(0, -0.1, 0)
			else nil
	end

	-- The treats and paper would stick through the lid, and the flaps have become part of it.
	local function setContentsHidden(isHidden: boolean)
		local parcel = house and house:FindFirstChild("Parcel")
		for _, place in
			{
				house and house:FindFirstChild("Contents"),
				parcel and parcel:FindFirstChild("Flaps"),
			} :: { any }
		do
			for _, part in place:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = if isHidden then 1 else 0
				end
			end
		end
	end

	-- The sign about the helper hangs right in front of the camera.
	local function setSignShown(isShown: boolean)
		local sign = house and house:FindFirstChild("HelperSign", true)
		if sign and sign:IsA("BillboardGui") then
			sign.StudsOffset = Vector3.new(0, if isShown then 0 else 1000, 0)
		end
	end

	local function drawPaper()
		local base = findBase()
		preview:ClearAllChildren()
		if base then
			ParcelModels.paper(preview, base, pickedStyle("Tissue"))
		end
	end

	-- The lid comes down, and then the tape rolls out.
	local function drawTape()
		local base = findBase()
		preview:ClearAllChildren()
		if not base then
			return
		end
		local fall = math.clamp(stageTime / LID_SECONDS, 0, 1)
		local box = Styles.equipped("Box", if profile then profile.equipped else {})
		ParcelModels.lid(preview, base, toColor(box.color), LID_FALL * (1 - fall * fall))
		local rolled = math.clamp(pickTime / TAPE_SECONDS, 0, 1)
		if fall == 1 and rolled > 0 then
			ParcelModels.tape(preview, base, pickedStyle("Tape"), rolled)
		end
	end

	-- By now the real parcel is in the player's hands, who cannot be seen from this close.
	local function drawFinished()
		local base = findBase()
		if base and order then
			local box = Styles.equipped("Box", if profile then profile.equipped else {})
			local tape = Styles.find(order.tape or "") or pickedStyle("Tape")
			ParcelModels.lid(preview, base, toColor(box.color), 0)
			ParcelModels.tape(preview, base, tape, 1)
			ParcelModels.label(preview, base, order.customer)
		end
		setContentsHidden(true)
	end

	local rows: { [string]: Frame } = {}
	local swatches: { [string]: { Swatch } } = {}
	local labelButtons: { TextButton } = {}

	local function priceOf(style: Styles.Style): number
		return Stock.price("Style", style.key, style.price, now())
	end

	local function renderNext()
		local kind = currentKind()
		nextPanel.Visible = kind ~= nil
		if not kind then
			return
		end
		local style = pickedStyle(kind)
		local owned = isOwned(style)
		local price = if owned then 0 else priceOf(style)
		local canPay = profile ~= nil and profile.coins >= price
		coin.Visible = not owned
		nextButton.Text = if owned then "Next" else `Buy {price}`
		nextButton.TextSize = if owned then 34 else 24
		nextButton.TextXAlignment = Enum.TextXAlignment.Center
		nextButton.TextColor3 = if owned then Widgets.Colors.Text else WHITE
		Widgets.setEnabled(
			nextButton,
			canPay and not isWaiting,
			if owned then MINT else Widgets.Colors.Buy
		)
	end

	local function render()
		local stage = currentStage()
		local kind = currentKind()
		if not order or not stage then
			return
		end
		customer.Text = `Parcel for {order.customer}`
		local number = #STEPS + 1 -- Post
		for index, step in STEPS do
			number = if step.stage == stage then index else number
		end
		for index, step in STEPS do
			local pill = pills[index]
			pill.Text = if index < number then `✓ {step.name}` else `{index}  {step.name}`
			pill.BackgroundColor3 = if index == number
				then Widgets.Colors.Button
				elseif index < number then Widgets.Colors.Buy
				else Widgets.Colors.Row
			pill.TextColor3 = if index <= number then WHITE else Widgets.Colors.Text
		end
		for name, row in rows do
			row.Visible = name == kind
		end
		for index, choice in labelButtons do
			choice.Visible = stage == "Label"
			choice.Text = order.addresses[index] or ""
			Widgets.setEnabled(choice, not isWaiting)
		end
		title.Text = if stage == "Label"
			then "Who is it for? Pick the right label."
			elseif stage == "Post" then "All packed! Now take it to the mailbox."
			elseif kind then pickedStyle(kind).name
			else ""
		if kind then
			for _, swatch in swatches[kind] do
				local isPicked = swatch.style == pickedStyle(kind)
				swatch.stroke.Color = if isPicked then Widgets.Colors.Button else WHITE
				swatch.stroke.Thickness = if isPicked then 5 else 2
				swatch.lock.Visible = not isOwned(swatch.style)
			end
		end
		leavePanel.Visible = stage ~= "Post"
		tray.Size = UDim2.fromOffset(520, if stage == "Post" then 40 else 114)
		renderNext()
	end

	local function pick(style: Styles.Style)
		if not house or isWaiting or currentKind() ~= style.kind then
			return
		end
		picked[style.kind] = style
		pickTime = 0
		if style.kind == "Tissue" then
			drawPaper()
		end
		render()
	end
	for _, kind in { "Tissue", "Tape" } :: { Types.StyleKind } do
		rows[kind], swatches[kind] = buildSwatches(kind, tray, pick)
	end

	local function wait()
		isWaiting, waitTime = true, 0
		render()
	end
	for index = 1, LABEL_CHOICES do
		local at = UDim2.fromOffset(12 + (index - 1) * 168, 42)
		local choice = Widgets.button(`Label{index}`, at, UDim2.fromOffset(160, 54), tray, 16)
		choice.Activated:Connect(function()
			if choice.Active and house and currentStage() == "Label" then
				local address = choice.Text
				wait()
				actions.label(address)
			end
		end)
		labelButtons[index] = choice
	end

	local function goOn(mayBuy: boolean)
		local kind = currentKind()
		if not house or not kind or isWaiting or not nextButton.Active then
			return
		end
		local style = pickedStyle(kind)
		if isOwned(style) then
			wait()
			actions.wrap(style.key)
		elseif mayBuy then
			local price = priceOf(style)
			wait()
			actions.buy({ kind = "Style", key = style.key, price = price })
		end
	end
	nextButton.Activated:Connect(function()
		goOn(true)
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, isTaken: boolean)
		-- Buying takes a real press on the button. The first moment is still the E that opened this.
		if not isTaken and stageTime > 0.4 and table.find(NEXT_KEYS, input.KeyCode) then
			goOn(false)
		end
	end)

	local function close()
		if not house then
			return
		end
		setContentsHidden(false)
		setSignShown(true)
		preview:ClearAllChildren()
		preview.Parent = nil
		if loop then
			loop:Disconnect()
			loop = nil
		end
		house, shownStage = nil, nil
		isWaiting = false
		parent.Enabled = false
		CloseUp.stop()
		actions.closed()
	end
	leave.Activated:Connect(close)

	local function showStage()
		local stage = currentStage()
		if stage ~= shownStage then
			shownStage = stage
			stageTime, pickTime = 0, 0
			preview:ClearAllChildren()
			-- The server's lid may have arrived while the treats were still being hidden.
			setContentsHidden(false)
			if stage == "Tissue" then
				drawPaper()
			elseif stage == "Post" then
				drawFinished()
			end
		end
		render()
	end

	local function step(delta: number)
		if not house or not house.Parent then
			close()
			return
		end
		stageTime += delta
		waitTime += delta
		if isWaiting and waitTime > WAIT_SECONDS then
			isWaiting = false
			render()
		end
		if shownStage == "Tape" then
			local wasRolled = pickTime >= TAPE_SECONDS
			if stageTime >= LID_SECONDS then
				pickTime += delta
			end
			if not wasRolled then
				drawTape()
			end
			setContentsHidden(stageTime >= LID_SECONDS * 0.7)
		elseif shownStage == "Post" and stageTime > DONE_SECONDS then
			close()
		end
	end

	return {
		open = function(newHouse: Instance)
			local stage = currentStage()
			if house or not stage or not (KINDS[stage] or stage == "Label") then
				return
			end
			house = newHouse
			local base = findBase()
			if not base then
				house = nil
				return
			end
			preview.Parent = Workspace
			setSignShown(false)
			parent.Enabled = true
			CloseUp.show(base * ParcelModels.VIEW)
			loop = RunService.RenderStepped:Connect(step)
			showStage()
		end,
		close = close,
		isOpen = function(): boolean
			return house ~= nil
		end,
		update = function(new: Types.Order?)
			if not new or not order or new.id ~= order.id then
				table.clear(picked) -- the next parcel starts with what was used last
			end
			order = new
			isWaiting = false
			if house and new then
				showStage()
			elseif house then
				close()
			end
		end,
		setProfile = function(own: Types.ProfileView)
			profile = own
			if house then
				isWaiting = false
				render()
			end
		end,
	}
end

return PackView
