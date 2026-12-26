--!strict
-- Every icon is a small 3D model built in code, so the interface needs no uploaded images. Fronts face -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Emblems = require(Shared.Models.Emblems)
local Kit = require(Shared.Models.Kit)
local Materials = require(Shared.Config.Materials)
local Queens = require(Shared.Models.Queens)
local Model3D = require(script.Parent.Model3D)
local QueenView = require(script.Parent.QueenView)
local Ui = require(script.Parent.Ui)

type Builder = (Model, Color3) -> ()
type Icon = { build: Builder, options: Model3D.Options }

local rgb, shade = Kit.rgb, Kit.shade
local CF, V = CFrame.new, Vector3.new
local angles = CFrame.Angles
local pi = math.pi

local GOLD, WOOD, RED = rgb(255, 196, 46), rgb(176, 112, 62), rgb(230, 62, 56)
local LEAF, STEEL, SHELL = rgb(110, 196, 70), rgb(196, 206, 216), rgb(128, 62, 40)
local WHITE, BLACK = rgb(255, 252, 244), rgb(38, 26, 24)

local function box(m: Model, cf: CFrame, size: Vector3, color: Color3)
	Kit.block(m, cf, size, { color = color })
end
local function egg(m: Model, cf: CFrame, size: Vector3, color: Color3)
	Kit.egg(m, cf, size, { color = color })
end
local function rod(m: Model, a: Vector3, b: Vector3, d: number, color: Color3)
	Kit.limb(m, a, b, d, { color = color })
end
-- Disc facing the camera.
local function disc(m: Model, cf: CFrame, depth: number, d: number, color: Color3)
	Kit.cylinder(m, cf * angles(pi / 2, 0, 0), depth, d, { color = color })
end
local function leaf(m: Model, cf: CFrame, length: number, color: Color3)
	egg(m, cf, V(length * 0.55, length, length * 0.14), color)
	rod(
		m,
		(cf * CF(0, -length * 0.55, -0.02)).Position,
		(cf * CF(0, length * 0.3, -0.02)).Position,
		length * 0.05,
		shade(color, -0.3)
	)
end

-- Friendly ant face; `extra` decides worker or soldier.
local function face(m: Model, color: Color3, soldier: boolean)
	egg(m, CF(0, 0, 0), V(2.3, 2.1, 2), color)
	egg(m, CF(0, -0.35, -0.55), V(1.7, 1.1, 1.3), shade(color, 0.14))
	for _, s in { -1, 1 } do
		egg(m, CF(s * 0.52, 0.22, -0.86), V(0.66, 0.78, 0.36), WHITE)
		egg(m, CF(s * 0.46, 0.18, -1.02), V(0.32, 0.44, 0.2), BLACK)
		egg(m, CF(s * 0.4, 0.3, -1.12), V(0.12, 0.14, 0.08), WHITE)
		rod(m, V(s * 0.45, 0.9, -0.2), V(s * 0.95, 1.7, -0.3), 0.17, shade(color, -0.25))
		rod(m, V(s * 0.95, 1.7, -0.3), V(s * 1.45, 1.5, -0.6), 0.15, shade(color, -0.25))
		egg(m, CF(s * 1.45, 1.5, -0.6), V(0.3, 0.3, 0.3), shade(color, -0.1))
		if soldier then
			rod(m, V(s * 0.6, -0.6, -0.9), V(s * 0.95, -1.05, -1.35), 0.34, BLACK)
			rod(m, V(s * 0.95, -1.05, -1.35), V(s * 0.25, -1.3, -1.6), 0.24, BLACK)
			rod(m, V(s * 0.95, 0.78, -0.86), V(s * 0.24, 0.56, -1.08), 0.17, BLACK)
		else
			rod(m, V(s * 0.36, -0.46, -1.1), V(s * 0.17, -0.6, -1.17), 0.09, BLACK)
			rod(m, V(s * 0.17, -0.6, -1.17), V(0, -0.64, -1.19), 0.09, BLACK)
			egg(m, CF(s * 0.86, -0.28, -0.72), V(0.34, 0.24, 0.16), rgb(255, 150, 130))
		end
	end
end

local function flag(m: Model, color: Color3)
	rod(m, V(-0.9, -1.5, 0), V(-0.9, 1.6, 0), 0.24, WOOD)
	egg(m, CF(-0.9, 1.7, 0), V(0.42, 0.42, 0.42), GOLD)
	for i = 0, 5 do
		box(
			m,
			CF(-0.62 + i * 0.36, 0.78 + math.sin(i * 1.1) * 0.1, 0),
			V(0.36, 1.25, 0.16),
			shade(color, if i % 2 == 0 then 0 else 0.12)
		)
	end
end

local function crown(m: Model, cf: CFrame, r: number)
	Kit.cylinder(m, cf * CF(0, 0, 0), 0.5 * r, 2 * r, { color = GOLD })
	Kit.ring(cf * CF(0, 0.25 * r, 0), 8, 0.88 * r, function(i, at)
		local tall = if i % 2 == 1 then 1 else 0.55
		Kit.stack(m, at, 0.85 * r * tall, 0.55 * r, 0.12 * r, 4, { color = shade(GOLD, 0.1) })
		Kit.ball(m, at * CF(0, 0.92 * r * tall, 0), 0.26 * r, { color = if i % 2 == 1 then RED else WHITE })
	end)
end

local function gem(m: Model, color: Color3)
	Kit.stack(m, CF(0, -1.25, 0), 1.25, 0.12, 2.1, 14, { color = color })
	Kit.stack(m, CF(0, 0, 0), 0.65, 2.1, 1.2, 8, { color = shade(color, 0.3) })
	egg(m, CF(-0.4, 0.3, -0.8), V(0.4, 0.5, 0.2), shade(color, 0.75))
end

