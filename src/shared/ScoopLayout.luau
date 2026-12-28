--!strict
-- Where things are at the scooping station, measured from the middle of its foot; the front
-- faces +Z. The server builds with these numbers, and clients move the spoon and camera by them.

local ScoopLayout = {}

ScoopLayout.TOP = 3.1 -- height of the counter
ScoopLayout.CUP = Vector3.new(-3, 5.35, 0) -- the middle of the beads in the big cup
ScoopLayout.CUP_RADIUS = 1.75 -- of the space for the beads
ScoopLayout.RIM_RADIUS = 2.15
ScoopLayout.TRAY = Vector3.new(1.6, 3.4, 1) -- the middle of the tray's floor
ScoopLayout.BEAD = 0.62 -- width of a scooped bead

-- The spoon's pivot is the middle of its bowl, and its handle points along +X.
ScoopLayout.SPOON = CFrame.new(4.75, 3.3, -1.1) * CFrame.Angles(0, math.rad(-80), 0)

-- Looking at the whole station, and down into the cup.
ScoopLayout.FAR_VIEW = CFrame.lookAt(Vector3.new(0.3, 9.4, 9.2), Vector3.new(0.1, 5, 0))
ScoopLayout.CUP_VIEW = CFrame.lookAt(Vector3.new(-2.2, 11.2, 4.6), Vector3.new(-2.2, 5.2, 0))

local TRAY_COLUMNS = 3

-- Where a scooped bead lies in the tray.
function ScoopLayout.trayBead(index: number): Vector3
	local column = (index - 1) % TRAY_COLUMNS
	local row = (index - 1) // TRAY_COLUMNS
	local offset = Vector3.new((column - 1) * 1.1, ScoopLayout.BEAD / 2, (row - 0.5) * 0.9)
	return ScoopLayout.TRAY + offset
end

return ScoopLayout
