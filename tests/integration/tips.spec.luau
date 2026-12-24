-- Tips: each shown once, at the moment it helps, in the words for the device in hand, and never in the way.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local V, C, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local PHONE = roblox.Vector2.new(812, 375)

local function boot(options)
	options = options or {}
	if options.touch then
		options.viewport = PHONE
	end
	local h = Harness.new(options)
	if options.touch then
		local input = h:service("UserInputService")._props
		input.TouchEnabled, input.MouseEnabled, input.KeyboardEnabled = true, false, false
	end
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Tippy", 42)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	if not options.fresh then
		h:settle(p)
	end
	if not options.slow then
		colony.data.settings.tipsShown = "d" -- the harness runs at 20 frames a second, which counts as a slow device
	end
	-- the walkthroughs, which come before tips, have been seen
	local Walks, seen = h:shared("Config/Walkthroughs"), ""
	for _, walk in Walks.list do
		seen ..= walk.code
	end
	colony.data.settings[Walks.DONE] = seen
	if options.before then
		options.before(colony)
	end
	h:runScripts("client", p)
	h:advance(0.5)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	local w = {
		h = h,
		player = p,
		colony = colony,
		client = client,
		Tips = h:shared("Config/Tips", env),
		State = client("State"),
		Bridge = client("Bridge"),
		gui = p.PlayerGui,
	}
	-- The words on the screen, or nil
	function w.tip()
		local screen = w.gui:FindFirstChild("Tips")
		local card = screen and screen.Root:FindFirstChild("Tip")
		return if card and card.Interactable ~= false then card:FindFirstChild("Words", true).Text else nil
	end
	function w.did(name, times)
		for _ = 1, times or 1 do
			w.Bridge.did:Fire(name)
		end
	end
	function w.text(id, kind)
		for _, tip in w.Tips.list do
			if tip.id == id then
				return tip.text[kind]
			end
		end
		error(id)
	end
	-- Until the next tip may be up, with one still showing
	function w.wait()
		h:advance(w.Tips.GAP + w.Tips.SHOW + 2, 1 / 5)
	end
	function w.first()
		h:advance(w.Tips.FIRST + 1, 1 / 5)
	end
	return w
end

