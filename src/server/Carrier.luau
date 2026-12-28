--!strict
-- What a player carries: the treats they took from the shelves, or the finished parcel. It hangs
-- on their character, so everyone sees it; clients lift the arms (see CarryMotion).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemModels = require(script.Parent.ItemModels)
local ParcelModels = require(ReplicatedStorage.Shared.ParcelModels)
local Parts = require(script.Parent.Parts)
local ShopModels = require(ReplicatedStorage.Shared.ShopModels)
local Styles = require(ReplicatedStorage.Shared.Config.Styles)
local Tags = require(ReplicatedStorage.Shared.Tags)

local NAME = "Carried"
local TREAT_SIZE, TREAT_GAP, PER_ROW = 0.55, 1, 3
local PARCEL_SIZE = 0.5
-- From the middle of the player; -Z is in front of them.
local PLATE = CFrame.new(0, -0.45, -2)
local PARCEL = CFrame.new(0, -0.5, -2)
local FLIGHT_STEPS, STEP_SECONDS = 9, 0.045
local WHITE = Color3.fromRGB(255, 252, 250)

local Carrier = {}

local function start(character: Model): (Model?, CFrame?)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil, nil
	end
	local model = Parts.group(NAME, "Model", root.Parent :: Instance) :: Model
	return model, root.CFrame
end

-- Hangs the parts on the character.
local function attach(model: Model, character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
			part.Anchored = false
		end
	end
	model:AddTag(Tags.Carried)
end

local function resize(model: Instance, middle: CFrame, share: number)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local place = middle:ToObjectSpace(part.CFrame)
			part.Size *= share
			part.CFrame = middle * (place + place.Position * (share - 1))
		end
	end
end

function Carrier.clear(character: Instance)
	local old = character:FindFirstChild(NAME)
	if old then
		old:Destroy()
	end
end

-- keys are the treats, in the order they were taken.
function Carrier.showTreats(character: Model, keys: { string })
	Carrier.clear(character)
	local model, root = start(character)
	if not model or not root then
		return
	end
	local rows = math.ceil(#keys / PER_ROW)
	local size = Vector3.new(PER_ROW * TREAT_GAP + 0.3, 0.12, rows * TREAT_GAP + 0.2)
	local plate = root * PLATE
	Parts.block(model, "Plate", size, plate, WHITE)
	for index, key in keys do
		local row = (index - 1) // PER_ROW
		local inRow = math.min(PER_ROW, #keys - row * PER_ROW)
		local x = ((index - 1) % PER_ROW - (inRow - 1) / 2) * TREAT_GAP
		local z = (row - (rows - 1) / 2) * TREAT_GAP
		ItemModels.build(key, plate * CFrame.new(x, 0.06, z), TREAT_SIZE, model)
	end
	attach(model, character)
end

function Carrier.showParcel(character: Model, customer: string, box: Color3, tape: Styles.Style)
	Carrier.clear(character)
	local model, root = start(character)
	if not model or not root then
		return
	end
	local base = root * PARCEL
	ShopModels.copy("Box", base, model, nil, { card = box })
	ParcelModels.lid(model, base, box, 0)
	ParcelModels.tape(model, base, tape, 1)
	ParcelModels.label(model, base, customer)
	resize(model, base, PARCEL_SIZE)
	attach(model, character)
end

-- The parcel leaves the player's hands and shrinks into the slot. Yields.
function Carrier.post(character: Model, slot: CFrame, parent: Instance)
	local model = character:FindFirstChild(NAME)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not model or not root or not root:IsA("BasePart") then
		return
	end
	local at = root.CFrame * PARCEL
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = parent
	for step = 1, FLIGHT_STEPS do
		local share = step / FLIGHT_STEPS
		local arc = Vector3.new(0, math.sin(share * math.pi) * 0.8, 0)
		local goal = (root.CFrame * PARCEL):Lerp(slot, share) + arc
		local move = goal * at:Inverse()
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CFrame = move * part.CFrame
			end
		end
		resize(model, goal, 0.87)
		at = goal
		task.wait(STEP_SECONDS)
	end
	model:Destroy()
end

return Carrier