local function sugar(m: Model)
	local side = rgb(232, 244, 255)
	box(m, CF(-0.65, -0.5, 0) * angles(0, 0.2, 0), V(1.15, 1.1, 1.15), WHITE)
	box(m, CF(0.62, -0.5, 0.1) * angles(0, -0.3, 0), V(1.15, 1.1, 1.15), side)
	box(m, CF(0, 0.62, 0) * angles(0, 0.55, 0), V(1.15, 1.1, 1.15), WHITE)
	for _, p in { V(-0.7, -0.3, -0.6), V(0.65, -0.65, -0.5), V(0.1, 0.8, -0.66), V(-0.3, 0.45, -0.62) } do
		box(m, CF(p) * angles(0, 0, 0.7), V(0.2, 0.2, 0.1), rgb(170, 214, 250))
	end
end

local function pile(m: Model, color: Color3)
	for i, p in
		{
			V(-0.7, -0.5, 0),
			V(0.7, -0.5, 0.1),
			V(0, -0.5, -0.6),
			V(0, -0.45, 0.6),
			V(-0.3, 0.3, -0.1),
			V(0.35, 0.25, 0.15),
			V(0, 0.95, 0),
		}
	do
		box(
			m,
			CF(p) * angles(i * 0.7, i * 1.1, i * 0.4),
			V(0.95, 0.8, 0.9),
			shade(color, (i % 3) * 0.12 - 0.08)
		)
	end
end
local function grains(m: Model, color: Color3)
	for i, p in { V(-0.65, -0.4, 0), V(0.65, -0.4, 0), V(0, -0.4, -0.6), V(0, 0.4, -0.1), V(0.1, -0.3, 0.6) } do
		egg(m, CF(p) * angles(0.3, i * 0.9, i * 1.2), V(0.75, 1.35, 0.7), shade(color, (i % 3) * 0.13 - 0.06))
	end
end
local function drop(m: Model, color: Color3)
	egg(m, CF(0, -0.35, 0), V(1.9, 1.9, 1.9), color)
	Kit.stack(m, CF(0, 0.2, 0), 1.35, 1.6, 0.1, 7, { color = color })
	egg(m, CF(-0.42, -0.15, -0.82), V(0.34, 0.6, 0.18), shade(color, 0.7))
end
local function vial(m: Model, color: Color3)
	egg(m, CF(0, -0.4, 0), V(2, 1.9, 2), color)
	Kit.cylinder(m, CF(0, 0.7, 0), 0.9, 0.75, { color = shade(color, 0.55) })
	Kit.cylinder(m, CF(0, 1.3, 0), 0.4, 0.95, { color = WOOD })
	egg(m, CF(-0.45, -0.15, -0.82), V(0.34, 0.62, 0.18), shade(color, 0.75))
end
local function brick(m: Model, color: Color3)
	box(m, CF(-0.62, -0.5, 0), V(1.15, 0.7, 1.1), color)
	box(m, CF(0.62, -0.5, 0), V(1.15, 0.7, 1.1), shade(color, 0.1))
	box(m, CF(0, 0.28, 0), V(1.15, 0.7, 1.1), shade(color, 0.05))
end
local function crystal(m: Model, color: Color3)
	for i, r in { { 0, 2.4, 0.9 }, { -0.6, 1.5, 0.7 }, { 0.65, 1.7, 0.65 } } do
		local lean = CF(r[1], -1, 0) * angles(0, i, -r[1] * 0.5)
		box(m, lean * CF(0, r[2] * 0.4, 0), V(r[3], r[2] * 0.8, r[3]), shade(color, 0.1 * i - 0.1))
		Kit.stack(m, lean * CF(0, r[2] * 0.8, 0), r[2] * 0.3, r[3], 0.1, 4, { color = shade(color, 0.4) })
	end
end
local function spool(m: Model, color: Color3)
	for _, y in { -0.95, 0.95 } do
		Kit.cylinder(m, CF(0, y, 0), 0.3, 1.9, { color = WOOD })
	end
	for i = 0, 4 do
		Kit.cylinder(
			m,
			CF(0, -0.64 + i * 0.32, 0),
			0.32,
			1.45 + (i % 2) * 0.12,
			{ color = shade(color, (i % 2) * 0.12) }
		)
	end
end
local function mushroom(m: Model, color: Color3)
	Kit.cylinder(m, CF(0, -0.55, 0), 1.3, 0.7, { color = rgb(245, 232, 205) })
	egg(m, CF(0, 0.3, 0), V(2.4, 1.5, 2.4), color)
	for _, p in { V(-0.5, 0.65, -0.85), V(0.45, 0.4, -1.05), V(0.1, 0.95, -0.4) } do
		egg(m, CF(p), V(0.4, 0.34, 0.26), WHITE)
	end
end
local function logs(m: Model, color: Color3)
	for _, p in { V(-0.55, -0.5, 0), V(0.55, -0.5, 0), V(0, 0.4, 0) } do
		disc(m, CF(p), 2, 1, color)
		disc(m, CF(p + V(0, 0, -1.01)), 0.06, 0.72, shade(color, 0.45))
	end
end

local function clock(m: Model)
	disc(m, CF(0, 0, 0), 0.5, 2.5, WOOD)
	disc(m, CF(0, 0, -0.26), 0.1, 2.05, WHITE)
	rod(m, V(0, 0, -0.36), V(0, 0.72, -0.36), 0.18, BLACK)
	rod(m, V(0, 0, -0.36), V(0.5, -0.2, -0.36), 0.18, RED)
end
local function lock(m: Model)
	box(m, CF(0, -0.5, 0), V(1.8, 1.5, 0.8), GOLD)
	for _, s in { -1, 1 } do
		rod(m, V(s * 0.55, 0.2, 0), V(s * 0.55, 0.85, 0), 0.32, STEEL)
		rod(m, V(s * 0.55, 0.85, 0), V(0, 1.3, 0), 0.32, STEEL)
	end
	disc(m, CF(0, -0.35, -0.42), 0.1, 0.5, BLACK)
	box(m, CF(0, -0.72, -0.42), V(0.2, 0.6, 0.1), BLACK)
end

local function gear(m: Model, color: Color3)
	disc(m, CF(0, 0, 0), 0.7, 1.9, color)
	disc(m, CF(0, 0, -0.32), 0.2, 1.25, shade(color, 0.3))
	disc(m, CF(0, 0, -0.42), 0.12, 0.7, rgb(72, 52, 44))
	for i = 0, 7 do
		box(m, angles(0, 0, i * pi / 4) * CF(0, 1.08, 0), V(0.5, 0.56, 0.68), color)
	end
