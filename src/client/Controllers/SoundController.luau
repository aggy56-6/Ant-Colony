--!strict
-- All sound: interface and world effects, music that follows what is going on, and ambience that follows the weather.
-- Every effect is a slice of one of three uploaded files. Whatever file is not there (not uploaded, not permitted, taken
-- down, still on its way) is stood in for: a file counts only once Roblox has really loaded it.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Events = require(Shared.Config.Events)
local Ids = require(Shared.Config.SoundIds)
local Map = require(Shared.Config.SoundMap)
local Settings = require(Shared.Config.Settings)

-- volume; stand-in file and speed; gap = least seconds between two of them; spread = random pitch;
-- stand = for effects of the newer files, the one that stands in while that file is not there, played at `speed`;
-- it may have a stand-in of its own;
-- slice = the effect it borrows, if not its own; notes = a little tune of pitches instead of one sound
type Clip = {
	volume: number,
	file: string?,
	speed: number?,
	gap: number?,
	spread: number?,
	stand: string?,
	slice: string?,
	notes: { number }?,
}
local PING, SNAP, SWOOSH = "electronicpingshort.wav", "snap.mp3", "swoosh.wav"
local CLIPS: { [string]: Clip } = {
	click = { volume = 0.5, file = "clickfast.wav", speed = 1.15 },
	hover = { volume = 0.16, gap = 0.06, spread = 0.12 },
	open = { volume = 0.4 },
	close = { volume = 0.35 },
	error = { volume = 0.5, file = "button.wav", speed = 0.7 },
	notify = { volume = 0.45 },
	travel = { volume = 0.5, file = SWOOSH, speed = 1.1 },
	tick = { volume = 0.35, gap = 0.03 },
	-- money
	sell = { volume = 0.55, file = PING, speed = 1.1 },
	coin = { volume = 0.35, gap = 0.03, spread = 0 },
	collect = { volume = 0.5, file = PING, speed = 1.5 },
	reward = { volume = 0.55, file = PING, speed = 0.9 },
	purchase = { volume = 0.7, file = PING, speed = 0.8 },
	-- C, E, G on the coin, kept soft: everybody hears it every few minutes
	restock = { volume = 0.16, slice = "coin", file = PING, spread = 0, gap = 5, notes = { 1.33, 1.68, 2 } },
	-- colony
	place = { volume = 0.6, file = SNAP, speed = 0.85 },
	dig = { volume = 0.35, gap = 0.12, spread = 0.18 },
	built = { volume = 0.6, file = SNAP, speed = 0.7 },
	hatch = { volume = 0.35, gap = 0.12, spread = 0.18 },
	learn = { volume = 0.6, file = PING, speed = 0.75 },
	queen = { volume = 0.7, file = PING, speed = 0.6 },
	mutate = { volume = 0.6, file = PING, speed = 0.7 },
	-- war
	horn = { volume = 0.6, file = SWOOSH, speed = 0.8 },
	alarm = { volume = 0.6, file = SWOOSH, speed = 0.8, gap = 4 },
	capture = { volume = 0.65, file = PING, speed = 0.65 },
	lost = { volume = 0.5, gap = 1 },
	bite = { volume = 0.35, gap = 0.07, spread = 0.18 },
	spit = { volume = 0.35, gap = 0.08, spread = 0.15 },
	-- the ants beside the player in the challenge: up to a dozen of them, so quieter and never in a rush
	helpbite = { volume = 0.26, slice = "bite", gap = 0.11, spread = 0.26 },
	helpspit = { volume = 0.24, slice = "spit", gap = 0.13, spread = 0.22 },
	splat = { volume = 0.5, gap = 0.1, spread = 0.12 },
	zap = { volume = 0.32, gap = 0.08, spread = 0.15 },
	heal = { volume = 0.3, gap = 0.2, spread = 0.08 },
	poof = { volume = 0.4, gap = 0.08, spread = 0.18 },
	slam = { volume = 0.7, gap = 0.15, spread = 0.1 },
	roar = { volume = 0.8, gap = 3 },
	weather = { volume = 0.5, gap = 3 },
	raid = { volume = 0.65, stand = "alarm", gap = 4 },
	evolve = { volume = 0.5, stand = "mutate", gap = 4 },
	festive = { volume = 0.5, stand = "weather", gap = 3 },
	-- lessons and Amber
	step = { volume = 0.5, stand = "reward" },
	invite = { volume = 0.45, stand = "notify", gap = 2 },
	amberland = { volume = 0.55, stand = "place", gap = 0.2 },
	amberget = { volume = 0.6, stand = "reward" },
	-- the Ant Games
	count = { volume = 0.5, stand = "tick", spread = 0 },
	go = { volume = 0.6, stand = "horn", speed = 1.3, spread = 0 },
	jump = { volume = 0.4, stand = "travel", speed = 1.7 },
	stumble = { volume = 0.55, stand = "slam", speed = 1.4 },
	splash = { volume = 0.5, stand = "splat" },
	zoom = { volume = 0.5, stand = "collect" },
	catch = { volume = 0.4, stand = "coin", gap = 0.03, spread = 0 },
	golden = { volume = 0.5, stand = "collect", spread = 0 },
	combo = { volume = 0.5, stand = "reward" },
	shower = { volume = 0.6, stand = "capture" },
	mole = { volume = 0.6, stand = "roar", speed = 1.4 },
	treasure = { volume = 0.65, stand = "capture" },
	cheer = { volume = 0.65, stand = "capture" },
	wheel = { volume = 0.55, stand = "click", gap = 0.03, spread = 0 },
	prize = { volume = 0.6, stand = "reward" },
	jackpot = { volume = 0.7, stand = "queen" },
	gameopen = { volume = 0.45, stand = "open" },
	footstep = { volume = 0.22, stand = "tick", speed = 0.6, gap = 0.09, spread = 0.14 },
	finish = { volume = 0.55, stand = "capture" },
	star = { volume = 0.45, stand = "collect", gap = 0.03, spread = 0 },
	wheelspin = { volume = 0.5, stand = "travel" },
	wheelstop = { volume = 0.6, stand = "built" },
	-- the group's gift: ready, the ant beside it says hello, the box hops, and opens
	giftready = { volume = 0.5, slice = "coin", file = PING, spread = 0, notes = { 1, 1.26, 1.5, 2 } },
	gifthop = { volume = 0.22, slice = "place", file = SNAP, speed = 1.5, gap = 0.4, spread = 0.12 },
	-- the wishing well: a coin leaves the hand, the water takes it, and more luck
	wellthrow = { volume = 0.35, slice = "travel", file = SWOOSH, speed = 1.5, spread = 0.12 },
	wellcoin = { volume = 0.4, slice = "coin", file = PING, speed = 1.3, spread = 0.08 },
	giftopen = { volume = 0.6, slice = "built", file = SNAP, speed = 0.9 },
	-- the Amber Rain
	rainstart = { volume = 0.6, stand = "festive", gap = 3 },
	tokenland = { volume = 0.22, stand = "tick", speed = 1.5, gap = 0.07, spread = 0.2 },
	tokenget = { volume = 0.4, stand = "coin", gap = 0.03, spread = 0 },
	tokenbig = { volume = 0.55, stand = "golden", gap = 0.03, spread = 0 },
	jackfall = { volume = 0.6, stand = "raid", gap = 1 },
	jackget = { volume = 0.7, stand = "jackpot", spread = 0 },
	finale = { volume = 0.6, stand = "go", gap = 3 },
	rainend = { volume = 0.6, stand = "cheer", gap = 3 },
	-- big news, spells and prestige
	announce = { volume = 0.6, stand = "cheer", gap = 1, spread = 0 },
	warn = { volume = 0.65, stand = "raid", gap = 1, spread = 0 },
	spellcast = { volume = 0.6, stand = "zoom" },
	spellhit = { volume = 0.75, stand = "slam", speed = 0.8, gap = 0.1 },
	spellready = { volume = 0.45, stand = "notify", spread = 0 },
	prestige = { volume = 0.75, stand = "queen", spread = 0 },
	rebirth = { volume = 0.75, stand = "prestige", spread = 0 }, -- the whole of the prestige film
	eggcrack = { volume = 0.55, stand = "dig", gap = 0.1 },
	-- Tunnel Dash: her jaws in the earth, and the mole right behind
	burrow = { volume = 0.45, stand = "dig", gap = 0.2, spread = 0.12 },
	rumble = { volume = 0.6, stand = "alarm", speed = 1.2, gap = 2 },
	-- land that comes back, the free Granary, and the Amber of a boss
	landback = { volume = 0.65, stand = "capture", spread = 0 },
	granary = { volume = 0.6, stand = "reward", spread = 0 },
	bossshare = { volume = 0.65, stand = "reward", spread = 0 },
	egghatch = { volume = 0.7, stand = "queen", spread = 0 },
}
local FALLBACK = PING -- if a client ever stops shipping one of the others
local MIN_GAP = 0.05 -- the same sound twice in one frame is only louder
local NOTE = 0.11 -- seconds from one note of a tune to the next
local SPREAD = 0.06 -- random pitch, so repeats don't grate

