--!strict
-- The way down to "Last Ant Standing": a mound with a shaft in its top, shut with a plug of dirt and pebbles while the
-- challenge is closed, and a small ring in front, where the host shows off. Built around the origin with visitors at -Z.
-- Client/World/TrialHost moves the plug, lights the lamps and brings the host; SHAFT and STAGE tell it where.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Props = require(script.Parent.Props)
local V, C, rgb = Vector3.new, CFrame.new, Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local SOIL, PLANK, TRIM = rgb(162, 112, 74), rgb(206, 154, 98), rgb(132, 88, 58)
local RED, CREAM, GOLD = rgb(222, 58, 60), rgb(255, 244, 222), rgb(255, 200, 70)
local STOREY, STOREYS = 1.9, 5
local BACK = 5 -- the mound stands this far behind the origin

local Mound = {
	SHAFT = C(0, STOREY * STOREYS, BACK), -- its mouth
	STAGE = C(0, 2.2, -12), -- the floor of the ring
	SIGN = V(0, 38, 13), -- middle of the sign with the countdown
}

local function prompt(m: Model, cf: CFrame)
	local anchor = Kit.block(m, cf, V(2, 2, 2), { transparency = 1, shadow = false, name = "Stall_trial" })
	local p = Instance.new("ProximityPrompt")
	p.ObjectText = "Last Ant Standing"
	p.ActionText = "Enter the challenge"
	p.MaxActivationDistance = 20
	p.RequiresLineOfSight = false
	p.HoldDuration = 0
	p.Enabled = false -- the client opens it with the mound
	p:SetAttribute("Screen", "trial")
	p.Parent = anchor
end

