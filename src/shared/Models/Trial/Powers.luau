--!strict
-- What the abilities of the queens look like: a few shapes, coloured by whoever uses them. Same rules as Pieces: every
-- part is anchored, `show(cf, k)` puts the thing at `cf` on the ground with `k` 0..1 of its time gone, and it can be
-- shown again and again. Bright where it matters and thin everywhere else, so nobody is lost behind it.
local Curves = require(script.Parent.Parent.Ants.Curves)
local Kit = require(script.Parent.Parent.Kit)
local Pieces = require(script.Parent.Pieces)
local V, C, turn = Vector3.new, CFrame.new, CFrame.Angles
local NEON = Enum.Material.Neon
local LYING = turn(0, 0, math.pi / 2) -- a cylinder lies along X
local TAU = 2 * math.pi
local smooth = Curves.smooth
type Marker = Pieces.Marker

local Powers = {}
local WHITE = Color3.new(1, 1, 1)

local function glow(color: Color3, transparency: number): Kit.Look
	return { color = color, transparency = transparency, material = NEON, shadow = false }
end
local function marker(model: Model, show: (CFrame, number) -> ()): Marker
	return {
		model = model,
		show = function(cf, k)
			show(cf, math.clamp(k, 0, 1))
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end
-- There at once, gone at the end.
local function presence(k: number, by: number): number
	return smooth(k / by) * (1 - smooth((k - 1 + by) / by))
end
local function scatter(i: number): number -- 0..1, the same every time
	return i * 0.618034 % 1
end

-- Wind running out along -Z: long streaks that overtake each other behind three bent fronts.
function Powers.gust(length: number, width: number, color: Color3): Marker
	local model = Kit.model("Gust")
	local pale = color:Lerp(WHITE, 0.5)
	local streaks, fronts = {}, {}
	for i = 1, 9 do
		streaks[i] = Kit.block(model, C(), V(0.5, 0.3, 1), glow(if i % 2 == 0 then color else pale, 0.25))
	end
	for i = 1, 3 do
		local pieces = {}
		for n = -1, 1 do
			pieces[n + 2] = Kit.block(model, C(), V(1, 1.4, 0.6), glow(pale, 0.1 + i * 0.2))
		end
		fronts[i] = pieces
	end
	return marker(model, function(cf, k)
		local fade = 1 - smooth((k - 0.6) / 0.4)
		for i, streak in streaks do
			local far = math.min(1, k * (1.1 + 0.5 * scatter(i)))
			local open = 0.45 + 0.55 * far -- narrow at her feet
			local long =
				math.max(0.1, length * (0.16 + 0.34 * scatter(i * 5)) * math.sin(far * math.pi) + 1.5 * fade)
			streak.Size = V(0.8 * fade + 0.02, 0.3, long)
			streak.CFrame = cf
				* C((scatter(i) - 0.5) * width * open, 0.6 + 2 * scatter(i * 3), -far * length + long / 2)
		end
		for i, pieces in fronts do
			local far = math.clamp(k * 1.35 - i * 0.12, 0, 1)
			local wide = width * (0.4 + 0.6 * far) / 3
			for n, piece in pieces do
				local side = n - 2
				piece.Size = V(wide * 1.04, 1.7 * fade * math.min(1, far * 6) + 0.02, 0.7)
				piece.CFrame = cf
					* C(side * wide * 0.96, 0.9, -far * length + math.abs(side) * wide * 0.2)
					* turn(0, -side * 0.4, 0)
			end
		end
	end)
end

-- A ring of light running outwards over a flash on the ground.
function Powers.nova(radius: number, color: Color3): Marker
	local model = Kit.model("Nova")
	local count = if radius < 10 then 14 else 22
	local fill = Kit.cylinder(model, C(), 0.1, 1, glow(color, 0.6))
	local rim = {}
	for i = 1, count do
		rim[i] =
			Kit.block(model, C(), V(1, 1, 1), glow(if i % 2 == 0 then color else Kit.shade(color, 0.3), 0.1))
	end
	return marker(model, function(cf, k)
		local far = 1 - (1 - k) * (1 - k) * (1 - k)
		local r = math.max(0.4, radius * far)
		local fade = 1 - smooth((k - 0.35) / 0.65)
		fill.Size = V(0.1, r * 2, r * 2)
		fill.CFrame = cf * C(0, 0.22, 0) * LYING
		fill.Transparency = 1 - 0.45 * fade
		local wide = 2 * r * math.tan(math.pi / count)
		for i, piece in rim do
			local tall = (1.2 + 1.3 * scatter(i)) * fade + 0.04
			piece.Size = V(wide * 1.05, tall, 0.9 * fade + 0.05)
			piece.CFrame = cf * turn(0, i / count * TAU, 0) * C(0, tall / 2, -r)
		end
	end)
end

-- Lightning, or anything else that falls from the sky in an instant.
function Powers.bolt(color: Color3): Marker
	local model = Kit.model("Bolt")
	local STEPS, HIGH = 5, 26
	local limbs, cores = {}, {}
	for i = 1, STEPS do
		limbs[i] = Kit.block(model, C(), V(1, 1, 1), glow(color, 0.35))
		cores[i] = Kit.block(model, C(), V(1, 1, 1), glow(color:Lerp(WHITE, 0.8), 0))
	end
	local splash = Kit.cylinder(model, C(), 0.1, 1, glow(color, 0.35))
	local heart = Kit.ball(model, C(), 1, glow(color:Lerp(WHITE, 0.7), 0.1))
	return marker(model, function(cf, k)
		local fade = 1 - smooth((k - 0.25) / 0.6)
		local jump = math.floor(k * 6) -- another way down a few times on its way
		local from = V(0, 0, 0)
		for i = 1, STEPS do
			local side = (scatter(i * 7 + jump * 3) - 0.5) * 4.4
			local deep = (scatter(i * 11 + jump * 5) - 0.5) * 4.4
			local to = V(side, HIGH * i / STEPS, deep)
			local middle, long = (from + to) / 2, (to - from).Magnitude
			local at = cf * CFrame.lookAt(middle, to, Vector3.xAxis)
			limbs[i].Size = V(1.3 * fade + 0.02, 1.3 * fade + 0.02, long + 0.5)
			cores[i].Size = V(0.55 * fade + 0.02, 0.55 * fade + 0.02, long + 0.6)
			limbs[i].CFrame, cores[i].CFrame = at, at
			from = to
		end
		local wide = 1 + 6 * (1 - (1 - k) ^ 3)
		splash.Size = V(0.1, wide, wide)
		splash.CFrame = cf * C(0, 0.24, 0) * LYING
		splash.Transparency = 1 - 0.65 * fade
		heart.Size = Vector3.one * (2.4 * fade + 0.02)
		heart.CFrame = cf * C(0, 0.6, 0)
	end)
end

-- A shell round somebody: thin enough to see through, with plates wandering over it. Blinks before it goes.
function Powers.dome(radius: number, color: Color3): Marker
	local model = Kit.model("Dome")
	local shell = Kit.ball(model, C(), 1, glow(color, 0.7))
	local foot = Kit.cylinder(model, C(), 0.1, 1, glow(color, 0.45))
	local plates = {}
	for i = 1, 5 do
		plates[i] = Kit.block(model, C(), V(1, 1, 1), glow(Kit.shade(color, 0.45), 0.25))
	end
	return marker(model, function(cf, k)
		local size = radius * (1 + 0.18 * math.sin(math.min(1, k * 14) * math.pi)) * presence(k, 0.05)
		local there = k < 0.8 or k * 26 % 1 < 0.6
		shell.Transparency = if there then 0.7 else 0.9
		shell.Size = Vector3.one * math.max(0.05, size * 2)
		shell.CFrame = cf * C(0, size * 0.35, 0)
		local wide = math.max(0.05, size * 1.95)
		foot.Size = V(0.1, wide, wide)
		foot.CFrame = cf * C(0, 0.23, 0) * LYING
		for i, plate in plates do
			plate.Size = V(0.5, 0.5, 0.09) * size + Vector3.one * 0.01
			plate.Transparency = if there then 0.25 else 0.7
			plate.CFrame = cf
				* C(0, size * 0.35, 0)
				* turn(0, i / 5 * TAU + k * 9, 0)
				* turn(0.35 + 0.3 * math.sin(i * 2 + k * 14), 0, 0)
				* C(0, 0, -size)
				* turn(0, 0, i)
		end
	end)
end

-- Crosses of light rising inside a circle: whoever stands here is healed.
function Powers.mend(radius: number, color: Color3): Marker
	local model = Kit.model("Mend")
	local edge = Kit.cylinder(model, C(), 0.1, 1, glow(color, 0.4))
	local floor = Kit.cylinder(model, C(), 0.1, 1, glow(color:Lerp(WHITE, 0.3), 0.6))
	local crosses = {}
	for i = 1, 8 do
		local pair = {}
		for n = 1, 2 do
			pair[n] = Kit.block(model, C(), V(1, 1, 1), glow(color:Lerp(WHITE, 0.25), 0.05))
		end
		crosses[i] = pair
	end
	return marker(model, function(cf, k)
		local there = presence(k, 0.07)
		local wide = math.max(0.05, radius * 2 * there)
		edge.Size, floor.Size = V(0.1, wide, wide), V(0.1, wide * 0.93, wide * 0.93)
		edge.CFrame = cf * C(0, 0.18, 0) * LYING
		floor.CFrame = cf * C(0, 0.24, 0) * LYING
		for i, pair in crosses do
			local rise = (k * 5 + scatter(i * 5)) % 1
			local out = radius * (0.3 + 0.62 * scatter(i * 3)) * there
			local size = 2.3 * math.sin(rise * math.pi) * there + 0.02
			-- lying nearly flat, because the camera looks down
			local at = cf
				* turn(0, i * 2.4, 0)
				* C(0, 0.6 + 5 * rise, -out)
				* turn(0, -i * 2.4, 0)
				* turn(0.5, 0, 0)
			pair[1].Size, pair[2].Size = V(size, 0.3, size * 0.34), V(size * 0.34, 0.32, size)
			pair[1].CFrame, pair[2].CFrame = at, at
		end
	end)
end

-- Ground that does something for as long as it lies there. The larger, the fainter: people fight on it.
function Powers.field(radius: number, color: Color3): Marker
	local model = Kit.model("Field")
	local vast = radius > 30
	local edge = Kit.cylinder(model, C(), 0.1, 1, glow(color, if vast then 0.86 else 0.4))
	local floor = if vast then nil else Kit.cylinder(model, C(), 0.1, 1, glow(Kit.shade(color, -0.35), 0.45))
	local flecks = {}
	for i = 1, if radius < 6 then 3 else 6 do
		flecks[i] = Kit.block(model, C(), V(1, 1, 1), glow(Kit.shade(color, 0.3), 0.1))
	end
	return marker(model, function(cf, k)
		local there = presence(k, 0.06)
		local wide = math.max(0.05, radius * 2 * there)
		edge.Size = V(0.1, wide, wide)
		edge.CFrame = cf * C(0, 0.16, 0) * LYING
		if floor then
			local inner = math.max(0.04, wide - 1)
			floor.Size = V(0.1, inner, inner)
			floor.CFrame = cf * C(0, 0.22, 0) * LYING
		end
		for i, fleck in flecks do
			local rise = (k * 6 + scatter(i * 5)) % 1
			local size = 0.9 * math.sin(rise * math.pi) * there + 0.02
			fleck.Size = V(size * 0.6, size * 1.8, size * 0.6)
			fleck.CFrame = cf
				* turn(0, i * 2.4, 0)
				* C(0, 0.3 + 1.6 * rise, -radius * (0.2 + 0.66 * scatter(i * 3)) * there)
				* turn(0, k * 9 + i, 0.3)
		end
	end)
end

-- Something thrown: a spinning shard with a tail. `cf` looks the way it flies, `k` = seconds.
function Powers.missile(size: number, color: Color3): Marker
	local model = Kit.model("Missile")
	local shard = Kit.block(model, C(), V(0.7, 0.7, 1.7) * size, glow(Kit.shade(color, 0.35), 0))
	local tail = {}
	for i = 1, 2 do
		tail[i] =
			Kit.block(model, C(), V(0.5 - i * 0.14, 0.5 - i * 0.14, 1.5) * size, glow(color, 0.15 + i * 0.25))
	end
	return {
		model = model,
		show = function(cf, k)
			shard.CFrame = cf * turn(0, 0, k * 14)
			for i, piece in tail do
				piece.CFrame = cf * C(0, 0, size * (0.3 + i * 1.1)) * turn(0, 0, -k * 9)
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end
return Powers