end
local function shovel(m: Model)
	local tilt = angles(0, 0, -0.6)
	rod(m, (tilt * CF(0, -0.2, 0)).Position, (tilt * CF(0, 1.7, 0)).Position, 0.26, WOOD)
	rod(m, (tilt * CF(-0.4, 1.75, 0)).Position, (tilt * CF(0.4, 1.75, 0)).Position, 0.26, GOLD)
	egg(m, tilt * CF(0, -0.95, 0), V(1.35, 1.9, 0.4), STEEL)
	egg(m, tilt * CF(0, -0.9, -0.14), V(0.9, 1.35, 0.3), shade(STEEL, 0.4))
end

local list: { [string]: Icon } = {}
local function icon(name: string, options: Model3D.Options, build: Builder)
	list[name] = { build = build, options = options }
end

icon("shop", { yaw = 24, pitch = 30 }, function(m) -- woven basket of finds
	Kit.stack(m, CF(0, -1.15, 0), 1.5, 1.7, 2.5, 5, { color = rgb(214, 148, 74) })
	for i = 0, 2 do
		Kit.cylinder(m, CF(0, -0.9 + i * 0.5, 0), 0.14, 1.97 + i * 0.29, { color = rgb(164, 100, 44) })
	end
	Kit.cylinder(m, CF(0, 0.38, 0), 0.26, 2.75, { color = rgb(164, 100, 44) })
	for _, s in { -1, 1 } do
		rod(m, V(s * 1.25, 0.4, 0), V(s * 1.0, 1.5, 0), 0.24, rgb(140, 82, 38))
		rod(m, V(s * 1.0, 1.5, 0), V(0, 1.95, 0), 0.24, rgb(140, 82, 38))
	end
	egg(m, CF(-0.55, 0.62, -0.35), V(1.05, 1.05, 1.05), RED)
	egg(m, CF(0.5, 0.66, -0.4), V(0.95, 1.2, 0.9), rgb(255, 178, 50))
	egg(m, CF(0.05, 0.75, 0.4), V(1.1, 1.1, 1.1), rgb(120, 110, 224))
	leaf(m, CF(-0.1, 1.15, -0.5) * angles(0, 0, 0.7), 0.95, LEAF)
end)
icon("research", { yaw = 18, pitch = 12 }, function(m) -- a flask with a sprout in it
	egg(m, CF(0, -0.45, 0), V(2.3, 2.1, 2.1), rgb(70, 178, 240))
	egg(m, CF(0, 0, 0), V(2.0, 0.84, 2.0), rgb(140, 220, 255))
	Kit.cylinder(m, CF(0, 0.75, 0), 0.9, 0.85, { color = rgb(196, 236, 255) })
	Kit.cylinder(m, CF(0, 1.22, 0), 0.24, 1.15, { color = WHITE })
	rod(m, V(0, 1.2, 0), V(0, 1.9, 0), 0.16, shade(LEAF, -0.2))
	leaf(m, CF(-0.45, 2.05, 0) * angles(0, 0, 1), 1, LEAF)
	leaf(m, CF(0.45, 2.15, 0) * angles(0, 0, -1), 1, shade(LEAF, 0.2))
	egg(m, CF(-0.55, -0.2, -0.88), V(0.34, 0.62, 0.2), WHITE)
	egg(m, CF(0.35, -0.75, -0.92), V(0.3, 0.3, 0.2), rgb(200, 240, 255))
	egg(m, CF(0.1, -0.3, -1.0), V(0.2, 0.2, 0.14), rgb(200, 240, 255))
end)
icon(
	"trial",
	{ yaw = 16, pitch = 16 },
	function(m) -- the host of the challenge: headband, crest, the one antenna he has left
		local rust, dark = rgb(222, 116, 56), rgb(140, 62, 34)
		box(m, CF(0, 0, 0), V(2.4, 1.9, 1.7), rust)
		box(m, CF(0, 0.66, 0), V(2.54, 0.36, 1.84), RED)
		for i, tall in { 0.8, 0.65, 0.45 } do
			box(
				m,
				CF(0, 0.9 + tall / 2, -0.95 + i * 0.52) * angles(0.2, 0, 0),
				V(0.8, tall, 0.5),
				shade(GOLD, (2 - i) * 0.16)
			)
		end
		rod(m, V(0.85, 0.9, -0.3), V(1.35, 1.7, -0.4), 0.26, dark)
		for _, s in { -1, 1 } do
			box(m, CF(s * 0.74, 0.02, -0.86), V(0.64, 0.72, 0.2), BLACK)
			box(m, CF(s * 0.6, 0.2, -0.98), V(0.24, 0.24, 0.1), WHITE)
			box(m, CF(s * 0.62, -0.78, -1.2) * angles(0, s * 0.3, 0), V(0.42, 0.42, 1.1), WHITE)
			box(m, CF(s * 0.44, -0.78, -1.76) * angles(0, s * -0.5, 0), V(0.66, 0.38, 0.38), WHITE)
		end
	end
)
icon("settings", { yaw = 16, pitch = 10 }, function(m)
	gear(m, STEEL)
end)
icon("quests", { yaw = -16, pitch = 10 }, function(m) -- note on a leaf
	leaf(m, CF(0.35, 0, 0.35) * angles(0, 0, -0.35), 3.3, LEAF)
	box(m, CF(-0.1, 0, 0), V(1.8, 2.3, 0.16), rgb(255, 240, 204))
	for i = 0, 2 do
		disc(
			m,
			CF(-0.65, 0.68 - i * 0.65, -0.12),
			0.12,
			0.34,
			if i < 2 then rgb(84, 176, 60) else rgb(220, 196, 150)
		)
		box(m, CF(0.2, 0.68 - i * 0.65, -0.1), V(0.95, 0.18, 0.08), rgb(160, 116, 76))
	end
end)
icon("queens", { yaw = 14, pitch = 16 }, function(m)
	crown(m, CF(0, -0.5, 0), 1.2)
end)
icon("trophy", { yaw = 16, pitch = 12 }, function(m) -- gold cup with a red star
	box(m, CF(0, -1.45, 0), V(1.7, 0.5, 1.3), WOOD)
	Kit.stack(m, CF(0, -1.2, 0), 0.3, 1.2, 0.6, 3, { color = shade(GOLD, -0.12) })
	Kit.cylinder(m, CF(0, -0.75, 0), 0.7, 0.42, { color = shade(GOLD, -0.12) })
	Kit.stack(m, CF(0, -0.6, 0), 1.75, 0.9, 2.25, 6, { color = GOLD })
	Kit.cylinder(m, CF(0, 1.22, 0), 0.26, 2.5, { color = shade(GOLD, 0.35) })
	Kit.cylinder(m, CF(0, 1.37, 0), 0.06, 2.05, { color = shade(GOLD, -0.4) })
	for _, s in { -1, 1 } do
		local last = V(s * 0.95, 0.9, 0)
		for _, p in { V(1.55, 0.95, 0), V(1.75, 0.45, 0), V(1.4, -0.1, 0), V(0.75, -0.3, 0) } do
			local at = V(s * p.X, p.Y, 0)
			rod(m, last, at, 0.28, shade(GOLD, 0.15))
			last = at
		end
	end
	for i = 0, 4 do
		egg(m, CF(0, 0.38, -1.02) * angles(0, 0, i * pi * 0.4) * CF(0, 0.26, 0), V(0.32, 0.62, 0.2), RED)
	end
	egg(m, CF(0, 0.38, -1.06), V(0.46, 0.46, 0.2), RED)
	egg(m, CF(-0.72, 0.75, -0.82), V(0.2, 0.5, 0.14), WHITE)
end)
icon("allies", { yaw = 0, pitch = 6 }, function(m)
	local a, b = Kit.model("a"), Kit.model("b")
	face(a, rgb(224, 92, 60), false)
	face(b, rgb(74, 146, 226), false)
	a:PivotTo(CF(-0.95, 0.1, 0.5) * angles(0, -0.3, 0.1))
	b:PivotTo(CF(0.95, -0.25, -0.4) * angles(0, 0.3, -0.1))
	a.Parent, b.Parent = m, m
end)
icon("supercolony", { yaw = 16, pitch = 16 }, function(m) -- one hill, three banners
	Kit.stack(m, CF(0, -1.3, 0), 1.6, 3.6, 1.7, 5, { color = rgb(170, 104, 58) })
	Kit.cylinder(m, CF(0, 0.38, 0), 0.2, 1.9, { color = LEAF })
	for i, color in { rgb(226, 74, 60), GOLD, rgb(58, 134, 232) } do
		local x, z = (i - 2) * 1.05, if i == 2 then 0.3 else -0.35
		local base = if i == 2 then 0.4 else -0.6
		rod(m, V(x, base, z), V(x, base + 1.7, z), 0.15, WOOD)
		box(m, CF(x + 0.4, base + 1.35, z), V(0.75, 0.6, 0.12), color)
	end
	egg(m, CF(0, -0.75, -1.5), V(0.9, 1.05, 0.5), BLACK)
end)
icon("craft", { yaw = 20, pitch = 16 }, function(m) -- hammer over a gear
	gear(m, rgb(236, 170, 72))
	local tilt = CF(0, 0, -0.9) * angles(0, 0, 0.75)
	rod(m, (tilt * CF(0, -1.7, 0)).Position, (tilt * CF(0, 1, 0)).Position, 0.32, WOOD)
	box(m, tilt * CF(0, 1.1, 0), V(1.7, 0.75, 0.75), STEEL)
	box(m, tilt * CF(-0.9, 1.1, 0), V(0.24, 0.92, 0.92), shade(STEEL, -0.2))
end)
icon("colony", { yaw = 20, pitch = 14 }, function(m, color)
	Kit.stack(m, CF(0, -1.2, 0), 1.9, 3.2, 0.9, 6, { color = rgb(170, 104, 58) })
	Kit.cylinder(m, CF(0, -1.25, 0), 0.24, 3.7, { color = LEAF })
	egg(m, CF(0, -0.75, -1.35), V(0.85, 1.05, 0.5), BLACK)
	egg(m, CF(0.55, 0.1, -0.8), V(0.4, 0.5, 0.3), BLACK)
	rod(m, V(0, 0.6, 0), V(0, 2, 0), 0.16, WOOD)
	box(m, CF(0.5, 1.6, 0), V(0.95, 0.65, 0.12), color)
end)
icon("prestige", { yaw = 18, pitch = 12 }, function(m) -- a star rising out of the mound
	Kit.stack(m, CF(0, -1.5, 0), 1.2, 3.2, 1.3, 5, { color = rgb(170, 104, 58) })
	egg(m, CF(0, -1.2, -1.35), V(0.8, 0.8, 0.5), BLACK)
	for i = 0, 4 do
		local a = i / 5 * 2 * pi
		for step, d in { 0.95, 0.72, 0.46, 0.22 } do -- arms that run out in a point
			local from, to = (step - 1) * 0.33, step * 0.33
			rod(
				m,
				V(math.sin(a) * from, 0.75 + math.cos(a) * from, 0),
				V(math.sin(a) * to, 0.75 + math.cos(a) * to, 0),
				d,
				GOLD
			)
		end
	end
end)
icon("egg", { yaw = 20, pitch = 12 }, function(m) -- a queen's egg in its nest
	Kit.cylinder(m, CF(0, -1.25, 0), 0.7, 2.7, { color = rgb(164, 100, 44) })
	Kit.cylinder(m, CF(0, -0.95, 0), 0.4, 3, { color = rgb(214, 148, 74) })
	egg(m, CF(0, 0.15, 0), V(2.1, 2.9, 2.1), rgb(228, 238, 255))
	crown(m, CF(0, 1.25, 0), 0.62)
end)
icon("sell", { yaw = 20, pitch = 14 }, function(m) -- sack of sugar
	egg(m, CF(0, -0.35, 0), V(2.5, 2.3, 2.2), rgb(222, 168, 100))
	Kit.cylinder(m, CF(0, 0.75, 0), 0.24, 1.25, { color = RED })
	Kit.stack(m, CF(0, 0.85, 0), 0.6, 0.95, 1.7, 3, { color = rgb(240, 194, 128) })
	box(m, CF(0, 1.55, 0) * angles(0.4, 0.5, 0.2), V(0.75, 0.75, 0.75), WHITE)
	disc(m, CF(0, -0.35, -1.06), 0.14, 1.15, GOLD)
	box(m, CF(0, -0.35, -1.16) * angles(0, 0, pi / 4), V(0.5, 0.5, 0.1), WHITE)
end)
icon("sugar", { yaw = 30, pitch = 26 }, function(m)
	sugar(m)
end)
icon("amber", { yaw = 14, pitch = 10 }, function(m)
	gem(m, rgb(255, 150, 30))
	egg(m, CF(0.15, -0.15, -0.86), V(0.4, 0.28, 0.2), rgb(120, 52, 14))
	egg(m, CF(-0.14, -0.28, -0.84), V(0.26, 0.24, 0.2), rgb(120, 52, 14))
end)
icon("gift", { yaw = 26, pitch = 22 }, function(m)
	box(m, CF(0, -0.4, 0), V(2.1, 1.5, 2.1), rgb(240, 84, 76))
	box(m, CF(0, 0.5, 0), V(2.4, 0.5, 2.4), rgb(255, 110, 96))
	box(m, CF(0, -0.4, 0), V(0.5, 1.54, 2.16), GOLD)
	box(m, CF(0, -0.4, 0), V(2.16, 1.54, 0.5), GOLD)
	box(m, CF(0, 0.5, 0), V(0.5, 0.54, 2.46), GOLD)
	box(m, CF(0, 0.5, 0), V(2.46, 0.54, 0.5), GOLD)
	for _, s in { -1, 1 } do
		egg(m, CF(s * 0.5, 1.05, 0) * angles(0, 0, s * 0.5), V(1.05, 0.62, 0.55), shade(GOLD, 0.2))
	end
	egg(m, CF(0, 0.95, 0), V(0.5, 0.5, 0.55), GOLD)
end)
icon("starter", { yaw = 24, pitch = 20 }, function(m, color)
	box(m, CF(0, -0.75, 0), V(2.7, 1.2, 2.2), rgb(186, 116, 60))
	box(m, CF(0, -0.75, 0), V(2.76, 0.22, 2.26), GOLD)
	box(m, CF(0, 0.55, 1.1) * angles(0.5, 0, 0), V(2.7, 1.2, 0.3), rgb(206, 134, 74))
	Kit.stack(m, CF(-0.65, -0.2, 0), 1.15, 1.35, 0.4, 5, { color = rgb(150, 92, 52) })
	egg(m, CF(0.55, 0.05, -0.35), V(0.9, 0.9, 0.9), rgb(255, 160, 40))
	box(m, CF(0.7, 0.35, 0.4) * angles(0.3, 0.5, 0), V(0.75, 0.75, 0.75), WHITE)
	rod(m, V(-0.65, 0.9, 0), V(-0.65, 1.6, 0), 0.12, WOOD)
	box(m, CF(-0.35, 1.4, 0), V(0.55, 0.4, 0.08), color)
end)
icon("flag", { yaw = 12, pitch = 6 }, flag)
icon("shovel", { yaw = 10, pitch = 6 }, function(m)
	shovel(m)
end)
icon("soldier", { yaw = 14, pitch = 4 }, function(m)
	face(m, rgb(190, 52, 40), true)
end)
icon("worker", { yaw = 14, pitch = 4 }, function(m)
	face(m, rgb(226, 146, 68), false)
end)
icon("stash", { yaw = 24, pitch = 14 }, function(m) -- acorn-shell pack
	egg(m, CF(0, -0.35, 0), V(2.3, 2.4, 2), rgb(206, 140, 72))
	egg(m, CF(0, 0.55, 0), V(2.6, 1.2, 2.3), rgb(124, 76, 44))
	Kit.cylinder(m, CF(0, 1.3, 0), 0.5, 0.3, { color = rgb(100, 60, 34) })
	box(m, CF(0, -0.55, -0.95), V(1.2, 0.95, 0.35), rgb(232, 176, 104))
	box(m, CF(0, -0.18, -1.0), V(1.3, 0.35, 0.4), rgb(124, 76, 44))
	egg(m, CF(0, -0.32, -1.2), V(0.28, 0.28, 0.2), GOLD)
end)
icon("mandibles", { yaw = 0, pitch = 8 }, function(m) -- two jaws closing on a pebble
	for _, s in { -1, 1 } do
		local last = V(s * 0.75, -1.3, 0)
		for i = 1, 6 do
			local a = i / 6 * 2.5
			local at = V(s * (0.75 + math.sin(a) * 0.75), -1.3 + i * 0.42, 0)
			rod(m, last, at, 0.72 - i * 0.075, if i > 4 then shade(SHELL, 0.25) else SHELL)
			last = at
		end
		for i = 0, 1 do -- teeth on the inner edge
			local y = 0.15 + i * 0.5
			rod(m, V(s * 1.35, y, 0), V(s * 0.85, y + 0.12, 0), 0.26, shade(SHELL, 0.35))
		end
	end
	egg(m, CF(0, -1.45, 0), V(2.1, 0.95, 1.1), shade(SHELL, -0.15))
	egg(m, CF(0, 0.3, 0), V(0.95, 0.9, 0.9), rgb(190, 190, 200))
end)
icon("swarm", { yaw = 10, pitch = 6 }, function(m, color)
	local f, a = Kit.model("f"), Kit.model("a")
	flag(f, color)
	face(a, rgb(190, 52, 40), true)
	f:PivotTo(CF(1.05, 0.75, 0.9))
	a:PivotTo(CF(-0.25, -0.35, 0))
	f.Parent, a.Parent = m, m
end)
icon("clock", { yaw = 14, pitch = 8 }, function(m)
	clock(m)
end)
icon("yes", { yaw = 12, pitch = 6 }, function(m)
	disc(m, CF(0, 0, 0), 0.6, 2.5, WHITE)
	rod(m, V(0.65, 0, -0.5), V(0.2, -0.5, -0.5), 0.4, rgb(76, 170, 48))
	rod(m, V(0.2, -0.5, -0.5), V(-0.7, 0.55, -0.5), 0.4, rgb(76, 170, 48))
end)
icon("no", { yaw = 12, pitch = 6 }, function(m)
	disc(m, CF(0, 0, 0), 0.6, 2.5, WHITE)
	rod(m, V(-0.55, -0.55, -0.5), V(0.55, 0.55, -0.5), 0.4, RED)
	rod(m, V(0.55, -0.55, -0.5), V(-0.55, 0.55, -0.5), 0.4, RED)
end)
icon("lock", { yaw = 18, pitch = 10 }, function(m)
	lock(m)
end)
icon("event", { yaw = 14, pitch = 10 }, function(m) -- cloud with a bolt
	egg(m, CF(-0.7, 0.45, 0), V(1.5, 1.3, 1.2), rgb(214, 226, 240))
	egg(m, CF(0.75, 0.4, 0), V(1.5, 1.2, 1.2), rgb(200, 214, 232))
	egg(m, CF(0, 0.75, 0), V(1.7, 1.7, 1.4), WHITE)
	box(m, CF(0.15, -0.4, -0.3) * angles(0, 0, -0.45), V(0.5, 1, 0.3), GOLD)
	box(m, CF(-0.1, -1.1, -0.3) * angles(0, 0, -0.45), V(0.34, 0.95, 0.3), GOLD)
end)
icon("night", { yaw = 16, pitch = 8 }, function(m) -- crescent and star
	local last: Vector3? = nil
	for i = 0, 14 do
		local a = 0.7 + i / 14 * 4.2
		local at = V(math.cos(a), math.sin(a), 0)
		if last then
			rod(m, last, at, 0.14 + math.sin((i - 0.5) / 14 * pi) * 0.72, rgb(196, 176, 255))
		end
		last = at
	end
	egg(m, CF(0.65, 0.35, -0.1), V(0.24, 0.95, 0.2), GOLD)
	egg(m, CF(0.65, 0.35, -0.1), V(0.95, 0.24, 0.2), GOLD)
end)
icon("calendar", { yaw = 20, pitch = 12 }, function(m)
	box(m, CF(0, -0.15, 0), V(2.3, 2.1, 0.5), WHITE)
	box(m, CF(0, 0.75, -0.04), V(2.34, 0.62, 0.52), RED)
	for _, s in { -1, 1 } do
		rod(m, V(s * 0.6, 0.85, -0.3), V(s * 0.6, 1.35, -0.3), 0.24, STEEL)
	end
	for x = -1, 1 do
		for y = 0, 1 do
			local last = x == 1 and y == 1
			box(
				m,
				CF(x * 0.65, 0.05 - y * 0.65, -0.28),
				V(0.42, 0.42, 0.1),
				if last then GOLD else rgb(196, 188, 190)
			)
		end
	end
end)
icon("book", { yaw = 26, pitch = 18 }, function(m)
	box(m, CF(0, 0, 0.3), V(1.9, 2.4, 0.16), rgb(56, 120, 220))
	box(m, CF(0.06, 0, 0), V(1.7, 2.2, 0.5), WHITE)
	box(m, CF(0, 0, -0.3), V(1.9, 2.4, 0.16), rgb(72, 146, 246))
	box(m, CF(-0.92, 0, 0), V(0.18, 2.4, 0.74), rgb(40, 92, 180))
	box(m, CF(0.45, -1.2, -0.05), V(0.3, 0.6, 0.1), RED)
	egg(m, CF(0.05, 0.42, -0.42), V(0.62, 0.56, 0.14), GOLD) -- a small ant on the cover
	egg(m, CF(0.05, 0.02, -0.42), V(0.4, 0.4, 0.14), GOLD)
	egg(m, CF(0.05, -0.48, -0.42), V(0.74, 0.8, 0.14), GOLD)
end)
icon("robux", { yaw = 14, pitch = 8 }, function(m) -- generic premium token, not the Robux logo
	disc(m, CF(0, 0, 0), 0.6, 2.4, GOLD)
	disc(m, CF(0, 0, -0.3), 0.14, 1.85, shade(GOLD, 0.4))
	leaf(m, CF(0, 0, -0.42), 1.3, rgb(230, 130, 20))
end)
icon(
	"token",
	{ yaw = 18, pitch = 8 },
	function(m) -- of the Amber Rain: a pale coin like those that fall, no gem
		disc(m, CF(0, 0, 0), 0.5, 2.5, rgb(92, 36, 8))
		disc(m, CF(0, 0, -0.2), 0.3, 2.1, rgb(255, 244, 178))
		leaf(m, CF(0, 0, -0.4), 1.25, rgb(92, 36, 8))
	end
)
icon("help", { yaw = 16, pitch = 8 }, function(m) -- a question mark of blocks
	for i, color in { shade(GOLD, -0.45), GOLD } do -- a dark one behind the bright one
		local z, more = if i == 1 then 0 else -0.3, if i == 1 then 0.2 else 0
		for _, part in
			{
				{ 0.72, 0.85, 0.5, 0.6 }, -- the hook, its top, its side, back to the middle, the dot
				{ 0, 1.3, 1.5, 0.5 },
				{ -0.72, 0.8, 0.5, 1 },
				{ -0.25, 0.25, 1, 0.5 },
				{ 0, -0.1, 0.5, 0.6 },
				{ 0, -0.95, 0.56, 0.52 },
			}
		do
			box(m, CF(part[1], part[2], z), V(part[3] + more, part[4] + more, 0.5), color)
		end
	end
end)
icon("speed", { yaw = 14, pitch = 8 }, function(m)
	for i = 0, 1 do
		for _, s in { -1, 1 } do
			rod(m, V(0.7 - i * 1.1, s * 0.95, 0), V(-0.25 - i * 1.1, 0, 0), 0.48, GOLD)
		end
	end
end)
icon("music", { yaw = 14, pitch = 8 }, function(m) -- two joined notes
	local blue = rgb(120, 200, 255)
	for _, s in { -1, 1 } do
		egg(m, CF(s * 0.75 - 0.25, -0.85 + s * 0.12, 0) * angles(0, 0, 0.35), V(0.95, 0.7, 0.6), blue)
		rod(m, V(s * 0.75 + 0.12, -0.8 + s * 0.12, 0), V(s * 0.75 + 0.12, 0.95 + s * 0.12, 0), 0.24, blue)
	end
	rod(m, V(-0.63, 0.83, 0), V(0.87, 1.07, 0), 0.5, WHITE)
end)
icon("sound", { yaw = 18, pitch = 8 }, function(m) -- loudspeaker with two waves
	box(m, CF(-0.95, 0, 0), V(0.6, 0.85, 0.7), STEEL)
	rod(m, V(-0.75, 0, 0), V(-0.1, 0, 0), 0.8, GOLD)
	disc(m, CF(-0.1, 0, 0) * angles(0, 0.9, 0), 0.5, 1.8, GOLD)
	for i = 1, 2 do
		local r = 0.35 + i * 0.45
		local last: Vector3? = nil
		for k = -3, 3 do
			local at = V(0.2 + math.cos(k * 0.24) * r, math.sin(k * 0.24) * r * 1.2, 0)
			if last then
				rod(m, last, at, 0.2, WHITE)
			end
			last = at
		end
	end
end)
icon("home", { yaw = 22, pitch = 14 }, function(m)
	Kit.stack(m, CF(0, -1.2, 0), 2.3, 2.9, 0.7, 7, { color = rgb(170, 104, 58) })
	egg(m, CF(0, -0.7, -1.2), V(0.85, 1.1, 0.5), BLACK)
end)
icon("heart", { yaw = 14, pitch = 8 }, function(m)
	for _, s in { -1, 1 } do
		egg(m, CF(s * 0.5, 0.45, 0) * angles(0, 0, s * 0.5), V(1.25, 1.5, 0.9), RED)
		rod(m, V(s * 0.75, 0.1, 0), V(0, -1.05, 0), 0.85, RED)
	end
	egg(m, CF(0, 0, 0), V(1.2, 1.2, 0.85), RED)
	egg(m, CF(-0.6, 0.7, -0.4), V(0.4, 0.3, 0.15), WHITE)
end)
icon("shield", { yaw = 14, pitch = 8 }, function(m)
	box(m, CF(0, 0.5, 0), V(2, 1.3, 0.4), rgb(80, 150, 226))
	egg(m, CF(0, -0.1, 0), V(2.05, 2.7, 0.42), rgb(80, 150, 226))
	box(m, CF(0, 0.05, -0.16), V(0.34, 2, 0.24), WHITE)
	box(m, CF(0, 0.4, -0.16), V(1.4, 0.34, 0.24), WHITE)
end)

