-- Film strips of any move, one row per creature (keys separated by commas). lune run tools/preview/export .out/x.json anim_strip <key> [frames] [move] [from] [to] [lod] [plain]
-- Moves: strike, special (the use of its power), idle<n> (n-th habit of the species), wary, flinch, cheer, dig, carry, start, stop, turn, hatch,
-- flip, crumple, topple, drop, tower. The frame of contact stands on red unless plain. Render with --cols <frames> --view -1,0.35,-0.3.
return function(h, env, key, frames, move, from, to, lod, plain)
	local g = env.genv
	local V, CF = g.Vector3.new, g.CFrame.new
	local Ants = h:find("ReplicatedStorage/Shared/Models/Ants", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	move = move or "strike"
	local n = tonumber(frames) or 8
	local first, last = tonumber(from) or 0, tonumber(to) or 1
	local out = {}
	for key in string.gmatch(key or "soldier", "[%w_]+") do
		for i = 0, n - 1 do
			local k = first + (last - first) * (if n > 1 then i / (n - 1) else 0)
			local rig = Ants.build(key, Palette.colony[2], 1, tonumber(lod) or 1)
			local fly = #rig.legs == 0 or key == "alate"
			local hover = if fly then 4 else 0
			local state = { moving = 0, attack = 0, fly = fly, gait = 0, seed = 0 }
			local root, t = CF(0, hover, 0), 0.4 + k
			local habit = string.match(move, "^idle(%d+)$")
			if move == "strike" or move == "special" then
				state.special = move == "special"
				state.attack, state.far, state.below = k, 5, hover - 1
				t = k * 0.8
			elseif habit then
				-- the time at which that habit comes up for unit 0
				local list = rig.nature.idles
				for turn = 1, 400 do
					local draw = math.sin(turn * 12.9898) * 43758.5453
					if math.floor((draw - math.floor(draw)) * #list * 1.34) + 1 == tonumber(habit) then
						t = (turn + 0.06 + 0.68 * k) * 5.2 / rig.nature.pace
						break
					end
				end
			elseif move == "wary" then
				state.alert, t = math.min(1, k * 4), k * 3
			elseif move == "flinch" then
				state.hurt, state.hurtX, state.hurtZ = k, 0.3, 0.95
			elseif move == "cheer" or move == "dig" or move == "carry" then
				t = k * 1.2
				state[move] = if move == "dig" then 1 elseif move == "carry" then 1 - 2 * k else k
			elseif move == "start" or move == "stop" or move == "turn" then
				-- the same smoothing as the game, at 60 frames a second over 0.8 s
				local want = if move == "start" then 1 elseif move == "stop" then 0 else 0
				local moving = if move == "stop" then 1 else 0
				local gait, x, yaw = 0.2, 0, 0
				local steps, spinning = math.floor(k * 48), 0
				for _ = 1, steps do
					moving += (want - moving) / 6
					if move == "turn" then
						spinning += (3 - spinning) / 6
						yaw += spinning / 60
						gait += spinning / 60 / 0.9
					else
						x += moving * 14 / 60
						gait += moving * 14 / 60 / rig.stride
					end
				end
				state.moving, state.gait, state.surge = moving, gait, (want - moving) * 0.8
				if move == "turn" then
					state.moving, state.turn = spinning / 3 * 0.6, spinning / 3
					state.advance, state.spin = 0, 0.9
				end
				root = CF(0, hover, -x) * g.CFrame.Angles(0, yaw, 0)
			elseif move == "hatch" then
				root = Ants.falls.hatch(k, rig, hover, state)
			else
				root = Ants.falls.die(move, k, rig, 1, hover, state)
				t = 0.4 + k * 1.2
			end
			local cf = {}
			Ants.pose(rig, root, t, state, cf)
			for p, part in rig.parts do
				part.CFrame = cf[p]
			end
			local hit = not plain
				and move == "strike"
				and math.abs(k - Ants.STRIKE_AT) < 0.5 * math.abs(last - first) / math.max(1, n - 1)
			for slab = -6, 5 do
				Kit.block(rig.model, CF(0, -0.1, slab), V(6, 0.2, 1), {
					color = if hit
						then Kit.rgb(226, 150, 120)
						elseif slab % 2 == 0 then Kit.rgb(150, 178, 110)
						else Kit.rgb(176, 200, 132),
				})
			end
			table.insert(out, { `{key} {move} {string.format("%.2f", k)}`, rig.model })
		end
	end
	return out
end
