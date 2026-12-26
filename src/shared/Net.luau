--!strict
-- The only place remotes are named, created, looked up and type-checked.

local Types = require("./Types")

export type RemoteName =
	"SwapRequest"
	| "LabelRequest"
	| "BuyRequest"
	| "EquipRequest"
	| "TakeRequest"
	| "ClaimRequest"
	| "OrderUpdate"
	| "BoardOpen"
	| "ProfileUpdate"
	| "Notice"

local REMOTE_NAMES: { RemoteName } = {
	"SwapRequest",
	"LabelRequest",
	"BuyRequest",
	"EquipRequest",
	"TakeRequest",
	"ClaimRequest", -- carries nothing
	"OrderUpdate",
	"BoardOpen", -- the player clicked their computer
	"ProfileUpdate",
	"Notice",
}
local FOLDER_NAME = "Remotes"
local MAX_TEXT_LENGTH = 64
local MAX_CANDIES = 20
local MAX_PRICE = 1_000_000

local Net = {}

-- Server only. Call once, before anything else uses remotes.
function Net.createRemotes()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in REMOTE_NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = game:GetService("ReplicatedStorage")
end

function Net.getRemote(name: RemoteName): RemoteEvent
	local folder = game:GetService("ReplicatedStorage"):WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name) :: RemoteEvent
end

local function asText(value: unknown): string?
	if type(value) == "string" and #value > 0 and #value <= MAX_TEXT_LENGTH then
		return value
	end
	return nil
end

function Net.parseSwap(payload: unknown): number?
	-- NaN fails the % test.
	if
		type(payload) == "number"
		and payload % 1 == 0
		and payload >= 1
		and payload <= MAX_CANDIES
	then
		return payload
	end
	return nil
end

-- The id of an order on the board.
function Net.parseTake(payload: unknown): string?
	return asText(payload)
end

-- The style key to use.
function Net.parseEquip(payload: unknown): string?
	return asText(payload)
end

function Net.parseLabel(payload: unknown): string?
	return asText(payload)
end

function Net.parseBuy(payload: unknown): Types.BuyRequest?
	if type(payload) ~= "table" then
		return nil
	end
	local request = payload :: { [string]: unknown }
	local key = asText(request.key)
	local kind: Types.BuyKind? = if request.kind == "Upgrade"
		then "Upgrade"
		elseif request.kind == "Sweet" then "Sweet"
		elseif request.kind == "Style" then "Style"
		elseif request.kind == "Helper" then "Helper"
		else nil
	local price = request.price
	if not key or not kind or type(price) ~= "number" then
		return nil
	end
	-- Written so that NaN fails too.
	if not (price >= 0 and price <= MAX_PRICE) then
		return nil
	end
	return { kind = kind, key = key, price = price }
end

return Net
