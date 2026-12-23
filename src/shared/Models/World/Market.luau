--!strict
-- The Market Log: a fallen, hollow log with its front rotted open. Built in Territories.MARKET's frame: visitors
-- stand at -Z looking in. Stalls carry a ProximityPrompt whose "Screen" attribute names the UI screen to open.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local BARK, INNER = rgb(128, 90, 62), rgb(232, 186, 128)
local PLANK, TRIM = rgb(206, 154, 98), rgb(160, 110, 68)
local R = 31
local AXIS = C(0, 23, 14)

local function prompt(m: Model, cf: CFrame, screen: string, object: string, action: string)
	local anchor =
		Kit.block(m, cf, V(2, 2, 2), { transparency = 1, shadow = false, name = "Stall_" .. screen })
	local p = Instance.new("ProximityPrompt")
	p.ObjectText = object
	p.ActionText = action
	p.MaxActivationDistance = 16
	p.RequiresLineOfSight = false
	p.HoldDuration = 0
	p:SetAttribute("Screen", screen)
	p.Parent = anchor
end

-- Board whose -Z face shows a SurfaceGui; returns the face part.
local function board(m: Model, cf: CFrame, w: number, h: number, name: string): Part
	Kit.block(m, cf * C(0, 0, 0.9), V(w + 3, h + 3, 1.4), { color = TRIM, material = M.Wood, collide = true })
	return Kit.block(m, cf, V(w, h, 0.6), { color = rgb(70, 52, 44), name = name })
end

local function sign(m: Model, cf: CFrame, text: string, w: number, h: number)
	Kit.block(m, cf * C(0, 0, 0.6), V(w + 1.6, h + 1.6, 1), { color = TRIM, material = M.Wood })
	local face = Kit.block(m, cf, V(w, h, 0.6), { color = rgb(250, 230, 190), name = "Sign" })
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
	label.Text = text
	label.Parent = gui
	gui.Parent = face
end

local function counter(m: Model, cf: CFrame, awning: Color3)
	Kit.block(m, cf * C(0, 2, 0), V(20, 4, 5), { color = PLANK, material = M.Wood, collide = true })
	Kit.block(m, cf * C(0, 4.3, -0.4), V(22, 0.8, 7), { color = rgb(236, 192, 132), studs = "top" })
	for _, x in { -10, 10 } do
		Kit.cylinder(m, cf * C(x, 7.5, -2.6), 15, 1.1, { color = TRIM, material = M.Wood })
	end
	for i = 0, 5 do
		Kit.block(
			m,
			cf * C(-10 + i * 4, 15.4, -1.4) * Angles(-0.32, 0, 0),
			V(4, 0.8, 10),
			{ color = if i % 2 == 0 then awning else rgb(255, 248, 234), material = M.Fabric }
		)
	end
end

-- Dark square corner eyes with a glint, as on the walking ants. `head` is the size of the block they sit on.
local function blockEyes(m: Instance, cf: CFrame, head: Vector3, size: number)
	for _, x in { -1, 1 } do
		local at = cf * C(x * (head.X / 2 - size * 0.4), head.Y * 0.08, -head.Z / 2 + size * 0.4)
		Kit.block(m, at, V(size, size * 1.12, size), { color = rgb(24, 20, 26), shadow = false })
		Kit.block(
			m,
			at * C(x * size * 0.1, size * 0.24, -size * 0.36),
			V(0.46, 0.46, 0.36) * size,
			{ color = rgb(255, 252, 244), shadow = false }
		)
	end
end

local function bar(m: Instance, a: Vector3, b: Vector3, thick: number, color: Color3)
	local up = (b - a).Unit
	local cf = CFrame.fromMatrix((a + b) / 2, up:Cross(Vector3.yAxis).Unit, up)
	Kit.block(m, cf, V(thick, (b - a).Magnitude, thick), { color = color })
end

-- A piece that can move on its own: its pivot is the hinge. Client/World/Keepers poses these by name, so a keeper is a
-- tree of them; parts directly in the keeper are its body.
local function joint(parent: Instance, name: string, hinge: CFrame): Model
	local j = Kit.model(name)
	j.WorldPivot = hinge
	j.Parent = parent
	return j
