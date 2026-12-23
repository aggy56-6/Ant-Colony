--!strict
-- Everything seen in "Last Ant Standing": the arena, its fighters and what warns of them.
--   local rig = Trial.rig("brute", red)   -- parent rig.model yourself; pose moves its parts
--   Trial.queen("ember", colour)          -- the player: one of the queens, with everything she wears
--   Trial.soldier("spitter", blue)        -- one of her swarm: the army's own model
--   rig.at = CFrame.lookAt(spot, target)  -- its spot on the ground; it faces -Z
--   Trial.pose(rig, "walk", t, speed)     -- t = seconds in that state, speed = studs a second over the ground
-- The colour is that of the disc under it, which tells friend from foe; the queen's is a ring. It goes out as they fall.
-- States: "idle", "walk", "attack", "hurt", "die" and "cheer" are for everyone, "windup" and "special" not for soldiers.
-- A queen also has "cast", her ability, which strikes at Trial.CAST_AT of its time; the rest is the host's. "attack" is a whole blow that lands at Trial.STRIKE_AT of its time. "windup" and "special" are the two halves of
-- the big move: the first ends where the second begins, and stays there if it is held longer. How long each lasts stands
-- in `rig.time`; write other numbers there if the rules take more or less time. Any speed goes with any state.
local Workspace = game:GetService("Workspace")
local Ants = require(script.Parent.Ants)
local Arena = require(script.Arena)
local Ends = require(script.Ends)
local Curves = require(script.Parent.Ants.Curves)
local Kit = require(script.Parent.Kit)
local Moves = require(script.Moves)
local Nature = require(script.Parent.Ants.Nature)
local Pieces = require(script.Pieces)
local Pose = require(script.Parent.Ants.Pose)
local Powers = require(script.Powers)
local Queens = require(script.Parent.Queens)
local Units = require(script.Parent.Parent.Config.Units)
local Rigger = require(script.Parent.Ants.Rigger)
local Rigs = require(script.Rigs)

export type Kind = "champion" | "nipper" | "spitter" | "brute" | "burster" | "matriarch" | "host"
export type State =
	"idle"
	| "walk"
	| "attack"
	| "windup"
	| "special"
	| "hurt"
	| "die"
	| "cheer"
	| "cast"
	| "beckon"
	| "wave"
	| "box"
	| "look"
	| "flex"
export type Marker = Pieces.Marker
export type Rig = {
	kind: string, -- a Kind, "queen" or the id of a unit
	model: Model,
	at: CFrame, -- where it stands; set it before each pose
	time: { [string]: number }, -- seconds
	height: number,
	body: Pose.Rig,
	extra: Rigs.Extra,
	moves: Moves.Set,
	loops: { [string]: boolean },
	fall: Ends.End,
	queen: Queens.Rig?,
	unit: boolean, -- moves as it does in the yard
	hover: number, -- how high it flies
	parts: { BasePart }, -- those of the body, then its disc
	discs: { CFrame }, -- where those are, seen from its spot
	out: { CFrame },
	colors: { Color3 },
	sizes: { Vector3 },
	seed: number,
	side: number,
	fresh: boolean,
	state: string,
	clock: number,
	life: number,
	gait: number,
	moving: number,
	turning: number,
	heading: number,
	swollen: number,
	lit: Color3?,
}
type Shape = { scale: number, pace: number, paws: number, time: { [string]: number } }

