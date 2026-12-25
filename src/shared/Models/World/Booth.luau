--!strict
-- The pass booth of the market: a ticket stand in blue and gold with a lit sign, a huge golden ticket on its roof, and a
-- mantis in pink shades behind the counter. Built at the ground with visitors at -Z. It is a model of its own, because
-- yards saved before there was one get it at boot. World/Keepers (client) moves the mantis and the ticket ("Prize", a
-- piece of the mantis) and lets the bulbs run.
local Keeper = require(script.Parent.Parent.Keeper)
local Kit = require(script.Parent.Parent.Kit)
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Kit.rgb
local M = Enum.Material
local pi = math.pi
local ROOF = 22.3 -- height of its underside's middle, clear of the keeper's feelers
local PRIZE = ROOF + 13.8

local BLUE, NAVY, CREAM = rgb(62, 108, 226), rgb(40, 54, 140), rgb(255, 246, 224)
local GOLD, AMBER, RED = rgb(255, 204, 70), rgb(226, 150, 38), rgb(222, 58, 74)
local GREEN, LIME, PINK = rgb(122, 200, 70), rgb(196, 234, 120), rgb(255, 84, 160)

-- A ticket with bitten corners, upright and facing -Z on both sides; `w` studs wide.
local function ticket(m: Instance, cf: CFrame, w: number, color: Color3, rich: boolean?)
	local h, d = w * 0.52, if rich then w * 0.09 else 0.24
	local small = { color = color, shadow = rich == true }
	Kit.block(m, cf, V(w, h * 0.64, d), small)
	Kit.block(m, cf, V(w * 0.86, h, d * 0.98), small)
	if not rich then
		return
	end
	local dark = { color = AMBER, shadow = false }
	Kit.block(m, cf, V(w * 0.76, h * 0.78, d + 0.24), dark)
	Kit.block(m, cf, V(w * 0.7, h * 0.67, d + 0.44), { color = rgb(255, 222, 112), shadow = false })
	for _, turn in { 0, pi / 4 } do -- the star
		Kit.block(m, cf * A(0, 0, turn), V(h * 0.4, h * 0.4, d + 0.9), { color = CREAM, shadow = false })
	end
	Kit.block(m, cf * A(0, 0, pi / 4), V(h * 0.2, h * 0.2, d + 1.2), { color = PINK, shadow = false })
	for _, x in { -1, 1 } do -- where it is torn off
		Kit.block(m, cf * C(x * w * 0.28, 0, 0), V(w * 0.03, h * 0.5, d + 0.7), dark)
	end
end

