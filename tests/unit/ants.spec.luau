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
		local r = (
			math.abs(cf.RightVector.Y) * s.X
			+ math.abs(cf.UpVector.Y) * s.Y
			+ math.abs(cf.LookVector.Y) * s.Z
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
			local limit = if def.tier >= 12 then 45 elseif def.tier >= 8 then 32 else 22
			for lod = 1, 2 do
				local rig = Ants.build(key, RED, 1, lod)
				local budget = if lod == 2 then 5 else limit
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
			t.ok(#Ants.build(key, RED, 1).parts <= 22, key)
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
