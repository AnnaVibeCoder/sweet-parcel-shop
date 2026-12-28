--!strict
-- Scooping, close up: the player stirs the big cup until the ring around it is full, and the
-- spoon carries the beads to the tray. The server picks the beads; this only shows them.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CloseUp = require(script.Parent.CloseUp)
local ScoopLayout = require(ReplicatedStorage.Shared.ScoopLayout)
local Stir = require(ReplicatedStorage.Shared.Stir)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type ScoopView = {
	open: (house: Instance) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	update: (Types.Order?) -> (),
}

-- Look: at the whole station. Stir: until the ring is full. Wait: for the server's beads.
-- Pour: the spoon takes them to the tray. Done: a moment to look at them.
type Phase = "Look" | "Stir" | "Wait" | "Pour" | "Done"

local RING_DOTS = 64
local RING_RADIUS = ScoopLayout.RIM_RADIUS + 0.42
local WAIT_SECONDS = 4 -- then the player may stir again
local DONE_SECONDS = 1.6
local TILT_AT, POUR_SECONDS = 1.35, 2.7 -- into the pour
local FALL_SECONDS, FALL_GAP = 0.32, 0.1
local STIR_KEYS = { Enum.KeyCode.E, Enum.KeyCode.ButtonX }
local SCOOP_COLOR = Color3.fromRGB(150, 226, 196)
local RING_FULL = Color3.fromRGB(120, 230, 165)
local WHITE = Color3.fromRGB(255, 255, 255)

local CUP, TRAY = ScoopLayout.CUP, ScoopLayout.TRAY
local TILTED = CFrame.Angles(math.rad(-115), 0, 0)
local HANDLE = CFrame.Angles(0, math.rad(-22), math.rad(24)) -- to the right and up
-- Where the spoon is, seconds into the pour.
local POUR_PATH: { { at: number, place: CFrame } } = {
	{ at = 0, place = CFrame.new(CUP + Vector3.new(0, 0.1, 0)) * HANDLE },
	{ at = 0.55, place = CFrame.new(CUP + Vector3.new(0.2, 1.7, 0.4)) },
	{ at = 1.2, place = CFrame.new(TRAY + Vector3.new(0, 1.7, 0)) },
	{ at = 1.6, place = CFrame.new(TRAY + Vector3.new(0, 1.7, 0)) * TILTED },
	{ at = 2.1, place = CFrame.new(TRAY + Vector3.new(0, 1.9, 0)) * TILTED },
	{ at = POUR_SECONDS, place = ScoopLayout.SPOON },
}

local ScoopView = {}

local function smooth(share: number): number
	return share * share * (3 - 2 * share)
end

local function spoonAt(time: number): CFrame
	for index = 2, #POUR_PATH do
		local from, to = POUR_PATH[index - 1], POUR_PATH[index]
		if time < to.at then
			return from.place:Lerp(to.place, smooth((time - from.at) / (to.at - from.at)))
		end
	end
	return ScoopLayout.SPOON
end

-- "2x Lemon Tart  ·  Mint Cupcake"
function ScoopView.describe(candies: { Types.Candy }): string
	local counts: { [string]: number } = {}
	local names = {}
	for _, candy in candies do
		local sweet = Sweets.find(candy.key)
		local name = if sweet then sweet.name else candy.key
		if not counts[name] then
			table.insert(names, name)
		end
		counts[name] = (counts[name] or 0) + 1
	end
	for index, name in names do
		names[index] = if counts[name] > 1 then `{counts[name]}x {name}` else name
	end
	return table.concat(names, "  ·  ")
end

