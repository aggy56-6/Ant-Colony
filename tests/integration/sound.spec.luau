-- Sound: which music and ambience belong to what is going on, and that every named sound exists.
local Harness = require("../harness")
local fs = require("@lune/fs")

-- `missing` = names from SoundIds that Roblox refuses to play
local function boot(uploaded, missing)
	local h = Harness.new()
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Maple", 7)
	h:advance(0.5)
	local env = h:env("client", p)
	local Ids = h:shared("Config/SoundIds", env)
	local n = 0
	for name in Ids do
		n += 1
		Ids[name] = if uploaded then 1000 + n else 0
		if missing and table.find(missing, name) then
			h.silent["rbxassetid://" .. Ids[name]] = true
		end
	end
	if uploaded then
		h:shared("Config/SoundMap", env).effects.slam = { 0.5, 1 }
	end
	h:runScripts("client", p)
	h:advance(2)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	return h, client, h:service("SoundService"), Ids
end

local function sources(dir, out)
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			sources(path, out)
		else
			out[path] = fs.readFile(path)
		end
	end
	return out
end

return {
	["every file in assets/audio has its own uploaded id"] = function(t)
		-- 0 = made, but not uploaded by the owner yet: something else plays instead
		local Ids, seen, files = require("../../src/shared/Config/SoundIds"), {}, 0
		for _, file in fs.readDir("assets/audio") do
			local name = file:match("^(.+)%.ogg$")
			if name then
				files += 1
				local id = t.ok(Ids[name], name .. " has no line in SoundIds")
				t.ok(id >= 0 and id % 1 == 0 and not seen[id], name)
				t.ok(tostring(id):match("^%d+$"), name .. " is written out in full")
				seen[id] = id > 0 or nil
			end
		end
		t.eq(files, 22)
		for name in { effects = 1, music_day1 = 1, music_battle = 1, ambience_meadow = 1 } do
			t.ok(Ids[name] > 0, name)
		end
	end,
	["every sound the game asks for is known, and every effect is in the packed file"] = function(t)
		local controller = fs.readFile("src/client/Controllers/SoundController.luau")
		local clips = controller:match("local CLIPS.-\n}\n")
		local known = {}
		for name in clips:gmatch("\n\t(%w+) = {") do
			known[name] = true
		end
		local asked = 0
		for path, text in sources("src/client", {}) do
			for _, pattern in { 'sound:Fire%("(%w+)"', 'soundAt:Fire%("(%w+)"', 'soundAt%("(%w+)"' } do
				for name in text:gmatch(pattern) do
					asked += 1
					t.ok(known[name], `{path} asks for "{name}"`)
				end
			end
		end
		t.ok(asked > 60)
		local Map = require("../../src/shared/Config/SoundMap")
		if next(Map.effects) == nil then
			return -- effects.ogg has not been built yet
		end
		for name in known do
			local borrowed = clips:match("\n\t" .. name .. ' = {[^\n]-slice = "(%w+)"')
			local more = clips:match("\n\t" .. name .. ' = {[^\n]-stand = "(%w+)"')
			local slice = if more
				then Map.effects_new[name]
					or Map.effects_more[name]
					or Map.effects_tunnel[name]
					or Map.effects_land[name]
				else Map.effects[borrowed or name]
			t.ok(slice, name .. " is not in its file")
			local seen = 0
			while more and seen < 9 do -- a stand-in may have one itself, but in the end stands something in effects.ogg
				t.ok(known[more], name .. " has a stand-in")
				more, seen = clips:match("\n\t" .. more .. ' = {[^\n]-stand = "(%w+)"'), seen + 1
			end
			t.ok(seen < 9, name .. " goes round in circles")
			local longest = if name == "rebirth" then 7 else 4 -- that one goes with a film
			t.ok(slice[2] > slice[1] and slice[2] - slice[1] < longest, name)
		end
	end,
	["music and ambience follow the world"] = function(t)
		local h, client = boot()
		local Sound = client("Controllers/SoundController")
		local quiet = { nightMarket = { open = false }, event = {} }
		t.eq(Sound.mood(quiet, false), "day")
		t.eq(Sound.mood(quiet, true), "battle")
		t.eq(Sound.mood({ nightMarket = { open = true }, event = {} }, false), "night")
		t.eq(Sound.mood({ nightMarket = { open = true }, event = {}, boss = {} }, false), "boss")
		t.eq(Sound.mood({ nightMarket = { open = false }, event = { id = "shower" } }, false), "amber")
		client("Bridge").tune:Fire("race")
		t.eq(Sound.mood({ nightMarket = { open = true }, event = {}, boss = {} }, true), "race")
		client("Bridge").tune:Fire(nil)
		t.eq(Sound.mood(quiet, false), "day")
		t.eq(Sound.weather(quiet), "ambience_meadow")
		t.eq(Sound.weather({ nightMarket = { open = false }, event = { id = "rain" } }), "ambience_rain")
		h:assertClean()
	end,
	["the Amber Rain's tune replaces every other at once, and the right one comes back"] = function(t)
		local h, client, service = boot(true)
		local World = h:serverModule("World")
		local function heard()
			local names = {}
			for _, sound in service.Music:GetChildren() do
				if sound.Volume > 0.01 then
					table.insert(names, sound.Name)
				end
			end
			return table.concat(names, " ")
		end
		client("Bridge").tune:Fire("race")
		h:advance(5, 0.1)
		t.eq(heard(), "music_race")
		World.set({ "event", "endsAt" }, 1e12)
		World.set({ "event", "id" }, "shower")
		World.set({ "nightMarket", "open" }, true)
		h:advance(1, 0.1)
		t.eq(heard(), "music_amber")
		World.set({ "event", "id" }, nil)
		h:advance(5, 0.1)
		t.eq(heard(), "music_race")
		client("Bridge").tune:Fire(nil)
		h:advance(5, 0.1)
		t.eq(heard(), "music_night")
		h:assertClean()
	end,
	["a file Roblox refuses to play is stood in for, and named in the output"] = function(t)
		local new = { "announce", "warn", "spellcast", "spellhit", "spellready", "prestige" }
		local h, client, service, Ids =
			boot(true, { "effects_new", "effects_more", "music_amber", "music_race" })
		local wheel = service.Effects:FindFirstChild("wheel")
		t.eq(wheel.SoundId, "rbxassetid://" .. Ids.effects, "the click instead")
		t.eq(wheel.PlaybackRegion.Min, service.Effects:FindFirstChild("click").PlaybackRegion.Min)
		for _, name in new do
			t.ok(
				service.Effects:FindFirstChild(name).SoundId:find("rbxassetid://" .. Ids.effects .. "$"),
				name
			)
		end
		client("State").world.event.id = "shower"
		h:advance(4)
		t.ok(service.Music.music_day1.Volume > 0, "a tune that is there")
		t.eq(service.Music.music_amber.Volume, 0)
		h:advance(25)
		local said = 0
		for _, line in h.warnings do
			if line:find("%[Sound%]") then
				said += 1
				for _, name in { "effects_new.ogg", "effects_more.ogg", "music_amber.ogg", "docs/AUDIO.md" } do
					t.ok(line:find(name, 1, true), name)
				end
				t.ok(not line:find("music_day1", 1, true))
			end
		end
		t.eq(said, 1)
		-- and it comes after all
		table.clear(h.silent)
		h:advance(6)
		t.eq(wheel.SoundId, "rbxassetid://" .. Ids.effects_more)
		h:advance(4)
		t.ok(service.Music.music_amber.Volume > 0)
	end,
	["stand-ins before the upload, slices of one file after it"] = function(t)
		local h, _, service = boot()
		local click = service.Effects:FindFirstChild("click")
		t.ok(click.SoundId:find("rbxasset://", 1, true))
		t.eq(service.Effects:FindFirstChild("hover"), nil, "silent until there is something to play")
		t.eq(#service.Music:GetChildren(), 0)
		h:assertClean()

		local h2, client, after = boot(true)
		local slam = after.Effects:FindFirstChild("slam")
		t.ok(slam.SoundId:find("rbxassetid://", 1, true))
		t.eq(slam.PlaybackRegion.Min, 0.5)
		t.eq(#after.Music:GetChildren(), 14)
		t.ok(after.Music.music_day1.IsPlaying or after.Music.music_day1.Volume >= 0)
		local Bridge = client("Bridge")
		local camera = h2:service("Workspace").CurrentCamera
		for _ = 1, 40 do
			Bridge.soundAt:Fire("bite", camera.CFrame.Position)
			h2:advance(0.1)
		end
		Bridge.sound:Fire("coin", 1.4)
		Bridge.sound:Fire("no such sound")
		h2:advance(1.5)
		-- the restock tune: the coin three times, each note higher, and quieter than any button
		local bell, coin = after.Effects:FindFirstChild("restock"), after.Effects:FindFirstChild("coin")
		t.eq(bell.PlaybackRegion.Min, coin.PlaybackRegion.Min)
		t.ok(bell.Volume < after.Effects:FindFirstChild("click").Volume / 2)
		local notes = {}
		bell:GetPropertyChangedSignal("PlaybackSpeed"):Connect(function()
			table.insert(notes, bell.PlaybackSpeed)
		end)
		Bridge.sound:Fire("restock")
		h2:advance(1)
		t.eq(#notes, 3)
		t.ok(notes[1] < notes[2] and notes[2] < notes[3])
		Bridge.sound:Fire("restock")
		h2:advance(1)
		t.eq(#notes, 3, "never twice in a row")
		h2:assertClean()
	end,
}
