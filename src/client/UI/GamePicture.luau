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
		leaf(m, C(0, 5.1, -0.4) * A(0.4, 0.5, 0.25), 4.2, rgb(120, 214, 70))
		leaf(m, C(-3.2, 7, 0.6) * A(0.9, -0.4, 0.5), 2.6, GOLD)
		leaf(m, C(3, 7.6, 0.4) * A(-0.7, 0.9, 0.6), 2.8, rgb(255, 130, 50))
	end,
	tunnel_dash = function(m, mine)
		for i = 0, 11 do -- the mouth of the tunnel
			local a = math.pi * 2 * i / 12
			Kit.block(
				m,
				C(math.sin(a) * 4, 3 + math.cos(a) * 4, 1) * A(0, 0, -a),
				V(2.5, 2, 3.4),
				{ color = Kit.shade(SOIL, if i % 2 == 0 then 0.12 else -0.08) }
			)
		end
		Kit.cylinder(m, C(0, 3, 2.9) * A(math.pi / 2, 0, 0), 0.4, 7.6, { color = INK })
		for side = -1, 1, 2 do
			Kit.egg(m, C(side * 2.4, 0.5, -1.6), V(1.5, 1.2, 1.4), { color = rgb(150, 146, 156) })
		end
		ant(m, mine, C(0, 1.4, -1) * A(0, 0.25, 0), 1.35)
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