icon("picnic", { yaw = 24, pitch = 34 }, function(m) -- blanket, basket and a slice of cake
	for x = -1, 1 do
		for z = -1, 1 do
			box(m, CF(x * 0.95, -0.9, z * 0.95), V(0.95, 0.12, 0.95), if (x + z) % 2 == 0 then RED else WHITE)
		end
	end
	Kit.stack(m, CF(-0.45, -0.85, 0.3), 1, 1.2, 1.6, 4, { color = rgb(214, 148, 74) })
	for _, s in { -1, 1 } do
		rod(m, V(-0.45 + s * 0.75, 0.1, 0.3), V(-0.45, 1, 0.3), 0.16, rgb(140, 82, 38))
	end
	box(m, CF(0.8, -0.5, -0.6) * angles(0, 0.5, 0), V(0.9, 0.55, 0.7), rgb(255, 226, 170))
	egg(m, CF(0.8, -0.1, -0.6), V(0.4, 0.4, 0.4), RED)
end)
icon("stump", { yaw = 20, pitch = 30 }, function(m)
	Kit.stack(m, CF(0, -1, 0), 1.6, 2.6, 1.9, 4, { color = rgb(140, 92, 58) })
	Kit.cylinder(m, CF(0, 0.66, 0), 0.1, 1.75, { color = rgb(232, 190, 130) })
	Kit.cylinder(m, CF(0, 0.74, 0), 0.06, 1.1, { color = rgb(200, 148, 92) })
	Kit.cylinder(m, CF(0, 0.79, 0), 0.05, 0.55, { color = rgb(232, 190, 130) })
	egg(m, CF(0.1, -0.55, -1.15), V(0.7, 0.9, 0.4), BLACK)
	leaf(m, CF(0.95, 0.7, -0.4) * angles(0, 0, -0.7), 1, LEAF)
end)
icon("flower", { yaw = 12, pitch = 14 }, function(m)
	rod(m, V(0, -1.7, 0), V(0, 0.2, 0), 0.24, shade(LEAF, -0.2))
	leaf(m, CF(0.55, -1.05, 0) * angles(0, 0, -1), 1.1, LEAF)
	for i = 0, 6 do
		egg(
			m,
			angles(0, 0, i * pi * 2 / 7) * CF(0, 1, 0) + V(0, 0.4, 0),
			V(0.85, 1.2, 0.3),
			rgb(255, 140, 178)
		)
	end
	egg(m, CF(0, 0.4, -0.16), V(1.15, 1.15, 0.6), GOLD)
end)
icon("dew", { yaw = 24, pitch = 20 }, function(m)
	drop(m, rgb(96, 190, 246))
end)
icon("twig", { yaw = 24, pitch = 16 }, function(m) -- tent of twigs
	for i = 0, 5 do
		local a = i * pi / 3
		rod(
			m,
			V(math.cos(a) * 1.35, -1.1, math.sin(a) * 1.35),
			V(-math.cos(a) * 0.25, 1.35, -math.sin(a) * 0.25),
			0.3,
			if i % 2 == 0 then WOOD else shade(WOOD, -0.2)
		)
	end
	Kit.stack(m, CF(0, -1.05, 0), 1.7, 2.1, 0.5, 5, { color = shade(LEAF, -0.1) })
	egg(m, CF(0, -0.7, -0.95), V(0.6, 0.85, 0.3), BLACK)
end)
icon("market", { yaw = 24, pitch = 16 }, function(m) -- striped stall
	box(m, CF(0, -0.75, 0), V(2.4, 0.9, 1.4), WOOD)
	for _, s in { -1, 1 } do
		rod(m, V(s * 1.1, -1.1, -0.5), V(s * 1.1, 0.9, -0.5), 0.18, shade(WOOD, -0.3))
	end
	for i = -2, 2 do
		box(
			m,
			CF(i * 0.52, 1, -0.2) * angles(-0.4, 0, 0),
			V(0.52, 0.18, 1.9),
			if i % 2 == 0 then RED else WHITE
		)
	end
	egg(m, CF(-0.5, -0.1, -0.2), V(0.6, 0.6, 0.6), GOLD)
	egg(m, CF(0.4, -0.1, -0.2), V(0.7, 0.6, 0.6), rgb(120, 110, 224))
end)

