--!strict
-- Shows the real houses around the garden while the player picks one. The camera floats above the
-- fountain, turns to a house, and slowly swings from side to side in front of it.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CloseUp = require(script.Parent.CloseUp)

local STEP_NAME = "HouseTour"
-- Measured from the middle of a house with a floor this wide, and grows with it. High enough to
-- look over the trees; the house ends up between the title and the buttons.
local FLOOR_WIDTH = 64.6
local DISTANCE, HEIGHT = 126, 46
local TARGET = Vector3.new(0, 15, 10)
local SWING, SWING_SECONDS = math.rad(18), 16
local FULL_ASPECT = 1.3 -- on screens narrower than this, the camera moves back

local HouseTour = {}

local floor: BasePart? = nil
local startedAt = 0

-- Where the camera is. seconds is how long this house has been shown.
function HouseTour.view(place: CFrame, width: number, aspect: number, seconds: number): CFrame
	local scale = width / FLOOR_WIDTH
	local back = scale * math.max(1, FULL_ASPECT / aspect)
	local angle = SWING * math.sin(seconds * 2 * math.pi / SWING_SECONDS)
	local from = Vector3.new(math.sin(angle) * DISTANCE, HEIGHT, math.cos(angle) * DISTANCE)
	local target = TARGET * scale
	return place * CFrame.lookAt(target + (from - TARGET) * back, target)
end

local function step()
	local size = Workspace.CurrentCamera.ViewportSize
	if floor and size.X > 0 and size.Y > 0 then
		local seconds = os.clock() - startedAt
		CloseUp.show(HouseTour.view(floor.CFrame, floor.Size.X, size.X / size.Y, seconds))
	end
end

-- Call it again for another house, or when this one was built again. A house that has not arrived
-- yet changes nothing.
function HouseTour.show(house: Instance?)
	local room = house and house:FindFirstChild("Room")
	local found = room and room:FindFirstChild("Floor")
	if not found or not found:IsA("BasePart") or found == floor then
		return
	end
	local isNew = floor == nil
	if not floor or floor.CFrame ~= found.CFrame then
		startedAt = os.clock()
	end
	floor = found
	if isNew then
		RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value, step)
	end
end

function HouseTour.stop()
	if floor then
		floor = nil
		RunService:UnbindFromRenderStep(STEP_NAME)
		CloseUp.stop()
	end
end

return HouseTour