local SHAPES: { [string]: Shape } = {
	champion = {
		scale = 1.5,
		pace = 1,
		paws = 1,
		time = { attack = 0.34, windup = 0.12, special = 0.34, hurt = 0.4, die = 2.4, cheer = 1.5 },
	},
	nipper = {
		scale = 1.35,
		pace = 1.3,
		paws = 0,
		time = { attack = 0.5, windup = 0.4, special = 0.5, hurt = 0.3, die = 0.95, cheer = 1.1 },
	},
	spitter = {
		scale = 1.5,
		pace = 1,
		paws = 1,
		time = { attack = 1, windup = 0.7, special = 0.6, hurt = 0.35, die = 1.3, cheer = 1.4 },
	},
	brute = {
		scale = 2.3,
		pace = 0.7,
		paws = 1,
		time = { attack = 0.9, windup = 0.95, special = 1, hurt = 0.55, die = 1.7, cheer = 1.9 },
	},
	burster = {
		scale = 1.55,
		pace = 1,
		paws = 1,
		time = { attack = 0.5, windup = 1, special = 0.6, hurt = 0.35, die = 1.1, cheer = 1.4 },
	},
	matriarch = {
		scale = 4,
		pace = 0.6,
		paws = 2,
		time = { attack = 1.1, windup = 1.1, special = 1.2, hurt = 0.6, die = 3, cheer = 2 },
	},
	host = {
		scale = 2.8,
		pace = 0.8,
		paws = 2,
		time = { attack = 0.5, windup = 0.4, special = 0.6, hurt = 0.4, die = 2.4, cheer = 1.6 },
	},
}
local STEPS = 3.4 -- strides a second at most: above that the legs reach further instead of blurring
local LONGEST = 1.5 -- of a stride
local TAU = 2 * math.pi
local min, max, sin, cos = math.min, math.max, math.sin, math.cos
local BULK = Enum.BulkMoveMode.FireCFrameChanged

local Trial = {
	arena = Arena.build,
	crowd = Arena.crowd,
	circle = Pieces.circle,
	line = Pieces.line,
	ring = Pieces.ring,
	glob = Pieces.glob,
	spark = Pieces.spark,
	gust = Powers.gust,
	nova = Powers.nova,
	bolt = Powers.bolt,
	dome = Powers.dome,
	mend = Powers.mend,
	field = Powers.field,
	missile = Powers.missile,
	STRIKE_AT = Pose.STRIKE_AT,
	CAST_AT = Moves.CAST_AT,
}

-- The move being played and how far it is. Pose plays a nature's attack; every nature here has this one.
local playing: Moves.Move, progress = Moves.of.queen.attack, 0
local function play(c: any, _: number, size: number, reach: number)
	playing(c, progress, size, reach)
end

-- One nature a kind.
local natures: { [string]: Nature.Nature } = {}
local function natureOf(kind: string, shape: Shape): Nature.Nature
	local known = natures[kind]
	if known then
		return known
	end
	local nature = table.clone(Nature.ant)
	nature.pace, nature.paws = shape.pace, shape.paws
	nature.attack = play
	natures[kind] = nature
	return nature
end

local born = 0
local LYING = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X
local GONE = CFrame.new(0, -8, 0) -- under the floor
-- Puts a finished body into a rig, with discs of { width, colour, transparency } under it, the first one lowest.
local function rigOf(
	kind: string,
	body: Pose.Rig,
	extra: Rigs.Extra,
	time: { [string]: number },
	under: { { any } }
): Rig
	born += 1
	local parts = table.clone(body.parts)
	local out = table.clone(body.rest)
	local discs: { CFrame } = {}
	for i, d in under do
		local rest = CFrame.new(0, 0.05 + i * 0.05, 0) * LYING
		local disc = Kit.cylinder(body.model, rest, 0.08, d[1], {
			color = d[2],
			transparency = d[3],
			material = Enum.Material.Neon,
			shadow = false,
			name = "Disc",
		})
		discs[i] = rest
		table.insert(parts, disc :: BasePart)
		table.insert(out, rest)
	end
	local colors, sizes = {} :: { Color3 }, {} :: { Vector3 }
	for i, part in parts do
		colors[i], sizes[i] = part.Color, part.Size
	end
	body.model.Name = kind
	return {
		kind = kind,
		model = body.model,
		at = CFrame.identity,
		time = time,
		height = body.height,
		body = body,
		extra = extra,
		moves = Moves.of[kind] or {},
		loops = Moves.loops[kind] or {},
		fall = Ends[kind],
		unit = false,
		hover = 0,
		parts = parts,
		discs = discs,
		out = out,
		colors = colors,
		sizes = sizes,
		seed = born,
		side = if born % 2 == 0 then 1 else -1,
		fresh = true,
		state = "",
		clock = 0,
		life = born * 0.618 % 1 * 5,
		gait = born * 0.618 % 1,
		moving = 0,
		turning = 0,
		heading = 0,
		swollen = 0,
		lit = nil,
	}
