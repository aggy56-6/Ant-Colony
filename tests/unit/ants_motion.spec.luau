local Harness = require("../harness")

local h = Harness.new({})
local env = h:env("client", h:join("Animator", 1))
local Ants = h:find("ReplicatedStorage/Shared/Models/Ants", env)
local Kind = h:find("ReplicatedStorage/Shared/Models/Ants/Pose", env).Kind
local Units = h:find("ReplicatedStorage/Shared/Config/Units", env)
local g = env.genv
local RED = g.Color3.fromRGB(226, 74, 60)
local HOME = g.CFrame.new()
local FRAME = 1 / 60

local function flies(rig, key)
	return #rig.legs == 0 or key == "alate"
end
-- Parts whose speed means nothing: whirring wings and drumsticks.
local function steady(rig, i)
	local joint = rig.joints[i]
	return not joint or (joint.kind ~= Kind.Wing and joint.kind ~= Kind.Mallet)
end
-- Farthest any part moved between two frames, and which.
local function jump(rig, a, b)
	local most, which = 0, 0
	for i in rig.parts do
		if steady(rig, i) then
			local d = (a[i].Position - b[i].Position).Magnitude
			if d > most then
				most, which = d, i
			end
		end
	end
	return most, which
end
local function feet(rig, out)
	local list = {}
	for n, leg in rig.legs do
		for i, owner in rig.owner do
			if owner == leg.foot then
				list[n] = out[i].Position
			elseif owner == leg.tibia and leg.foot == 0 then
				list[n] = out[i] * g.Vector3.new(0, rig.parts[i].Size.Y / 2, 0)
			end
		end
	end
	return list
end
-- Runs `write(state, time, dt)` at 60 frames a second and calls `check(out, previous, time)`.
local function play(rig, fly, seconds, write, check)
	local state = { moving = 0, attack = 0, fly = fly, gait = 0, seed = 3 }
	local out, last = {}, nil
	for n = 0, math.floor(seconds / FRAME) do
		local root = write(state, n * FRAME) or HOME
		Ants.pose(rig, root, 20 + n * FRAME, state, out)
		if last then
			check(out, last, n * FRAME)
		end
		last = table.clone(out)
	end
end

