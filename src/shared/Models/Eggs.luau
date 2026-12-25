--!strict
-- Queen eggs from prestige, about 4 studs high, pivot at the ground centre, front to -Z. They also differ in how they
-- open: silver lifts its cap, gold unfolds like a flower under its crown, diamond comes apart into floating splinters.
--   local egg = Eggs.build("silver")
--   Eggs.pose(egg, seconds, 0)        -- alive: rocks, glints, stirs inside
--   Eggs.pose(egg, seconds, crack)    -- 0..1, hatching; at 1 it stands open around its light
-- Move the model with PivotTo as you like, but give it its size before the first pose, which notes where parts rest.
local Kit = require(script.Parent.Kit)

type Look = Kit.Look
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Kit.rgb
local PI, QUARTER = math.pi, math.pi / 4
local sin, cos, min, max = math.sin, math.cos, math.min, math.max
local EGG = 0.42 -- where it touches its stand, and rocks

-- What a part does, kept in its name so that it survives a Clone:
-- Stand stays put, Shell rocks, Cap, Petal and Shard open, Heart is inside, Glint twinkles, Seam shows while it breaks,
-- Ring circles.
local function look(name: string, color: Color3, extra: Look?): Look
	local l: Look = if extra then table.clone(extra) else {}
	l.name, l.color = name, color
	if l.shadow == nil then
		l.shadow = name ~= "Glint" and name ~= "Seam" and name ~= "Heart"
	end
	return l
end
local function neon(name: string, color: Color3): Look
	return look(name, color, { material = Enum.Material.Neon })
end

local function slice(m: Model, y: number, wide: number, tall: number, l: Look)
	Kit.cylinder(m, C(0, y, 0), tall, wide, l)
end
local function glints(m: Model, places: { Vector3 }, size: number)
	for i, p in places do
		local s = size * (1 - i % 2 * 0.3)
		Kit.block(m, C(p) * A(QUARTER, 0, QUARTER), V(s, s, s), neon("Glint", rgb(255, 255, 255)))
	end
end

local builders: { [string]: (Model) -> () } = {}

function builders.silver(m: Model)
	local shell: Look = { reflectance = 0.22 }
	local pale, cool, shade = rgb(214, 222, 238), rgb(178, 190, 218), rgb(142, 156, 196)
	-- a nest of folded silk
	Kit.cylinder(m, C(0, 0.2, 0), 0.4, 3, look("Stand", rgb(92, 104, 158)))
	for i = 0, 5 do
		Kit.block(
			m,
			A(0, i / 6 * 2 * PI, 0) * C(0, 0.42, -1.36) * A(0.3, 0, (i % 2 * 2 - 1) * 0.1),
			V(1.5, 0.5, 0.42),
			look("Stand", if i % 2 == 0 then rgb(126, 140, 202) else rgb(166, 178, 226))
		)
	end
	-- turned from one piece, ring by ring
	slice(m, 0.72, 1.74, 0.44, look("Shell", shade, shell))
	slice(m, 1.08, 2.24, 0.4, look("Shell", cool, shell))
	slice(m, 1.48, 2.56, 0.5, look("Shell", pale, shell))
	slice(m, 1.92, 2.68, 0.44, look("Shell", cool, shell))
	-- a belt of eight studs over the edge it will break along
	slice(m, 2.2, 2.5, 0.2, neon("Shell", rgb(150, 196, 255)))
	for i = 0, 7 do
		Kit.block(
			m,
			A(0, (i + 0.5) / 8 * 2 * PI, 0) * C(0, 1.92, -1.32) * A(0, 0, QUARTER),
			V(0.4, 0.4, 0.2),
			look("Shell", rgb(250, 252, 255), shell)
		)
	end
	slice(m, 2.48, 2.6, 0.4, look("Cap", pale, shell))
	slice(m, 2.86, 2.36, 0.4, look("Cap", cool, shell))
	slice(m, 3.22, 1.98, 0.36, look("Cap", pale, shell))
	slice(m, 3.54, 1.46, 0.32, look("Cap", cool, shell))
	slice(m, 3.79, 0.86, 0.22, look("Cap", pale, shell))
	-- a crescent moon on its brow
	for i = -2, 2 do
		local a = i * 0.52
		Kit.block(
			m,
			C(-0.08 - cos(a) * 0.42, 2.88 + sin(a) * 0.52, -1.24 + math.abs(i) * 0.03) * A(0, 0, -a),
			V(0.27 - math.abs(i) * 0.06, 0.34, 0.24),
			neon("Cap", rgb(255, 250, 226))
		)
	end
	for i, p in { V(-0.62, 1.6, -1.12), V(0.1, 1.5, -1.24), V(0.74, 1.66, -1.06) } do
		Kit.block(
			m,
			C(p) * A(0, 0, (i - 2) * 0.7 + 0.5),
			V(0.14, 0.9, 0.16),
			neon("Seam", rgb(196, 226, 255))
		)
	end
	Kit.block(
		m,
		C(0, 1.9, 0) * A(QUARTER, 0, QUARTER),
		V(1.15, 1.15, 1.15),
		neon("Heart", rgb(206, 230, 255))
	)
	glints(m, { V(-0.95, 2.95, -0.95), V(1.15, 1.7, -1.05), V(0.5, 3.7, -0.5) }, 0.36)
