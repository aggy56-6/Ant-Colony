--!strict
-- The wishing well beside the shop: a ring of pebbles around glowing dew, under a lucky clover. Built at the ground, its
-- front towards -Z. World/WishingWell (client) brings "Water" and "Gleam" to life.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Props = require(script.Parent.Props)
local Config = require(script.Parent.Parent.Parent.Config.Well)
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, pi = Kit.rgb, math.pi
local M = Enum.Material

local WishingWell = {
	WATER = 4, -- height of the water
	MOUTH = 5, -- from its middle to the wall
}
local STONE, MORTAR, MOSS = rgb(172, 176, 194), rgb(96, 102, 128), rgb(120, 186, 72)
local STEM, LEAF, VEIN = rgb(92, 158, 60), rgb(98, 194, 78), rgb(168, 230, 124)
local GOLD, WOOD, LAMP = rgb(255, 208, 72), rgb(142, 96, 62), rgb(255, 222, 130)

-- Four square leaves with a notch, like cut from board.
local function clover(m: Model, cf: CFrame)
	Kit.block(m, cf, V(4.4, 1.6, 4.4), { color = STEM })
	for i = 0, 3 do
		local leaf = cf * A(0, i * pi / 2, 0) * A(0.14, 0, 0)
		local color = Kit.shade(LEAF, if i % 2 == 0 then 0.05 else -0.05)
		Kit.block(m, leaf * C(0, 0, -4.9), V(6.4, 1.4, 6.6), { color = color, studs = "top" })
		for _, s in { -1, 1 } do
			Kit.block(m, leaf * C(s * 2.9, 0.3, -7.4), V(4.6, 1.5, 5), { color = color, studs = "top" })
		end
		Kit.block(m, leaf * C(0, 0.85, -4.6), V(0.9, 0.7, 6), { color = VEIN, shadow = false })
	end
	Kit.block(m, cf * C(0, 1, 0), V(2.6, 1.4, 2.6), { color = VEIN })
end

local function sign(m: Model)
	local plate = C(0, 2.6, -10.6) * A(0.3, 0, 0)
	Kit.block(m, plate * C(0, 0, 0.6), V(14.6, 4.6, 1), { color = rgb(160, 110, 68), material = M.Wood })
	local face = Kit.block(m, plate, V(13, 3, 0.6), { color = rgb(250, 230, 190), name = "Sign" })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = rgb(110, 66, 40)
	label.Text = Config.NAME:upper()
	label.Parent = gui
	gui.Parent = face
	local anchor =
		Kit.block(m, C(0, 6, -7), V(2, 2, 2), { transparency = 1, shadow = false, name = "Stall_well" })
	local p = Instance.new("ProximityPrompt")
	p.ObjectText = Config.NAME
	p.ActionText = "Make a wish"
	p.MaxActivationDistance = 16
	p.RequiresLineOfSight = false
	p.HoldDuration = 0
	p:SetAttribute("Screen", "well")
	p.Parent = anchor
end

function WishingWell.build(): Model
	local m, rng, cf = Kit.model("Well"), Kit.random("well"), CFrame.identity
	sign(m)
	Props.disc(m, cf, Layers.floor(2) + 0.02, 25, rgb(214, 188, 146))
	Kit.block(m, cf * C(0, 1.7, 0), V(12, 3.4, 12), { color = MORTAR, collide = true })
	-- four walls of two courses, each brick a little different and the upper ones set across the joints
	for side = 0, 3 do
		local wall = cf * A(0, side * pi / 2, 0)
		for course = 0, 1 do
			local count = 3 - course
			local long = 13.4 / count
			for i = 1, count do
				local out = 6.7 + (i + side + course) % 2 * 0.3
				Kit.block(
					m,
					wall * C(-6.7 + (i - 0.5) * long, 1.4 + course * 2.6, -out),
					V(long - 0.35, 2.4, 2.8),
					{ color = Kit.shade(STONE, ((i * 2 + side + course) % 3 - 1) * 0.08), collide = true }
				)
			end
		end
		Kit.block(
			m,
			wall * C(6.9, 2.9, -6.9),
			V(3.6, 5.8, 3.6),
			{ color = Kit.shade(STONE, -0.14), collide = true }
		)
		Kit.block(
			m,
			wall * C(6.9, 6.1, -6.9),
			V(4.2, 0.8, 4.2),
			{ color = if side % 2 == 0 then MOSS else STONE }
		)
	end
	local water = Kit.block(
		m,
		cf * C(0, WishingWell.WATER - 0.2, 0),
		V(WishingWell.MOUTH * 2 + 0.6, 0.4, WishingWell.MOUTH * 2 + 0.6),
		{ color = rgb(74, 196, 232), material = M.Neon, transparency = 0.15, shadow = false, name = "Water" }
	)
	Kit.light(water, rgb(120, 224, 255), 22, 1)
	Kit.block(m, cf * C(0, WishingWell.WATER + 0.2, 0), V(5, 0.16, 5), {
		color = rgb(206, 248, 255),
		material = M.Neon,
		transparency = 0.55,
		shadow = false,
		name = "Gleam",
	})
	-- two posts and a beam hold the clover up, and square lanterns hang from it
	for _, s in { -1, 1 } do
		Kit.block(
			m,
			cf * C(s * 6.9, 10.7, 0),
			V(1.6, 12.4, 1.6),
			{ color = WOOD, material = M.Wood, collide = true }
		)
		Kit.block(
			m,
			cf * C(s * 4.6, 15, 0) * A(0, 0, s * 0.78),
			V(1, 5.4, 1),
			{ color = WOOD, material = M.Wood }
		)
		Kit.block(m, cf * C(s * 3.2, 14.6, 0), V(0.4, 3, 0.4), { color = rgb(92, 68, 52), shadow = false })
		Kit.block(
			m,
			cf * C(s * 3.2, 12.4, 0),
			V(1.9, 2.1, 1.9),
			{ color = LAMP, material = M.Neon, shadow = false }
		)
		Kit.block(m, cf * C(s * 3.2, 13.6, 0), V(2.4, 0.5, 2.4), { color = WOOD, material = M.Wood })
	end
	Kit.block(m, cf * C(0, 16.9, 0), V(17, 1.7, 1.9), { color = WOOD, material = M.Wood })
	clover(m, cf * C(0, 18.5, 0) * A(-0.1, 0, 0))
	-- wishes that missed
	for i = 1, 5 do
		local a = 2.2 + i * 0.62
		Kit.cylinder(
			m,
			cf
				* C(math.cos(a) * (10.4 + i % 2 * 1.4), 0.4, -math.sin(a) * (10.4 + i % 2 * 1.4))
				* A(0, i, 0.06 * (i % 3 - 1)),
			0.45,
			2.3,
			{ color = Kit.shade(GOLD, i % 2 * -0.1), material = M.Metal }
		)
	end
	Props.clover(m, cf * C(-11.5, 0, 3), rng, 7)
	Props.clover(m, cf * C(11.8, 0, 4), rng, 6)
	return m
end
return WishingWell
