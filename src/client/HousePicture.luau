--!strict
-- A 3D picture of one of the houses around the garden: a copy of the real house on a round lawn.
-- Text on signs does not show in pictures like this; Roblox leaves it out.

local PARTS = { "Shell", "Room", "Fence" } -- of the house, see HouseBuilder

-- Everything here is measured for a house with a floor this wide, and grows with it.
local FLOOR_WIDTH = 53.2
local FROM, TOWARDS = Vector3.new(-44, 27, 98), Vector3.new(2, 14, 4) -- from its floor
local LAWN = Color3.fromRGB(150, 210, 140)
local PATH = Color3.fromRGB(245, 230, 215)
local SKY = Color3.fromRGB(205, 232, 250)

export type HousePicture = {
	show: (house: Instance?) -> (), -- does nothing when it already shows all of this house
	clear: () -> (),
}

local HousePicture = {}

local function countParts(house: Instance): number
	local count = 0
	for _, name in PARTS do
		local folder = house:FindFirstChild(name)
		count += if folder then #folder:GetDescendants() else 0
	end
	return count
end

local function addGround(floor: BasePart, parent: Instance)
	local scale = floor.Size.X / FLOOR_WIDTH
	local function piece(size: Vector3, at: CFrame, color: Color3): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.Size = size
		part.CFrame = floor.CFrame * at
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = parent
		return part
	end
	local under = -floor.Size.Y / 2 - 0.5
	local lawn = piece(
		Vector3.new(1, 112 * scale, 112 * scale),
		CFrame.new(0, under, 6 * scale) * CFrame.Angles(0, 0, math.rad(90)),
		LAWN
	)
	lawn.Shape = Enum.PartType.Cylinder
	local path = Vector3.new(9 * scale, 1, 39 * scale)
	piece(path, CFrame.new(0, under + 0.1, 41 * scale), PATH)
end

function HousePicture.new(position: UDim2, size: UDim2, parent: Instance): HousePicture
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Picture"
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = SKY
	frame.BorderSizePixel = 0
	frame.Ambient = Color3.fromRGB(192, 184, 188)
	frame.LightColor = Color3.fromRGB(200, 192, 182)
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame

	local shown: Instance? = nil
	local shownParts = 0

	local function clear()
		shown, shownParts = nil, 0
		for _, child in frame:GetChildren() do
			if not child:IsA("UICorner") then
				child:Destroy()
			end
		end
	end

	local function show(house: Instance?)
		local room = house and house:FindFirstChild("Room")
		local floor = room and room:FindFirstChild("Floor")
		if not house or not floor or not floor:IsA("BasePart") then
			return
		end
		-- The house can arrive in pieces, so draw it again when there is more of it.
		local count = countParts(house)
		if house == shown and count == shownParts then
			return
		end
		clear()
		shown, shownParts = house, count
		for _, name in PARTS do
			local folder = house:FindFirstChild(name)
			if folder then
				local copy = folder:Clone()
				for _, item in copy:GetDescendants() do
					if item.Name == "Glass" and item:IsA("BasePart") then
						item.Transparency = 0.35 -- warm windows, as nobody lives there yet
					end
				end
				copy.Parent = frame
			end
		end
		addGround(floor, frame)
		local place = floor.CFrame
		frame.LightDirection = (place * CFrame.new(0.5, -1, -0.9)).Position - place.Position
		local camera = Instance.new("Camera")
		camera.FieldOfView = 35
		local scale = floor.Size.X / FLOOR_WIDTH
		camera.CFrame = place * CFrame.lookAt(FROM * scale, TOWARDS * scale)
		camera.Parent = frame
		frame.CurrentCamera = camera
	end

	return { show = show, clear = clear }
end

return HousePicture