end

function builders.golden(m: Model)
	local shell: Look = { reflectance = 0.18 }
	local gold, deep, ruby = rgb(255, 196, 56), rgb(222, 142, 34), rgb(230, 44, 66)
	-- three paws hold it
	Kit.cylinder(m, C(0, 0.18, 0), 0.36, 2.5, look("Stand", rgb(126, 40, 58)))
	for i = 0, 2 do
		local a = A(0, i / 3 * 2 * PI, 0)
		Kit.block(m, a * C(0, 0.36, -1.35), V(0.6, 0.72, 0.7), look("Stand", deep, shell))
		Kit.block(m, a * C(0, 0.92, -1.42) * A(-0.3, 0, 0), V(0.42, 0.8, 0.36), look("Stand", gold, shell))
	end
	-- four leaves of gold with light in the gaps between them
	for i = 0, 3 do
		local a = A(0, QUARTER + i * PI / 2, 0)
		local hinge = a * C(0, 0.62, -0.62)
		local leaf = look("Petal", if i % 2 == 0 then gold else rgb(255, 178, 44), shell)
		local parts = {
			Kit.block(
				m,
				a * C(0, 0.98, -0.84) * A(-0.3, 0, 0),
				V(1.42, 0.96, 0.42),
				look("Petal", deep, shell)
			),
			Kit.block(m, a * C(0, 1.86, -1.04), V(1.72, 1.12, 0.44), leaf),
			Kit.block(m, a * C(0, 2.76, -0.8) * A(0.42, 0, 0), V(1.42, 1.02, 0.42), leaf),
			Kit.block(
				m,
				a * C(0, 3.36, -0.42) * A(0.86, 0, 0),
				V(0.92, 0.7, 0.38),
				look("Petal", deep, shell)
			),
			Kit.block(
				m,
				a * C(0, 1.9, -1.28) * A(0, 0, QUARTER),
				V(0.62, 0.62, 0.24),
				look("Petal", ruby, shell)
			),
		}
		for _, part in parts do
			part.PivotOffset = part.CFrame:Inverse() * hinge
		end
	end
	-- and a crown to keep them shut
	Kit.cylinder(m, C(0, 3.52, 0), 0.34, 1.3, look("Cap", gold, shell))
	for i = 0, 4 do
		local a = A(0, i / 5 * 2 * PI, 0)
		Kit.block(m, a * C(0, 3.84, -0.52) * A(-0.2, 0, 0), V(0.3, 0.52, 0.2), look("Cap", gold, shell))
		Kit.block(
			m,
			a * C(0, 4.14, -0.6) * A(QUARTER, 0, QUARTER),
			V(0.24, 0.24, 0.24),
			neon("Cap", if i % 2 == 0 then rgb(255, 76, 92) else rgb(255, 240, 180))
		)
	end
	Kit.block(m, C(0, 1.9, 0) * A(0, QUARTER, 0), V(1.3, 2.3, 1.3), neon("Heart", rgb(255, 170, 40)))
	Kit.block(
		m,
		C(0, 1.9, 0) * A(QUARTER, 0, QUARTER),
		V(1.28, 1.28, 1.28),
		neon("Heart", rgb(255, 232, 130))
	)
	glints(m, { V(-1, 3, -1.05), V(1.3, 2, -0.95), V(0.2, 1.3, -1.5) }, 0.38)
