--!strict
-- The three nests of the Instinct Tree: colours, chamber shape and the scenery behind the tunnels.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage.Shared.Models.Kit)
local Model3D = require(script.Parent.Parent.Model3D)
local Motion = require(script.Parent.Parent.Motion)
local Theme = require(script.Parent.Parent.Theme)
local Ui = require(script.Parent.Parent.Ui)
local View = require(script.Parent.Parent.View)

local CF, V = CFrame.new, Vector3.new
local HALF = 5 -- the scenery camera sees y = -5..5
local rgb = Kit.rgb

type Layer = (Model, number, Random) -> () -- the number is how far the picture reaches to each side
export type World = {
	tone: Theme.Tone,
	shape: string, -- see Shapes
	icon: string, -- in the heart
	name: string, -- of the heart
	sky: Color3, -- earth at the top of the view
	deep: Color3, -- and at the bottom
	dug: Color3, -- floor of a tunnel nobody uses yet
	floor: Color3, -- and of one in use
	trail: Color3, -- scent on it
	ant: Color3,
	specks: { count: number, seconds: number, colors: { Color3 } }, -- of light, rising
	far: Layer,
	near: Layer,
}

local function flat(color: Color3): Kit.Look
	return { color = color, material = Enum.Material.Neon } -- unlit, like cut paper
end
-- A lump with its corners cut off.
local function lump(m: Model, x: number, y: number, z: number, wide: number, tall: number, color: Color3)
	local cut = math.min(wide, tall) * 0.28
	Kit.block(m, CF(x, y, z), V(wide - cut * 2, tall, 0.4), flat(color))
	Kit.block(m, CF(x, y, z), V(wide, tall - cut * 2, 0.4), flat(color))
end
local function rod(m: Model, a: Vector3, b: Vector3, d: number, color: Color3)
	Kit.limb(m, a, b, d, flat(color))
end
-- Wavy bands of earth, one below the other.
local function strata(m: Model, reach: number, random: Random, colors: { Color3 })
	for i, color in colors do
		local y = HALF + 2 - i * (2 * HALF + 2) / #colors
		local x = -reach - 2
		while x < reach + 3 do
			local wide = random:NextNumber(4, 8)
			lump(m, x, y - 1.4, 12 - i, wide * 1.5, random:NextNumber(3.6, 5), color)
			x += wide * 0.6
		end
	end
end
local function pebbles(m: Model, reach: number, random: Random, count: number, color: Color3, lit: Color3)
	for _ = 1, count do
		local x, y, d =
			random:NextNumber(-reach, reach), random:NextNumber(-HALF, HALF), random:NextNumber(0.25, 0.7)
		lump(m, x, y, 2, d * 1.3, d, color)
		lump(m, x - d * 0.15, y + d * 0.18, 1.6, d * 0.6, d * 0.35, lit)
	end
end
-- A root that wanders from `from` along `way`, thinner and thinner, with rootlets.
local function root(
	m: Model,
	random: Random,
	from: Vector3,
	way: Vector3,
	thick: number,
	steps: number,
	color: Color3
)
	local p, d = from, thick
	for i = 1, steps do
		local turn = V(random:NextNumber(-0.7, 0.7), random:NextNumber(-0.5, 0.5), 0)
		local q = p + (way + turn * way.Magnitude)
		rod(m, p, q, d, color)
		if i > 1 and d > 0.14 then
			local side = V(-way.Y, way.X, 0) * (if i % 2 == 0 then 0.7 else -0.7)
			local tip = p + side + way * 0.5
			rod(m, p, tip, d * 0.4, color)
			rod(m, tip, tip + way * 0.6 + side * 0.2, d * 0.25, color)
		end
		p, d = q, d * 0.82
	end
end
local function spike(
	m: Model,
	x: number,
	y: number,
	z: number,
	wide: number,
	tall: number,
	light: Color3,
	dark: Color3
)
	local up = CF(x, y + tall / 2, z) * CFrame.Angles(if tall > 0 then 0 else math.pi, 0, 0)
	for side = 0, 1 do
		Kit.wedge(
			m,
			up * CFrame.Angles(0, side * math.pi + math.pi / 2, 0) * CF(0, 0, wide / 4),
			V(0.4, math.abs(tall), wide / 2),
			flat(if side == 0 then light else dark)
		)
	end