end

-- Shoulder, elbow and hand, for the right side; `x` = -1 mirrors it. Returns the hand, for things to hold.
local function arm(
	keeper: Model,
	cf: CFrame,
	x: number,
	points: { Vector3 },
	thick: number,
	color: Color3
): Model
	local side = if x < 0 then "L" else "R"
	local flip = V(x, 1, 1)
	local shoulder, elbow, tip = points[1] * flip, points[2] * flip, points[3] * flip
	local upper = joint(keeper, "Arm" .. side, cf * C(shoulder))
	bar(upper, cf * shoulder, cf * elbow, thick, color)
	local fore = joint(upper, "Fore" .. side, cf * C(elbow))
	bar(fore, cf * elbow, cf * tip, thick * 0.86, Kit.shade(color, -0.12))
	local hand = joint(fore, "Hand" .. side, cf * C(tip))
	Kit.block(hand, cf * C(tip), V(1.3, 1.3, 1.3) * thick, { color = color, shadow = false })
	return hand
end

-- Eyelids wait inside the head, where nobody sees them, and jump out to the eyes for a blink.
local function eyelids(headJoint: Model, cf: CFrame, head: Vector3, size: number, color: Color3)
	for _, x in { -1, 1 } do
		local lid = joint(headJoint, if x < 0 then "LidL" else "LidR", cf)
		Kit.block(lid, cf * C(x * 1.2, 0, 0), V(1.1, 1.2, 1.1) * size, { color = color, shadow = false })
	end
end

local function snail(parent: Model, cf: CFrame)
	local m = joint(parent, "Snail", cf)
	local skin, shell, cream = rgb(244, 204, 150), rgb(238, 126, 88), rgb(255, 206, 142)
	Kit.block(m, cf * C(0, 1, 1.4), V(5, 2, 12), { color = skin })
	local tail = joint(m, "Tail", cf * C(0, 0.6, 7))
	Kit.block(tail, cf * C(0, 1, 8.2), V(3, 1.2, 3), { color = Kit.shade(skin, -0.1) })
	local neck = joint(m, "Head", cf * C(0, 1.4, -3.4))
	Kit.block(neck, cf * C(0, 3.6, -3.8), V(4, 5.4, 3.6), { color = skin })
	Kit.block(neck, cf * C(0, 7, -4.6), V(5, 3.6, 4), { color = Kit.shade(skin, 0.12) })
	-- a square spiral, stepping up on both sides
	local house = joint(m, "Shell", cf * C(0, 2, 3))
	for i, s in { 9.6, 6.6, 3.6 } do
		Kit.block(house, cf * C(0, 6.6, 3) * Angles((i - 1) * 0.4, 0, 0), V(4.4 + i * 1.1, s, s), {
			color = if i % 2 == 0 then cream else Kit.shade(shell, (i - 1) * 0.06),
			studs = "all",
			shadow = i == 1,
		})
	end
	for _, x in { -1, 1 } do -- eyes on stalks
		local stalk = joint(neck, if x < 0 then "StalkL" else "StalkR", cf * C(x * 1.4, 8.4, -4.8))
		bar(stalk, cf * V(x * 1.4, 7.6, -4.8), cf * V(x * 1.7, 10.6, -5.2), 0.7, skin)
		local eye = cf * C(x * 1.85, 11.3, -5.2)
		Kit.block(stalk, eye, V(1.7, 1.9, 1.7), { color = rgb(24, 20, 26), shadow = false })
		Kit.block(
			stalk,
			eye * C(x * 0.17, 0.4, -0.61),
			V(0.78, 0.78, 0.61),
			{ color = rgb(255, 252, 244), shadow = false }
		)
	end
	Kit.block(neck, cf * C(0, 6, -6.7), V(2, 0.4, 0.3), { color = rgb(170, 84, 66), shadow = false })
	local visor = joint(neck, "Hat", cf * C(0, 8.6, -3.6)) -- shopkeeper's visor
	Kit.block(visor, cf * C(0, 8.7, -5.6), V(5.4, 0.5, 4.4), { color = rgb(92, 172, 96) })
	-- two soft feelers behind the counter, one with a feather duster
	local feeler = { V(1.8, 4, -5), V(3.8, 3.9, -6.4), V(3.4, 5.5, -8.6) }
	arm(m, cf, 1, feeler, 0.9, skin)
	local duster = arm(m, cf, -1, feeler, 0.9, skin)
	local grip = cf * C(feeler[3] * V(-1, 1, 1)) * Angles(-1.1, 0, 0)
	Kit.block(duster, grip * C(0, 1.4, 0), V(0.4, 3.4, 0.4), { color = TRIM, shadow = false })
	Kit.block(
		duster,
		grip * C(0, 3.7, 0),
		V(1.9, 2, 1.9),
		{ color = rgb(255, 168, 196), material = M.Fabric, shadow = false }
	)