-- Behind the shaft, so that it hides nobody who comes out of it.
local function sign(m: Model)
	local REAR = 13
	for side = -1, 1, 2 do
		Kit.block(m, C(side * 14, 14.5 - Props.ROOT / 2, REAR), V(1.6, 29 + Props.ROOT, 1.6), {
			color = TRIM,
			material = M.Wood,
			collide = true,
		})
		Kit.block(m, C(side * 14, 29.6, REAR), V(2.6, 1.2, 2.6), { color = GOLD, shadow = false })
	end
	Kit.block(m, C(0, 24.6, REAR + 0.4), V(30, 7.4, 1.2), { color = RED, material = M.Wood })
	local face = Kit.block(m, C(0, 24.6, REAR - 0.4), V(25.6, 5.8, 0.6), { color = CREAM, name = "Sign" })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 1)
	label.Position = UDim2.fromScale(0.03, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = rgb(150, 34, 44)
	label.Text = "LAST ANT STANDING"
	label.Parent = gui
	gui.Parent = face
	-- bunting between the posts
	for i = 0, 6 do
		Kit.wedge(
			Props.fine(m),
			C(-10.5 + i * 3.5, 19.95, REAR) * Angles(math.pi, 0, 0),
			V(1.9, 2.2, 0.3),
			{ color = ({ RED, GOLD, rgb(66, 140, 226) })[i % 3 + 1], shadow = false }
		)
	end
end

local function ring(m: Model)
	local at = Mound.STAGE
	Kit.block(m, at * C(0, -1.35, 0), V(18, 2.7, 14), { color = PLANK, studs = "top", collide = true })
	Kit.block(m, at * C(0, -1.9, -8), V(8, 1.2, 2.4), { color = TRIM, studs = "top", collide = true })
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			local post = at * C(x * 8.2, 0, z * 6.2)
			Kit.block(
				m,
				post * C(0, 2.4, 0),
				V(1, 4.8, 1),
				{ color = if x < 0 then RED else rgb(66, 140, 226) }
			)
			Kit.block(m, post * C(0, 5, 0), V(1.4, 0.6, 1.4), { color = GOLD, shadow = false })
		end
		for i, color in { CREAM, RED } do -- ropes on the flanks; the front stays open
			Kit.block(
				m,
				at * C(x * 8.2, 0.6 + i * 1.7, 0),
				V(0.4, 0.4, 11.4),
				{ color = color, shadow = false }
			)
		end
	end
	-- steps up to the shaft
	for i = 0, 2 do
		Kit.block(
			m,
			C(0, 1.4 + i * 1.3, -4.2 + i * 1.5),
			V(8.6 - i * 1.1, 2.8 + i * 2.6, 2),
			{ color = Kit.shade(PLANK, -0.1 - i * 0.05), material = M.Wood, collide = true }
		)
	end
end

-- Everything that comes off when it opens; the pivot is the mouth it sits in.
local function plug(m: Model, rng: Random)
	local lid = Kit.model("Plug")
	lid.WorldPivot = Mound.SHAFT
	local soil = Kit.shade(SOIL, -0.14)
	Kit.cylinder(lid, Mound.SHAFT * C(0, 0.5, 0), 2.6, 12.4, { color = soil, material = M.Ground })
	Props.tier(lid, Mound.SHAFT * C(0, 1.8, 0), 1.3, 9, { color = Kit.shade(soil, 0.1), material = M.Ground })
	for i, spot in { V(3.4, 2.6, -2), V(-3.2, 2.4, -2.6), V(-0.4, 3.4, 2.4), V(0.6, 3.2, -3.4) } do
		Kit.block(
			lid,
			Mound.SHAFT * C(spot) * Angles(rng:NextNumber(-0.3, 0.3), i * 1.3, rng:NextNumber(-0.3, 0.3)),
			V(3, 2, 2.4) * (1 - i * 0.08),
			{ color = Props.STONE[i], material = M.Slate }
		)
	end
	-- the loop he pulls it shut by
	Kit.block(lid, Mound.SHAFT * C(-1, 4.1, 0), V(0.5, 2.2, 0.5), { color = CREAM, shadow = false })
	Kit.block(lid, Mound.SHAFT * C(1, 4.1, 0), V(0.5, 2.2, 0.5), { color = CREAM, shadow = false })
	Kit.block(lid, Mound.SHAFT * C(0, 5.2, 0), V(2.5, 0.5, 0.5), { color = CREAM, shadow = false })
	lid.Parent = m
end

function Mound.build(): Model
	local m = Kit.model("Mound")
	local rng = Kit.random("mound")
	local fine = Props.fine(m)
	Props.disc(m, C(0, 0, -2), Layers.floor(2), 46, rgb(178, 134, 92))
	for i = 0, STOREYS - 1 do
		Props.tier(m, C(0, i * STOREY, BACK) * Angles(0, i * 0.16, 0), STOREY, 34 - i * 4.2, {
			color = Kit.shade(SOIL, (i % 2) * 0.07 - 0.04),
			material = M.Ground,
			collide = true,
		})
	end
	-- the shaft: darkness with a kerb of stones round it
	Kit.cylinder(m, Mound.SHAFT * C(0, -0.4, 0), 1.1, 12, { color = rgb(26, 18, 22), shadow = false })
	Kit.ring(Mound.SHAFT, 9, 6.8, function(i, spot)
		Kit.block(
			m,
			spot * C(0, 0.4, 0) * Angles(0, rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.12, 0.12)),
			V(4, 2 + i % 3 * 0.3, 2.2),
			{ color = Kit.shade(Props.STONE[i % 4 + 1], -0.06), material = M.Slate }
		)
	end)
	plug(m, rng)
	ring(m)
	sign(m)
	-- lamps left and right of the ring; the client puts them out while it is shut
	for side = -1, 1, 2 do
		local foot = V(side * 14.5, 0, -15)
		Props.bar(m, foot - V(0, Props.ROOT, 0), foot + V(0, 10, 0), 1, { color = TRIM, material = M.Wood })
		local lamp = Kit.block(m, C(foot + V(0, 11.2, 0)), V(3, 3, 3), {
			color = rgb(255, 176, 84),
			material = M.Neon,
			shadow = false,
			name = "TrialLamp",
		})
		Kit.light(lamp, rgb(255, 180, 100), 28, 1.1)
		Kit.block(m, C(foot + V(0, 13, 0)), V(4, 0.8, 4), { color = RED, shadow = false })
	end
	-- the host's things: a barbell of acorns, a bell, a stool
	local bar = C(12.5, 0.26, -5.5) * Angles(0, 0.5, 0)
	Kit.block(
		m,
		bar * C(0, 1.7, 0),
		V(7, 0.5, 0.5),
		{ color = rgb(150, 150, 160), material = M.Metal, shadow = false }
	)
	for side = -1, 1, 2 do
		Kit.cylinder(
			m,
			bar * C(side * 3, 1.7, 0) * Angles(0, 0, math.pi / 2),
			1.4,
			3.4,
			{ color = rgb(70, 62, 76) }
		)
	end
	local bell = C(-13.3, 0, -7.1)
	Kit.block(
		m,
		bell * C(0, 3 - Props.ROOT / 2, 0),
		V(0.8, 6 + Props.ROOT, 0.8),
		{ color = TRIM, material = M.Wood }
	)
	Kit.cylinder(
		m,
		bell * C(0, 5, -0.9) * Angles(math.pi / 2, 0, 0),
		1,
		3,
		{ color = GOLD, material = M.Metal }
	)
	for i = 1, 9 do
		local a = 2.1 + i * 0.36
		local spot = C(0, 0, BACK) * Angles(0, a, 0) * C(0, 0, -rng:NextNumber(17.5, 19.5))
		if i % 3 == 0 then
			Props.grass(fine, spot, rng, 7, 3)
		else
			Props.pebble(fine, spot, rng, rng:NextNumber(2, 4.4))
		end
	end
	prompt(m, Mound.STAGE * C(0, 3, -4))
	return m
end

return Mound
