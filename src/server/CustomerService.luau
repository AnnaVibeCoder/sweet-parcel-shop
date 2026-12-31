--!strict
-- Who orders a parcel: the player's friends on Roblox, and the other players on this server.
-- When there are none left to ask, OrderLogic makes customers up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local MOST_FRIENDS = 200
local ATTEMPTS = 3
local REMEMBERED = 8 -- customers who do not come again right away

local CustomerService = {}

local friends: { [Player]: { Types.Guest } } = {}
local recent: { [Player]: { number } } = {}
local random = Random.new()

local function loadFriends(userId: number): { Types.Guest }
	local list: { Types.Guest } = {}
	local pages = Players:GetFriendsAsync(userId)
	while true do
		for _, friend in pages:GetCurrentPage() :: { any } do
			table.insert(list, { userId = friend.Id, name = friend.DisplayName, kind = "Friend" })
		end
		if pages.IsFinished or #list >= MOST_FRIENDS then
			return list
		end
		pages:AdvanceToNextPageAsync()
	end
end

-- Yields while Roblox looks up the friends. Without them, the other customers still come.
function CustomerService.addPlayer(player: Player)
	friends[player], recent[player] = {}, {}
	for attempt = 1, ATTEMPTS do
		local ok, result = pcall(loadFriends, player.UserId)
		if not friends[player] then
			return -- left while loading
		elseif ok then
			friends[player] = result :: { Types.Guest }
			return
		end
		warn(`[SweetParcel] loading friends failed (try {attempt}): {result}`)
		task.wait(2 ^ attempt)
	end
end

function CustomerService.removePlayer(player: Player)
	friends[player], recent[player] = nil, nil
end

local function shuffle(list: { Types.Guest })
	for index = #list, 2, -1 do
		local other = random:NextInteger(1, index)
		list[index], list[other] = list[other], list[index]
	end
end

-- The next customer comes first in the list, and then others for the wrong labels. Empty when
-- everybody is waiting for a parcel already. waiting: names on the player's board.
function CustomerService.guests(player: Player, waiting: { [string]: boolean }): { Types.Guest }
	local known: { [number]: boolean } = { [player.UserId] = true }
	local seen = recent[player] or {}
	local groups: { { Types.Guest } } = { {}, {} }
	local later: { Types.Guest } = {}
	local function add(guest: Types.Guest, group: { Types.Guest })
		if known[guest.userId] or guest.name == "" then
			return
		end
		known[guest.userId] = true
		if not waiting[guest.name] then
			table.insert(if table.find(seen, guest.userId) then later else group, guest)
		end
	end
	for _, friend in friends[player] or {} do
		add(friend, groups[1])
	end
	for _, other in Players:GetPlayers() do
		add({ userId = other.UserId, name = other.DisplayName, kind = "Player" }, groups[2])
	end
	-- Players here are few and friends are many, so each group gets its turn.
	if random:NextInteger(1, 2) == 1 then
		groups[1], groups[2] = groups[2], groups[1]
	end
	local list = {}
	for _, group in { groups[1], groups[2], later } do
		shuffle(group)
		table.move(group, 1, #group, #list + 1, list)
	end
	local first = list[1]
	if first and recent[player] then
		table.insert(seen, first.userId)
		if #seen > REMEMBERED then
			table.remove(seen, 1)
		end
	end
	return list
end

return CustomerService