local function mantis(parent: Model, cf: CFrame)
	local m = Keeper.joint(parent, "Mantis", cf)
	local dark = Kit.shade(GREEN, -0.22)
	for _, x in { -1, 1 } do -- standing legs, mostly behind the counter
		Keeper.bar(m, cf * V(x * 0.8, 4.4, 1), cf * V(x * 2.6, 0, 1.4), 0.8, dark)
	end
	local tail = Keeper.joint(m, "Tail", cf * C(0, 4.6, 1))
	local back = cf * C(0, 4.8, 1) * A(-0.42, 0, 0)
	Kit.block(tail, back * C(0, 0, 2.2), V(3, 2.8, 5), { color = GREEN })
	Kit.block(tail, back * C(0, 1.5, 3), V(3, 0.5, 6), { color = LIME, shadow = false }) -- wing cases
	-- a tall narrow chest in a red waistcoat
	Kit.block(m, cf * C(0, 6.9, 0.2), V(2.9, 6.4, 2.7), { color = GREEN })
	Kit.block(m, cf * C(0, 6.6, 0.1), V(3.4, 4.2, 3.1), { color = RED, material = M.Fabric })
	Kit.block(m, cf * C(0, 6.8, -1.4), V(1.2, 4.4, 0.5), { color = CREAM, shadow = false })
	Kit.block(m, cf * C(0, 9.5, -1.5), V(3.6, 1.5, 0.8), { color = GOLD, shadow = false }) -- bow tie
	Kit.block(m, cf * C(0, 9.5, -1.6), V(0.9, 0.8, 0.9), { color = AMBER, shadow = false })
	-- a mantis' head: very wide on top, hardly any chin
	local top = Keeper.joint(m, "Head", cf * C(0, 10.3, 0))
	local head, middle = V(8.4, 3, 4.6), cf * C(0, 14.3, -0.4)
	Kit.block(top, middle, head, { color = GREEN })
	Kit.block(top, middle * C(0, 1.8, 0.1), V(4.6, 0.8, 3.8), { color = Kit.shade(GREEN, 0.12) })
	Kit.block(top, middle * C(0, -2.2, 0), V(5.4, 1.6, 4), { color = Kit.shade(GREEN, 0.06) })
	Kit.block(top, middle * C(0, -3.4, -0.1), V(3, 1.4, 3.2), { color = LIME })
	Kit.block(top, middle * C(0.3, -2.9, -1.9), V(1.7, 0.4, 0.4), { color = rgb(74, 96, 40), shadow = false })
	Keeper.eyes(top, middle, head, 2.3)
	Keeper.lids(top, middle, head, 2.3, dark)
	for _, x in { -1, 1 } do
		local hinge = cf * V(x * 1.2, 16.2, -0.6)
		local feeler = Keeper.joint(top, if x < 0 then "AntL" else "AntR", C(hinge) * cf.Rotation)
		Keeper.bar(feeler, hinge, cf * V(x * 2.4, 17.9, -0.6), 0.5, dark)
		Keeper.bar(feeler, cf * V(x * 2.4, 17.8, -0.6), cf * V(x * 5, 18.3, -2), 0.45, LIME)
	end
	-- shades that swing up on the forehead
	local shades = Keeper.joint(top, "Shades", middle * C(0, 0.3, 0))
	for _, x in { -1, 1 } do
		Kit.block(
			shades,
			middle * C(x * 2.5, 0.2, -2.95),
			V(3.9, 2.7, 0.5),
			{ color = CREAM, shadow = false }
		)
		Kit.block(shades, middle * C(x * 2.5, 0.2, -3.1), V(3.1, 1.9, 0.5), { color = PINK, shadow = false })
		Kit.block(shades, middle * C(x * 4.5, 0.5, -1.4), V(0.5, 0.6, 3.4), { color = CREAM, shadow = false })
	end
	Kit.block(shades, middle * C(0, 0.5, -2.95), V(1.4, 0.6, 0.4), { color = CREAM, shadow = false })
	-- folded arms with teeth: tickets fanned out in one hand, the golden one in the other
	local reach = { V(1.7, 9, -0.6), V(4.6, 6.2, -2), V(2.8, 9.4, -5.2) }
	for _, x in { -1, 1 } do
		local hand = Keeper.arm(m, cf, x, reach, 1.15, GREEN)
		local fore = hand.Parent :: Model
		local elbow, tip = reach[2] * V(x, 1, 1), reach[3] * V(x, 1, 1)
		for i = 1, 2 do
			local at = elbow:Lerp(tip, i * 0.32)
			Kit.block(fore, cf * C(at) * C(0, 0.6, 0.55), V(0.4, 0.9, 0.4), { color = LIME, shadow = false })
		end
		local grip = cf * C(tip) * C(0, 0.6, -0.4)
		if x > 0 then
			ticket(hand, grip * C(0, 1.2, 0), 3.4, GOLD)
		else
			for i, color in { BLUE, PINK, rgb(90, 200, 190) } do
				ticket(
					hand,
					grip * A(0, 0, (2 - i) * 0.42) * C(0, 1.7, (i - 2) * 0.26) * A(0, 0, pi / 2),
					2.8,
					color
				)
			end
		end
	end
	-- the ticket over the roof, which turns
	ticket(Keeper.joint(m, "Prize", cf * C(0, PRIZE - 1.1, -2)), cf * C(0, PRIZE - 1.1, -2), 15, GOLD, true)
end

local function sign(m: Model, cf: CFrame, w: number, h: number)
	Kit.block(m, cf * C(0, 0, 0.8), V(w + 3, h + 3, 1.4), { color = RED })
	Kit.block(m, cf * C(0, 0, 0.5), V(w + 1, h + 1, 1.4), { color = GOLD, shadow = false })
	for side, turn in { 0, pi } do -- it can be read from behind too
		local face = Kit.block(
			m,
			cf * C(0, 0, if side == 1 then 0 else 1.7) * A(0, turn, 0),
			V(w, h, 0.6),
			{ color = CREAM, name = "Sign" }
		)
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
		label.TextColor3 = NAVY
		label.Text = "PASSES"
		label.Parent = gui
		gui.Parent = face
	end
	-- bulbs all the way round, in the order the light runs
	local across, up = 6, 1
	local x, y = w / 2 + 1, h / 2 + 1
	local n = 0
	local function bulb(at: CFrame)
		n += 1
		local look = { color = if n % 2 == 0 then CREAM else GOLD, material = M.Neon, shadow = false }
		local part = Kit.block(m, cf * at * C(0, 0, 0.1), V(1.3, 1.3, 1.1), look)
		part.Name = "Bulb" .. n
	end
	for i = 0, across do
		bulb(C(-x + 2 * x * i / across, y, 0))
	end
	for i = 1, up do
		bulb(C(x, y - 2 * y * i / (up + 1), 0))
	end
	for i = 0, across do
		bulb(C(x - 2 * x * i / across, -y, 0))
	end
	for i = 1, up do
		bulb(C(-x, -y + 2 * y * i / (up + 1), 0))
	end
end

local Booth = {}