end
local function hexagon(m: Model, x: number, y: number, z: number, r: number, thick: number, color: Color3)
	for i = 0, 5 do
		local a, b = math.rad(i * 60 + 30), math.rad(i * 60 + 90)
		rod(
			m,
			V(x + math.cos(a) * r, y + math.sin(a) * r, z),
			V(x + math.cos(b) * r, y + math.sin(b) * r, z),
			thick,
			color
		)
	end
end

local Worlds = {}
-- Being learned looks the same in every nest, and like nothing else there.
Worlds.busy = { light = rgb(126, 226, 246), face = rgb(44, 146, 196), lip = rgb(20, 66, 102) } :: Theme.Tone
Worlds.list = {
	Foraging = {
		tone = { light = rgb(180, 232, 92), face = rgb(80, 172, 62), lip = rgb(32, 92, 42) },
		shape = "bloom",
		icon = "m:leaves",
		name = "The Root Garden",
		sky = rgb(38, 78, 58),
		deep = rgb(12, 30, 34),
		dug = rgb(40, 50, 38),
		floor = rgb(134, 104, 58),
		trail = rgb(214, 255, 120),
		ant = rgb(34, 16, 16),
		specks = { count = 10, seconds = 11, colors = { rgb(214, 255, 120), rgb(120, 226, 176) } },
		far = function(m, reach, random)
			strata(
				m,
				reach,
				random,
				{ rgb(34, 72, 54), rgb(28, 62, 50), rgb(23, 52, 46), rgb(18, 42, 41), rgb(15, 35, 37) }
			)
			pebbles(m, reach, random, 16, rgb(46, 82, 66), rgb(70, 110, 84))
		end,
		near = function(m, reach, random)
			for x = -reach, reach, 3.4 do -- roots reaching down from the lawn
				local long = random:NextInteger(3, 6)
				root(
					m,
					random,
					V(x + random:NextNumber(-1, 1), HALF + 0.6, 4),
					V(random:NextNumber(-0.4, 0.4), -1.15, 0),
					0.62,
					long,
					rgb(58, 74, 50)
				)
			end
			for x = -reach + 1, reach, 4.6 do -- shining mushrooms along the bottom
				local at = x + random:NextNumber(-1, 1)
				for i, tall in { 1.5, 2.3, 1.1 } do
					local px = at + (i - 2) * 0.75
					rod(
						m,
						V(px, -HALF - 0.4, 3),
						V(px + (i - 2) * 0.2, -HALF + tall, 3),
						0.2,
						rgb(96, 132, 108)
					)
					lump(
						m,
						px + (i - 2) * 0.2,
						-HALF + tall,
						2.6,
						1.15 - (i % 2) * 0.35,
						0.62,
						rgb(52, 158, 132)
					)
					lump(m, px + (i - 2) * 0.2 - 0.15, -HALF + tall + 0.12, 2.2, 0.4, 0.2, rgb(136, 236, 196))
				end
			end
			for _ = 1, 9 do -- leaves pulled into the earth
				local x, y = random:NextNumber(-reach, reach), random:NextNumber(-2.5, HALF)
				local turn = random:NextNumber(0, math.pi)
				local cf = CF(x, y, 1) * CFrame.Angles(0, 0, turn)
				for k, tall in { 0.24, 0.62, 0.86, 0.7, 0.4 } do
					Kit.block(m, cf * CF(-0.66 + k * 0.24, 0, 0), V(0.25, tall, 0.2), flat(rgb(74, 140, 60)))
				end
				Kit.block(m, cf * CF(0, 0, -0.3), V(1.7, 0.1, 0.1), flat(rgb(122, 176, 84)))
			end
		end,
	},
	Swarm = {
		tone = { light = rgb(255, 128, 92), face = rgb(222, 52, 56), lip = rgb(120, 20, 38) },
		shape = "blade",
		icon = "swarm",
		name = "The War Burrow",
		sky = rgb(82, 24, 32),
		deep = rgb(26, 8, 18),
		dug = rgb(62, 24, 32),
		floor = rgb(158, 62, 44),
		trail = rgb(255, 176, 84),
		ant = rgb(26, 6, 14),
		specks = {
			count = 16,
			seconds = 5,
			colors = { rgb(255, 150, 60), rgb(255, 84, 48), rgb(255, 214, 120) },
		},
		far = function(m, reach, random)
			strata(
				m,
				reach,
				random,
				{ rgb(78, 22, 31), rgb(66, 18, 29), rgb(54, 15, 26), rgb(43, 12, 23), rgb(34, 10, 20) }
			)
			for _ = 1, 12 do -- shards of flint
				local x, y = random:NextNumber(-reach, reach), random:NextNumber(-HALF, HALF - 1)
				local tall = random:NextNumber(0.7, 1.5)
				spike(m, x, y, 2, tall * 0.7, tall, rgb(104, 36, 42), rgb(74, 22, 32))
				spike(m, x, y, 2, tall * 0.7, -tall * 0.4, rgb(88, 28, 36), rgb(60, 18, 28))
			end
		end,
		near = function(m, reach, random)
			local x = -reach - 1
			while x < reach + 2 do -- the burrow has teeth
				local wide = random:NextNumber(1.1, 2.3)
				spike(
					m,
					x,
					HALF + 0.3,
					3,
					wide,
					-random:NextNumber(1, 3.3),
					rgb(116, 34, 40),
					rgb(60, 14, 26)
				)
				spike(
					m,
					x + 0.6,
					-HALF - 0.3,
					3,
					wide,
					random:NextNumber(0.8, 2.8),
					rgb(134, 40, 42),
					rgb(70, 16, 28)
				)
				x += wide * 0.92
			end
			for i = -1, 1 do -- crossed spears with a round shield
				local at = i * reach * 0.62
				local y = -0.4 + i * i * 1.6
				for side = -1, 1, 2 do
					rod(
						m,
						V(at - side * 1.5, y - 1.9, 2),
						V(at + side * 1.5, y + 1.7, 2),
						0.16,
						rgb(120, 52, 44)
					)
					lump(m, at + side * 1.62, y + 1.88, 1.8, 0.42, 0.62, rgb(196, 92, 66))
				end
				lump(m, at, y, 1.4, 1.5, 1.5, rgb(88, 22, 34))
				lump(m, at, y, 1.1, 1.15, 1.15, rgb(150, 38, 46))
				lump(m, at, y, 0.8, 0.42, 0.42, rgb(226, 118, 70))
			end
			pebbles(m, reach, random, 14, rgb(214, 88, 40), rgb(255, 188, 96)) -- embers
		end,
	},
	Colony = {
		tone = { light = rgb(255, 220, 92), face = rgb(244, 154, 36), lip = rgb(156, 78, 18) },
		shape = "cell",
		icon = "queens",
		name = "The Royal Nest",
		sky = rgb(108, 62, 20),
		deep = rgb(36, 16, 20),
		dug = rgb(78, 46, 26),
		floor = rgb(206, 134, 40),
		trail = rgb(255, 246, 170),
		ant = rgb(48, 18, 12),
		specks = { count = 12, seconds = 9, colors = { rgb(255, 236, 150), rgb(255, 186, 60) } },
		far = function(m, reach, random)
			strata(
				m,
				reach,
				random,
				{ rgb(102, 58, 20), rgb(88, 48, 20), rgb(74, 39, 20), rgb(60, 30, 20), rgb(48, 23, 20) }
			)
			for column = -math.ceil(reach / 1.5), math.ceil(reach / 1.5) do -- comb showing through the wall
				for line = -3, 3 do
					local x, y = column * 1.56, line * 1.8 + (if column % 2 == 0 then 0.9 else 0)
					if random:NextNumber() < 0.3 then
						hexagon(m, x, y, 2, 1, 0.13, rgb(142, 86, 26))
						if random:NextNumber() < 0.5 then
							lump(m, x, y, 2.4, 1.5, 1.5, rgb(150, 86, 18))
							lump(m, x - 0.25, y + 0.3, 2, 0.5, 0.34, rgb(230, 158, 50))
						end
					end
				end
			end
		end,
		near = function(m, reach, random)
			for x = -reach, reach, 3.1 do -- lamps of amber on threads
				local at, long = x + random:NextNumber(-0.8, 0.8), random:NextNumber(0.8, 3)
				rod(m, V(at, HALF + 0.5, 4), V(at, HALF - long, 4), 0.07, rgb(160, 104, 40))
				lump(m, at, HALF - long - 0.4, 3.4, 1.05, 1.3, rgb(170, 88, 18))
				lump(m, at, HALF - long - 0.45, 3, 0.72, 0.95, rgb(246, 164, 40))
				lump(m, at - 0.12, HALF - long - 0.25, 2.6, 0.24, 0.36, rgb(255, 236, 150))
			end
			for x = -reach + 0.5, reach, 5.2 do -- heaps of eggs and gold dust
				for i, at in
					{
						V(-0.8, 0, 0),
						V(0, 0, 0),
						V(0.8, 0, 0),
						V(-0.4, 0.62, -0.3),
						V(0.42, 0.6, -0.3),
						V(0, 1.2, -0.6),
					}
				do
					lump(
						m,
						x + at.X,
						-HALF + 0.3 + at.Y,
						3 + at.Z,
						0.95,
						1.1,
						if i > 3 then rgb(232, 196, 140) else rgb(186, 138, 84)
					)
					lump(m, x + at.X - 0.15, -HALF + 0.5 + at.Y, 2.4 + at.Z, 0.3, 0.42, rgb(255, 238, 200))
				end
			end
			pebbles(m, reach, random, 12, rgb(196, 122, 30), rgb(255, 220, 110))
		end,
	},
} :: { [string]: World }