end

local function beetle(parent: Model, cf: CFrame)
	local m = joint(parent, "Beetle", cf)
	local shell, dark = rgb(64, 142, 128), rgb(120, 176, 160)
	Kit.block(m, cf * C(0, 5.15, 1.6), V(8, 9.3, 5), { color = shell })
	Kit.block(m, cf * C(0, 5.4, 4.4), V(6, 7, 1.2), { color = Kit.shade(shell, 0.15) })
	Kit.block(m, cf * C(0, 4.8, -1.3), V(5.4, 7.6, 1.4), { color = rgb(240, 214, 164) })
	local head = V(6, 4.8, 5)
	local top = joint(m, "Head", cf * C(0, 9.8, 0.6))
	Kit.block(top, cf * C(0, 12, 0), head, { color = dark })
	blockEyes(top, cf * C(0, 12, 0), head, 1.7)
	eyelids(top, cf * C(0, 12, 0), head, 1.7, Kit.shade(dark, -0.2))
	Kit.cylinder(top, cf * C(2.2, 12.4, -2.75) * Angles(math.pi / 2, 0, 0), 0.2, 2.9, {
		color = rgb(255, 214, 90),
		transparency = 0.5,
		shadow = false,
	}) -- monocle
	for _, x in { -1, 1 } do
		local feeler = joint(top, if x < 0 then "AntL" else "AntR", cf * C(x * 1.4, 14, -0.8))
		bar(feeler, cf * V(x * 1.4, 14, -0.8), cf * V(x * 2.8, 17, -1), 0.6, dark)
		bar(feeler, cf * V(x * 2.8, 17, -0.9), cf * V(x * 4, 16.4, -3.4), 0.5, rgb(255, 196, 70))
	end
	local hat = joint(top, "Hat", cf * C(0, 14.4, 1.6))
	Kit.block(hat, cf * C(0, 15.8, 0.6), V(3.4, 3, 3.2), { color = rgb(196, 60, 70) })
	Kit.block(hat, cf * C(0, 14.5, 0.6), V(5.4, 0.6, 5), { color = rgb(196, 60, 70) })
	-- a coin in one hand, a cloth in the other: he polishes the day's takings
	local reach = { V(3.8, 7.6, 0), V(5.4, 6.6, -2.8), V(1.9, 8.5, -4.6) }
	local hand = arm(m, cf, 1, reach, 1.1, dark)
	Kit.cylinder(
		hand,
		cf * C(0.9, 9.5, -4.8) * Angles(math.pi / 2, 0, 0),
		0.5,
		3,
		{ color = rgb(255, 204, 70), material = M.Metal, shadow = false }
	)
	hand = arm(m, cf, -1, reach, 1.1, dark)
	Kit.block(
		hand,
		cf * C(-1.7, 8.7, -5.3),
		V(2, 2.2, 0.5),
		{ color = rgb(255, 250, 240), material = M.Fabric, shadow = false }
	)
end