return {
	["every tip is short, has its own letter, and says it for the devices it is for"] = function(t)
		local h = Harness.new()
		local Tips = h:shared("Config/Tips")
		local Settings = h:shared("Config/Settings")
		local ids, codes = {}, {}
		for _, tip in Tips.list do
			t.ok(not ids[tip.id] and not codes[tip.code], tip.id)
			ids[tip.id], codes[tip.code] = true, true
			t.ok(tip.code:find("^%a$"), tip.id) -- a to z are taken, A to Z follow
			t.ok(next(tip.text), tip.id)
			t.ok(#tip.learn > 0 or tip.done, `{tip.id} can be learned`)
			for kind, text in tip.text do
				t.ok(kind == "mouse" or kind == "touch" or kind == "gamepad", kind)
				local _, words = text:gsub("%S+", "")
				t.ok(words <= 12, `{tip.id} {kind}: {words} words`)
				if kind == "touch" then
					t.ok(not text:lower():find("click") and not text:find("Press %u%f[%W]"), text)
				end
			end
			for kind in tip.keys or {} do
				t.ok(tip.text[kind], `{tip.id}: a key for {kind}`)
			end
		end
		t.ok(#Tips.list <= 40, "fits the longest text a setting may hold")
		t.eq(Settings.tips.default, true)
		t.eq(Settings[Tips.DONE].default, "")
		t.eq(Settings[Tips.SHOWN].default, "")
	end,

	["the third time a forager's card is opened, a phone learns to tap the label, once"] = function(t)
		local w = boot({ touch = true })
		local h = w.h
		t.ok(h:request(w.player, "Place", "crumb_pile", 36, 4, 0))
		h:advance(2)
		w.first()
		local uid
		for id, b in w.State.me.buildings do
			uid = if b.id == "crumb_pile" then id else uid
		end
		local function look()
			w.Bridge.selected:Fire(uid)
			h:advance(4)
			t.eq(w.tip(), nil, "never beside an open card")
			w.Bridge.selected:Fire(nil)
			h:advance(4)
		end
		look()
		look()
		t.eq(w.tip(), nil)
		-- standing next to it, the yard's arrow shows which one
		w.player.Character:PivotTo(
			C.new(w.client("Controllers/BuildingRenderer").view(uid).cframe.Position + V.new(0, 3, 12))
		)
		look()
		t.eq(w.tip(), "Tap the label over a forager to harvest it at once")
		t.eq(w.gui.BeaconArrow.Enabled, true)
		h:advance(w.Tips.SHOW + 1)
		t.eq(w.tip(), nil, "gone by itself")
		t.eq(w.gui:FindFirstChild("Tips"), nil)
		t.eq(w.gui:FindFirstChild("BeaconArrow"), nil)
		t.ok(w.colony.data.settings.tipsShown:find("b"), "remembered")
		t.eq(w.colony.data.settings.tipsDone, nil, "but not learned yet")
		w.wait()
		look()
		t.eq(w.tip(), nil, "once is enough")
		-- and it works: the label is a button a thumb can hit
		local panel = w.gui.ForagerPanel
		t.ok(panel.Size.X.Scale >= 10)
		t.eq(panel.DistanceUpperLimit, 36)
		local had = w.colony.data.materials.crumbs or 0
		h:fire(panel:FindFirstChild("Collect", true), "Activated")
		h:advance(5)
		t.ok((w.colony.data.materials.crumbs or 0) > had)
		t.eq(w.colony.data.settings.tipsDone, "b")
		h:assertClean()
	end,

	["who does it already never hears about it, and doing it while it shows gets a cheer"] = function(t)
		local w = boot()
		local h = w.h
		w.did("label")
		w.did("card", 5)
		w.first()
		t.eq(w.tip(), nil)
		w.did("Teleport:home", 2)
		h:advance(1)
		t.eq(w.tip(), w.text("home", "mouse"))
		h:advance(5)
		h:input(Enum.KeyCode.H, "Begin")
		h:input(Enum.KeyCode.H, "End")
		h:advance(0.5)
		t.eq(w.tip(), "You got it!")
		h:advance(2.5)
		t.eq(w.tip(), nil)
		h:advance(3)
		local done = w.colony.data.settings.tipsDone
		t.ok(done:find("b") and done:find("h"), done)
		h:assertClean()
	end,

	["one at a time, the most useful first, minutes apart, and a tap puts it away"] = function(t)
		local w = boot()
		local h = w.h
		h:serverModule("World").set({ "event", "nextAt" }, h.epoch + 1e6) -- the news of an event goes before a tip
		w.did("open", 8)
		w.did("walked", 30)
		w.did("label", 4)
		h:advance(20)
		t.eq(w.tip(), nil, "not at once")
		h:advance(w.Tips.FIRST - 18)
		t.eq(w.tip(), w.text("run", "mouse"))
		h:fire(w.gui.Tips.Root.Tip, "Activated")
		h:advance(1)
		t.eq(w.gui:FindFirstChild("Tips"), nil)
		h:advance(w.Tips.GAP - 10, 1 / 5)
		t.eq(w.tip(), nil, "a pause")
		h:advance(12)
		t.eq(w.tip(), w.text("collectKey", "mouse"))
		w.wait()
		t.eq(w.tip(), w.text("menuKeys", "mouse"))
		w.wait()
		t.eq(w.tip(), w.text("hourly", "mouse"), "played for a while by now")
		h:assertClean()
	end,

	["never over a window, a mode, a film, a fight or when switched off, and an interrupted one returns"] = function(
		t
	)
		local w = boot()
		local h = w.h
		w.did("Teleport:home", 2)
		w.Bridge.open:Fire("quests")
		w.first()
		t.eq(w.tip(), nil, "window")
		w.Bridge.open:Fire(nil)
		h:advance(1)
		w.Bridge.hammer:Fire(true)
		h:advance(5)
		t.eq(w.tip(), nil, "mode")
		w.Bridge.cancel:Fire()
		h:advance(1)
		w.Bridge.cinema:Fire(true)
		h:advance(5)
		t.eq(w.tip(), nil, "film")
		w.Bridge.cinema:Fire(false)
		h:advance(1)
		for _ = 1, 30 do
			w.Bridge.soundAt:Fire("bite", V.new(0, 0, 0))
		end
		h:advance(6)
		t.eq(w.tip(), nil, "fight")
		h:request(w.player, "SetSetting", "tips", false)
		h:advance(30)
		t.eq(w.tip(), nil, "off")
		h:request(w.player, "SetSetting", "tips", true)
		h:advance(5)
		t.eq(w.tip(), w.text("home", "mouse"))
		w.Bridge.open:Fire("quests")
		h:advance(1)
		t.eq(w.tip(), nil, "makes way at once")
		w.Bridge.open:Fire(nil)
		h:advance(5)
		t.eq(w.tip(), w.text("home", "mouse"), "nobody had read it")
		h:advance(5)
		w.Bridge.open:Fire("quests")
		h:advance(1)
		w.Bridge.open:Fire(nil)
		w.wait()
		t.eq(w.tip(), nil, "now they had")
		h:assertClean()
	end,

	["a device that keeps stuttering is told about Low detail, and turning it on is all it takes"] = function(
		t
	)
		local w = boot({ slow = true })
		w.h:advance(w.Tips.FIRST + 5)
		t.eq(w.tip(), w.text("smooth", "mouse"))
		w.h:request(w.player, "SetSetting", "lowDetail", true)
		w.h:advance(0.6)
		t.eq(w.tip(), "You got it!")
		w.h:assertClean()
	end,

	["silent during the tutorial, which itself teaches the label on each device"] = function(t)
		for kind, words in
			{
				touch = "Your workers made something! Tap your Crumb Pile.",
				mouse = "Your workers made something! Click your Crumb Pile.",
			}
		do
			local w = boot({
				touch = kind == "touch",
				fresh = true,
				before = function(colony)
					colony.data.stats.play = 60
				end,
			})
			local h = w.h
			w.Bridge.cancel:Fire()
			t.ok(h:request(w.player, "Place", "crumb_pile", 36, 4, 0))
			t.ok(h:request(w.player, "Place", "egg_chamber", 28, 12, 0))
			h:advance(3)
			w.Bridge.cancel:Fire()
			w.did("Teleport:home", 2)
			w.did("walked", 30)
			h:advance(60, 1 / 5)
			t.eq(w.tip(), nil, "one teacher at a time")
			local hint = w.gui.Guide.Root.Hint
			local found = false
			for _, d in hint:GetDescendants() do
				found = found or d:IsA("TextLabel") and d.Text == words
			end
			t.ok(found, words)
			h:fire(w.gui.ForagerPanel:FindFirstChild("Collect", true), "Activated")
			h:advance(5)
			t.eq(w.client("UI/Facts").tutorial(w.State.me, w.State.world, "1").key, "sell")
			t.eq(w.colony.data.settings.tipsDone, "b", "and the tip is not needed any more")
			h:assertClean()
		end
	end,

	["the same save on another device gets what is new there"] = function(t)
		local h = Harness.new()
		local Tips = h:shared("Config/Tips")
		local Template = h:serverModule("Data/Template")
		-- a save from before there were tips
		local me = Template.new(0)
		me.settings = { music = 0.2 }
		me = Template.upgrade(me, 0)
		me.derived = { jobs = 0, employed = 0, diggers = 5, armySlots = 1 }
		local seen = { card = 3, walked = 60, open = 9, ["Teleport:home"] = 3 }
		t.eq(Tips.pick("mouse", me, seen).id, "harvest")
		t.eq(Tips.pick("touch", me, seen).id, "harvest")
		t.eq(Tips.pick("gamepad", me, seen).id, "pad")
		me.settings.tipsShown, me.settings.tipsDone = "bc", "a"
		t.eq(Tips.pick("mouse", me, seen).id, "home")
		t.eq(Tips.pick("touch", me, seen), nil, "keys mean nothing to a thumb")
		me.settings.tipsDone = "ah"
		t.eq(Tips.pick("gamepad", me, seen).id, "menuKeys")
		-- what the save itself tells
		me.stats.hourly = 1
		seen.played = 2000
		me.hourly.slots = { {} }
		me.settings.tipsShown = "bcrstC"
		t.eq(Tips.pick("mouse", me, seen).id, "codes")
		me.codes.HELLO = true
		t.eq(Tips.pick("mouse", me, seen), nil)
		-- nonsense in the settings is no reason to stop
		me.settings.tipsDone, me.settings.tipsShown = 5, false
		t.ok(Tips.pick("mouse", me, seen))
	end,

	["Settings lists them for this device and ticks what is known"] = function(t)
		for _, touch in { false, true } do
			local w = boot({
				touch = touch,
				before = function(colony)
					colony.data.settings.tipsDone = "b"
					colony.data.settings.tipsShown = "bc"
				end,
			})
			t.eq(#w.gui.Windows:GetDescendants(), 2, "nothing before it is opened")
			w.Bridge.open:Fire("settings", "tips")
			w.h:advance(2)
			local kind = if touch then "touch" else "mouse"
			local rows = 0
			for _, tip in w.Tips.list do
				local row = w.gui.Windows:FindFirstChild(tip.id, true)
				local wanted = tip.text[kind]
				t.eq(row ~= nil, wanted ~= nil, tip.id)
				if row then
					rows += 1
					t.eq(row.Words.Text, wanted)
				end
			end
			t.ok(rows >= 18)
			local function count()
				for _, d in w.gui.Windows:GetDescendants() do
					local n = d:IsA("TextLabel") and d.Text:match("^You use (%d+) of")
					if n then
						return tonumber(n)
					end
				end
				return nil
			end
			t.eq(count(), 1)
			w.did("run")
			w.h:advance(4)
			t.eq(count(), 2, "live")
			w.h:assertClean()
		end
	end,
	["a member of a supercolony learns once where trophies come from"] = function(t)
		local w = boot()
		local tip
		for _, row in w.Tips.list do
			tip = if row.id == "trophies" then row else tip
		end
		t.ok(not tip.ready(w.State.me, {}), "means nothing to the others")
		t.ok(w.h:request(w.player, "SetSetting", "tipsShown", "abcdefghijklmnopqrstuvwxyz"))
		w.colony:set({ "supercolony", "id" }, "x")
		w.first()
		t.eq(w.tip(), tip.text.mouse)
		w.Bridge.open:Fire("supercolony", "trophies")
		w.h:advance(5)
		t.ok(w.colony.data.settings.tipsDone:find("A"), "opening the place is enough")
	end,
}