local VOICES = 14 -- world sounds at once; the oldest makes way
local NEAR, FAR = 45, 260 -- the camera flies high, so "close" is generous

local FIGHT = { bite = 1, spit = 1, splat = 2, zap = 1, slam = 3, poof = 1 } :: { [string]: number }
local HEAT_BATTLE, HEAT_FADE, HEAT_MAX = 14, 2, 30 -- how much fighting starts battle music, and how fast it is forgotten
local BATTLE_LEAST = 14 -- seconds
local CROSSFADE = 2.5
local CUT = 0.4 -- seconds: the Amber Rain's tune takes over at once
local TAKEOVER = "shower"
local MUSIC_VOLUME, AMBIENCE_VOLUME = 0.55, 0.5

local SoundController = {}
local sounds: { [string]: Sound } = {}
local voices: { { part: Part, sound: Sound } } = {}
local nextVoice = 1
local last: { [string]: number } = {}
local rng = Random.new()
local heat = 0
local battleUntil = 0

---------------------------------------------------------------- effects

local SHEETS = { "effects_new", "effects_more", "effects_tunnel", "effects_land" } -- the newer files, each with effects of its own
local maps: { [string]: { [string]: { number } } } = {
	effects = Map.effects,
	effects_more = Map.effects_more,
	effects_new = Map.effects_new,
	effects_tunnel = Map.effects_tunnel,
	effects_land = Map.effects_land,
}
local here: { [string]: boolean } = {} -- names from SoundIds whose file has loaded