local function queen(parent: Model, cf: CFrame)
	local body, gold = rgb(214, 118, 66), rgb(255, 204, 70)
	local grain = M.Wood
	Kit.cylinder(parent, cf * C(0, 1, 0), 2, 17, { color = rgb(150, 74, 140), collide = true })
	Kit.cylinder(parent, cf * C(0, 2.6, 0), 1.4, 14, { color = gold })
	local m = joint(parent, "Queen", cf)
	-- a queen's great abdomen in three stepped blocks
	local tail = cf * C(0, 6.6, 4.2) * Angles(-0.3, 0, 0)
	local rear = joint(m, "Tail", cf * C(0, 7.4, 0))
	Kit.block(rear, tail * C(0, 0, -2.6), V(6, 5.4, 3.4), { color = body, material = grain })
	Kit.block(rear, tail * C(0, 0.2, 0.8), V(7.4, 6.8, 4), { color = Kit.shade(body, 0.1), material = grain })
	Kit.block(rear, tail * C(0, 0, 4), V(5.4, 5, 2.8), { color = Kit.shade(body, -0.12), material = grain })
	Kit.block(rear, tail * C(0, 0.2, 2.7), V(7.7, 7.1, 0.8), { color = rgb(150, 74, 140), shadow = false })
	Kit.block(m, cf * C(0, 8.8, -2.4), V(4, 5, 4), { color = Kit.shade(body, 0.12), material = grain })
	local head = V(6.4, 5.2, 5.4)
	local top = joint(m, "Head", cf * C(0, 11.2, -3.4))
	Kit.block(top, cf * C(0, 13.6, -4.6), head, { color = body, material = grain })
	blockEyes(top, cf * C(0, 13.6, -4.6), head, 1.7)
	eyelids(top, cf * C(0, 13.6, -4.6), head, 1.7, Kit.shade(body, -0.25))
	Kit.block(top, cf * C(0, 16.6, -4.4), V(5, 1.1, 4.4), { color = gold })
	for i = -1, 1 do
		Kit.block(top, cf * C(i * 1.9, 17.9, -6), V(1, if i == 0 then 2.6 else 1.8, 0.9), { color = gold })
	end
	-- arms on high elbows; one hand rests on the dais, the other holds a petal fan
	local limb = { V(1.8, 8.6, -3), V(5, 8.8, -4), V(5.2, 4, -5.4) }
	arm(m, cf, 1, limb, 0.9, body)
	local hand = arm(m, cf, -1, limb, 0.9, body)
	local grip = cf * C(limb[3] * V(-1, 1, 1)) * Angles(-0.5, 0, 0)
	Kit.block(hand, grip * C(0, 1.1, 0), V(0.4, 2.6, 0.4), { color = gold, shadow = false })
	Kit.block(hand, grip * C(0, 3.6, 0), V(3.8, 3, 0.56), { color = rgb(236, 130, 190), shadow = false })
	for _, x in { -1, 1 } do
		local elbow = cf * V(x * 4.6, 19, -6)
		local feeler = joint(top, if x < 0 then "AntL" else "AntR", cf * C(x * 2.8, 15.6, -5.4))
		bar(feeler, cf * V(x * 2.8, 15.6, -5.4), elbow, 0.6, Kit.shade(body, -0.35))
		bar(feeler, elbow, cf * V(x * 6, 17.6, -9.6), 0.5, Kit.shade(body, -0.35))
		local egg = joint(m, if x < 0 then "EggL" else "EggR", cf * C(x * 9.5, 0, -2))
		Kit.egg(egg, cf * C(x * 9.5, 2.2, -2), V(3.4, 4.8, 3.4), { color = rgb(255, 246, 226) })
	end
end

