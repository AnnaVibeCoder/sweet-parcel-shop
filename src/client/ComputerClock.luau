--!strict
-- Shows the player's own time on every computer in the street.

local Street = require(script.Parent.Street)

local ComputerClock = {}

function ComputerClock.tick()
	local time = os.date("%H:%M") :: string
	for _, house in Street.houses() do
		local computer = house:FindFirstChild("Computer")
		local clock = computer and computer:FindFirstChild("Clock", true)
		if clock and clock:IsA("TextLabel") then
			clock.Text = time
		end
	end
end

return ComputerClock