return {
	["every blow lands when its effect plays"] = function(t)
		local melee = 0
		for _, def in Units.list do
			if def.projectile ~= "melee" and def.projectile ~= "sting" then
				continue
			end
			melee += 1
			local key = Ants.keyFor(def)
			local rig = Ants.build(key, RED, 1)
			local out, front = {}, {}
			-- how far forward the foremost part reaches, frame by frame
			for step = 0, 100 do
				Ants.pose(rig, HOME, 0, {
					moving = 0,
					attack = step / 100,
					fly = flies(rig, key),
					far = 5,
					below = 3,
				}, out)
				local reach = math.huge
				for i in rig.parts do
					local joint = rig.joints[i]
					local swings = joint and (joint.kind == Kind.Antenna or joint.kind == Kind.Feeler)
					if steady(rig, i) and not swings then
						reach = math.min(reach, out[i].Position.Z)
					end
				end
				front[step] = -reach
			end
			local contact = math.floor(Ants.STRIKE_AT * 100 + 0.5)
			local most, least = -math.huge, math.huge
			for step = 0, 100 do
				most, least = math.max(most, front[step]), math.min(least, front[step])
			end
			t.ok(most - least > 0.3, `{def.id} does not reach out`)
			if key ~= "drummer" then
				t.ok(
					front[contact] > least + 0.8 * (most - least),
					`{def.id} is short of its target at contact: {front[contact]} in {least}..{most}`
				)
				t.ok(front[contact - 14] < front[contact] - 0.25 * (most - least), `{def.id} gathers first`)
			end
		end
		t.ok(melee > 15)
	end,
	["strikes and powers are smooth, leave from rest and come back to it"] = function(t)
		local function check(def, special, seconds)
			local key = Ants.keyFor(def)
			local rig = Ants.build(key, RED, 1)
			local fly = flies(rig, key)
			local moved = 0
			play(rig, fly, seconds + 0.1, function(state, time)
				local p = time / seconds
				state.attack, state.far, state.below = if p < 1 then p else 0, 5, 3
				state.special = special
				return HOME
			end, function(out, last, time)
				local far, which = jump(rig, out, last)
				moved += far
				t.ok(far < (if fly then 4 else 1.7), `{key} part {which} jumps {far} at {time / seconds}`)
			end)
			t.ok(moved > 0.5, `{key} hardly moves`)
			local a, b = {}, {}
			for _, edge in { 1e-4, 1 - 1e-4 } do
				local state =
					{ moving = 0, attack = 0, fly = fly, seed = 1, far = 5, below = 3, special = special }
				Ants.pose(rig, HOME, 3, state, a)
				state.attack = edge
				Ants.pose(rig, HOME, 3, state, b)
				t.ok(jump(rig, a, b) < 0.05, `{key} is off its rest pose at {edge}`)
			end
		end
		local powers = { web = 0.8, ambush = 0.93, raise = 1, eclipse = 1.7, reborn = 1.2, pull = 1.1 } -- seconds, see UnitRenderer
		for _, def in Units.list do
			check(def, nil, math.clamp(def.cooldown * 0.85, 0.35, 1.1))
			local power = Units.powers[def.id]
			if power and powers[power.kind] then
				check(def, true, powers[power.kind])
			end
		end
	end,
	["habits never snap, differ between neighbours and keep the other feet planted"] = function(t)
		for _, key in Ants.keys do
			local rig = Ants.build(key, RED, 1)
			local fly = flies(rig, key)
			local home = feet(rig, rig.rest)
			local raised, planted = 0, 0
			play(rig, fly, 40, function() end, function(out, last, time)
				local far, which = jump(rig, out, last)
				t.ok(far < 0.4, `{key} part {which} jumps {far} at {time}`)
				if fly then
					return
				end
				local up = 0
				for n, foot in feet(rig, out) do
					if foot.Y > home[n].Y + 0.02 then
						up += 1
					else
						planted += 1
						t.ok(
							(foot - home[n]).Magnitude < 0.05,
							`{key} foot {n} slid {(foot - home[n]).Magnitude} while idling at {time}`
						)
					end
				end
				raised = math.max(raised, up)
				t.ok(up <= 2, `{key} lifts {up} feet at once`)
			end)
			t.ok(fly or planted > 0)
			local a, b, apart = {}, {}, 0
			for time = 1, 30 do
				Ants.pose(rig, HOME, time, { moving = 0, attack = 0, fly = fly, seed = 1 }, a)
				Ants.pose(rig, HOME, time, { moving = 0, attack = 0, fly = fly, seed = 2 }, b)
				apart = math.max(apart, (jump(rig, a, b)))
			end
			t.ok(apart > 0.15, key .. " does the same as its neighbour")
		end
	end,
	["feet hold their ground while turning on the spot and while stepping round a curve"] = function(t)
		for _, key in { "soldier", "stag", "spider", "mantis" } do
			for _, advance in { 0, 0.7 } do
				local rig = Ants.build(key, RED, 1)
				local spin = 0.9
				local yaw, at, gait, last, held = 0, g.Vector3.new(), 0, {}, 0
				local home = feet(rig, rig.rest)
				local out = {}
				for _ = 1, 160 do
					local step = 1 / 80
					gait += step
					yaw += spin * step
					at += g.CFrame.Angles(0, yaw, 0).LookVector * advance * rig.stride * step
					Ants.pose(rig, g.CFrame.new(at) * g.CFrame.Angles(0, yaw, 0), gait, {
						moving = 1,
						attack = 0,
						fly = false,
						gait = gait,
						spin = spin,
						advance = advance,
						turn = 1,
					}, out)
					for n, foot in feet(rig, out) do
						if foot.Y < home[n].Y + 0.02 then
							if last[n] then
								held += 1
								t.ok((foot - last[n]).Magnitude < 0.05, `{key} foot {n} slides in a turn`)
							end
							last[n] = foot
						else
							last[n] = nil
						end
					end
				end
				t.ok(held > 100)
			end
		end
	end,
	["stopping takes a step or two, never a slide"] = function(t)
		local rig = Ants.build("soldier", RED, 1)
		local gait, z, moving = 0.2, 0, 1
		local last, home, out = {}, feet(rig, rig.rest), {}
		for n = 1, 60 do
			moving -= moving / 6
			z -= moving * 14 * FRAME
			gait += moving * 14 * FRAME / rig.stride
			Ants.pose(
				rig,
				g.CFrame.new(0, 0, z),
				n * FRAME,
				{ moving = moving, attack = 0, fly = false, gait = gait },
				out
			)
			for i, foot in feet(rig, out) do
				local low = foot.Y < home[i].Y + 0.03
				if low and last[i] then
					t.ok(
						(foot - last[i]).Magnitude < 0.12,
						`foot {i} slides {(foot - last[i]).Magnitude} at frame {n}`
					)
				end
				last[i] = if low then foot else nil
			end
		end
	end,
	["hatching ends standing, dying starts standing and ends underground"] = function(t)
		for _, key in
			{ "soldier", "stag", "spider", "centipede", "wasp", "moth", "boss_mantis", "boss_wasp_queen" }
		do
			local rig = Ants.build(key, RED, 1)
			local fly = flies(rig, key)
			local hover = if fly then 7 else 0
			local still = {}
			Ants.pose(
				rig,
				g.CFrame.new(0, hover, 0),
				20,
				{ moving = 0, attack = 0, fly = fly, seed = 3 },
				still
			)
			local function top(out)
				local high = -math.huge
				for i, part in rig.parts do
					if steady(rig, i) then
						high = math.max(high, out[i].Position.Y - part.Size.Magnitude / 2)
					end
				end
				return high
			end
			local final
			play(rig, fly, Ants.falls.HATCH_TIME, function(state, time)
				return Ants.falls.hatch(time / Ants.falls.HATCH_TIME, rig, hover, state)
			end, function(out, last, time)
				t.ok(jump(rig, out, last) < 1.6, `{key} hatches in jumps at {time}`)
				final = table.clone(out)
			end)
			t.ok(jump(rig, final, still) < 1, key .. " ends up standing")
			for way, seconds in Ants.falls.time do
				if way ~= "tower" and (way == "drop") ~= fly then
					continue
				end
				local first
				play(rig, fly, seconds, function(state, time)
					return Ants.falls.die(way, time / seconds, rig, 1, hover, state)
				end, function(out, last, time)
					first = first or last
					t.ok(jump(rig, out, last) < 1.7, `{key} {way} jumps at {time / seconds}`)
					final = table.clone(out)
				end)
				t.ok(jump(rig, first, still) < 0.1, `{key} {way} starts from standing`)
				t.ok(top(final) < 0, `{key} {way} is still above ground: {top(final)}`)
			end
		end
	end,
	["no state, however odd, breaks a pose"] = function(t)
		local odd = { -2, 0, 0.3, 1, 7 }
		for k, key in Ants.keys do
			for lod = 1, 3 do
				local rig = Ants.build(key, RED, 1.3, lod)
				local out = {}
				for n = 1, 60 do
					local function pick(step)
						return odd[(n * step + k) % #odd + 1]
					end
					Ants.pose(rig, HOME, 1e6 * pick(1), {
						moving = math.clamp(pick(2), 0, 1),
						attack = pick(3),
						fly = n % 2 == 0,
						gait = pick(4),
						seed = pick(1) * 1e5,
						advance = pick(2),
						spin = pick(3),
						turn = math.clamp(pick(4), -1, 1),
						surge = math.clamp(pick(1), -1, 1),
						alert = math.clamp(pick(2), 0, 1),
						hurt = pick(3),
						hurtPower = math.clamp(pick(4), 0, 1),
						hurtX = math.clamp(pick(1), -1, 1),
						hurtZ = 0,
						cheer = pick(2),
						dig = math.clamp(pick(3), 0, 1),
						carry = math.clamp(pick(4), -1, 1),
						limp = math.clamp(pick(1), 0, 1),
						splay = math.clamp(pick(2), 0, 1),
						crouch = math.clamp(pick(3), 0, 1),
						greet = math.clamp(pick(4), 0, 1),
						greetYaw = pick(1),
					}, out)
					for i in rig.parts do
						local at = out[i]
						local sum = at.X + at.Y + at.Z + at.LookVector.X + at.UpVector.Y
						t.ok(sum == sum and math.abs(sum) < 80, `{key} part {i} case {n}`)
						t.near(at.LookVector:Dot(at.UpVector), 0, 1e-3)
					end
				end
			end
		end
	end,
	["shooters fire from their nozzle, fighters have none"] = function(t)
		for _, def in Units.list do
			local rig = Ants.build(Ants.keyFor(def), RED, def.scale)
			local shoots = def.projectile ~= "melee" and def.projectile ~= "sting"
			t.eq(Ants.muzzle(rig) ~= nil, shoots, def.id)
		end
	end,
}