local function moth(parent: Model, cf: CFrame)
	local m = joint(parent, "Moth", cf)
	local fur, wing, down = rgb(236, 228, 246), rgb(142, 124, 206), rgb(120, 98, 170)
	Kit.block(m, cf * C(0, 4.6, 1), V(4.8, 6.4, 4.6), { color = fur, material = M.Fabric })
	Kit.block(m, cf * C(0, 4, -1.4), V(3.4, 4, 0.8), { color = Kit.shade(wing, 0.55), shadow = false })
	Kit.block(m, cf * C(0, 8.3, 0.6), V(5.8, 1.8, 5.2), { color = Kit.shade(wing, 0.3), material = M.Fabric }) -- ruff
	local head = V(5.4, 4.4, 4.4)
	local top = joint(m, "Head", cf * C(0, 9.2, 0.2))
	Kit.block(top, cf * C(0, 11.4, -0.4), head, { color = fur, material = M.Fabric })
	blockEyes(top, cf * C(0, 11.4, -0.4), head, 1.8)
	eyelids(top, cf * C(0, 11.4, -0.4), head, 1.8, Kit.shade(wing, 0.3))
	local reach = { V(2.2, 6.8, -1), V(3.8, 5.2, -2.4), V(2.4, 5.4, -4.6) }
	for _, x in { -1, 1 } do
		local side = if x < 0 then "L" else "R"
		local flight = joint(m, "Wing" .. side, cf * C(x * 2.2, 8.4, 2.8))
		local fore = cf * C(x * 7.4, 9.4, 3) * Angles(0, x * 0.35, x * 0.3)
		Kit.block(flight, fore, V(10.6, 8.4, 0.7), { color = wing })
		Kit.block(
			flight,
			fore * C(x * 5, 0, 0),
			V(1.4, 6, 1),
			{ color = Kit.shade(wing, 0.5), shadow = false }
		)
		-- the eyespot shows on both faces, for the wings are folded back at rest
		Kit.block(flight, fore * C(x * 1.2, 0.4, 0), V(3.6, 3.6, 1.1), { color = rgb(255, 222, 120) })
		Kit.block(
			flight,
			fore * C(x * 1.2, 0.4, 0),
			V(1.7, 1.7, 1.5),
			{ color = rgb(92, 72, 150), shadow = false }
		)
		local hind = joint(m, "Hind" .. side, cf * C(x * 2.2, 5, 2.9))
		Kit.block(
			hind,
			cf * C(x * 6, 3.8, 3) * Angles(0, x * 0.35, x * -0.35),
			V(7.4, 6, 0.7),
			{ color = Kit.shade(wing, 0.25) }
		)
		local feeler = joint(top, "Ant" .. side, cf * C(x * 1.4, 13.4, -1))
		bar(feeler, cf * V(x * 1.4, 13.4, -1), cf * V(x * 2.6, 16.2, -1.4), 0.6, down)
		bar(feeler, cf * V(x * 2.4, 16, -1.4), cf * V(x * 4.6, 17, -3), 0.9, down)
		Kit.block( -- the feathery comb
			feeler,
			cf * C(x * 3.7, 15.9, -2.3) * Angles(0, x * 0.63, x * 0.36),
			V(2.6, 1.6, 0.4),
			{ color = Kit.shade(down, 0.35), material = M.Fabric, shadow = false }
		)
		Kit.block(m, cf * C(x * 1.4, 1.75, -1.6), V(1.6, 0.9, 2.4), { color = down, shadow = false }) -- feet
		local hand = arm(m, cf, x, reach, 0.8, down)
		if x < 0 then -- a jar of glow-dust
			Kit.block(
				hand,
				cf * C(-2.4, 3.9, -4.8),
				V(1.7, 2, 1.7),
				{ color = rgb(255, 226, 130), material = M.Neon, shadow = false }
			)
			Kit.block(hand, cf * C(-2.4, 5, -4.8), V(2, 0.5, 2), { color = TRIM, shadow = false })
		end
	end
end