-- What to play for a clip right now: a slice of a file or one of Roblox's own, and how fast.
type Source = { file: string?, slice: { number }?, own: string?, speed: number }
local function source(name: string, clip: Clip): Source?
	if clip.stand then
		for _, file in SHEETS do
			if here[file] and maps[file][name] then
				return { file = file, slice = maps[file][name], speed = 1 }
			end
		end
		local other = source(clip.stand, CLIPS[clip.stand])
		if other then
			other.speed *= clip.speed or 1
		end
		return other
	end
	local slice = maps.effects[clip.slice or name]
	if here.effects and slice then
		return { file = "effects", slice = slice, speed = 1 }
	elseif clip.file then
		return { own = clip.file, speed = clip.speed or 1 }
	end
	return nil
end

-- Points a Sound at a clip. Returns false when there is nothing to play yet.
local function dress(sound: Sound, name: string, clip: Clip): boolean
	local from = source(name, clip)
	if not from then
		return false
	end
	local slice = from.slice
	if from.file and slice then
		sound.SoundId = "rbxassetid://" .. Ids[from.file]
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = NumberRange.new(slice[1], slice[2])
	else
		sound.SoundId = "rbxasset://sounds/" .. (from.own :: string)
		sound.PlaybackRegionsEnabled = false
	end
	sound:SetAttribute("Speed", from.speed)
	sound.Volume = clip.volume
	return true
