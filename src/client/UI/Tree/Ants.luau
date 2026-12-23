--!strict
-- The colony at work in the tree: a few ants run from the heart to a chamber and carry something home. Each is a row of
-- round pieces that follow each other along the tunnel, so it bends with it without anything being turned.
local Ui = require(script.Parent.Parent.Ui)

local SPEED = 95 -- pixels a second
local PIECES = { 13, 10, 18 } -- head, chest, tail
local APART = 10
local LEGS = 6 -- three on each side
local FEELERS = 2
local LOAD = 12

export type Route = { Vector2 } -- points a fixed distance apart, from the heart outwards
type Ant = {
	parts: { Frame },
	legs: { Frame },
	load: Frame,
	route: Route?,
	long: number,
	at: number, -- pixels walked, there and back
	pace: number,
	shown: boolean,
}
export type Ants = {
	step: (dt: number, t: number, inView: (Vector2) -> boolean) -> (),
}

local Ants = {}
-- `pick` returns where the next trip goes, or nil when there is nowhere to go.
function Ants.new(
	ground: Frame,
	count: number,
	color: Color3,
	cargo: Color3,
	gap: number,
	pick: () -> Route?
): Ants
	local function piece(d: number, tint: Color3, z: number): Frame
		return Ui.frame({
			Name = "Ant",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(d, d),
			BackgroundColor3 = tint,
			ZIndex = z,
			Visible = false,
			Parent = ground,
		}, { Ui.round() })
	end
	local ants: { Ant } = {}
	for i = 1, count do
		local parts, legs = {}, {}
		for l = 1, LEGS + FEELERS do
			legs[l] = piece(if l > LEGS then 4 else 5, color, 4)
		end
		for p, d in PIECES do
			parts[p] = piece(d, color, 4)
			Ui.frame({ -- light on its back
				Position = UDim2.fromScale(0.22, 0.16),
				Size = UDim2.fromScale(0.34, 0.34),
				BackgroundColor3 = cargo,
				BackgroundTransparency = 0.55,
				Parent = parts[p],
			}, { Ui.round() })
		end
		local load = piece(LOAD, cargo, 4)
		Ui.stroke(2).Parent = load
		ants[i] = {
			parts = parts,
			legs = legs,
			load = load,
			route = nil,
			long = 0,
			at = -i * 60, -- they leave one after another
			pace = SPEED * (0.85 + i % 3 * 0.15),
			shown = false,
		}
	end
	local function show(ant: Ant, on: boolean)
		if ant.shown ~= on then
			ant.shown = on
			for _, f in ant.parts do
				f.Visible = on
			end
			for _, f in ant.legs do
				f.Visible = on
			end
		end
		local carries = on and ant.at > ant.long
		if ant.load.Visible ~= carries then
			ant.load.Visible = carries
		end
	end
	local round = 0
	return {
		step = function(dt, t, inView)
			round += 1
			for n, ant in ants do
				ant.at += ant.pace * dt
				local route = ant.route
				if not route or ant.at >= ant.long * 2 then
					ant.route = pick()
					route = ant.route
					ant.long = if route then (#route - 1) * gap else 0
					ant.at = math.min(ant.at, 0) -- keeps the head start of the first trip
				end
				if not route or ant.at <= 0 then
					show(ant, false)
					continue
				end
				local home = ant.at > ant.long
				local function spot(behind: number): Vector2
					local d = math.max(0, ant.at - behind)
					d = math.clamp(if home then ant.long * 2 - d else d, 0, ant.long)
					local k = math.min(math.floor(d / gap), #route - 2)
					return route[k + 1]:Lerp(route[k + 2], d / gap - k)
				end
				local chest = spot(APART)
				if not inView(chest) then
					show(ant, false)
					continue
				end
				show(ant, true)
				local head, tail = spot(0), spot(APART * 2.3)
				for i, p in { head, chest, tail } do
					ant.parts[i].Position = UDim2.fromOffset(p.X, p.Y)
				end
				local along = head - chest
				if along.Magnitude > 0.1 then
					along = along.Unit
				end
				local side = Vector2.new(-along.Y, along.X)
				for l, leg in ant.legs do
					if (l + round) % 2 == 0 then -- half of them at a time
						continue
					end
					local s = if l % 2 == 0 then 1 else -1
					local p: Vector2
					if l > LEGS then
						p = head + along * 9 + side * s * 5
					else
						local row = (l - 1) // 2 - 1
						p = chest + side * s * 10 - along * (row * 7 + math.sin(t * 18 + l * 2.4 + n) * 2.5)
					end
					leg.Position = UDim2.fromOffset(p.X, p.Y)
				end
				if home then
					local p = head + along * 13
					ant.load.Position = UDim2.fromOffset(p.X, p.Y)
				end
			end
		end,
	}
end
return Ants