---------------------------------------------------------------- materials

local shapes: { [string]: (Model, Color3) -> () } = {
	crumbs = pile,
	seeds = grains,
	clay = brick,
	leaves = function(m, c)
		leaf(m, CF(-0.35, 0, 0.1) * angles(0, 0, 0.4), 2.6, c)
		leaf(m, CF(0.45, -0.1, -0.2) * angles(0, 0, -0.5), 2.2, shade(c, 0.15))
	end,
	antbread = function(m, c)
		egg(m, CF(0, 0, 0), V(2.6, 1.6, 1.7), shade(c, -0.15))
		for i = -1, 1 do
			box(m, CF(i * 0.62, 0.66, -0.12) * angles(0.1, 0, 0.45), V(0.24, 0.3, 1), shade(c, 0.35))
		end
	end,
	berry = function(m, c)
		egg(m, CF(0, -0.2, 0), V(2, 2.2, 2), c)
		for i = 0, 4 do
			leaf(
				m,
				CF(0, 0.85, 0) * angles(0, i * pi * 0.4, 0) * CF(0, 0.1, -0.5) * angles(-1.2, 0, 0),
				0.9,
				LEAF
			)
		end
		for _, p in
			{
				V(-0.45, 0.05, -0.85),
				V(0.4, 0.1, -0.86),
				V(0, -0.45, -0.95),
				V(0.55, -0.6, -0.72),
				V(-0.55, -0.65, -0.7),
			}
		do
			egg(m, CF(p), V(0.16, 0.24, 0.12), rgb(255, 226, 130))
		end
	end,
	fungus = mushroom,
	honeydew = drop,
	fiber = logs,
	pebbles = function(m, c)
		egg(m, CF(-0.55, -0.4, 0), V(1.5, 1.1, 1.3), c)
		egg(m, CF(0.65, -0.5, -0.2), V(1.2, 0.9, 1.1), shade(c, 0.2))
		egg(m, CF(0.05, 0.4, 0), V(1.3, 0.9, 1.1), shade(c, -0.12))
	end,
	bricks = brick,
	pollen = grains,
	honey = function(m, c)
		Kit.cylinder(m, CF(0, -0.3, 0), 1.7, 2, { color = c })
		Kit.cylinder(m, CF(0, 0.72, 0), 0.4, 2.2, { color = rgb(255, 240, 204) })
		egg(m, CF(0.4, 0.45, -0.85), V(0.5, 0.95, 0.4), rgb(255, 240, 204))
		box(m, CF(0, -0.4, -0.95), V(1, 0.7, 0.2), WHITE)
	end,
	pheromone = vial,
	quartz = crystal,
	nectar = drop,
	jelly = vial,
	spores = mushroom,
	glow = vial,
	moondew = drop,
	frostsilk = spool,
	sunstone = gem,
	stormglass = crystal,
	dreams = vial,
	heartwood = logs,
}
for _, def in Materials.list do
	local build = shapes[def.id]
	list["m:" .. def.id] = {
		build = function(m)
			build(m, def.color)
		end,
		options = { yaw = 24, pitch = 20 },
	}