end

function builders.diamond(m: Model)
	local ice, sky, rose = rgb(150, 230, 255), rgb(84, 176, 255), rgb(226, 170, 255)
	local clear: Look = { transparency = 0.28, reflectance = 0.2 }
	-- a bed of crystals
	Kit.cylinder(m, C(0, 0.16, 0), 0.32, 2.6, look("Stand", rgb(74, 84, 164)))
	for i = 0, 5 do
		local tall = if i % 2 == 0 then 1.15 else 0.8
		Kit.block(
			m,
			A(0, i / 6 * 2 * PI, 0)
				* C(0, 0.3, -1.12)
				* A(-0.42, 0, 0)
				* C(0, tall / 2 - 0.1, 0)
				* A(0, QUARTER, 0),
			V(0.4, tall, 0.4),
			look("Stand", if i % 2 == 0 then sky else rose, { reflectance = 0.2 })
		)
	end
	-- a cut stone: four long faces below and four short ones above, held by bright edges
	for i = 0, 3 do
		local a = A(0, i * PI / 2, 0)
		local own = if i % 2 == 0 then ice else sky
		Kit.block(m, a * C(0, 1.62, -0.72) * A(-0.42, 0, 0), V(1.7, 1.86, 0.3), look("Shard", own, clear))
		Kit.block(
			m,
			a * C(0, 3.18, -0.66) * A(0.56, 0, 0),
			V(1.62, 1.74, 0.3),
			look("Shard", rgb(196, 236, 255), clear)
		)
		local b = a * A(0, QUARTER, 0)
		Kit.block(
			m,
			b * C(0, 1.62, -0.98) * A(-0.5, 0, 0),
			V(0.26, 2, 0.26),
			look("Shard", rgb(240, 252, 255), { reflectance = 0.3 })
		)
		Kit.block(
			m,
			b * C(0, 3.2, -0.86) * A(0.66, 0, 0),
			V(0.26, 1.96, 0.26),
			look("Shard", rgb(240, 252, 255), { reflectance = 0.3 })
		)
	end
	-- somebody sleeps in there, curled up
	local pearl = rgb(255, 150, 214)
	Kit.block(m, C(0.06, 1.98, 0.12) * A(0.3, 0, 0.2), V(0.62, 0.74, 0.62), neon("Heart", pearl))
	Kit.block(
		m,
		C(-0.1, 2.5, -0.16) * A(0.5, 0.2, 0.1),
		V(0.56, 0.5, 0.54),
		neon("Heart", rgb(255, 190, 232))
	)
	Kit.block(m, C(0.14, 1.52, -0.14) * A(0.9, 0, 0), V(0.46, 0.66, 0.46), neon("Heart", rgb(214, 130, 255)))
	-- splinters of every colour circle it
	for i, color in
		{ rgb(255, 120, 150), rgb(255, 214, 90), rgb(120, 240, 160), rgb(110, 180, 255), rgb(200, 130, 255) }
	do
		local s = if i % 2 == 0 then 0.3 else 0.4
		Kit.block(
			m,
			A(0, i / 5 * 2 * PI, 0) * C(0, 2.3 + (i % 2 - 0.5) * 0.4, -1.95) * A(QUARTER, 0, QUARTER),
			V(s, s, s),
			neon("Ring", color)
		)
	end
	glints(m, { V(-0.75, 3.1, -0.9), V(0.85, 2.3, -1.25), V(0.1, 3.75, -0.2) }, 0.36)
end

---------------------------------------------------------------- life

type Rest = { part: BasePart, at: CFrame, hinge: CFrame, name: string, turn: number, clear: number }
local rests: { [Model]: { Rest } } = setmetatable({}, { __mode = "k" }) :: any

local function restOf(model: Model): { Rest }
	local found = rests[model]
	if found then
		return found
	end
	local pivot = model:GetPivot()
	local list: { Rest } = {}
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			local part = child :: BasePart
			local at = pivot:ToObjectSpace(part.CFrame)
			table.insert(list, {
				part = part,
				at = at,
				hinge = pivot:ToObjectSpace(part:GetPivot()),
				name = part.Name,
				turn = #list * 1.7,
				clear = part.Transparency,
			})
		end
	end
	rests[model] = list
	return list
end

