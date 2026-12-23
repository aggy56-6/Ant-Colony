local Harness = require("../harness")

local h = Harness.new({})
local env = h:env("client", h:join("Artist", 1))
local Ants = h:find("ReplicatedStorage/Shared/Models/Ants", env)
local Units = h:find("ReplicatedStorage/Shared/Config/Units", env)
local g = env.genv
local RED = g.Color3.fromRGB(226, 74, 60)

local function lowest(rig, frames)
	local low = math.huge
	for i, part in rig.parts do
		local cf, s = frames[i], part.Size
		local x, y, z = cf.RightVector.Y * s.X, cf.UpVector.Y * s.Y, cf.LookVector.Y * s.Z
		local round = part:FindFirstChildWhichIsA("SpecialMesh") -- a ball has no corners to reach down with
		local r = (
			if round then math.sqrt(x * x + y * y + z * z) else math.abs(x) + math.abs(y) + math.abs(z)
		) / 2
		low = math.min(low, cf.Position.Y - r)
	end
	return low
end
local function moved(a, b)
	local most = 0
	for i in a do
		most = math.max(most, (a[i].Position - b[i].Position).Magnitude)
	end
	return most
end

return {
	["every unit has a model inside its part budget, wearing the colony colour"] = function(t)
		for _, def in Units.list do
			local key = Ants.keyFor(def)
			local limit = if def.tier >= 8 then 45 else 40
			for lod = 1, 3 do
				local rig = Ants.build(key, RED, 1, lod)
				local budget = if lod == 2 then 5 elseif lod == 3 and limit == 40 then 34 else limit
				t.ok(#rig.parts <= budget, `{def.id} lod {lod}: {#rig.parts} parts`)
				t.eq(#rig.rest, #rig.parts)
				local worn = false
				for _, part in rig.parts do
					worn = worn or part.Color == RED
				end
				t.ok(worn, `{def.id} lod {lod} hides its colony colour`)
			end
		end
		for _, key in { "worker", "worker_crumb", "worker_leaf", "digger" } do
			t.ok(#Ants.build(key, RED, 1).parts <= 40, key)
			t.ok(#Ants.build(key, RED, 1, 3).parts <= 30, key .. " for crowds")
		end
	end,
	["walkers stand on the ground and never sink through it"] = function(t)
		for _, def in Units.list do
			if def.class == "flying" or def.id == "boss_wasp_queen" then
				continue
			end
			local rig = Ants.build(Ants.keyFor(def), RED, 1)
			t.near(lowest(rig, rig.rest), 0, 0.12, def.id .. " feet")
			local out = {}
			for step = 0, 7 do
				Ants.pose(rig, g.CFrame.new(), step, {
					moving = 1,
					attack = 0,
					fly = false,
					gait = step / 8,
				}, out)
				t.ok(lowest(rig, out) > -0.3, `{def.id} sinks {lowest(rig, out)} at step {step}`)
			end
		end
	end,
	["planted feet hold their ground while the body passes over"] = function(t)
		for _, key in Ants.keys do
			local rig = Ants.build(key, RED, 1)
			local out, last = {}, {}
			local steps = 48
			local planted, fewest = 0, math.huge
			for step = 0, steps * 2 do
				-- walk forward (-Z) exactly as far as the gait says
				local gait = step / steps
				Ants.pose(rig, g.CFrame.new(0, 0, -gait * rig.stride), gait, {
					moving = 1,
					attack = 0,
					fly = false,
					gait = gait,
				}, out)
				local holding = 0
				for n, leg in rig.legs do
					local foot, shin
					for i, owner in rig.owner do
						if owner == leg.foot then
							foot = out[i].Position
						elseif owner == leg.tibia then
							shin = out[i] * g.Vector3.new(0, rig.parts[i].Size.Y / 2, 0)
						end
					end
					foot = foot or shin
					t.ok((foot - shin).Magnitude < 0.02, `{key} leg {n} reaches its foot`)
					local onGround = foot.Y < leg.fy + 0.02
					t.ok(foot.Y > leg.fy - 0.02, `{key} foot {n} under the ground at {gait}`)
					if onGround then
						holding += 1
						if last[n] then
							planted += 1
							t.ok((foot - last[n]).Magnitude < 0.15, `{key} foot {n} slid at {gait}`)
						end
						last[n] = last[n] or foot
					else
						last[n] = nil
					end
				end
				fewest = math.min(fewest, holding)
			end
			if #rig.legs > 0 then
				t.ok(planted > 0)
				t.ok(fewest >= #rig.legs // 2, `{key} stands on {fewest} of {#rig.legs} feet`)
			end
		end
	end,
	["a stride is long enough for the unit's speed"] = function(t)
		for _, def in Units.list do
			local rig = Ants.build(Ants.keyFor(def), RED, def.scale)
			if #rig.legs > 0 and def.class ~= "flying" then
				-- UnitRenderer turns the legs at most 4.5 times a second
				t.ok(def.speed / rig.stride <= 4.5, `{def.id} needs {def.speed / rig.stride} cycles a second`)
			end
		end
	end,
	["no pose ever breaks, however odd the numbers"] = function(t)
		for _, key in Ants.keys do
			for lod = 1, 3 do
				local rig = Ants.build(key, RED, 1.3, lod)
				local out = {}
				for _, time in { 0, 0.001, 5.2, 86400.5, 1e7 } do
					for _, gait in { 0, 0.54, 0.99999, 1000, -3.3 } do
						for _, fly in { true, false } do
							Ants.pose(rig, g.CFrame.Angles(0, 1, math.pi * 0.94), time, {
								moving = gait % 1,
								attack = time % 1,
								fly = fly,
								gait = gait,
							}, out)
							for i in rig.parts do
								local at = out[i]
								local sum = at.X
									+ at.Y
									+ at.Z
									+ at.LookVector.X
									+ at.UpVector.Y
									+ at.RightVector.Z
								t.ok(sum == sum and math.abs(sum) < 60, `{key} part {i} at {time}/{gait}`)
								t.near(at.LookVector:Dot(at.UpVector), 0, 1e-3)
							end
						end
					end
				end
			end
		end
	end,
	["poses scale, follow the root, strike, and fill at an offset"] = function(t)
		local still = { moving = 0, attack = 0, fly = false }
		for _, key in { "soldier", "spitter", "scorpion", "mantis", "wasp" } do
			local rig = Ants.build(key, RED, 2)
			local a, b = {}, {}
			Ants.pose(rig, g.CFrame.new(), 0, still, a)
			t.ok(moved(a, rig.rest) < 0.8, key .. " idles near its rest pose")
			Ants.pose(rig, g.CFrame.new(100, 0, 0), 0, still, b)
			t.near(b[1].Position.X - a[1].Position.X, 100, 1e-3)
			Ants.pose(rig, g.CFrame.new(), 0, { moving = 0, attack = Ants.STRIKE_AT, fly = false }, b)
			t.ok(moved(a, b) > 0.8, key .. " visibly attacks")
			local shifted = {}
			for i = 1, 3 do
				shifted[i] = false
			end
			Ants.pose(rig, g.CFrame.new(), 0, still, shifted, 3)
			t.eq(#shifted, #rig.parts + 3)
			t.near((shifted[4].Position - a[1].Position).Magnitude, 0, 1e-4)
		end
		t.ok(Ants.strike(0) == 0 and Ants.strike(1) == 0)
	end,
}