local function colorOf(candy: Types.Candy): Color3
	local sweet = Sweets.find(candy.key)
	local rgb = if sweet then sweet.color else { 255, 255, 255 }
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- onScoop asks the server for the beads.
function ScoopView.new(parent: ScreenGui, onScoop: () -> (), onClosed: () -> ()): ScoopView
	parent.Enabled = false
	local function button(name: string, text: string, anchor: Vector2, at: UDim2, size: UDim2)
		local panel = Widgets.panel(name, anchor, at, size, parent)
		local new = Widgets.button("Button", UDim2.new(), UDim2.fromScale(1, 1), panel, 24)
		new.Font = Enum.Font.FredokaOne
		new.Text = text
		return panel, new
	end
	local leavePanel, leave = button(
		"Leave",
		"Leave",
		Vector2.new(0, 1),
		UDim2.new(0, 20, 1, -20),
		UDim2.fromOffset(120, 48)
	)
	leave.BackgroundColor3 = Widgets.Colors.Panel
	leave.TextColor3 = Widgets.Colors.Text
	local scoopPanel, scoop = button(
		"Scoop",
		"Scoop!",
		Vector2.new(1, 1),
		UDim2.new(1, -24, 1, -20),
		UDim2.fromOffset(210, 84)
	)
	scoop.BackgroundColor3 = SCOOP_COLOR
	scoop.TextColor3 = Widgets.Colors.Text
	scoop.TextSize = 36

	local hintPanel = Widgets.panel(
		"Hint",
		Vector2.new(0.5, 1),
		UDim2.new(0.5, 0, 1, -24),
		UDim2.fromOffset(560, 56),
		parent
	)
	local hint = Widgets.label("Text", UDim2.new(), UDim2.fromScale(1, 1), hintPanel, 22)
	hint.Font = Enum.Font.FredokaOne
	hint.TextXAlignment = Enum.TextXAlignment.Center

	local ring: { Frame } = {}
	for index = 1, RING_DOTS do
		local dot = Instance.new("Frame")
		dot.Name = "RingDot"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BorderSizePixel = 0
		dot.Visible = false
		dot.Parent = parent
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = dot
		ring[index] = dot
	end

	local phase: Phase = "Look"
	local phaseTime = 0
	local origin: CFrame? = nil -- nil while closed
	local house: Instance? = nil
	local progress = 0
	local stirred = 0 -- the angle of the spoon in the cup
	local lastAngle: number? = nil
	local candies: { Types.Candy } = {}
	local pouring: { Part } = {}
	local beadHomes: { [BasePart]: CFrame } = {}
	local loop: RBXScriptConnection? = nil

	local function spoonModel(): Model?
		local station = house and house:FindFirstChild("ScoopStation")
		return station and station:FindFirstChild("Spoon") :: Model?
	end

	local function moveSpoon(place: CFrame)
		local spoon = spoonModel()
		if spoon and origin then
			spoon:PivotTo(origin * place)
		end
	end

	-- The beads of the order, which the server puts in the tray at once.
	local function setTrayHidden(isHidden: boolean)
		local tray = house and house:FindFirstChild("Tray")
		for _, item in if tray then tray:GetDescendants() else {} do
			if item:IsA("BasePart") then
				item.LocalTransparencyModifier = if isHidden then 1 else 0
			elseif item:IsA("Sparkles") then
				item.Enabled = not isHidden
			end
		end
	end

	local function clearPouring()
		for _, bead in pouring do
			bead:Destroy()
		end
		table.clear(pouring)
	end

	local function setPhase(new: Phase)
		phase, phaseTime = new, 0
		scoopPanel.Visible = new == "Look"
		leavePanel.Visible = new == "Look" or new == "Stir"
		hintPanel.Visible = new == "Stir" or new == "Done"
		for _, dot in ring do
			dot.Visible = new == "Stir" or new == "Wait"
		end
		if new == "Stir" then
			progress, lastAngle = 0, nil
			hint.Text = "Draw circles to stir! (or hold E)"
		elseif new == "Done" then
			hint.Text = ScoopView.describe(candies)
		end
		if origin then
			local isNear = new == "Stir" or new == "Wait"
			local view = if isNear then ScoopLayout.CUP_VIEW else ScoopLayout.FAR_VIEW
			CloseUp.show(origin * view)
		end
	end

	local function close()
		if not origin then
			return
		end
		moveSpoon(ScoopLayout.SPOON)
		setTrayHidden(false)
		clearPouring()
		for bead, home in beadHomes do
			bead.CFrame = home
		end
		table.clear(beadHomes)
		if loop then
			loop:Disconnect()
			loop = nil
		end
		origin, house = nil, nil
		parent.Enabled = false
		CloseUp.stop()
		onClosed()
	end

	local function drawRing(camera: Camera, base: CFrame)
		local scale = camera.ViewportSize.Y / 640
		for index, dot in ring do
			local angle = index / RING_DOTS * 2 * math.pi - math.pi / 2
			local rim = CUP
				+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * RING_RADIUS
				+ Vector3.new(0, 0.5, 0)
			local at = camera:WorldToViewportPoint(base * rim)
			dot.Position = UDim2.fromOffset(at.X, at.Y)
			dot.Size = UDim2.fromOffset(17 * scale, 17 * scale)
			dot.BackgroundColor3 = if index / RING_DOTS <= progress then RING_FULL else WHITE
		end
	end

	-- The angle of the mouse or finger around the cup, as seen on the screen.
	local function pointerAngle(camera: Camera, base: CFrame, pointer: Vector2): number
		local middle = camera:WorldToViewportPoint(base * CUP)
		return math.atan2(pointer.Y - middle.Y, pointer.X - middle.X)
	end

	-- All beads follow the spoon round, the ones in the middle fastest.
	local function swirl(base: CFrame)
		local cup = house and house:FindFirstChild("Cup")
		local beads = cup and cup:FindFirstChild("Beads")
		for _, bead in if beads then beads:GetChildren() else {} do
			if bead:IsA("BasePart") then
				local home = beadHomes[bead] or bead.CFrame
				beadHomes[bead] = home
				local offset = base:PointToObjectSpace(home.Position) - CUP
				local turn = stirred * (1 - 0.35 * offset.Magnitude / ScoopLayout.CUP_RADIUS)
				local at = CFrame.Angles(0, -turn, 0) * offset
				bead.CFrame = base * CFrame.new(CUP + at)
			end
		end
	end

	local function stir(delta: number, base: CFrame)
		local camera = Workspace.CurrentCamera
		if phase == "Stir" then
			local touches = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
			if not touches then
				local angle = pointerAngle(camera, base, UserInputService:GetMouseLocation())
				if lastAngle then
					progress = Stir.move(progress, lastAngle, angle)
					stirred += Stir.between(lastAngle, angle)
				end
				lastAngle = angle
			end
			for _, key in STIR_KEYS do
				local isDown = if key == Enum.KeyCode.ButtonX
					then UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, key)
					else UserInputService:IsKeyDown(key)
				if isDown then
					progress = Stir.hold(progress, delta)
					stirred += delta * 7
				end
			end
			if progress >= 1 then
				setPhase("Wait")
				onScoop()
			end
		elseif phaseTime > WAIT_SECONDS then
			setPhase("Stir")
		end
		local around = Vector3.new(math.cos(stirred), 0, math.sin(stirred)) * 0.75
		moveSpoon(CFrame.new(CUP + around + Vector3.new(0, 0.28, 0)) * HANDLE)
		swirl(base)
		drawRing(camera, base)
	end

	local function inSpoon(index: number): Vector3
		local angle = index * 2.4
		local out = if #candies == 1 then 0 else 0.34
		return Vector3.new(math.cos(angle) * out, 0.42 + index * 0.04, math.sin(angle) * out)
	end

	local function pour(base: CFrame)
		moveSpoon(spoonAt(phaseTime))
		local allLanded = true
		for index, bead in pouring do
			local starts = TILT_AT + (index - 1) * FALL_GAP
			local share = math.clamp((phaseTime - starts) / FALL_SECONDS, 0, 1)
			local held = spoonAt(math.min(phaseTime, starts)) * inSpoon(index)
			local place = held:Lerp(ScoopLayout.trayBead(index), share)
			-- Falls faster and faster.
			local y = held.Y + (ScoopLayout.trayBead(index).Y - held.Y) * share * share
			bead.CFrame = base * CFrame.new(place.X, y, place.Z)
			allLanded = allLanded and share == 1
		end
		setTrayHidden(not allLanded)
		if allLanded then
			clearPouring()
		end
		if phaseTime > POUR_SECONDS then
			setPhase("Done")
		end
	end

	local function step(delta: number)
		local base = origin
		if not base then
			return
		end
		phaseTime += delta
		local isOver = phase == "Done" and phaseTime > DONE_SECONDS
		if isOver or not house or not house.Parent then
			close()
		elseif phase == "Stir" or phase == "Wait" then
			stir(delta, base)
		elseif phase == "Pour" then
			pour(base)
		end
	end

	leave.Activated:Connect(close)
	scoop.Activated:Connect(function()
		if origin and phase == "Look" then
			setPhase("Stir")
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, isTaken: boolean)
		if origin and phase == "Look" and not isTaken and phaseTime > 0.3 then
			if table.find(STIR_KEYS, input.KeyCode) then
				setPhase("Stir")
			end
		end
	end)
	local function touch(input: InputObject)
		local base = origin
		if base and phase == "Stir" and input.UserInputType == Enum.UserInputType.Touch then
			local inset = GuiService:GetGuiInset()
			local pointer = Vector2.new(input.Position.X, input.Position.Y) + inset
			local angle = pointerAngle(Workspace.CurrentCamera, base, pointer)
			if lastAngle and input.UserInputState == Enum.UserInputState.Change then
				progress = Stir.move(progress, lastAngle, angle)
				stirred += Stir.between(lastAngle, angle)
			end
			lastAngle = angle
		end
	end
	UserInputService.TouchStarted:Connect(touch)
	UserInputService.TouchMoved:Connect(touch)

	return {
		open = function(newHouse: Instance)
			local station = newHouse:FindFirstChild("ScoopStation")
			if origin or not station or not station:IsA("Model") then
				return
			end
			house = newHouse
			origin = station:GetPivot()
			stirred = 0
			parent.Enabled = true
			setPhase("Look")
			loop = RunService.RenderStepped:Connect(step)
		end,
		close = close,
		isOpen = function(): boolean
			return origin ~= nil
		end,
		update = function(order: Types.Order?)
			if not origin then
				return
			end
			if not order then
				close()
			elseif order.stage == "Gather" and phase ~= "Pour" and phase ~= "Done" then
				candies = order.candies
				clearPouring()
				for index, candy in candies do
					local bead = Instance.new("Part")
					bead.Name = "PouredBead"
					bead.Shape = Enum.PartType.Ball
					bead.Size = Vector3.one * ScoopLayout.BEAD
					bead.Color = colorOf(candy)
					bead.Material = Enum.Material.SmoothPlastic
					bead.Anchored = true
					bead.CanCollide = false
					bead.CanQuery = false
					bead.CFrame = (origin :: CFrame) * CFrame.new(CUP)
					bead.Parent = Workspace
					pouring[index] = bead
				end
				setPhase("Pour")
			end
		end,
	}
end

return ScoopView
