--!strict
-- Flies the camera to something the player is using, such as the computer, and back afterwards.
-- Meanwhile the player stands still and is hidden, so they are not in front of it.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local STEP_NAME = "CloseUp"
local SPEED = 7
local FIELD_OF_VIEW = 50

local CloseUp = {}

local goal: CFrame? = nil
local oldFieldOfView = 70
local oldView: CFrame? = nil
local root: BasePart? = nil

local function setCharacterHidden(isHidden: boolean)
	local character = Players.LocalPlayer.Character
	for _, item in if character then character:GetDescendants() else {} do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.LocalTransparencyModifier = if isHidden then 1 else 0
		end
	end
end

-- Call it again to move on to another view.
function CloseUp.show(view: CFrame)
	local isNew = goal == nil
	goal = view
	if not isNew then
		return
	end
	oldFieldOfView = Workspace.CurrentCamera.FieldOfView
	oldView = Workspace.CurrentCamera.CFrame
	ProximityPromptService.Enabled = false
	local character = Players.LocalPlayer.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	if part and part:IsA("BasePart") then
		part.Anchored = true
		root = part
	end
	RunService:BindToRenderStep(
		STEP_NAME,
		Enum.RenderPriority.Camera.Value + 2, -- after HouseCamera
		function(delta: number)
			local camera = Workspace.CurrentCamera
			local share = 1 - math.exp(-delta * SPEED)
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = camera.CFrame:Lerp(goal :: CFrame, share)
			camera.FieldOfView += (FIELD_OF_VIEW - camera.FieldOfView) * share
			setCharacterHidden(true)
		end
	)
end

function CloseUp.stop()
	if not goal then
		return
	end
	goal = nil
	RunService:UnbindFromRenderStep(STEP_NAME)
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = oldFieldOfView
	if oldView then
		camera.CFrame = oldView -- or the player would go on looking down
	end
	ProximityPromptService.Enabled = true
	setCharacterHidden(false)
	if root then
		root.Anchored = false
		root = nil
	end
end

return CloseUp