end

local function due(name: string, clip: Clip): boolean
	local now = os.clock()
	if now - (last[name] or -100) < (clip.gap or MIN_GAP) then
		return false
	end
	last[name] = now
	return true
end

local function pitched(sound: Sound, clip: Clip, pitch: number?)
	local spread = clip.spread or SPREAD
	local speed = tonumber(sound:GetAttribute("Speed")) or 1
	sound.PlaybackSpeed = speed * (pitch or 1) * (1 + rng:NextNumber(-spread, spread))
	sound:Play()
end

function SoundController.play(name: string, pitch: number?)
	local clip, sound = CLIPS[name], sounds[name]
	if clip and sound and due(name, clip) then
		local notes: { number } = clip.notes or { 1 }
		for i, note in notes do
			if i == 1 then
				pitched(sound, clip, (pitch or 1) * note)
			else
				task.delay((i - 1) * NOTE, pitched, sound, clip, (pitch or 1) * note)
			end
		end
	end
end

function SoundController.playAt(name: string, at: Vector3)
	local clip = CLIPS[name]
	heat = math.min(HEAT_MAX, heat + (FIGHT[name] or 0))
	local camera = Workspace.CurrentCamera
	if not clip or not camera or (at - camera.CFrame.Position).Magnitude > FAR or not due(name, clip) then
		return
	end
	local voice = voices[nextVoice]
	if voice and dress(voice.sound, name, clip) then
		nextVoice = nextVoice % #voices + 1
		voice.part.Position = at
		pitched(voice.sound, clip)
	end
end

---------------------------------------------------------------- music and ambience

type Track = { sound: Sound, length: number, tween: Tween? }

local function track(name: string, group: SoundGroup): Track?
	local id = Ids[name]
	if not id or id == 0 then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = "rbxassetid://" .. id
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = group
	sound.Parent = group
	return { sound = sound, length = Map.lengths[name] or 60, tween = nil }
end

local function fade(t: Track, volume: number, seconds: number)
	if t.tween then
		t.tween:Cancel()
	end
	if volume > 0 and not t.sound.IsPlaying then
		t.sound.TimePosition = 0
		t.sound:Play()
	end
	local tween = TweenService:Create(t.sound, TweenInfo.new(seconds), { Volume = volume })
	t.tween = tween
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and volume == 0 then
			t.sound:Stop()
		end
	end)
	tween:Play()
end

-- Plays one of its tracks at a time, sliding from one to the next.
local function deck(names: { string }, group: SoundGroup, volume: number): (string, number?) -> ()
	local tracks: { [string]: Track } = {}
	for _, name in names do
		tracks[name] = track(name, group) :: any
	end
	local current = ""
	return function(name: string, seconds: number?)
		if name == current then
			return
		end
		local from, to = tracks[current], tracks[name]
		current = name
		if from then
			fade(from, 0, seconds or CROSSFADE)
		end
		if to then
			fade(to, volume, seconds or CROSSFADE)
		end
	end
end

-- Good times with a tune of their own, by event.
local PARTIES = {
	shower = "amber",
	digging = "digging",
	lucky = "lucky",
	helpers = "helpers",
	sugar = "sugar",
	bloom = "helpers",
} :: { [string]: string }
-- What plays instead while a tune is not there; everything else falls back to the day's tunes.
local INSTEAD = { boss = "battle", trial = "battle" } :: { [string]: string }
local gameTune: string? = nil -- the tune of the game being played

-- What the music should be about right now.
function SoundController.mood(world: any, fighting: boolean): string
	local event = world.event and world.event.id
	if event == TAKEOVER and here.music_amber then
		return "amber" -- over a game, a battle, a boss and the night
	elseif gameTune then
		return gameTune
	elseif world.boss then
		return "boss"
	elseif fighting then
		return "battle"
	elseif world.nightMarket and world.nightMarket.open then
		return "night"
	end
	return PARTIES[event or ""] or "day"