end
local function disc(width: number, colour: Color3?): { { any } }
	return if colour then { { width, colour, 0.45 } } else {}
end

function Trial.rig(kind: Kind, colour: Color3?): Rig
	local shape = SHAPES[kind] or error("no fighter " .. kind)
	local r = Rigger.new(
		"ant",
		colour or Kit.rgb(236, 62, 72),
		shape.scale,
		if kind == "host" then "full" else "middle",
		1.2
	)
	local body, extra = Rigs.builders[kind](r, shape.scale, colour or Kit.rgb(236, 62, 72))
	body.nature = natureOf(kind, shape)
	return rigOf(kind, body, extra, table.clone(shape.time), disc(3 * shape.scale, colour))
end

-- Every queen is the same size here, whatever her rank. Her ring stays in sight in the thick of a fight: a bright edge,
-- the colour, and dark ground that lifts her off the sand.
local QUEEN = 1.5
local MIDDLE = CFrame.new(0, 0, -0.8 * QUEEN) -- her feet are far forward: this brings the middle of her to her spot
function Trial.queen(id: string, colour: Color3): Rig
	local queen = Queens.build(id, QUEEN, true)
	local body = queen.body
	local nature = table.clone(body.nature) -- her own in the yard goes on as before
	nature.attack = play
	nature.pace = 1
	body.nature = nature
	local crown: { number } = {}
	for i, joint in body.joints do
		if joint and joint.kind == Pose.Kind.Load then
			table.insert(crown, i)
		end
	end
	table.sort(crown)
	local rig = rigOf("queen", body, { crown = if #crown > 0 then crown else nil }, {
		attack = 0.34,
		windup = 0.12,
		special = 0.34,
		cast = 0.7,
		hurt = 0.4,
		die = 2.4,
		cheer = queen.own.seconds,
	}, {
		{ 11.6, Color3.new(1, 1, 1), 0.15 },
		{ 10.7, colour, 0.1 },
		{ 8.4, Kit.shade(colour, -0.72), 0.35 },
	})
	rig.queen = queen
	rig.moves = table.clone(rig.moves)
	rig.moves.cast = Moves.casts[id]
	-- she cheers with the habit that is hers alone
	rig.moves.cheer = queen.own.run :: Moves.Move
	return rig
end

-- About as big as one another, so that fourteen find room around her; the strong ones still stand out.
function Trial.soldier(id: string, colour: Color3): Rig
	local def = Units.byId[id]
	local scale = 0.72 + 0.22 * math.min(1, def.scale / 2)
	local body = Ants.build(Ants.keyFor(def), colour, scale, 3)
	local fly = def.class == "flying"
	local way: Ants.Way = Ants.falls.way(fly, false, born)
	local rig = rigOf(id, body, {}, {
		attack = 0.55,
		hurt = 0.35,
		die = Ants.falls.time[way],
		cheer = 1.3,
	}, disc(2.8 * scale, colour))
	rig.unit = true
	rig.hover = if fly then 3 else 0
	rig.fall = function(k, of, state, side)
		return Ants.falls.die(way, k, of, side, rig.hover, state)
	end
	return rig
end

-- Everything in one colour, for the instant a blow lands; nil puts its own colours back. Costs nothing if unchanged.
function Trial.flash(rig: Rig, colour: Color3?)
	if rig.lit ~= colour then
		rig.lit = colour
		for i, part in rig.body.parts do
			part.Color = colour or rig.colors[i]
		end
	end
end

local shared: Pose.State = { moving = 0, attack = 0, fly = false }

