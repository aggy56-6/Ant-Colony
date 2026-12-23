--!strict
-- What flies, glows and warns in the arena. The rules live elsewhere; a marker only shows where and how soon.
-- Every piece is anchored and moved by its owner.
local Kit = require(script.Parent.Parent.Kit)
local V, C, rgb = Vector3.new, CFrame.new, Kit.rgb
local NEON = Enum.Material.Neon

export type Marker = {
	model: Model,
	-- `cf` on the ground, looking the way a line runs; `k` = 0 when the warning appears, 1 when it strikes
	show: (cf: CFrame, k: number) -> (),
	destroy: () -> (),
}
local Pieces = {}
local DANGER, CORE = rgb(255, 74, 56), rgb(255, 206, 92)
local LOW, HIGH = 0.12, 0.2 -- studs above the floor: the area, then what fills it

local function flat(color: Color3, transparency: number): Kit.Look
	return { color = color, transparency = transparency, material = NEON, shadow = false }
end
local function marker(name: string): Model
	return Kit.model(name)
end

-- Fills from the middle: struck when it touches the rim.
function Pieces.circle(radius: number): Marker
	local model = marker("Circle")
	local area = Kit.cylinder(model, C(0, LOW, 0), 0.1, radius * 2, flat(DANGER, 0.72))
	local fill = Kit.cylinder(model, C(0, HIGH, 0), 0.1, 0.2, flat(DANGER, 0.5))
	local rim = {}
	local pieces = 16
	for i = 1, pieces do
		rim[i] = Kit.block(
			model,
			C(),
			V(2 * radius * math.tan(math.pi / pieces) * 0.7, 0.16, 0.5),
			flat(CORE, 0.1)
		)
	end
	return {
		model = model,
		show = function(cf, k)
			k = math.clamp(k, 0, 1)
			local lay = CFrame.Angles(0, 0, math.pi / 2)
			area.CFrame = cf * C(0, LOW, 0) * lay
			fill.CFrame = cf * C(0, HIGH, 0) * lay
			local wide = math.max(0.2, radius * 2 * k)
			fill.Size = V(0.1, wide, wide)
			for i, piece in rim do
				piece.CFrame = cf
					* CFrame.Angles(0, (i + k * 2) / pieces * 2 * math.pi, 0)
					* C(0, HIGH + 0.08, -radius)
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

-- From the ground point `cf` straight ahead (-Z). Arrows run along it; it fills in the same direction.
function Pieces.line(length: number, width: number): Marker
	local model = marker("Line")
	local area = Kit.block(model, C(), V(width, 0.1, length), flat(DANGER, 0.72))
	local fill = Kit.block(model, C(), V(width, 0.1, 0.2), flat(DANGER, 0.5))
	local edges = {}
	for i = 1, 2 do
		edges[i] = Kit.block(model, C(), V(0.4, 0.16, length), flat(CORE, 0.1))
	end
	local arrows = {}
	local count = math.max(2, math.floor(length / 10))
	for i = 1, count do
		local pair = {}
		for side = 1, 2 do
			pair[side] = Kit.block(model, C(), V(width * 0.42, 0.16, 0.7), flat(CORE, 0.1))
		end
		arrows[i] = pair
	end
	return {
		model = model,
		show = function(cf, k)
			k = math.clamp(k, 0, 1)
			area.CFrame = cf * C(0, LOW, -length / 2)
			local far = math.max(0.2, length * k)
			fill.Size = V(width, 0.1, far)
			fill.CFrame = cf * C(0, HIGH, -far / 2)
			for i, edge in edges do
				edge.CFrame = cf * C((i * 2 - 3) * width / 2, HIGH + 0.08, -length / 2)
			end
			for i, pair in arrows do
				local z = ((i - 1) / count + k * 0.8) % 1 * (length - 2) + 1
				for side, bar in pair do
					local x = side * 2 - 3
					bar.CFrame = cf * C(x * width * 0.14, HIGH + 0.1, -z) * CFrame.Angles(0, x * -0.7, 0)
				end
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

-- The matriarch's shock wave: a wall of light that runs outwards. `k` = 0 at her feet, 1 at `radius`.
function Pieces.ring(radius: number): Marker
	local model = marker("Ring")
	local pieces = 24
	local wall, dust = {}, {}
	for i = 1, pieces do
		wall[i] = Kit.block(model, C(), V(1, 1.5, 0.7), flat(CORE, 0.15))
		dust[i] = Kit.block(model, C(), V(1, 0.7, 1.8), flat(DANGER, 0.45))
	end
	return {
		model = model,
		show = function(cf, k)
			k = math.clamp(k, 0, 1)
			local r = math.max(0.5, radius * k)
			local wide = 2 * r * math.tan(math.pi / pieces) + 0.3
			local tall = 1.7 - 0.9 * k
			for i = 1, pieces do
				local at = cf * CFrame.Angles(0, i / pieces * 2 * math.pi, 0)
				wall[i].Size = V(wide, tall, 0.7)
				wall[i].CFrame = at * C(0, tall / 2, -r)
				dust[i].Size = V(wide, tall * 0.5, 1.8)
				dust[i].CFrame = at * C(0, tall * 0.25, -math.max(0, r - 1.2))
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

-- The spitter's shot: a wobbling drop with a tail. `show(at, t)` with `at` looking the way it flies.
function Pieces.glob(size: number): Marker
	local model = marker("Glob")
	local acid = rgb(190, 255, 70)
	local skin =
		Kit.ball(model, C(), size, { color = acid, material = NEON, transparency = 0.35, shadow = true })
	local heart =
		Kit.ball(model, C(), size * 0.62, { color = rgb(240, 255, 170), material = NEON, shadow = false })
	local tail = {}
	for i = 1, 2 do
		tail[i] = Kit.ball(
			model,
			C(),
			size * (0.66 - i * 0.18),
			{ color = acid, material = NEON, transparency = 0.3 + i * 0.15, shadow = false }
		)
	end
	return {
		model = model,
		show = function(cf, t)
			local wobble = 1 + 0.1 * math.sin(t * 22)
			skin.Size = Vector3.one * size * wobble
			skin.CFrame = cf
			heart.CFrame = cf * C(0, 0, -size * 0.1)
			for i, drop in tail do
				local swing = math.sin(t * 16 - i) * size * 0.14
				drop.CFrame = cf * C(swing, -swing, size * (0.3 + i * 0.36))
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

-- A shard of light: what a pick-up is made of. `show(at, t)`: `t` seconds since it lay there.
function Pieces.spark(color: Color3): Marker
	local model = marker("Spark")
	local halo = Kit.cylinder(model, C(), 0.08, 3.4, flat(color, 0.6))
	local shard = Kit.block(model, C(), V(1.3, 1.3, 1.3), { color = color, material = NEON, shadow = false })
	local shell = Kit.block(
		model,
		C(),
		V(1.8, 1.8, 1.8),
		{ color = Kit.shade(color, 0.4), material = Enum.Material.Glass, transparency = 0.6, shadow = false }
	)
	return {
		model = model,
		show = function(cf, t)
			local pop = math.min(1, t * 4)
			local rise = 1.8 * pop + 0.3 * math.sin(t * 3)
			halo.CFrame = cf * C(0, LOW, 0) * CFrame.Angles(0, 0, math.pi / 2)
			local spin = CFrame.Angles(0, t * 2.4, 0) * CFrame.Angles(0.78, 0, 0.62)
			shard.CFrame = cf * C(0, rise, 0) * spin
			shell.CFrame = shard.CFrame
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

return Pieces
