--!strict
-- Rounder shapes for detailed furniture, made of simple parts. Nothing here is bumped into or
-- catches clicks. Every place is measured from the origin the kit was made with.

local Parts = require(script.Parent.Parts)

export type Kit = {
	add: (name: string, size: Vector3, at: CFrame, color: Color3) -> Part,
	-- An upright disc.
	disc: (name: string, width: number, height: number, at: CFrame, color: Color3) -> Part,
	-- A disc whose flat side faces +Z.
	face: (name: string, width: number, depth: number, at: CFrame, color: Color3) -> Part,
	ball: (name: string, width: number, at: CFrame, color: Color3) -> Part,
	egg: (name: string, size: Vector3, at: CFrame, color: Color3) -> Part,
	-- A block with round corners, seen from +Z.
	slab: (name: string, size: Vector3, radius: number, at: CFrame, color: Color3) -> (),
	heart: (size: number, at: CFrame, color: Color3) -> (), -- faces +Z
}

local Shapes = {}

function Shapes.turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

function Shapes.new(parent: Instance, origin: CFrame): Kit
	local function decorate(part: Part): Part
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		return part
	end
	local function add(name: string, size: Vector3, at: CFrame, color: Color3): Part
		return decorate(Parts.block(parent, name, size, origin * at, color))
	end
	local function disc(
		name: string,
		width: number,
		height: number,
		at: CFrame,
		color: Color3
	): Part
		return decorate(Parts.disc(parent, name, width, height, origin * at, color))
	end
	local function face(name: string, width: number, depth: number, at: CFrame, color: Color3): Part
		return disc(name, width, depth, at * Shapes.turn(90, 0, 0), color)
	end

	return {
		add = add,
		disc = disc,
		face = face,
		ball = function(name: string, width: number, at: CFrame, color: Color3): Part
			local part = add(name, Vector3.one * width, at, color)
			part.Shape = Enum.PartType.Ball
			return part
		end,
		egg = function(name: string, size: Vector3, at: CFrame, color: Color3): Part
			local part = add(name, size, at, color)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
			return part
		end,
		slab = function(name: string, size: Vector3, radius: number, at: CFrame, color: Color3)
			add(name, size - Vector3.new(radius * 2, 0, 0), at, color)
			add(name, size - Vector3.new(0, radius * 2, 0), at, color)
			for _, x in { -1, 1 } do
				for _, y in { -1, 1 } do
					local corner =
						CFrame.new(x * (size.X / 2 - radius), y * (size.Y / 2 - radius), 0)
					face(name, radius * 2, size.Z, at * corner, color)
				end
			end
		end,
		heart = function(size: number, at: CFrame, color: Color3)
			add("Heart", Vector3.new(size, size, 0.06), at * Shapes.turn(0, 0, 45), color)
			for _, side in { -1, 1 } do
				local half = CFrame.new(side * size * 0.354, size * 0.354, 0)
				face("Heart", size, 0.06, at * half, color)
			end
		end,
	}
end

return Shapes
