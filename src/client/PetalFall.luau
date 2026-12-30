--!strict
-- Now and then a few petals let go of a blossom tree near the player, sway down, and lie on the
-- grass for a moment. Just for show, so every client has its own.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PAUSE_LOW, PAUSE_HIGH = 1, 2.6 -- seconds from one flurry to the next
local FLURRY_LOW, FLURRY_HIGH = 6, 11 -- petals
local MOST = 64 -- petals at once
local NEAR = 75 -- studs from the camera to a tree that may lose petals
local SPEED = 1.7 -- studs a second
local GROUND = 0.22 -- just above the lawn and the stones
local LIE, FADE = 3, 1 -- seconds on the ground, and to vanish there
local SIZE = Vector3.new(0.85, 0.1, 0.62)
local COLORS = {
	Color3.fromRGB(255, 120, 178),
	Color3.fromRGB(255, 155, 202),
	Color3.fromRGB(255, 200, 224),
}

export type Petal = {
	from: Vector3, -- where it let go
	sway: number, -- studs to each side
	phase: number, -- so that no two move alike
	drift: Vector3, -- studs a second, with the wind
}
type Falling = { petal: Petal, part: Part, startedAt: number }

local PetalFall = {}

-- Where a petal is, and how much it has faded, from 0 to 1. nil when it is gone.
function PetalFall.at(petal: Petal, seconds: number): (CFrame?, number)
	local landing = math.max(0, petal.from.Y - GROUND) / SPEED
	if seconds > landing + LIE + FADE then
		return nil, 1
	end
	local flying = math.min(seconds, landing)
	-- It lets go and lands gently: the swaying grows at first and ends on the ground.
	local ease = math.min(1, flying / 1.2, (landing - flying) / 1.2)
	local swing = flying * 1.9 + petal.phase
	local place = petal.from
		+ petal.drift * flying
		+ Vector3.new(math.sin(swing), 0, math.cos(swing * 0.7)) * petal.sway * ease
		- Vector3.new(0, SPEED * flying, 0)
	local lean = math.cos(swing) * 0.7 * ease
	local turn = CFrame.Angles(lean, petal.phase + flying * 0.9, lean * 0.6)
	return CFrame.new(place) * turn, math.clamp((seconds - landing - LIE) / FADE, 0, 1)
end

local function newPart(): Part
	local part = Instance.new("Part")
	part.Name = "Petal"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false -- never in the way of a click
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = SIZE
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- The crowns of all trees. The garden never changes, but may arrive in pieces.
local function findCrowns(): { BasePart }
	local crowns: { BasePart } = {}
	local garden = Workspace:FindFirstChild("Garden")
	for _, item in if garden then garden:GetDescendants() else {} do
		if item.Name == "blossom_core" and item:IsA("BasePart") then
			table.insert(crowns, item)
		end
	end
	return crowns
end

function PetalFall.start()
	local folder = Instance.new("Folder")
	folder.Name = "Petals"
	folder.Parent = Workspace
	local random = Random.new()
	local falling: { Falling } = {}
	local spare: { Part } = {}
	local crowns: { BasePart } = {}
	local nextFlurry, nextSearch = 0, 0

	local function drop(crown: BasePart, now: number)
		local angle = random:NextNumber(0, 2 * math.pi)
		local out = random:NextNumber(0.5, 1.1) * crown.Size.X / 2
		local offset =
			Vector3.new(math.cos(angle) * out, -crown.Size.Y * 0.25, math.sin(angle) * out)
		local part = table.remove(spare) or newPart()
		part.Color = COLORS[random:NextInteger(1, #COLORS)]
		part.Transparency = 1 -- until it has its place
		part.Parent = folder
		table.insert(falling, {
			part = part,
			startedAt = now + random:NextNumber(0, 1.5),
			petal = {
				from = crown.Position + offset,
				sway = random:NextNumber(0.6, 1.4),
				phase = random:NextNumber(0, 2 * math.pi),
				drift = Vector3.new(random:NextNumber(0.1, 0.4), 0, random:NextNumber(-0.1, 0.25)),
			},
		})
	end

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now >= nextSearch then
			nextSearch = now + 10
			crowns = findCrowns()
		end
		if now >= nextFlurry then
			nextFlurry = now + random:NextNumber(PAUSE_LOW, PAUSE_HIGH)
			local eye = Workspace.CurrentCamera.CFrame
			local near = {}
			for _, crown in crowns do
				local way = crown.Position - eye.Position
				-- Only where the player looks.
				if way.Magnitude < NEAR and way.Unit:Dot(eye.LookVector) > 0.55 then
					table.insert(near, crown)
				end
			end
			if #near > 0 then
				local crown = near[random:NextInteger(1, #near)]
				for _ = 1, math.min(random:NextInteger(FLURRY_LOW, FLURRY_HIGH), MOST - #falling) do
					drop(crown, now)
				end
			end
		end
		for index = #falling, 1, -1 do
			local one = falling[index]
			local seconds = now - one.startedAt
			if seconds >= 0 then
				local place, faded = PetalFall.at(one.petal, seconds)
				if place then
					one.part.CFrame = place
					one.part.Transparency = faded
				else
					one.part.Parent = nil
					table.insert(spare, one.part)
					falling[index] = falling[#falling]
					falling[#falling] = nil
				end
			end
		end
	end)
end

return PetalFall