return function(m: Model, rng: Random)
	-- clearing and boardwalk
	for i, s in { { 0, -6, 180 }, { -74, 6, 90 }, { 78, 4, 96 }, { 0, -46, 92 } } do
		Props.disc(m, C(s[1], 0, s[2]), Layers.floor(1) + (i - 1) * 0.01, s[3], rgb(196, 152, 104))
	end
	for i = 0, 13 do
		Kit.block(
			m,
			C(-65 + i * 10, -0.1, -2),
			V(9.6, 1, 34 + rng:NextNumber(-3, 3)),
			{ color = Kit.shade(PLANK, rng:NextNumber(-0.12, 0.12)), material = M.Wood, shadow = false }
		)
	end
	-- the log: bark staves around a horizontal axis, open from the floor to just above head height at the front
	for i = 0, 7 do
		local a = math.rad(-48 + i * 23) -- 0 = straight back (+Z), 90 = up
		local stave = AXIS * Angles(-a, 0, 0)
		local len = 146 + i % 3 * 5
		Kit.block(
			m,
			stave * C(0, 0, R + 2),
			V(len, 14, 5),
			{ color = Kit.shade(BARK, (i % 3 - 1) * 0.08), material = M.Wood, collide = i < 4 }
		)
		Kit.block(
			m,
			stave * C(0, 0, R - 1),
			V(140, 12.4, 2),
			{ color = Kit.shade(INNER, (i % 2) * -0.07), material = M.Wood }
		)
	end
	-- the front edge rotted away unevenly
	for i = 0, 8 do
		local drop = 9 + i * 7 % 10
		Kit.block(
			m,
			AXIS
				* Angles(math.rad(-124), 0, 0)
				* C(-66 + i * 16.5, drop / 2 - 1, R + 2)
				* Angles(-0.02, 0, i % 3 * 0.05 - 0.05),
			V(17, drop, 4.6 + i % 2 * 0.4),
			{ color = Kit.shade(BARK, (i % 3 - 1) * 0.08), material = M.Wood }
		)
	end
	-- sawn ends with growth rings
	for _, side in { -1, 1 } do
		for i, d in { 70.4, 62, 44, 25 } do
			Kit.cylinder(m, AXIS * C(side * (72 + i * 0.35), 0, 0) * Angles(0, 0, math.pi / 2), 3, d, {
				color = if i == 1
					then Kit.shade(BARK, -0.1)
					elseif i % 2 == 0 then INNER
					else Kit.shade(INNER, -0.16),
				material = M.Wood,
				collide = i == 1,
			})
		end
	end
	-- the end walls catch the lamplight, each with a round window
	for _, side in { -1, 1 } do
		local wall = AXIS * C(side * 70.6, 0, 0) * Angles(0, 0, math.pi / 2)
		Kit.cylinder(m, wall, 1.4, 62, { color = Kit.shade(INNER, -0.12), material = M.Wood })
		Kit.cylinder(m, wall * C(0, side * 0.3, 0), 1.6, 17, { color = TRIM, material = M.Wood })
		Kit.cylinder(
			m,
			wall * C(0, side * 0.6, 0),
			1.6,
			13,
			{ color = rgb(255, 222, 150), material = M.Neon, shadow = false }
		)
	end
	-- lamps strung across the opening
	local last = V(-70.2, 42, -10)
	for i = 1, 8 do
		local at = V(-70.2 + i * 17.55, if i % 2 == 0 then 42 else 36, -10)
		Kit.limb(m, last, at, 0.5, { color = rgb(92, 68, 52), shadow = false })
		if i % 2 == 1 then
			local lamp = Kit.ball(m, C(at - V(0, 2, 0)), 4.4, {
				color = if i % 4 == 1 then rgb(255, 214, 120) else rgb(255, 170, 110),
				material = M.Neon,
				shadow = false,
				name = "Lantern",
			})
			if i == 3 or i == 5 then
				Kit.light(lamp, rgb(255, 206, 140), 40, 1)
			end
		end
		last = at
	end
	-- moss, shoots and shelf fungus on top
	for i = 1, 8 do
		local a = math.rad(62 + i * 37 % 45)
		local top = AXIS
			* C(-78 + i * 17, 0, 0)
			* Angles(-a, 0, 0)
			* C(0, 0, R + 4.6)
			* Angles(math.pi / 2, 0, 0)
		Kit.egg(
			m,
			top,
			V(rng:NextNumber(16, 28), 4, rng:NextNumber(12, 18)),
			{ color = if i % 2 == 0 then rgb(120, 178, 66) else rgb(98, 158, 60), material = M.Grass }
		)
	end
	Props.mushroom(m, C(-52, 55, 14), 18, rgb(228, 74, 58), true)
	Props.mushroom(m, C(-38, 56, 18), 11, rgb(228, 74, 58))
	Props.grass(m, C(46, 55, 16), rng, 15, 5)
	-- snapped branch, a landmark from the road
	Props.twig(m, V(30, 50, 14), V(46, 86, 8), 12, BARK)
	Props.leaf(m, C(56, 88, 4) * Angles(0.3, -1.2, 0.4), 28, rgb(124, 190, 66))
	Props.leaf(m, C(44, 97, 2) * Angles(0.7, 0.6, 0), 24, rgb(146, 208, 80))

	sign(m, C(0, 64, -2), "MARKET LOG", 58, 13)
	for _, x in { -18, 18 } do
		Kit.limb(m, V(x, 58, -1), V(x, 50, 2), 2, { color = TRIM })
	end

	local shop = C(-46, 0.4, -4)
	counter(m, shop, rgb(244, 98, 78))
	snail(m, shop * C(0, 0, 11))
	sign(m, shop * C(0, 18.6, -4), "BUY", 13, 5)
	for i, c in { rgb(232, 66, 62), rgb(255, 196, 60), rgb(120, 196, 84) } do
		Kit.ball(m, shop * C(-7 + i * 2.6, 5.8, -1.6), 2.4, { color = c })
	end
	Props.acorn(m, shop * C(7, 4.6, -1), 4)
	-- a crate of seedlings beside the counter
	local crate = shop * C(-16.5, 0, 0) * Angles(0, 0.25, 0)
	Kit.block(
		m,
		crate * C(0, 2.6, 0),
		V(8, 5.2, 6),
		{ color = PLANK, material = M.WoodPlanks, collide = true }
	)
	Kit.block(m, crate * C(0, 4.8, 0), V(8.6, 1.2, 6.6), { color = TRIM, material = M.Wood })
	for i = -1, 1 do
		Kit.egg(
			m,
			crate * C(i * 2.4, 6.6, i % 2 * 0.8) * Angles(0, 0, i * -0.3),
			V(3.2, 5, 3.2),
			{ color = if i == 0 then rgb(146, 208, 80) else rgb(108, 176, 68) }
		)
	end
	Kit.ball(m, crate * C(0, 9.6, 0), 2.4, { color = rgb(250, 150, 190) })
	prompt(m, shop * C(0, 6, -5), "shop", "Snail's Stall", "Buy")

	local sell = C(-14, 0.4, -4)
	counter(m, sell, rgb(66, 170, 150))
	beetle(m, sell * C(0, -2.4, 9))
	sign(m, sell * C(0, 18.6, -4), "SELL", 13, 5)
	Kit.cylinder(m, sell * C(6, 5.2, -1), 1, 5, { color = rgb(255, 204, 70), material = M.Metal }) -- scales
	Kit.block(m, sell * C(-5, 6.4, -1), V(4, 3.4, 3.4), { color = rgb(255, 250, 240) }) -- sugar cube
	Kit.block(
		m,
		sell * C(-2.4, 5.8, -2.4) * Angles(0, 0.5, 0),
		V(2.2, 2.2, 2.2),
		{ color = rgb(255, 250, 240) }
	)
	-- the day's takings: a sack of sugar and stacked coins
	local sack = sell * C(14.5, 0, -1)
	Kit.egg(m, sack * C(0, 3.4, 0), V(7.4, 8, 6.6), { color = rgb(244, 226, 190), material = M.Fabric })
	Kit.cylinder(m, sack * C(0, 7.6, 0), 1.8, 3.4, { color = rgb(244, 226, 190), material = M.Fabric })
	Kit.cylinder(m, sack * C(0, 7, 0), 0.8, 2.8, { color = rgb(66, 170, 150), shadow = false })
	for i = 1, 3 do
		Kit.cylinder(
			m,
			sack * C(-5.6 + i * 0.3, i * 0.9 - 0.4, -2.6 - i % 2 * 0.4),
			0.9,
			4.2,
			{ color = Kit.shade(rgb(255, 204, 70), i % 2 * -0.12), material = M.Metal }
		)
	end
	prompt(m, sell * C(0, 6, -5), "sell", "Beetle Merchant", "Sell")

	board(m, C(17, 14, 6) * Angles(0.04, 0, 0), 32, 24, "PriceBoard")
	for _, x in { 4, 30 } do
		Kit.cylinder(m, C(x, 8, 7.6), 16, 1.6, { color = TRIM, material = M.Wood })
	end

	local stand = C(52, 0.4, 2)
	for i, color in { rgb(150, 74, 140), rgb(236, 176, 214) } do -- royal rug
		Kit.cylinder(
			m,
			stand * C(0, 0.1 + i * 0.15, -13),
			0.4,
			17 - i * 3,
			{ color = color, material = M.Fabric, shadow = false }
		)
	end
	queen(m, stand)
	sign(m, stand * C(0, 25, 4), "QUEENS", 18, 5)
	for _, x in { -8, 8 } do
		Kit.cylinder(m, stand * C(x, 13, 5), 26, 1.1, { color = TRIM, material = M.Wood })
	end
	prompt(m, stand * C(0, 7, -9), "queens", "Royal Nursery", "Visit the queens")

	-- moth's landing pad: a broad toadstool lit by lanterns
	local pad = C(102, 0, -14)
	Kit.cylinder(m, pad * C(0, 2, 0), 4, 15, { color = rgb(240, 230, 210), collide = true })
	Kit.cylinder(m, pad * C(0, 4.2, 0), 2.4, 34, { color = rgb(112, 92, 176), collide = true })
	Kit.cylinder(m, pad * C(0, 5.1, 0), 1, 28, { color = rgb(150, 130, 214) })
	Kit.ring(pad * C(0, 5.7, 0), 6, 11, function(_, spot)
		Kit.egg(m, spot, V(3.4, 0.7, 3.4), { color = rgb(238, 230, 255), shadow = false })
	end)
	for _, x in { -17, 17 } do
		Kit.cylinder(m, pad * C(x, 10, 6), 20, 1.4, { color = TRIM, material = M.Wood })
		local lamp = Kit.ball(
			m,
			pad * C(x, 21.5, 6),
			5,
			{ color = rgb(206, 186, 255), material = M.Neon, shadow = false, name = "NightLantern" }
		)
		Kit.light(lamp, rgb(196, 170, 255), 30, 1.2)
	end
	moth(m, pad * C(0, 4.15, 0))
	sign(m, pad * C(0, 24, 10), "NIGHT MARKET", 26, 6)
	for _, x in { -11, 11 } do
		Kit.cylinder(m, pad * C(x, 11, 11), 22, 1.2, { color = TRIM, material = M.Wood })
	end
	prompt(m, pad * C(0, 8, -12), "nightMarket", "Moth Trader", "Browse")

	-- leaderboard: a standing slab of bark
	local slab = C(-98, 0, -16) * Angles(0, -0.45, 0)
	Kit.block(m, slab * C(0, 17, 2.4), V(38, 34, 3), { color = BARK, material = M.Wood, collide = true })
	board(m, slab * C(0, 18, 0), 30, 26, "LeaderBoard")
	Kit.wedge(
		m,
		slab * C(0, 37, 2.4) * Angles(0, math.pi / 2, 0),
		V(3, 6, 19),
		{ color = BARK, material = M.Wood }
	)
	Kit.egg(m, slab * C(0, 35, -0.4), V(7, 7, 2), { color = rgb(255, 206, 70), reflectance = 0.1 })
	for _, x in { -20, 20 } do
		Props.pebble(m, slab * C(x, 0, 0), rng, 8)
	end

	for i = 0, 6 do -- pebbles marking the edge of the clearing
		Props.pebble(
			m,
			C(-54 + i * 18 + rng:NextNumber(-3, 3), 0, -84 + math.abs(i - 3) * 8),
			rng,
			5 + i % 3 * 2
		)
	end
	for i, p in { V(-62, 0, -52), V(126, 0, -20), V(-86, 0, 24), V(92, 0, 26), V(-30, 0, 58), V(34, 0, 60) } do
		Props.grass(m, C(p), rng, 24, 5)
		if i > 3 then
			Props.daisy(m, C(p + V(12, 0, 4)), rng, 40, rgb(255, 250, 244))
		end
	end
end
