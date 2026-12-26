--!strict
-- The three nests of the Instinct Tree: one earth, and in each of them the light has a colour of its own.
local Motion = require(script.Parent.Parent.Motion)
local Theme = require(script.Parent.Parent.Theme)
local Ui = require(script.Parent.Parent.Ui)

local rgb = Color3.fromRGB
export type World = {
	tone: Theme.Tone, -- of a chamber whose instinct is learned
	icon: string, -- in the heart
	name: string, -- of the heart
	deep: Color3, -- earth
	stone: Color3, -- what lies in it
	dug: Color3, -- floor of a tunnel nobody uses yet
	floor: Color3, -- of one that is open
	trail: Color3, -- and of one that is full of light
	ant: Color3,
}

local Worlds = {}
Worlds.list = {
	Foraging = {
		tone = { light = rgb(170, 176, 92), face = rgb(122, 132, 62), lip = rgb(66, 74, 38) },
		icon = "m:leaves",
		name = "The Root Garden",
		deep = rgb(30, 25, 21),
		stone = rgb(41, 35, 27),
		dug = rgb(58, 49, 35),
		floor = rgb(94, 82, 48),
		trail = rgb(206, 188, 98),
		ant = Theme.ink,
	},
	Swarm = {
		tone = { light = rgb(206, 92, 54), face = rgb(170, 62, 34), lip = rgb(92, 32, 20) },
		icon = "swarm",
		name = "The War Burrow",
		deep = rgb(33, 20, 21),
		stone = rgb(46, 27, 26),
		dug = rgb(66, 37, 32),
		floor = rgb(112, 52, 34),
		trail = rgb(222, 122, 66),
		ant = Theme.ink,
	},
	Colony = {
		tone = { light = Theme.bands[6], face = Theme.bands[4], lip = Theme.bands[1] },
		icon = "queens",
		name = "The Royal Nest",
		deep = rgb(34, 23, 21),
		stone = rgb(48, 33, 27),
		dug = rgb(70, 48, 34),
		floor = rgb(122, 74, 38),
		trail = Theme.bands[7],
		ant = Theme.ink,
	},
} :: { [string]: World }

local REST = 90 -- how much further than the view the stones reach to each side, so they can slide
local SHARE = 0.16 -- of the way the view goes

-- Paints the wall behind the tunnels into `view`, `width` x `height`: bare earth with stones in it. Returns how to
-- slide them when the view moves.
function Worlds.wall(branch: string, view: Frame, width: number, height: number): (number, number) -> ()
	local world = Worlds.list[branch]
	local wall = Ui.frame({
		Name = "Earth",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = world.deep,
		ZIndex = 0,
		Parent = view,
	})
	if Motion.plain then
		return function() end
	end
	local layer = Ui.frame({ Name = "Stones", Size = UDim2.fromScale(1, 1), Parent = wall })
	local random = Random.new(#world.name)
	local wide, tall = 210, 150 -- of the field one stone lies in
	for x = -REST, width + REST, wide do
		for y = -REST, height + REST, tall do
			local long = random:NextInteger(40, 150)
			Ui.frame({
				Position = UDim2.fromOffset(
					x + random:NextInteger(0, wide - 50),
					y + random:NextInteger(0, tall - 30)
				),
				Size = UDim2.fromOffset(long, random:NextInteger(12, 34)),
				BackgroundColor3 = world.stone,
				Parent = layer,
			})
		end
	end
	return function(x: number, y: number)
		layer.Position =
			UDim2.fromOffset(-math.clamp(x * SHARE, -REST, REST), -math.clamp(y * SHARE, -REST, REST))
	end
end
return Worlds
