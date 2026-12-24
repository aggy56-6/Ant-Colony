--!strict
-- Where a queen's spell comes down: a circle on the ground in its colour, wide enough to be told from high above. Used to
-- aim it, and as the warning everybody sees. Same rules as Trial/Pieces: anchored parts, moved by their owner.
local Kit = require(script.Parent.Kit)
local V, C, turn = Vector3.new, CFrame.new, CFrame.Angles
local NEON = Enum.Material.Neon
local LYING = turn(0, 0, math.pi / 2) -- a cylinder lies along X
local PIECES = 20
local LOW = 0.9 -- studs: over the floors of the places and the discs under soldiers

export type Mark = {
	model: Model,
	-- the middle on the ground, seconds (the rim turns), and 0..1 how close it is to coming down
	show: (Vector3, number, number) -> (),
	destroy: () -> (),
}

return function(radius: number, color: Color3): Mark
	local model = Kit.model("SpellMark")
	local pale = Kit.shade(color, 0.55)
	local function look(tint: Color3, transparency: number): Kit.Look
		return { color = tint, transparency = transparency, material = NEON, shadow = false }
	end
	local area = Kit.cylinder(model, C(), 0.1, radius * 2, look(color, 0.5))
	local fill = Kit.cylinder(model, C(), 0.1, 0.2, look(color, 0.2))
	local wide = 2 * radius * math.tan(math.pi / PIECES)
	local rim, cross = {}, {}
	for i = 1, PIECES do
		rim[i] = Kit.block(model, C(), V(wide * 0.68, 0.5, math.max(1, radius * 0.07)), look(pale, 0.05))
	end
	for i = 1, 4 do
		cross[i] = Kit.block(model, C(), V(0.7, 0.4, radius * 0.3), look(pale, 0.15))
	end
	return {
		model = model,
		show = function(at: Vector3, t: number, k: number)
			local cf = C(at.X, LOW, at.Z)
			local spin = turn(0, t * 0.5, 0)
			area.CFrame = cf * LYING
			local full = math.max(0.2, radius * 2 * math.clamp(k, 0, 1))
			fill.Size = V(0.1, full, full)
			fill.CFrame = cf * C(0, 0.18, 0) * LYING
			for i, piece in rim do
				piece.CFrame = cf * spin * turn(0, i / PIECES * 2 * math.pi, 0) * C(0, 0.3, -radius)
			end
			for i, bar in cross do
				bar.CFrame = cf * turn(0, i * math.pi / 2, 0) * C(0, 0.36, -radius * 0.72)
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end