-- Legs of one piece: planted, lifted and set down in the same two tripods as jointed ones.
local function sticks(rig: Rig, list: { Rigs.Stick }, root: CFrame, limp: number, cycleLength: number)
	local out = rig.out
	local chest = out[1]
	local walk = min(1, rig.moving * 2)
	local lift = rig.body.manner.lift
	for _, leg in list do
		local p = (rig.gait + leg.phase) % 1
		local along, up = 0, 0
		if p < Pose.DUTY then
			along = p / Pose.DUTY - 0.5
		else
			local q = (p - Pose.DUTY) / (1 - Pose.DUTY)
			along = 0.5 - q * q * (3 - 2 * q)
			up = sin(q * math.pi) * lift
		end
		local hip = chest * leg.hip
		local foot = root * (leg.foot + Vector3.new(0, up * walk, along * Pose.DUTY * cycleLength * walk))
		if limp > 0 then
			local curl = leg.hip * Vector3.new(2.2, 0, 1.4)
			foot = foot:Lerp(chest * (curl + Vector3.new(0, -0.9 * rig.body.size, 0)), limp)
		end
		local length = rig.sizes[leg.part].Y
		local axis = (foot - hip).Unit
		local side = axis:Cross(root.LookVector)
		side = if side.Magnitude < 1e-3 then root.RightVector else side.Unit
		out[leg.part] = CFrame.fromMatrix(hip + axis * (length / 2), side, axis)
	end
end

-- The belly of a burster grows with the danger and blinks ever faster; below 0 it is running empty.
local function swell(rig: Rig, list: { number }, k: number)
	k = math.floor(k * 14 + 0.5) / 14 -- a new size only a few times a second
	if rig.swollen == k then
		return
	end
	rig.swollen = k
	for i, index in list do
		local part = rig.body.parts[index]
		part.Size = rig.sizes[index] * (1 + 0.6 * k)
		if i == 1 and rig.lit == nil then
			part.Color = rig.colors[index]:Lerp(Color3.new(1, 0.16, 0.08), max(0, k))
		end
	end
end

-- Flies to pieces, which tumble, bounce once and shrink away.
local function burst(rig: Rig, k: number)
	local t = k * rig.time.special
	local size = rig.body.size
	local parts = rig.body.parts
	for i, part in parts do
		local a, b = i * 2.39996, (i * 0.618) % 1
		local out, up = (7 + 9 * b) * size, (6 + 9 * (1 - b)) * size
		local gone = 1 - math.exp(-3 * t)
		local height = max(0.1, 1.4 * size + up * t - 19 * size * t * t)
		local cf = rig.at
			* CFrame.new(cos(a) * out * gone * 0.5, height, sin(a) * out * gone * 0.5)
			* CFrame.Angles(t * (5 + i % 4 * 3), t * 7, a)
		rig.out[i] = cf
		part.Size = rig.sizes[i] * max(0.02, 1 - k * k)
	end
end

-- Every second leap of a cheer is a somersault: 0..1 through it.
local function somersault(t: number, period: number): number
	local turnNo = t / period
	local p = turnNo % 1
	if turnNo % 2 < 1 then
		return 0
	end
	local k = math.clamp((p - 0.12) / 0.5, 0, 1)
	return k * k * (3 - 2 * k)
end

