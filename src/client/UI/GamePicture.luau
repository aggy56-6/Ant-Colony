--!strict
-- What each of the Ant Games looks like in a picture, built like every other model.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Ants = require(Shared.Models.Ants)
local Kit = require(Shared.Models.Kit)
local Cards = require(script.Parent.Cards)
local Icons = require(script.Parent.Icons)
local Model3D = require(script.Parent.Model3D)
local Ui = require(script.Parent.Ui)
local V, C, A, rgb = Vector3.new, CFrame.new, CFrame.Angles, Kit.rgb

local GREEN, SAND, SOIL, WHITE = rgb(92, 190, 62), rgb(232, 190, 120), rgb(138, 88, 56), rgb(250, 246, 236)
local INK, RED, GOLD = rgb(40, 30, 36), rgb(232, 64, 62), rgb(255, 196, 60)

local function ant(m: Model, color: Color3, at: CFrame, scale: number)
	local model = Ants.build("ant", color, scale, 3).model
	model:PivotTo(at)
	model.Parent = m
end
local function leaf(m: Model, at: CFrame, size: number, color: Color3)
	Kit.egg(m, at, V(size * 0.62, size * 0.1, size), { color = color })
	Kit.block(m, at * C(0, size * 0.05, 0), V(size * 0.05, size * 0.06, size * 0.9), { color = WHITE })
end

type Draw = (m: Model, mine: Color3) -> ()
local SCENES: { [string]: Draw } = {
	ant_race = function(m, mine)
		Kit.block(m, C(0, -0.5, 0), V(9, 1, 11), { color = GREEN })
		Kit.block(m, C(0, 0.05, 0), V(7.4, 0.3, 11.02), { color = SAND })
		Kit.block(m, C(0, 0.22, 0), V(0.25, 0.1, 11.02), { color = WHITE })
		for i = 0, 7 do -- the finish
			for k = 0, 1 do
				Kit.block(
					m,
					C(-3.24 + i * 0.925, 0.25, -4 + k * 0.9),
					V(0.92, 0.1, 0.9),
					{ color = if (i + k) % 2 == 0 then WHITE else INK }
				)
			end
		end
		for side = -1, 1, 2 do
			Kit.block(m, C(side * 4, 2.6, -3.6), V(0.4, 5.2, 0.4), { color = SOIL })
		end
		Kit.block(m, C(0, 5, -3.6), V(8.8, 1.3, 0.4), { color = RED })
		ant(m, mine, C(-1.8, 1.4, -1) * A(0, 0.15, 0), 1.15)
		ant(m, rgb(74, 146, 226), C(1.9, 1.4, 2.4) * A(0, -0.1, 0), 1.15)
	end,
	leaf_catch = function(m, mine)
		Kit.cylinder(m, C(0, -0.4, 0), 0.8, 9, { color = GREEN })
		ant(m, mine, C(0, 1.1, 0) * A(0, 0.5, 0), 1.5)
		leaf(m, C(0, 5.1, -0.4) * A(0.7, 0.5, 0.25), 5.4, rgb(120, 214, 70))
		leaf(m, C(-3.2, 7, 0.6) * A(1.1, -0.4, 0.5), 3.8, GOLD)
		leaf(m, C(3, 7.6, 0.4) * A(1, 0.6, -0.5), 4, rgb(255, 130, 50))
	end,
	tunnel_dash = function(m, mine) -- a block of ground cut open: the ant bites her way through, her tunnel behind her
		local function earth(
			x: number,
			y: number,
			z: number,
			wide: number,
			tall: number,
			deep: number,
			shade: number
		)
			Kit.block(m, C(x, y, z), V(wide, tall, deep), { color = Kit.shade(SOIL, shade) })
		end
		earth(0, 3.4, 3.2, 14, 9.6, 1, -0.45) -- the back of the tunnel
		earth(0, -0.6, 0, 14, 1.6, 5.4, -0.2)
		earth(0, 7.2, 0, 14, 2, 5.4, 0.04)
		earth(-5.4, 3.2, 0, 3.2, 6, 5.4, 0.12) -- still solid, with a rough face
		Kit.block(m, C(0, 8.5, 0), V(14.2, 0.7, 5.6), { color = GREEN })
		for i, p in
			{ V(-3.4, 1.2, -1.4), V(-3.6, 3.2, -0.2), V(-3.3, 5, -1.3), V(-3.5, 4.3, 1.4), V(-3.4, 2, 1.3) }
		do
			Kit.block(m, C(p) * A(i, i * 0.7, 0.3), V(1.7, 1.7, 1.7), {
				color = Kit.shade(SOIL, if i % 2 == 0 then 0.24 else -0.1),
			})
		end
		for i, p in
			{ V(-1.4, 5.4, -2.4), V(0.6, 6, -2.9), V(2.6, 4.9, -2.6), V(4.8, 0.7, -1.9), V(5.8, 0.6, 0.4) }
		do
			Kit.block(m, C(p) * A(i, i, 0.4), V(1, 0.9, 0.9), { color = Kit.shade(SOIL, 0.1 + i % 2 * 0.16) })
		end
		for i, x in { -1.6, 2.2, 5 } do -- roots
			Kit.block(
				m,
				C(x, 5.6, -1.6) * A(0, 0, 0.25 - i % 2 * 0.5),
				V(0.5, 2.6, 0.5),
				{ color = rgb(214, 172, 122) }
			)
		end
		Kit.block(m, C(-5.6, 3.6, -2.8) * A(0, 0, math.pi / 4), V(1.9, 1.9, 0.9), {
			color = rgb(80, 230, 255),
			material = Enum.Material.Neon,
		})
		ant(m, mine, C(0.7, 0.2, -0.6) * A(0, math.pi / 2, 0), 1.6)
	end,
}

local GamePicture = {}
function GamePicture.view(id: string, props: Ui.Props?): Frame
	local draw = SCENES[id]
	if not draw then
		return Icons.view("trial", props, 0.06)
	end
	local mine = Cards.colonyColor()
	return Model3D.lazy(`game:{id}:{mine:ToHex()}`, function()
		local m = Kit.model(id)
		draw(m, mine)
		return m
	end, { yaw = 30, pitch = 22, zoom = 1.12, outline = 0.045 }, props)
end
return GamePicture
