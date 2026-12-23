--!strict
-- The visiting queens as creatures: one body (Queens/Body), twenty wardrobes (Court, Throne), a habit each (Gestures).
-- Rest pose: feet on y = 0, facing -Z, about 5 studs tall at scale 1.
--   local rig = Queens.build("ember")                  -- rig.model holds anchored parts
--   Queens.pose(rig, rootCFrame, time, out)            -- one world CFrame per part; breathes, looks about, plays her habit
--   Queens.pose(rig, rootCFrame, time, out, rig.enter, progress)
-- The walking, breathing and joints are the ants' own (Ants/Rigger, Ants/Pose).
local Config = require(script.Parent.Parent.Config.Queens)
local Nature = require(script.Parent.Ants.Nature)
local Pose = require(script.Parent.Ants.Pose)
local Rigger = require(script.Parent.Ants.Rigger)
local Curves = require(script.Parent.Ants.Curves)
local Attacks = require(script.Parent.Ants.Attacks)
local Court = require(script.Court)
local Dress = require(script.Dress)
local Gestures = require(script.Gestures)
local Throne = require(script.Throne)

export type Act = Gestures.Act
type Floating = { parts: { number }, drift: Dress.Drift }
export type Rig = {
	id: string,
	model: Model,
	parts: { BasePart },
	rest: { CFrame },
	body: Pose.Rig,
	floating: { Floating },
	enter: Act,
	crowned: Act,
	own: Act,
}

local Queens = {}
local EVERY, FIRST = 11, 2.2 -- seconds from one habit to the next, and until the first
local TAU = 2 * math.pi
local PACE = 0.72 -- of a restless little ant

local looks: { [string]: Court.Look } = {}
for _, group in { Court, Throne } do
	for id, look in group do
		looks[id] = look
		Nature["queen_" .. id] = { attack = Attacks.bite, idles = Gestures.habits, pace = PACE, paws = 0 }
	end
end

-- `plain` leaves out feet, glints and other pieces nobody sees from a distance.
function Queens.build(id: string, scale: number?, plain: boolean?): Rig
	local look = looks[id] or error("no queen " .. id)
	local size = scale or 1
	local r = Rigger.new("queen_" .. id, Config.byId[id].color, size, if plain then "middle" else "full", 1.2)
	local drifts: { Dress.Drift } = {}
	look(r, drifts)
	local body = r.finish(2.6, 0.4, nil, { bob = 0.34, roll = 0.045, lift = 0.4 })
	local floating: { Floating } = {}
	for i, d in drifts do
		local parts: { number } = {}
		for n, joint in body.owner do
			if joint == d.joint then
				table.insert(parts, n)
			end
		end
		-- the same thing in the finished size
		local scaled = table.clone(d)
		scaled.at *= size
		scaled.reach *= size
		floating[i] = { parts = parts, drift = scaled }
	end
	return {
		id = id,
		model = body.model,
		parts = body.parts,
		rest = body.rest,
		body = body,
		floating = floating,
		enter = Gestures.entrance(id),
		crowned = Gestures.crowned,
		own = Gestures.own[id],
	}
end

-- What a floating piece does at time t, as a move of its rest pose. `wild` 0..1 while she is up to something, `p` how
-- far into it she is.
local function drifting(d: Dress.Drift, t: number, wild: number, p: number, own: boolean): CFrame
	local at, reach = d.at, d.reach
	local turn = (t * d.rate + d.phase) * TAU
	if d.kind == "orbit" then
		-- pushing outwards first keeps the circle round
		local out = CFrame.new(0, reach.Y * math.sin(turn * 3 + d.phase * 9), 0)
		local around = CFrame.Angles(0, t * d.rate * TAU + TAU * Curves.smooth(p), 0)
		local a = d.phase * TAU
		local push = CFrame.new(math.sin(a) * reach.X * 1.6 * wild, 0, math.cos(a) * reach.Z * 1.6 * wild)
		return CFrame.new(at) * around * out * push * CFrame.new(Vector3.zero - at)
	elseif d.kind == "wheel" then
		return CFrame.new(at)
			* CFrame.Angles(0, 0, t * d.rate * TAU + TAU * Curves.smooth(p))
			* CFrame.new(Vector3.zero - at)
	elseif d.kind == "toss" then
		local u = math.clamp((p - 0.24) / 0.46, 0, 1)
		if not own or u <= 0 or u >= 1 then
			return CFrame.identity
		end
		return CFrame.new(at + reach * 4 * u * (1 - u))
			* CFrame.Angles(u * TAU * d.rate, 0, 0)
			* CFrame.new(Vector3.zero - at)
	elseif d.kind == "bob" then
		return CFrame.new(reach * (math.sin(turn) + 3 * wild))
	end
	return CFrame.new(reach * (0.14 * math.sin(turn) + 1.3 * wild))
end

-- Moves what floats about her, in poses already in `out`. `wild` 0..1 and `p` as above; `own` = it is her own habit.
function Queens.drift(
	rig: Rig,
	t: number,
	wild: number,
	p: number,
	own: boolean,
	out: { CFrame },
	base: number?
)
	local first = base or 0
	for _, f in rig.floating do
		local move = drifting(f.drift, t, wild, p, own)
		for _, n in f.parts do
			local rest = rig.rest[n]
			out[first + n] = out[first + n] * rest:Inverse() * move * rest
		end
	end
end

-- One CFrame per part into `out` from `base` + 1 on. Without an act she lives her own life; `seed` keeps two apart.
function Queens.pose(
	rig: Rig,
	root: CFrame,
	t: number,
	out: { CFrame },
	act: Act?,
	progress: number?,
	seed: number?,
	base: number?
)
	local doing, p = act, progress or 0
	if not doing then
		local since = (t + (seed or 0) * 4.3) % EVERY - FIRST
		if since > 0 and since < rig.own.seconds then
			doing, p = rig.own, since / rig.own.seconds
		end
	end
	local body, moving, wild = rig.body, 0, 0
	if doing then
		p = math.clamp(p, 0.001, 0.999)
		body.nature.attack = doing.run :: any
		local walks = doing.walks
		moving = if walks then 1 - Curves.smooth((p - walks * 0.8) / (walks * 0.3)) else 0
		wild = if doing == rig.enter
			then 1 - Curves.smooth(p / 0.85)
			else Curves.smooth(p / 0.35) * (1 - Curves.smooth((p - 0.6) / 0.4))
	else
		p = 0
	end
	local first = base or 0
	Pose.apply(body, root, t, {
		moving = moving,
		attack = if doing then p else 0,
		fly = false,
		seed = seed,
		gait = if doing and doing.walks then -4.5 / 2.6 * (1 - math.min(1, p / doing.walks)) ^ 2 else 0,
	}, out, first)
	Queens.drift(rig, t, wild, p, doing == rig.own, out, first)
end

-- A picture of her: standing still, chin up.
function Queens.still(id: string): Model
	local rig = Queens.build(id, 1, true)
	local out: { CFrame } = {}
	Queens.pose(rig, CFrame.identity, 0.9, out)
	for i, part in rig.parts do
		part.CFrame = out[i]
	end
	return rig.model
end

-- How big she stands in the yard: the rarer, the taller.
local STATURE = {
	Common = 0.92,
	Uncommon = 0.96,
	Rare = 1,
	Epic = 1.05,
	Legendary = 1.1,
	Mythic = 1.16,
	Secret = 1.2,
	Divine = 1.26,
	Titan = 1.34,
} :: { [string]: number }
function Queens.stature(id: string): number
	return STATURE[Config.byId[id].rarity]
end
return Queens
