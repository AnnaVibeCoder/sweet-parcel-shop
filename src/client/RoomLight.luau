--!strict
-- Sets the mood light the player equipped. Only they see it; friends keep their own.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Styles = require(ReplicatedStorage.Shared.Config.Styles)
local Types = require(ReplicatedStorage.Shared.Types)

local FADE = TweenInfo.new(1)

local RoomLight = {}

local shown: string? = nil

local function color(rgb: Types.Color): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

function RoomLight.show(equipped: { [string]: string })
	local style = Styles.equipped("Room", equipped)
	local light = style.light
	if not light or shown == style.key then
		return
	end
	shown = style.key
	Lighting.ClockTime = light.clock -- fading this would spin the sun across the sky
	TweenService:Create(Lighting, FADE, {
		Brightness = light.brightness,
		Ambient = color(light.ambient),
		OutdoorAmbient = color(light.ambient),
	}):Play()
	local tint = Lighting:FindFirstChild("Tint") -- made in default.project.json
	if tint then
		TweenService:Create(tint, FADE, { TintColor = color(light.tint) }):Play()
	end
end

return RoomLight
