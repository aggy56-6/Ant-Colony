-- "Last Ant Standing". Arguments: <what> ...
-- arena [t]: the empty colosseum; fight: a wave in full swing; pieces: markers, glob, pick-up;
-- <kind>[,<kind>] [state] [frames] [seconds] [speed]: film strips, one row a kind. `kinds` = all of them.
-- Strips: --cols <frames> --view -1,0.7,-1. Arena: --single --view 0,62,44 --look 0,0,0 --fov 60.
return function(h, env, what, state, frames, seconds, speed)
	local g = env.genv
	local V, CF = g.Vector3.new, g.CFrame.new
	local Trial = h:find("ReplicatedStorage/Shared/Models/Trial", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local out = {}
	local Queens = h:find("ReplicatedStorage/Shared/Config/Queens", env).byId
	local Units = h:find("ReplicatedStorage/Shared/Config/Units", env).byId
	local BLUE, RED = Kit.rgb(20, 110, 255), Kit.rgb(235, 24, 24)
	-- "ember" = the queen, "u_spitter" = one of the swarm, anything else a foe
	local function make(kind)
		local unit = string.match(kind, "^u_(.+)")
		if Queens[kind] then
			return Trial.queen(kind, Kit.rgb(255, 150, 40))
		elseif unit then
			assert(Units[unit], unit)
			return Trial.soldier(unit, BLUE)
		end
		return Trial.rig(kind, if kind ~= "host" then RED else nil)
	end
	local function put(rig, at, name, t, pace)
		rig.at = at
		Trial.pose(rig, name, t, pace or 0)
		return rig.model
	end
	if what == "arena" or what == "fight" then
		local arena = Trial.arena()
		local crowd = Trial.crowd(arena)
		for _ = 1, 3 do
			crowd(tonumber(state) or 1.3, 0.8)
		end
		table.insert(out, { "arena", arena })
		if what == "arena" then
			return out
		end
		local function facing(x, z, tx, tz)
			return g.CFrame.lookAt(V(x, 0, z), V(tx or 0, 0, tz or 0))
		end
		local list = {
			{ "tempest", facing(0, 0, 10, -14), "cast", 0.4, 0 },
			{ "brute", facing(-26, 6), "windup", 0.5, 0 },
			{ "brute", facing(30, -30), "walk", 0.4, 7 },
			{ "matriarch", facing(-22, -34), "windup", 0.9, 0 },
			{ "spitter", facing(26, 6), "windup", 0.6, 0 },
			{ "spitter", facing(8, -34), "walk", 0.4, 9 },
			{ "burster", facing(-10, 16), "windup", 0.8, 0 },
			{ "burster", facing(18, 22), "walk", 0.3, 11 },
		}
		for i = 1, 14 do
			local a = i * 0.45
			table.insert(list, {
				"nipper",
				facing(math.cos(a) * (9 + i % 5 * 4), math.sin(a) * (9 + i % 5 * 4)),
				"walk",
				i,
				13,
			})
		end
		local swarm = { "soldier", "spitter", "ladybird", "wasp", "drummer", "ground_beetle", "medic" }
		for i = 1, 14 do
			local a = i * 2.4
			local far = 8.5 + i % 3 * 2.6
			local x, z = math.cos(a) * far, math.sin(a) * far + 1.5
			table.insert(list, {
				"u_" .. swarm[i % #swarm + 1],
				facing(x, z, x * 4, z * 4 - 9),
				if i % 3 == 0 then "attack" else "walk",
				i * 0.17 % 0.5,
				12,
			})
		end
		for _, one in list do
			table.insert(out, { one[1], put(make(one[1]), one[2], one[3], one[4], one[5]) })
		end
		local line, glob, circle = Trial.line(46, 6), Trial.glob(3.4), Trial.circle(9)
		line.show(facing(-26, 6), 0.55)
		glob.show(facing(15, 4) * CF(0, 2.4, 0), 0.3)
		circle.show(CF(-10, 0, 16), 0.8)
		table.insert(out, { "line", line.model })
		table.insert(out, { "glob", glob.model })
		table.insert(out, { "circle", circle.model })
		return out
	elseif what == "powers" then
		-- [seconds of each, 0..1]: every ability shape round a queen at the size it is used
		local GOLD, TEAL, FIRE = Kit.rgb(255, 215, 70), Kit.rgb(130, 200, 180), Kit.rgb(240, 100, 50)
		for i = 1, 4 do
			local k = i / 4 - 0.12
			for name, piece in
				{
					gust = Trial.gust(28, 22, Kit.rgb(170, 215, 240)),
					nova = Trial.nova(13, FIRE),
					bolt = Trial.bolt(Kit.rgb(100, 120, 240)),
					dome = Trial.dome(5, Kit.rgb(140, 140, 155)),
					mend = Trial.mend(13, GOLD),
					field = Trial.field(11, TEAL),
					missile = Trial.missile(1.2, Kit.rgb(130, 180, 90)),
				}
			do
				piece.show(CF(0, if name == "missile" then 2 else 0, if name == "gust" then 14 else 0), k)
				local at = CF(0, 0, if name == "gust" then 14 else 0)
				put(make("ember"), at, "cast", 0.35).Parent = piece.model
				Kit.block(piece.model, CF(0, -0.1, 0), V(34, 0.2, 34), { color = Kit.rgb(214, 184, 138) })
				table.insert(out, { name .. " " .. k, piece.model })
			end
		end
		table.sort(out, function(a, b)
			return a[1] < b[1]
		end)
		return out
	elseif what == "pieces" then
		for i = 1, 4 do
			local k = i / 4
			for name, piece in
				{
					line = Trial.line(30, 6),
					circle = Trial.circle(9),
					ring = Trial.ring(16),
					glob = Trial.glob(3.4),
					spark = Trial.spark(Kit.rgb(255, 180, 50)),
				}
			do
				piece.show(CF(0, if name == "glob" then 3 else 0, 0), k)
				table.insert(out, { name, piece.model })
			end
		end
		table.sort(out, function(a, b)
			return a[1] < b[1]
		end)
		return out
	end
	if what == "kinds" then
		what = "champion,nipper,spitter,brute,burster,matriarch,host"
	end
	local n = tonumber(frames) or 1
	for kind in string.gmatch(what, "[%w_]+") do
		for i = 1, n do
			local rig = make(kind)
			local length = tonumber(seconds) or rig.time[state or "idle"] or 1
			local t = if n == 1 then length else (i - 1) / (n - 1) * length
			-- as in the game: thirty poses a second up to that moment
			for step = 0, math.floor(t * 30) do
				put(rig, CF(), state or "idle", step / 30, tonumber(speed))
			end
			put(rig, CF(), state or "idle", t, tonumber(speed))
			for slab = -6, 5 do
				Kit.block(rig.model, CF(0, -0.1, slab * 1.6), V(9, 0.2, 1.6), {
					color = if slab % 2 == 0 then Kit.rgb(214, 184, 138) else Kit.rgb(200, 170, 124),
				})
			end
			table.insert(out, { string.format("%s %s %.2f", kind, state or "idle", t), rig.model })
		end
	end
	return out
end