end

function SoundController.weather(world: any): string
	local id = world.event and world.event.id
	local event = if id then Events.byId[id] else nil
	local sky = event and event.sky
	if sky == "rain" or sky == "storm" or sky == "amber" then
		return "ambience_rain"
	elseif sky == "dusk" or (world.nightMarket and world.nightMarket.open) then
		return "ambience_night"
	end
	return "ambience_meadow"
end

-- Soldiers are fighting where the player can see it, or did until a moment ago.
function SoundController.fighting(): boolean
	return os.clock() < battleUntil
end

local function conduct(music: SoundGroup, ambience: SoundGroup)
	local names = {}
	for name in Ids do
		if name:sub(1, 6) == "music_" then
			table.insert(names, name)
		end
	end
	local tune = deck(names, music, MUSIC_VOLUME)
	local air = deck({ "ambience_meadow", "ambience_rain", "ambience_night" }, ambience, AMBIENCE_VOLUME)
	local day, dayEnds = "music_day1", 0
	while true do
		local now = os.clock()
		if heat >= HEAT_BATTLE then
			battleUntil = now + BATTLE_LEAST
		end
		heat = math.max(0, heat - HEAT_FADE)
		local mood = SoundController.mood(State.world, SoundController.fighting())
		if mood ~= "day" and not here["music_" .. mood] then
			mood = INSTEAD[mood] or "day"
			if not here["music_" .. mood] then
				mood = "day"
			end
		end
		if mood == "day" then
			-- two tunes take turns, each played twice
			if now > dayEnds or not here[day] then
				day = if day == "music_day1" and dayEnds > 0 then "music_day2" else "music_day1"
				dayEnds = now + (Map.lengths[day] or 60) * 2 - CROSSFADE
			end
			tune(if here[day] then day elseif here.music_day1 then "music_day1" else "music_day2")
		else
			tune("music_" .. mood, if mood == "amber" then CUT else nil)
		end
		local weather = SoundController.weather(State.world)
		air(if here[weather] then weather else "ambience_meadow")
		local was, event = gameTune, State.world.event.id
		for _ = 1, 4 do -- the tune of a game or an event starts and ends with it
			task.wait(0.25)
			if gameTune ~= was or State.world.event.id ~= event then
				break
			end
		end
	end
end

----------------------------------------------------------------

local function group(name: string): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name = name
	g.Parent = SoundService
	return g
end

local music: SoundGroup, ambience: SoundGroup, effects: SoundGroup

-- Gives every effect the best there is by now. Called again when a file arrives.
local function dressAll()
	for name, clip in CLIPS do
		local sound = sounds[name] or Instance.new("Sound")
		if dress(sound, name, clip) then
			if not sounds[name] then
				sound.Name = name
				sound.SoundGroup = effects
				sound.Parent = effects
				sounds[name] = sound
			end
		elseif not sounds[name] then
			sound:Destroy()
		end
	end
end