local EYE = CFrame.lookAt(V(0, 0, -HALF / math.tan(math.rad(Model3D.fov / 2))), Vector3.zero)
local REST = 90 -- how much further than the view a layer reaches to each side, so it can slide
local SWAY = 5

-- Paints the wall behind the tunnels into `view`, `width` x `height`. Returns how to slide it when the view moves.
function Worlds.wall(branch: string, view: Frame, width: number, height: number): (number, number) -> ()
	local world = Worlds.list[branch]
	Ui.frame({
		Name = "Earth",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.white,
		ZIndex = 0,
		Parent = view,
	}, { Ui.gradient(world.sky, world.deep) })
	if Motion.plain then
		return function() end
	end
	local layers: { { frame: Frame, share: number } } = {}
	local wide, tall = width + REST * 2, height + REST * 2
	local reach = math.ceil(HALF * wide / tall) + 1
	for i, layer in { { draw = world.far, share = 0.07 }, { draw = world.near, share = 0.16 } } do
		local f = Model3D.lazy(`nest:{branch}:{i}:{reach}`, function()
			local m = Kit.model("nest")
			layer.draw(m, reach, Kit.random(branch .. i))
			return m
		end, { eye = EYE }, {
			Name = "Wall",
			Position = UDim2.fromOffset(-REST, -REST),
			Size = UDim2.fromOffset(wide, tall),
			ZIndex = 0,
			LayoutOrder = i,
			Parent = view,
		})
		layers[i] = { frame = f, share = layer.share }
	end
	Ui.frame({ -- far enough back to leave the chambers the stage
		Name = "Haze",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = world.deep,
		BackgroundTransparency = 0.68,
		ZIndex = 1,
		Parent = view,
	})
	local specks = world.specks
	Motion.motes(
		view,
		specks.colors,
		if View.compact then math.ceil(specks.count * 0.7) else specks.count,
		specks.seconds
	)
	local spotX, spotY, clock = 0, 0, 0
	local function place()
		for i, layer in layers do
			local sway = math.sin(clock * (0.35 + i * 0.12) + i) * SWAY * i -- it never stands quite still
			layer.frame.Position = UDim2.fromOffset(
				-REST - math.clamp(spotX * layer.share, -REST + SWAY * 2, REST - SWAY * 2) + sway,
				-REST - math.clamp(spotY * layer.share, -REST, REST)
			)
		end
	end
	Motion.add(layers[1].frame, function(t)
		clock = t
		place()
	end)
	return function(x: number, y: number)
		spotX, spotY = x, y
		place()
	end
end
return Worlds
