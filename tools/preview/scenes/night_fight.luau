-- One night hunter's power as the real client draws it, frame by frame.
-- `lune run tools/preview/export out.json night_fight <unit> [time between frames] [frames]`
local process = require("@lune/process")
local Harness = require("../../../tests/harness")
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"
local STATUS = { bolas_spider = 1, moon_roller = 4 } -- what its targets or friends are under afterwards

-- It runs a game of its own, so it works while it is loaded and not inside the exporter's.
local function film(id, gap, frames)
	local h = Harness.new({ motion = true })
	local p = h:join("Alice", 1001)
	h:_spawn(function()
		local Net = h:shared("Net")
		Net.handle("Ready", function(player)
			Net.fire(player, "State", "snapshot", { buildings = {}, settings = {} }, {
				plots = {
					["1"] = { owner = "1001", color = 2, land = {}, buildings = {} },
					["2"] = { owner = "7", color = 1, land = {}, buildings = {} },
				},
				territories = {},
			})
			return true
		end)
	end)
	local env = h:env("client", p)
	local R = h:find(CLIENT .. "Controllers/UnitRenderer", env)
	local State = h:find(CLIENT .. "State", env)
	local Effects = h:find(CLIENT .. "Controllers/EffectsController", env)
	h:_spawn(function()
		R.Init()
		Effects.Init()
		State.Init()
		State.wait()
		R.Start()
		Effects.Start()
	end)
	h:advance(3)
	local g = env.genv
	h:service("Workspace").CurrentCamera.CFrame = g.CFrame.lookAt(g.Vector3.new(0, 30, 40), g.Vector3.zero)
	local Codec, Units = h:shared("Net/UnitCodec"), h:shared("Config/Units")
	local remotes = h:service("ReplicatedStorage").Remotes
	local function spawn(nid, def, slot, x, z, flags)
		remotes.Units:FireClient(
			p,
			Codec.encodeSpawns({
				{
					nid = nid,
					def = Units.index[def],
					slot = slot,
					army = 1,
					x = x,
					z = z,
					hp = 1,
					flags = flags or 0,
				},
			})
		)
	end
	local def = Units.byId[id]
	local apart = math.min(def.range, 13)
	spawn(1, id, 1, -apart / 2, 0, if id == "assassin_bug" then 4 else 0)
	spawn(2, if id == "bolas_spider" then "wasp" else "stag_beetle", 2, apart / 2, 0)
	if id == "moon_roller" then
		spawn(3, "soldier", 1, -10, 9)
		spawn(4, "wasp", 1, 3, 9)
		spawn(5, "stag_beetle", 1, -12, -9)
	end
	h:advance(4)
	local function shoot(list)
		remotes.UnitShots:FireClient(p, Codec.encodeShots(list))
	end
	local own, blow = { from = 1, to = 1 }, { from = 1, to = 2 }
	if id == "assassin_bug" then
		shoot({ own, blow })
	elseif id == "jewel_wasp" then
		shoot({ blow, own })
		remotes.Units:FireClient(p, nil, Codec.encodeDeaths({ 2 }))
	else
		shoot({ blow })
		h:advance(if id == "bolas_spider" then 0.4 else 0)
		if STATUS[id] then
			shoot({ own })
			local marks = {}
			for nid = if id == "moon_roller" then 1 else 2, if id == "moon_roller" then 5 else 2 do
				if nid ~= 2 or id == "bolas_spider" then -- the foe gets no shield
					table.insert(marks, { nid = nid, status = STATUS[id] })
				end
			end
			remotes.Units:FireClient(p, nil, nil, Codec.encodeMarks(marks))
		end
	end
	local out = {}
	for i = 1, tonumber(frames or "6") do
		h:advance(tonumber(gap or "0.3"))
		if id == "jewel_wasp" and i == 4 then
			spawn(6, "stag_beetle", 1, apart / 2, 0, 16)
		end
		local shot = g.Instance.new("Model")
		local floor = g.Instance.new("Part")
		floor.Size, floor.CFrame = g.Vector3.new(30, 1, 22), g.CFrame.new(0, -0.5, 0)
		floor.Color = g.Color3.fromRGB(134, 168, 92)
		floor.Parent = shot
		for _, name in { "Units", "Effects" } do
			for _, part in h:service("Workspace"):FindFirstChild(name):GetDescendants() do
				if part:IsA("BasePart") and part.Position.Magnitude < 60 then
					local copy = part:Clone()
					copy.Transparency = 1
						- (1 - part.Transparency) * (1 - (part.LocalTransparencyModifier or 0))
					copy.Parent = shot
				end
			end
		end
		table.insert(out, { `{id} {i}`, shot })
	end
	return out
end

local shots = film(process.args[3], process.args[4], process.args[5])
return function()
	return shots
end
