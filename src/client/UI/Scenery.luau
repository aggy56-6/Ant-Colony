--!strict
-- Little landscapes behind banners, in shades of one colour so the words on top stay readable. Each kind is a different
-- corner of the yard. The camera sees x = -5..5 times the aspect and y = -5..5; the front faces -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage.Shared.Models.Kit)
local Model3D = require(script.Parent.Model3D)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local CF, V = CFrame.new, Vector3.new
local shade = Kit.shade
local HALF = 5

type Paint = { far: Color3, mid: Color3, near: Color3, pop: Color3, lit: Color3 }
type Draw = (Model, Paint, number, Random) -> () -- `number` is how far the picture reaches to each side

local function flat(color: Color3): Kit.Look
	return { color = color, material = Enum.Material.Neon } -- unlit, like cut paper
end
local function egg(m: Model, x: number, y: number, z: number, size: Vector3, color: Color3)
	Kit.egg(m, CF(x, y, z), size, flat(color))
end
local function rod(m: Model, a: Vector3, b: Vector3, d: number, color: Color3)
	Kit.limb(m, a, b, d, flat(color))
end
-- A point standing on y, or hanging from it when `tall` is negative.
local function spike(m: Model, x: number, y: number, z: number, wide: number, tall: number, color: Color3)
	local up = if tall > 0
		then CF(x, y + tall / 2, z)
		else CF(x, y + tall / 2, z) * CFrame.Angles(math.pi, 0, 0)
	for _, side in { 0, math.pi } do
		Kit.wedge(
			m,
			up * CFrame.Angles(0, side + math.pi / 2, 0) * CF(0, 0, wide / 4),
			V(0.4, math.abs(tall), wide / 2),
			flat(color)
		)
	end
end
local function hills(
	m: Model,
	reach: number,
	y: number,
	z: number,
	tall: number,
	color: Color3,
	random: Random
)
	local x = -reach - 4
	while x < reach + 6 do
		local wide = random:NextNumber(10, 17)
		egg(m, x, y, z, V(wide, tall * random:NextNumber(1.3, 2.2), 2), color)
		x += wide * 0.55
	end
end
local function spread(reach: number, step: number, random: Random, put: (number) -> ())
	local x = -reach
	while x <= reach do
		put(x + random:NextNumber(-0.35, 0.35) * step)
		x += step
	end
end

local places: { [string]: Draw } = {
	meadow = function(m, c, reach, random)
		hills(m, reach, -4.6, 9, 4, c.far, random)
		hills(m, reach, -5.6, 5, 3, c.mid, random)
		spread(reach, 2.6, random, function(x)
			for i = -1, 1 do
				spike(
					m,
					x + i * 0.45,
					-5.2,
					2 - i,
					0.7,
					random:NextNumber(1.6, 3.4),
					if i == 0 then c.pop else c.near
				)
			end
		end)
		spread(reach, 9, random, function(x)
			rod(m, V(x, -5, 1), V(x, -2.7, 1), 0.5, c.lit)
			egg(m, x, -2.4, 0.8, V(2.6, 1.5, 1), c.pop)
			egg(m, x - 0.5, -2.2, 0.2, V(0.5, 0.35, 0.3), c.lit)
		end)
	end,
	tunnel = function(m, c, reach, random)
		hills(m, reach, 5.8, 8, 3.4, c.far, random)
		hills(m, reach, -5.8, 6, 2.8, c.mid, random)
		spread(reach, 4.4, random, function(x)
			local long = random:NextNumber(1.2, 3)
			rod(m, V(x, 5.4, 3), V(x + 0.5, 5 - long, 3), 0.34, c.near) -- roots
			rod(m, V(x + 0.3, 4.6 - long * 0.4, 3), V(x + 1.4, 3.8 - long * 0.7, 3), 0.22, c.near)
		end)
		spread(reach, 6.5, random, function(x)
			for i, at in { V(0, -4.6, 1), V(1, -4.7, 1.2), V(0.5, -3.8, 1.4) } do -- eggs in a heap
				egg(m, x + at.X, at.Y, at.Z, V(1.1, 1.5, 1), if i == 3 then c.lit else c.pop)
			end
		end)
	end,
	camp = function(m, c, reach, random)
		hills(m, reach, -5, 9, 3.6, c.far, random)
		spread(reach, 1.5, random, function(x) -- palisade
			local tall = random:NextNumber(2, 3)
			rod(m, V(x, -5.4, 5), V(x, -5.4 + tall, 5), 0.95, c.mid)
			spike(m, x, -5.4 + tall, 5, 0.95, 1.1, c.near)
		end)
		rod(m, V(-reach, -4, 4.4), V(reach, -4, 4.4), 0.4, c.near)
		spread(reach, 8, random, function(x) -- pennants
			rod(m, V(x, -5, 3), V(x, 3.4, 3), 0.35, c.near)
			Kit.wedge(
				m,
				CF(x - 1.3, 2.3, 3) * CFrame.Angles(0, math.pi / 2, 0),
				V(0.3, 1.9, 2.6),
				flat(c.pop)
			)
			egg(m, x, 3.7, 3, V(0.7, 0.7, 0.7), c.lit)
		end)
	end,
	court = function(m, c, reach, random)
		hills(m, reach, -5.4, 8, 2.6, c.far, random)
		spread(reach, 5.5, random, function(x) -- crystals
			for i, tall in { 3.4, 5.6, 2.6 } do
				local at = x + (i - 2) * 1.1
				rod(
					m,
					V(at, -5.4, 5 - i),
					V(at + (i - 2) * 0.7, -5.4 + tall * 0.7, 5 - i),
					1,
					if i == 2 then c.pop else c.near
				)
				egg(
					m,
					at + (i - 2) * 0.72,
					-5.4 + tall * 0.74,
					5 - i,
					V(0.95, 1.7, 0.9),
					if i == 2 then c.lit else c.pop
				)
			end
		end)
		spread(reach, 8, random, function(x) -- hanging lamps
			rod(m, V(x, 6, 6), V(x, 3.2, 6), 0.16, c.near)
			egg(m, x, 2.7, 6, V(1.2, 1.4, 1), c.lit)
		end)
	end,
	garden = function(m, c, reach, random)
		hills(m, reach, -5.2, 9, 3.6, c.far, random)
		spread(reach, 4.8, random, function(x)
			local y = random:NextNumber(-2.2, 0.6)
			rod(m, V(x, -5.4, 3), V(x + 0.3, y, 3), 0.32, c.near)
			egg(m, x + 0.9, (y - 5) / 2, 3, V(1.5, 0.6, 0.4), c.near)
			for i = 0, 5 do
				local a = i * math.pi / 3
				egg(m, x + 0.3 + math.cos(a) * 0.95, y + math.sin(a) * 0.95, 2.6, V(1.2, 1.2, 0.4), c.pop)
			end
			egg(m, x + 0.3, y, 2.2, V(1.1, 1.1, 0.4), c.lit)
		end)
	end,
	hoard = function(m, c, reach, random)
		hills(m, reach, -5.4, 8, 3.4, c.far, random)
		spread(reach, 2.2, random, function(x) -- a heap of cells
			local y = random:NextNumber(-5, -3.6)
			egg(m, x, y, 4, V(2.3, 2.3, 0.8), c.mid)
			egg(m, x, y, 3.4, V(1.7, 1.7, 0.6), c.near)
		end)
		spread(reach, 7, random, function(x) -- pots
			egg(m, x, -3.8, 1.5, V(3.4, 3.2, 1), c.pop)
			egg(m, x, -2.3, 1.2, V(2.5, 0.8, 0.8), c.lit)
			egg(m, x - 0.8, -3.4, 0.6, V(0.5, 1.2, 0.3), c.lit)
		end)
	end,
}

