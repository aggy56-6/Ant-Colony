--!strict
-- Coming out of the ground and going back into it. Each returns where the creature stands relative to its spot on the
-- ground (heading included) and sets the parts of the state that fold, spread or squash its body.
local Curves = require(script.Parent.Curves)
local Pose = require(script.Parent.Pose)
local sin, max, min, pi = math.sin, math.max, math.min, math.pi
local smooth, bump = Curves.smooth, Curves.bump
local at, turn = CFrame.new, CFrame.Angles

export type Way = "flip" | "crumple" | "topple" | "drop" | "tower"
local Falls = {
	HATCH_TIME = 0.8,
	time = { flip = 1.15, crumple = 1.2, topple = 1.15, drop = 1.5, tower = 2.8 } :: { [Way]: number },
	-- share of the time after which nothing but sinking into the soil is left
	SINK_FROM = 0.62,
}
local GROUND = { "flip", "crumple", "topple" } :: { Way }

function Falls.way(fly: boolean, boss: boolean, id: number): Way
	return if boss then "tower" elseif fly then "drop" else GROUND[id % #GROUND + 1]
end

-- Digs itself out nose first, leaps clear, lands on all feet with a squash. k = 0..1, `hover` = height it stays at.
function Falls.hatch(k: number, rig: Pose.Rig, hover: number, state: Pose.State): CFrame
	if k <= 0 then
		k = 0
	elseif k >= 1 then
		return at(0, hover, 0)
	end
	local out = smooth(k / 0.5)
	state.limp = 1 - smooth((k - 0.1) / 0.35)
	state.crouch = bump(k, 0.6, 1)
	local wriggle = sin(k * 40) * 0.12 * (1 - out)
	return at(0, hover * out - (rig.height + 0.3) * (1 - out) + 1.5 * rig.size * bump(k, 0.24, 0.68), 0)
		* turn(0.9 * (1 - smooth(k / 0.6)) - 0.12 * bump(k, 0.5, 0.8), wriggle, wriggle)
end

-- k = 0..1, side = -1 or 1, `hover` = height it falls from.
function Falls.die(way: Way, k: number, rig: Pose.Rig, side: number, hover: number, state: Pose.State): CFrame
	k = min(1, max(0, k))
	if way == "flip" and rig.nature.upright then
		way = "crumple"
	end
	local size, height = rig.size, rig.height
	local sink = max(0, (k - Falls.SINK_FROM) / (1 - Falls.SINK_FROM))
	local down = sink * sink * (height + 0.4)
	local twitch = sin(k * 50) * 0.05 * bump(k, 0.36, 0.62)
	if way == "crumple" then
		-- a last stagger, then every knee gives
		local give = smooth((k - 0.1) / 0.24)
		state.splay = give * (1 - 0.12 * bump(k, 0.3, 0.46))
		return at(side * 0.12 * size * bump(k, 0, 0.24), -down, 0)
			* turn(0.12 * bump(k, 0, 0.2) - 0.05 * give, 0.3 * side * give, side * (0.1 * give + twitch))
	elseif way == "topple" then
		local roll = smooth(k / 0.3) + 0.1 * bump(k, 0.3, 0.44)
		state.limp = smooth((k - 0.06) / 0.3)
		-- comes to rest on its flank
		local lying = max(0.2 * height, rig.wide - 0.1 * size)
		return at(side * -0.5 * size * roll, lying * roll + 0.5 * size * bump(k, 0, 0.3) - down, 0)
			* turn(0, 0.35 * side * roll, side * (1.45 * roll + twitch))
			* at(0, -0.42 * height * roll, 0)
	elseif way == "drop" then
		-- wings stop; it tumbles down, bounces once and stays on its back
		local fall = min(1, k / 0.34)
		local roll = smooth(k / 0.46)
		state.limp = smooth(k / 0.25)
		local lift = hover * (1 - fall * fall) + 1.3 * size * bump(k, 0.34, 0.52)
		local mid = 0.42 * height
		return at(0, lift + mid * roll - down, 0)
			* turn(-0.7 * bump(k, 0, 0.4), side * 4.4 * smooth(k / 0.42), side * (0.94 * pi * roll + twitch))
			* at(0, -mid * roll, 0)
	elseif way == "tower" then
		-- too big to go quickly: reels, rears up, comes down flat
		local reel = bump(k, 0, 0.42)
		local give = smooth((k - 0.32) / 0.1)
		local fall = min(1, max(0, (k - 0.16) / 0.2))
		state.splay = give
		state.limp = if hover > 0 then 0.8 * give else 0
		return at(
			side * 0.3 * size * sin(k * 34) * reel,
			hover * (1 - fall * fall) + 0.4 * size * bump(k, 0.41, 0.5) - down,
			0
		) * turn(
			0.34 * reel - 0.05 * give,
			0.25 * side * give,
			side * (0.14 * sin(k * 34) * reel + 0.12 * give)
		)
	end
	local flip = min(1, k / 0.32)
	local mid = height * 0.42
	state.limp = smooth((k - 0.04) / 0.26)
	return at(
		0,
		hover * (1 - flip * flip)
			+ mid * flip
			+ sin(flip * pi) * 1.5 * size
			+ 0.25 * size * bump(k, 0.32, 0.44)
			- down,
		0
	) * turn(0, 0.5 * side * flip, side * (flip * pi * 0.94 + twitch)) * at(0, -mid * flip, 0)
end
return Falls