function Trial.pose(rig: Rig, state: State, t: number, speed: number)
	local body, extra, time = rig.body, rig.extra, rig.time
	local kind = rig.kind
	local dt = if state == rig.state then t - rig.clock else t
	dt = math.clamp(dt, 0, 0.1)
	rig.state, rig.clock = state, t
	rig.life += dt
	local look = rig.at.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local want = if speed > 0.5 and state ~= "die" then 1 else 0
	if rig.fresh then
		rig.fresh, rig.moving, rig.heading = false, want, heading
		dt = t
	end
	rig.moving += (want - rig.moving) * min(1, dt * 12)
	if rig.moving < 0.01 then
		rig.moving = 0
	end
	local rate = min(STEPS, speed / body.stride)
	local advance = if rate > 0 then min(LONGEST, speed / body.stride / rate) else 1
	rig.gait = (rig.gait + rate * dt) % 1000
	-- leans into its turns, head first
	local swing = (heading - rig.heading + math.pi) % TAU - math.pi
	rig.heading = heading
	if dt > 0 then
		local bend = math.clamp(swing / dt / 7, -1, 1) * (if state == "die" then 0 else 1)
		rig.turning += (bend - rig.turning) * min(1, dt * 10)
	end

	local s = shared
	s.moving, s.gait, s.advance, s.turn = rig.moving, rig.gait, advance, rig.turning
	s.seed, s.attack = rig.seed, 0
	s.hurt, s.cheer, s.limp, s.splay, s.crouch = nil, nil, nil, nil, nil
	s.alert = if state == "idle" and kind ~= "host" and not rig.queen then 0.5 else nil
	s.fly = rig.hover > 0

	local root = if rig.queen then rig.at * MIDDLE else rig.at
	local move = rig.moves[state]
	local length = time[state] or 1
	local full, wild, through = 0, 0, 0 -- the last two are for what floats about a queen
	if rig.hover > 0 and state ~= "die" then
		root *= CFrame.new(0, rig.hover, 0)
	end
	if state == "die" then
		root *= rig.fall(min(1, t / length), body, s, rig.side)
	elseif state == "hurt" then
		s.hurt = math.clamp(t / length, 0, 1)
	elseif move then
		local p = if rig.loops[state]
			then t
			elseif rig.queen and state == "cheer" then t / length % 1
			else math.clamp(t / length, 0, 0.9999)
		playing, progress = move, p
		s.attack = 0.5 -- anything between 0 and 1: it only switches the move on
		full = if state == "windup" then p else 0
		if state == "cast" or state == "cheer" then
			through = p
			wild = Curves.smooth(p / 0.3) * (1 - Curves.smooth((p - 0.6) / 0.4))
		end
	elseif rig.unit and state == "attack" then
		s.attack = math.clamp(t / length, 0, 1)
	elseif state == "cheer" then
		s.cheer = t / length % 1
		if kind == "nipper" then
			local flip = somersault(t, length)
			if flip > 0 and flip < 1 then
				local mid = 0.45 * body.height
				root *= CFrame.new(0, mid + 1.6 * body.size * sin(flip * math.pi), 0) * CFrame.Angles(
					flip * TAU,
					0,
					0
				) * CFrame.new(0, -mid, 0)
			end
		end
	end
	if kind == "burster" and state == "special" then
		burst(rig, min(1, t / length))
	else
		Pose.apply(body, root, rig.life, s, rig.out)
		if extra.sticks then
			sticks(rig, extra.sticks, root, s.limp or 0, body.stride * advance)
		end
		if extra.swell then
			local pulse = 0.5 + 0.5 * sin(full * full * 60)
			swell(
				rig,
				extra.swell,
				if state == "die"
					then -1.2 * min(1, t / length * 4)
					elseif full > 0 then full * (0.75 + 0.25 * pulse)
					else 0.06 * (1 + sin(rig.life * 4))
			)
		end
		if rig.queen then
			Queens.drift(rig.queen, rig.life, wild, through, state == "cheer", rig.out)
		end
		if extra.crown and state == "die" then
			-- the crown is thrown clear and rolls away
			local k = min(1, t / length)
			local off = math.clamp((k - 0.1) / 0.5, 0, 1)
			if off > 0 then
				local first = rig.out[extra.crown[1]]
				local hop = math.abs(sin(off * 2.5 * math.pi)) * (1 - off) * 3 * body.size
				local base = rig.at
					* CFrame.new(rig.side * 3.4 * body.size * off, 0.18 * body.size + hop, -3.2 * body.size)
					* CFrame.Angles(0, off * 9, (1 - off) * 5)
				local from = first:Inverse()
				local moved = first:Lerp(base, min(1, off * 6))
				for _, index in extra.crown do
					rig.out[index] = moved * (from * rig.out[index])
				end
			end
		end
	end
	local first = #body.parts
	local lost = state == "die" or kind == "burster" and state == "special"
	for i, rest in rig.discs do -- on the ground, whatever its owner is doing in the air
		rig.out[first + i] = rig.at * (if lost then GONE else rest)
	end
	Workspace:BulkMoveTo(rig.parts :: { any }, rig.out, BULK)
end

return Trial
