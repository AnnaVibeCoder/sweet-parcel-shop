--!strict
-- Small building blocks shared by everything the server builds.

local Parts = {}

function Parts.block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- An upright cylinder; cf is its middle. Roblox cylinders lie along X, so this stands them up.
function Parts.disc(
	parent: Instance,
	name: string,
	width: number,
	height: number,
	cf: CFrame,
	color: Color3
): Part
	local at = cf * CFrame.Angles(0, 0, math.rad(90))
	local part = Parts.block(parent, name, Vector3.new(height, width, width), at, color)
	part.Shape = Enum.PartType.Cylinder
	return part
end

function Parts.group(name: string, class: "Model" | "Folder", parent: Instance): any
	local instance = Instance.new(class :: any)
	instance.Name = name
	instance.Parent = parent
	return instance
end

-- Writes text on the +Z side of a part.
function Parts.sign(parent: BasePart, text: string, color: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.Parent = parent
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = color
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	return label
end

return Parts