function Booth.build(): Model
	local m = Kit.model("Passes")
	Kit.block(m, C(0, 0.2, 0.5), V(23, 1.4, 14), { color = NAVY, collide = true })
	Kit.block(m, C(0, 0.75, 0.5), V(21.6, 0.7, 12.6), { color = CREAM, studs = "top" })
	-- a red carpet with a golden hem for whoever comes
	Kit.block(m, C(0, 0.05, -12.2), V(13, 0.6, 11.8), { color = GOLD, shadow = false })
	Kit.block(m, C(0, 0.1, -11.8), V(11.4, 0.7, 11), { color = RED, material = M.Fabric, shadow = false })
	-- the counter
	Kit.block(m, C(0, 3, -3), V(18, 4.6, 4), { color = BLUE, collide = true })
	for i = -1, 1 do
		Kit.block(m, C(i * 7, 3, -3), V(2.4, 4.4, 4.3), { color = CREAM, shadow = false })
	end
	Kit.block(m, C(0, 3, -5.1), V(5, 3.6, 0.8), { color = GOLD, shadow = false })
	Kit.block(m, C(0, 3, -5.2) * A(0, 0, pi / 4), V(1.9, 1.9, 1.1), { color = CREAM, shadow = false })
	Kit.block(m, C(0, 5.6, -3.2), V(20, 0.8, 5.6), { color = GOLD, studs = "top" })
	-- a dark back wall, so that the keeper stands out
	Kit.block(m, C(0, ROOF / 2, 6.2), V(18.6, ROOF - 1, 1.2), { color = rgb(70, 78, 190), collide = true })
	for i, p in { V(-6.4, 14, 0), V(6.4, 11.6, 0) } do
		Kit.block(m, C(p.X, p.Y, 5.5) * A(0, 0, pi / 4), V(1, 1, 0.6) * (0.8 + i % 2 * 0.5), {
			color = GOLD,
			shadow = false,
		})
	end
	for _, x in { -1, 1 } do
		-- posts in rings of blue and cream
		for i = 0, 2 do
			Kit.block(m, C(x * 10, 4.1 + i * 6.8, -4.4), V(1.7, 6.8, 1.7), {
				color = if i % 2 == 0 then CREAM else BLUE,
				collide = i == 0,
			})
		end
		Kit.block(m, C(x * 10, ROOF / 2 + 0.4, 6), V(1.7, ROOF - 1.8, 1.7), { color = BLUE })
		-- ropes along the carpet
		for _, z in { -9.4, -16.4 } do
			Kit.block(m, C(x * 8, 2.1, z), V(0.9, 4.4, 0.9), { color = AMBER })
			Kit.block(m, C(x * 8, 4.6, z), V(1.6, 1.3, 1.6), { color = GOLD, shadow = false })
		end
		Kit.block(m, C(x * 8, 3.3, -12.9), V(0.7, 0.8, 6.2), { color = RED })
	end
	-- a striped awning in steps under a flat roof
	Kit.block(m, C(0, ROOF - 0.4, -6.3), V(22.4, 1.5, 3.4), { color = CREAM })
	Kit.block(m, C(0, ROOF - 1.4, -7.4), V(22.4, 1.4, 1), { color = CREAM })
	for i = 0, 3 do
		Kit.block(m, C(-9.8 + i * 5.6, ROOF - 0.9, -6.5), V(2.8, 2.8, 3.4), { color = BLUE })
	end
	Kit.block(m, C(0, ROOF, 1), V(23, 1.8, 13), { color = NAVY })
	Kit.block(m, C(0, ROOF + 1.4, 1), V(20, 1.2, 10), { color = BLUE, studs = "top" })
	sign(m, C(0, ROOF + 4.8, -5.4), 21, 5.6)
	Kit.block(m, C(0, ROOF + 3.2, -1), V(17, 4, 5), { color = NAVY, shadow = false }) -- what holds the sign
	Kit.block(m, C(0, ROOF + 5.8, 0.2), V(1.4, 8.4, 1.4), { color = AMBER })
	-- on the counter: a roll of tickets and a bell
	Kit.cylinder(m, C(-6.6, 7.4, -3) * A(0, 0, pi / 2), 1.8, 2.8, { color = PINK })
	Kit.block(m, C(-6.6, 6.2, -5.2), V(1.6, 0.3, 2.6), { color = PINK, shadow = false })
	Kit.block(m, C(6.6, 6.3, -3.6), V(2.4, 0.6, 2.4), { color = NAVY, shadow = false })
	Kit.block(m, C(6.6, 7, -3.6), V(1.9, 0.9, 1.9), { color = GOLD, material = M.Metal, shadow = false })
	mantis(m, C(0, 1.1, 2.4))
	local lamp = Kit.block(m, C(0, ROOF - 1.2, -1), V(4, 0.5, 2), {
		color = rgb(255, 232, 170),
		material = M.Neon,
		shadow = false,
	})
	Kit.light(lamp, rgb(255, 220, 160), 24, 0.9)

	local anchor =
		Kit.block(m, C(0, 7, -5), V(2, 2, 2), { transparency = 1, shadow = false, name = "Stall_passes" })
	local p = Instance.new("ProximityPrompt")
	p.ObjectText, p.ActionText = "Mantis Tickets", "See passes"
	p.MaxActivationDistance = 20
	p.RequiresLineOfSight = false
	p.HoldDuration = 0
	p:SetAttribute("Screen", "premium")
	p.Parent = anchor
	return m
end
return Booth