end

local Icons = {}
function Icons.emblem(id: string, color: Color3, props: Ui.Props): Frame
	return Model3D.lazy(`emblem:{id}:{color:ToHex()}`, function()
		local m = Kit.model(id)
		Emblems.build(m, id, CF(), 2, color)
		return m
	end, { yaw = 0, pitch = 0 }, props)
end
-- `unknown`: only her outline, for queens the player has yet to meet. `aspect`: width / height of where she stands.
function Icons.queen(id: string, props: Ui.Props, unknown: boolean?, aspect: number?): Frame
	return Model3D.lazy(`queen:{id}`, function()
		return Queens.still(id)
	end, {
		yaw = QueenView.options.yaw,
		pitch = QueenView.options.pitch,
		zoom = QueenView.options.zoom,
		figure = true,
		aspect = aspect,
		silhouette = unknown,
	}, props)
end
-- For tools/pictures.
function Icons.names(): { string }
	local names: { string } = {}
	for name in list do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end
function Icons.has(name: string): boolean
	return list[name] ~= nil
end
-- `tint` colours the parts that carry the player's colony colour.
function Icons.view(name: string, props: Ui.Props?, outline: number?, tint: Color3?): Frame
	local entry = list[name] or error("no icon " .. name)
	local color = tint or RED
	local options = table.clone(entry.options)
	options.outline = outline
	return Model3D.lazy(`icon:{name}:{color:ToHex()}`, function()
		local m = Kit.model(name)
		entry.build(m, color)
		return m
	end, options, props)
end
-- For the tiny ones: the uploaded image on every device, see Model3D.Options.
function Icons.flat(name: string, props: Ui.Props?): Frame
	local entry = list[name] or error("no icon " .. name)
	local options = table.clone(entry.options)
	options.flat = true
	return Model3D.lazy(`icon:{name}:{RED:ToHex()}`, function()
		local m = Kit.model(name)
		entry.build(m, RED)
		return m
	end, options, props)
end
-- The bare model, for use in the yard itself.
function Icons.model(name: string): Model
	local entry = list[name] or error("no icon " .. name)
	local m = Kit.model(name)
	entry.build(m, RED)
	return m
end
-- Square icon of a fixed size.
function Icons.at(name: string, size: number, props: Ui.Props?): Frame
	return Icons.view(name, Ui.apply({ Size = UDim2.fromOffset(size, size) } :: any, props))
end
return Icons
