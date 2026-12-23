--!strict
-- Turns how far a creature went and turned this frame into the parts of a state that drive legs and balance. Whoever
-- moves creatures keeps one of these for each.
export type Gait = {
	gait: number, -- cycles of steps so far
	moving: number,
	surge: number,
	turn: number,
	advance: number,
	spin: number,
}
local Gait = {}
local MOST = 4.5 -- cycles a second; faster than this the eye sees only a blur
local TURN_CYCLE = 0.9 -- radians turned per cycle of steps on the spot
local EASE = 10 -- per second
local min, max, abs, clamp = math.min, math.max, math.abs, math.clamp

-- `share` = speed as a share of its marching pace, `distance` and `turned` = this frame's way in studs and radians.
function Gait.follow(g: Gait, stride: number, share: number, distance: number, turned: number, dt: number)
	if dt <= 0 then
		return
	end
	local rate = turned / dt
	local ease = min(1, dt * EASE)
	local want = max(min(1, share), min(0.5, abs(rate) * 0.3))
	g.surge += (clamp(want - g.moving, -1, 1) - g.surge) * ease
	g.moving += (want - g.moving) * ease
	g.turn += (clamp(rate / 4, -1, 1) - g.turn) * ease
	local along = distance / stride
	local cycles = min(max(along, abs(turned) / TURN_CYCLE), MOST * dt)
	if cycles > 0.02 * dt then
		g.gait = (g.gait + cycles) % 1000
		g.advance += (min(1, along / cycles) - g.advance) * ease
		g.spin += (clamp(turned / cycles, -TURN_CYCLE, TURN_CYCLE) - g.spin) * ease
	end
end
return Gait
