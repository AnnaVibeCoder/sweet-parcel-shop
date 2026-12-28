--!strict
-- Placeholder sounds that ship with Roblox. To use your own, upload audio to Roblox and
-- replace an id below with "rbxassetid://<number>".

local SoundService = game:GetService("SoundService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

type Setup = { id: string, pitch: number }

local CLICK = "rbxasset://sounds/volume_slider.ogg"
local THUD = "rbxasset://sounds/action_jump_land.mp3"
local SPLASH = "rbxasset://sounds/impact_water.mp3"

local SETUPS: { [Types.NoticeKind]: Setup } = {
	Scoop = { id = SPLASH, pitch = 1.8 },
	Pack = { id = CLICK, pitch = 1.2 },
	Wrap = { id = THUD, pitch = 1.4 },
	Mistake = { id = CLICK, pitch = 0.6 },
	Shipped = { id = CLICK, pitch = 1.7 },
	Info = { id = CLICK, pitch = 1 },
}

local sounds: { [string]: Sound } = {}
for kind, setup in SETUPS do
	local sound = Instance.new("Sound")
	sound.Name = kind
	sound.SoundId = setup.id
	sound.PlaybackSpeed = setup.pitch
	sound.Volume = 0.5
	sound.Parent = SoundService
	sounds[kind] = sound
end

local Sounds = {}

local isOn = true

function Sounds.setOn(on: boolean)
	isOn = on
end

function Sounds.play(kind: Types.NoticeKind)
	local sound = sounds[kind]
	if sound and isOn then
		sound:Play()
	end
end

return Sounds