-- Roblox answers for a file it will not play (no permission, taken down) by never loading it: a Sound that points there is
-- silent without a word. So each file is tried out with a Sound of its own, and what never comes is named in the output.
local PATIENCE = 20 -- seconds
local LOOK = 0.5
local function watchFiles()
	local probes: { [string]: Sound } = {}
	local list: { any } = {}
	local folder = Instance.new("Folder")
	folder.Name = "SoundFiles"
	folder.Parent = SoundService
	for name, id in Ids do
		if id ~= 0 then
			local probe = Instance.new("Sound")
			probe.Name = name
			probe.Volume = 0
			probe.SoundId = "rbxassetid://" .. id
			probe.Parent = folder
			probes[name] = probe
			table.insert(list, probe)
		end
	end
	local function look()
		local effectsCame = false
		for name, probe in probes do
			if probe.IsLoaded then
				here[name], probes[name] = true, nil
				effectsCame = effectsCame or maps[name] ~= nil
				probe:Destroy()
			end
		end
		if effectsCame then
			dressAll()
		end
	end
	look()
	task.spawn(function()
		ContentProvider:PreloadAsync(list)
	end)
	task.spawn(function()
		local since, told = os.clock(), false
		while next(probes) do
			task.wait(if told then 5 else LOOK) -- a slow connection may still bring it
			look()
			if not told and next(probes) and os.clock() - since > PATIENCE then
				told = true
				local missing = {}
				for name in probes do
					table.insert(missing, `{name}.ogg (id {Ids[name]})`)
				end
				table.sort(missing)
				warn(
					`[Sound] Roblox did not load {table.concat(missing, ", ")}. Other sounds play instead. To fix: `
						.. "create.roblox.com > Creations > Development Items > Audio > open the file > Permissions > add this "
						.. "game. Is it marked as moderated, or owned by another account? Upload it again with the account "
						.. "that owns the game and put the new id in SoundIds. More in docs/AUDIO.md"
				)
			end
		end
	end)
end

function SoundController.Init()
	music, ambience, effects = group("Music"), group("Ambience"), group("Effects")
	dressAll()
	watchFiles()
	local list: { any } = {}
	for _, sound in sounds do
		table.insert(list, sound)
	end
	local folder = Instance.new("Folder")
	folder.Name = "Voices"
	folder.Parent = Workspace
	for i = 1, VOICES do
		local part = Instance.new("Part")
		part.Name = "Voice"
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		part.Transparency = 1
		part.Size = Vector3.one * 0.1
		part.Parent = folder
		local sound = Instance.new("Sound")
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance, sound.RollOffMaxDistance = NEAR, FAR
		sound.SoundGroup = effects
		sound.Parent = part
		voices[i] = { part = part, sound = sound }
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(list, function(id: string, status: Enum.AssetFetchStatus)
			if status == Enum.AssetFetchStatus.Failure and id:find("rbxasset://", 1, true) then
				for _, sound in sounds do
					if sound.SoundId == id then
						sound.SoundId = "rbxasset://sounds/" .. FALLBACK
					end
				end
			end
		end)
	end)
	Bridge.sound:Connect(SoundController.play)
	Bridge.soundAt:Connect(SoundController.playAt)
	Bridge.tune:Connect(function(name)
		gameTune = name
	end)
	State.observe("me.settings", function(settings: any)
		local sfx = (settings and settings.sfx) or Settings.sfx.default
		effects.Volume, ambience.Volume = sfx, sfx
		music.Volume = (settings and settings.music) or Settings.music.default
	end)
end

function SoundController.Start()
	-- Things that happen without a button being pressed
	local learned: { [string]: boolean }? = nil
	State.observe("me.research.done", function(done: any)
		if learned and done then
			for id in done do
				if not learned[id] then
					SoundController.play("learn")
					break
				end
			end
		end
		learned = table.clone(done or {})
	end)
	local function onChange(path: string, name: string, wanted: (any) -> boolean)
		local before: any, first = nil, true
		State.observe(path, function(value: any)
			if not first and value ~= before and wanted(value) then
				SoundController.play(name)
			end
			before, first = value, false
		end)
	end
	local function present(value: any): boolean
		return value ~= nil
	end
	onChange("world.boss.unit", "roar", present)
	onChange("world.event.id", "weather", function(id)
		return id ~= nil and PARTIES[id] == nil
	end)
	onChange("world.event.id", "festive", function(id)
		return id ~= nil and PARTIES[id] ~= nil and id ~= "shower" -- the Amber Rain has its own
	end)
	local levels: { [string]: number } = {}
	State.observe("world.plots", function(plots: any)
		for slot, plot in plots or {} do
			local level, before = plot.level or 1, levels[slot]
			levels[slot] = level
			if before and level > before then
				SoundController.play("evolve")
			end
		end
	end)
	onChange("world.nightMarket.open", "notify", function(value)
		return value == true
	end)
	task.spawn(conduct, music, ambience)
end
return SoundController