local function smooth(x: number): number
	local k = min(1, max(0, x))
	return k * k * (3 - 2 * k)
end
-- Past the end and back, for things thrown open.
local function spring(x: number): number
	local k = min(1, max(0, x))
	return 1 + 2.4 * (k - 1) ^ 3 + 1.4 * (k - 1) ^ 2
end

local Eggs = {}

function Eggs.build(kind: string): Model
	local builder = builders[kind] or error("no egg " .. kind)
	local model = Kit.model("Egg_" .. kind)
	builder(model)
	for _, child in model:GetChildren() do
		if child.Name == "Seam" then
			(child :: BasePart).Transparency = 1
		end
	end
	return model
end

function Eggs.pose(model: Model, t: number, crack: number)
	local pivot = model:GetPivot()
	-- somebody knocks every few seconds; once it breaks they do not stop until it is open
	local beat = t % 2.6 / 2.6
	local knock = if beat < 0.42 then sin(beat / 0.42 * PI) ^ 2 else 0
	local breaking = smooth(crack / 0.12) * (1 - smooth((crack - 0.4) / 0.1))
	local rock = 0.075 * sin(t * 13) * knock * (1 - smooth(crack * 6)) + 0.13 * sin(crack * 95) * breaking
	local open = (crack - 0.42) / 0.5
	local wide, burst = spring(open), smooth(open)
	local swell = 0.03 * sin(t * 2.2) * (1 - burst)
	local frame = pivot * C(0, EGG, 0) * A(0.35 * rock, 0, rock) * C(0, -EGG, 0)
	if open <= 0 then
		wide = 0
	end
	for _, r in restOf(model) do
		local part, at, name = r.part, r.at, r.name
		if name == "Stand" then
			part.CFrame = pivot * at
		elseif name == "Shell" then
			part.CFrame = frame * at
		elseif name == "Cap" then
			-- hops with every knock while it breaks, then flies up, tips over and stays hanging in the air
			local up = 0.12 * breaking * (0.5 + 0.5 * sin(crack * 95))
				+ 1.75 * wide
				+ 0.1 * sin(t * 2) * burst
			local middle = C(0, 3, 0)
			part.CFrame = frame
				* C(0, up, 0.75 * wide)
				* middle
				* A(0.55 * wide, t * 0.5 * burst, 0.12 * wide)
				* middle:Inverse()
				* at
		elseif name == "Petal" then
			local lean = 0.05 * breaking * (0.5 + 0.5 * sin(crack * 95 + 1)) + 1.12 * wide + swell
			part.CFrame = frame * r.hinge * A(-lean, 0, 0) * r.hinge:Inverse() * at
		elseif name == "Shard" then
			-- parts slide out along their own way and keep turning slowly around the light
			local out = V(at.X, 0, at.Z)
			local far = if out.Magnitude > 0.01 then out.Unit else Vector3.zero
			local lift = (at.Y - 2.2) * 0.45
			local way = far * (1.05 * wide + 0.05 * breaking + swell) + V(0, lift * wide, 0)
			part.CFrame = frame * A(0, t * 0.4 * burst, 0) * C(way) * at
		elseif name == "Heart" then
			local middle = C(0, 2, 0)
			part.CFrame = frame
				* C(0, 0.06 * sin(t * 2.6) + 0.5 * burst, 0)
				* middle
				* A(0.16 * sin(t * 1.7), t * (0.7 + 1.6 * burst), 0.12 * sin(t * 2.3))
				* middle:Inverse()
				* at
		elseif name == "Ring" then
			local spin = t * 0.9 + 2.5 * burst
			part.CFrame = pivot
				* A(0, spin, 0)
				* C(
					at.Position * V(1 + 0.35 * wide, 1, 1 + 0.35 * wide)
						+ V(0, 0.14 * sin(t * 1.9 + r.turn), 0)
				)
				* A(t * 1.3, r.turn, t)
		elseif name == "Glint" then
			local k = max(0, sin(t * 1.9 + r.turn * 2.1)) ^ 4 * (1 - burst)
			part.Transparency = 1 - k
			part.CFrame = frame * at * A(0, t * 2, 0)
		elseif name == "Seam" then
			part.Transparency = 1 - smooth(crack / 0.2) * (1 - burst)
			part.CFrame = frame * at
		end
	end
end

return Eggs