local EYE = CFrame.lookAt(V(0, 0, -HALF / math.tan(math.rad(Model3D.fov / 2))), Vector3.zero)

local Scenery = {}

-- Fills its parent, `aspect` = width / height. Low detail keeps the plain colour instead.
function Scenery.view(kind: string, toneName: string, aspect: number, corner: number, props: Ui.Props?): Frame
	local tone = Theme.tones[toneName]
	local paint: Paint = {
		far = tone.face:Lerp(tone.light, 0.22),
		mid = tone.face:Lerp(tone.lip, 0.2),
		near = tone.face:Lerp(tone.lip, 0.5),
		pop = tone.face:Lerp(tone.light, 0.45),
		lit = shade(tone.light, 0.35),
	}
	local reach = math.ceil(HALF * aspect) + 1
	return Model3D.lazy(`scene:{kind}:{toneName}:{reach}`, function()
		local m = Kit.model(kind)
		places[kind](m, paint, reach, Kit.random(kind))
		return m
	end, { eye = EYE, corner = corner }, props)
end

-- Beams of light from one point, `x` and `y` across and down the picture. They turn when `spin` is given.
function Scenery.rays(
	color: Color3,
	aspect: number,
	corner: number,
	at: Vector2,
	spin: number?,
	props: Ui.Props?
): Frame
	local cx, cy = (at.X - 0.5) * 2 * aspect, (0.5 - at.Y) * 2
	local far = 1 / math.tan(math.rad(Model3D.fov / 2))
	local reach = math.ceil(math.sqrt((aspect + math.abs(cx)) ^ 2 + (1 + math.abs(cy)) ^ 2)) + 1
	return Model3D.lazy(`rays:{color:ToHex()}:{reach}`, function()
		local m = Kit.model("rays")
		local BEAMS = 10
		local wide = reach * math.tan(math.pi / BEAMS)
		-- a wedge's thin edge sits at the centre and it widens outwards
		local base = CFrame.fromMatrix(Vector3.zero, V(0, 0, 1), V(0, 1, 0), V(-1, 0, 0))
		for i = 1, BEAMS do
			Kit.wedge(
				m,
				CFrame.Angles(0, 0, (i + 0.25) / BEAMS * 2 * math.pi) * base * CF(0, wide / 2, reach / 2),
				V(0.05, wide, reach),
				flat(color)
			)
		end
		return m
	end, {
		eye = CFrame.lookAt(V(cx, -cy, -far), V(cx, -cy, 0)),
		spin = spin,
		corner = corner,
	}, props)
end
return Scenery
