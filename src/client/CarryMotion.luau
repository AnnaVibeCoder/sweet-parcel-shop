--!strict
-- Lifts the arms of everyone who carries something. Just for show, so clients do it.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Tags = require(ReplicatedStorage.Shared.Tags)

local LIFT = CFrame.Angles(math.rad(62), 0, 0)
-- The upper arms and their joints, for both kinds of Roblox bodies.
local JOINTS = {
	{ limb = "RightUpperArm", joint = "RightShoulder", lifted = LIFT },
	{ limb = "LeftUpperArm", joint = "LeftShoulder", lifted = LIFT },
	{ limb = "Torso", joint = "Right Shoulder", lifted = CFrame.Angles(0, 0, math.rad(62)) },
	{ limb = "Torso", joint = "Left Shoulder", lifted = CFrame.Angles(0, 0, math.rad(-62)) },
}

local CarryMotion = {}

function CarryMotion.start()
	-- After the animations of the frame, which would put the arms down again.
	RunService.PreSimulation:Connect(function()
		for _, carried in CollectionService:GetTagged(Tags.Carried) do
			local character = carried.Parent
			for _, setup in if character then JOINTS else {} do
				local limb = (character :: Instance):FindFirstChild(setup.limb)
				local joint = limb and limb:FindFirstChild(setup.joint)
				if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
					(joint :: any).Transform = setup.lifted
				end
			end
		end
	end)
end

return CarryMotion
