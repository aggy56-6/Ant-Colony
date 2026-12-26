--!strict
-- How the ant with the group's gift and its present hold themselves at a moment. Pure, like Keepers/Poses: time and what
-- there is to notice go in, a pose comes out. Lengths are in the ant's own space, facing -Z; the present is to its right.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stand = require(ReplicatedStorage.Shared.Models.GroupGift)
local Poses = require(script.Parent.Keepers.Poses)
local Rig = require(script.Parent.Keepers.Rig)

export type Senses = {
	yaw: number, -- towards the visitor; 0 is straight ahead
	near: number, -- 0..1: somebody is there, so no dozing
	hello: number?, -- 0..1 through a greeting
	ready: number, -- 0 = the present is still being looked after, 1 = it wants to be opened
	party: number?, -- 0..1 through the joy when it was
}

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, pi = math.sin, math.cos, math.pi
local smooth, hold = Poses.smooth, Poses.hold
local HEAD, EYE = Stand.HEAD, Stand.EYE
local EYE_AT = V(HEAD.X / 2 - EYE * 0.4, HEAD.Y * 0.08, -HEAD.Z / 2 + EYE * 0.4)
local ROUND, RATTLE, HOP = 3.4, 1, 0.5 -- seconds: from one fit to the next, of rattling, and of each of two hops
local OPEN = 1.1 -- radians the lid flies back, clear of the bunting
local JUMP = 0.42 -- seconds of a jump for joy

local GiftPoses = {}

-- What the present is up to: how hard its lid rattles, and how high it hops.
local function fit(t: number): (number, number)
	local k = t % ROUND
	if k < RATTLE then
		return sin(k / RATTLE * pi), 0
	end
	local turn = (k - RATTLE) / HOP
	return 0, if turn < 1 then sin(turn * pi) * 1.3 elseif turn < 2 then sin((turn - 1) * pi) * 0.7 else 0
end

-- How many times it has come down from a hop until then: a step up is a landing, to be heard.
function GiftPoses.landings(t: number): number
	local k = t % ROUND
	return t // ROUND * 2 + (if k >= RATTLE + HOP * 2 then 2 elseif k >= RATTLE + HOP then 1 else 0)
end

function GiftPoses.present(rig: Rig.Rig, t: number, senses: Senses): CFrame
	local party = senses.party
	local rattle, hop = fit(t)
	local eager = if party then 0 else senses.ready
	local open = 0
	if party then -- flies open, swings back a little, and falls shut at the end
		local since = party * 6
		open = OPEN * (1 - math.exp(-4 * since) * cos(since * 7)) * (1 - smooth((party - 0.82) / 0.18))
	end
	local shake = sin(t * 38) * rattle * eager
	rig.turn.Lid = A(open + (0.07 + 0.05 * shake) * rattle * eager, 0, 0.035 * shake)
	rig.turn.Bow = A(0, 0, 0.1 * shake + 0.05 * sin(t * 2.2) * eager)
	return C(0, hop * eager, 0) * A(0, 0, (0.02 * shake + 0.06 * sin(t * 9) * math.min(1, hop)) * eager)
end

function GiftPoses.ant(rig: Rig.Rig, t: number, senses: Senses): CFrame
	local turn = rig.turn
	local which, k = Poses.habit(t, 8, 3, 3)
	local hello = if senses.hello then hold(senses.hello, 0.2) else 0
	local party = if senses.party then hold(senses.party, 0.1) else 0
	local ready = senses.ready * (1 - party)
	local idle = (1 - senses.ready) * (1 - hello) * (1 - party)
	local doze = if which == 1 then hold(k, 0.12) * idle * (1 - senses.near) else 0
	local work = if which == 3 or senses.near > 0.5 and which > 0
		then hold(k, 0.12) * idle * (1 - doze)
		else 0
	local rattle, hop = fit(t)
	local startled = rattle * ready * (1 - hello) -- looks round when the lid begins to rattle

	local breath = sin(t * (1.8 - 0.7 * math.round(doze)))
	turn.Tail =
		A(0.05 * breath + 0.12 * party * sin(t * 14), 0.09 * sin(t * 0.8) + 0.2 * party * sin(t * 11), 0)
	local aside = math.max(work, startled)
	turn.Head = C(0, -0.2 * doze, 0)
		* A(
			0.05 * sin(t * 1.6) - 0.42 * doze - 0.08 * doze * breath - 0.14 * work + 0.1 * hello + 0.2 * party,
			senses.yaw * (1 - aside) * (1 - doze) - 0.8 * aside,
			0.06 * sin(t * 0.7) + 0.16 * doze + 0.1 * hello * sin(t * 5)
		)
	Poses.lids(rig, t, 3, EYE_AT, doze > 0.55)
	local perk = 0.25 * math.max(startled, hello, party) - 0.65 * doze
	turn.AntL = A(perk + 0.12 * sin(t * 1.4), 0, 0.1 * sin(t * 1.1) + 0.25 * doze)
	turn.AntR = A(perk + 0.12 * sin(t * 1.4 + 1.2), 0, 0.1 * sin(t * 0.9 + 2) - 0.25 * doze)
	turn.Hat = A(-0.2 * doze, 0, -0.12 * doze + 0.05 * sin(t * 1.6))

	-- the right hand looks after the present: it rubs it, or shows it off
	local rub = t * 6
	local right = V(2.7, 3.2 + 0.1 * breath, -3.4)
		:Lerp(V(4.1, 4.3 + 0.7 * sin(rub), -1.7 + 0.8 * cos(rub)), work)
		:Lerp(V(4, 5.4 + 0.25 * sin(t * 3), -3.6), ready)
	local flat = -pi / 2 * math.max(work, ready * 0.6)
	local cheer = sin(t * 13) * 0.4
	Rig.reach(
		rig,
		"R",
		right:Lerp(V(4.1 + cheer, 8.6, -2), party),
		V(1, -0.6, 0.1),
		A(0, flat * (1 - party), 0.15 * sin(rub) * work + 0.5 * cheer * party)
	)
	-- and the left one waves people over
	local come = ready * (0.5 + 0.5 * sin(t * 0.9)) -- now and then
	local wave = sin(t * 9)
	local left = V(-2.7, 3.2 + 0.1 * breath, -3.2)
		:Lerp(V(-4.2 + 0.4 * wave, 6.4, -3.2), come)
		:Lerp(V(-4.6 + 0.6 * wave, 8.2, -2.2), math.max(hello, party))
	Rig.reach(rig, "L", left, V(-1, -0.5, 0.1), A(0, 0, 0.3 * wave * math.max(come, hello, party)))

	local jump = math.abs(sin(t * pi / JUMP)) * 1.5 * party
	local bob = 0.25 * hop * ready + 0.35 * hello * math.abs(sin(t * 6))
	return C(0, jump + bob - 0.12 * doze, 0)
		* A(-0.05 * doze, -0.12 * work, 0.05 * sin(t * 1.8) * ready + 0.07 * sin(t * pi / JUMP) * party)
end
return GiftPoses
