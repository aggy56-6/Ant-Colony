-- Finding help, the way to the next prestige, and the sign of a Premium member.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local function boot(before, viewport)
	local h = Harness.new({ viewport = viewport or roblox.Vector2.new(667, 375), bots = false, seed = 5 })
	local input = h:service("UserInputService")._props
	input.TouchEnabled, input.MouseEnabled, input.KeyboardEnabled = true, false, false
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Ann", 7)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	h:settle(p)
	local w = { h = h, player = p, colony = colony, data = colony.data, gui = p.PlayerGui }
	w.data.settings.walksDone = "abcdefghijklmnopqrstuvwxyz"
	w.data.settings.tipsShown = "abcdefghijklmnopqrstuvwxyzABC"
	w.data.claims.welcome, w.data.stats.play = true, 100
	if before then
		before(w)
	end
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	function w.client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	function w.tip()
		local screen = w.gui:FindFirstChild("Tips")
		local card = screen and screen.Root:FindFirstChild("Tip")
		return if card and card.Interactable ~= false then card:FindFirstChild("Words", true).Text else nil
	end
	function w.waits(seconds) -- until a tip comes; how long that took
		local from = h.time
		while h.time - from < seconds do
			if w.tip() then
				return h.time - from
			end
			h:advance(1, 1 / 5)
		end
		return nil
	end
	return w
end
local HELP = "Not sure what to do? Tap Help!"

return {
	["the Help button is there from the start and opens the lessons"] = function(t)
		for _, play in { 100, 1e5 } do
			local w = boot(function(w)
				w.data.stats.play = play
			end)
			local Guide = w.client("UI/Guide")
			local more = t.ok(Guide.find("menu:help"))
			t.eq(more.Name, "MoreButton", "the way there leads through the button it is behind")
			w.h:fire(more, "Activated")
			local help = t.ok(Guide.find("menu:help"))
			t.eq(help.Name, "Help")
			w.h:fire(help, "Activated")
			w.h:advance(1)
			t.ok(w.gui.Windows:FindFirstChild("queen", true), "How do I get a queen?")
			t.ok(w.gui.Windows:FindFirstChild("outpost", true), "How do I use my army?")
			w.h:assertClean()
		end
	end,

	["what is needed now and then stands behind one button, which counts what waits there"] = function(t)
		local w = boot(function(w)
			w.data.stats.play = 1e5
			w.data.crafting = { { id = "crumb_pile", doneAt = 1 }, { id = "crumb_pile", doneAt = 1 } }
		end)
		local hud, Guide = w.gui.Hud.Root.Hud, w.client("UI/Guide")
		local function press(name)
			w.h:fire(t.ok(hud:FindFirstChild(name, true), name), "Activated")
			w.h:advance(0.4)
		end
		local badge = hud.Left.MoreButton:FindFirstChild("Badge", true)
		t.eq(badge.Visible and badge:FindFirstChildWhichIsA("TextLabel").Text, "2", "two crafts are done")
		t.eq(hud:FindFirstChild("Craft", true), nil, "not even built")
		for _, name in { "Queens", "Index", "Craft", "Allies", "Clan", "Settings", "Help" } do
			press("MoreButton")
			t.ok(hud:FindFirstChild("FriendBoost", true))
			press(name)
			t.ok(#w.gui.Windows.Root:GetChildren() > 0, name)
			t.eq(hud:FindFirstChild("MoreLayer"), nil, "it closes behind them")
			w.client("Bridge").open:Fire(nil)
			w.h:advance(0.6)
		end
		press("MoreButton")
		press("Beside")
		t.eq(hud:FindFirstChild("MoreLayer"), nil, "a press beside it closes it")
		t.eq(Guide.find("menu:craft").Name, "MoreButton")
		press("MoreButton")
		t.eq(Guide.find("menu:craft").Name, "Craft")
		local early = boot() -- what is not there yet leads nowhere
		t.eq(early.client("UI/Guide").find("menu:supercolony"), nil)
		w.h:assertClean()
	end,

	["a phone shows two small pills at most, and one gift, none beside a card"] = function(t)
		local w = boot(function(w)
			w.data.stats.play, w.data.claims.welcome = 1e5, false
			w.data.boosts = { sugar = 1e12, dig = 1e12 }
			for _, game in w.h:shared("Config/Minigames").games do -- no news of these
				w.data.minigames.ready[game.id] = 1e12
			end
		end)
		local hud = w.gui.Hud.Root.Hud
		local function count(row)
			local n = 0
			for _, c in row:GetChildren() do
				n += if c:IsA("TextButton") and c.Visible then 1 else 0
			end
			return n
		end
		w.World = w.h:serverModule("World")
		local chips = nil
		for _, d in hud.Wallet:GetDescendants() do
			chips = chips
				or d:IsA("UIListLayout") and d.FillDirection.Name == "Horizontal" and d.Parent
				or nil
		end
		t.eq(count(chips), 2)
		t.eq(count(hud.Gifts), 1)
		local card = w.h:env("client", w.player).genv.Instance.new("ScreenGui")
		card.Name, card.Parent = "Notice", w.gui
		w.h:advance(0.6)
		t.eq(count(hud.Gifts), 0)
		t.eq(count(chips), 1)
		card:Destroy()
		w.h:advance(0.6)
		t.eq(count(hud.Gifts), 1)
		w.h:assertClean()
	end,

	["whoever gets nowhere is pointed at Help, twice at most"] = function(t)
		local w = boot()
		local first = t.ok(w.waits(260))
		t.ok(first > 150, `not at once: {first}`)
		t.eq(w.tip(), HELP)
		t.eq(w.client("UI/Guide").aimed, nil, "the tip has an arrow of its own")
		w.h:advance(20, 1 / 5)
		t.eq(w.tip(), nil)
		t.ok(w.waits(400), "again, some minutes later")
		t.eq(w.tip(), HELP)
		w.h:advance(20, 1 / 5)
		t.eq(w.waits(500), nil, "and never more")
		t.eq(w.data.settings.tipsShown:sub(-2), "DE")
		w.h:assertClean()
	end,

	["no reminder while they get on, after the first hour, or once they found Help"] = function(t)
		local w = boot()
		for _ = 1, 8 do
			w.h:advance(60, 1 / 5)
			t.eq(w.tip(), nil)
			w.colony:set({ "stats", "earn" }, (w.data.stats.earn or 0) + 10)
		end
		local old = boot(function(w)
			w.data.stats.play = 4000
		end)
		t.eq(old.waits(300), nil)
		local knows = boot()
		knows.client("Bridge").open:Fire("settings", "help")
		knows.h:advance(1)
		knows.client("Bridge").open:Fire(nil)
		t.eq(knows.waits(300), nil)
		t.ok(knows.data.settings.tipsDone:find("D"))
	end,

	["Prestige is one of the main buttons, says how far it is, and opens a page for one glance"] = function(
		t
	)
		for _, size in { roblox.Vector2.new(667, 375), roblox.Vector2.new(1920, 1080) } do
			local w = boot(nil, size)
			local hud = w.gui.Hud.Root.Hud
			local tile = t.ok(hud.Left:FindFirstChild("Prestige", true))
			t.eq(tile.Visible, false, "not among the first things")
			w.colony:set({ "stats", "play" }, 720)
			w.colony:set({ "stats", "earn" }, 1.2e9)
			w.h:advance(0.6)
			t.eq(tile.Visible, true)
			local way = tile:FindFirstChild("Way", true)
			t.eq(way.Text, "24%")
			t.near(tile:FindFirstChild("Fill", true).Size.X.Scale, 0.24, 0.001)
			w.h:fire(tile, "Activated")
			w.h:advance(0.6)
			local words = {}
			for _, d in w.gui.Windows:GetDescendants() do
				if d:IsA("TextLabel") then
					table.insert(words, d.Text)
				end
			end
			local all = table.concat(words, "|")
			t.ok(all:find("You start over, but stronger.", 1, true), all)
			t.ok(all:find("1.2B / 5B Sugar (24%)", 1, true), all)
			t.ok(
				w.gui.Windows:FindFirstChild("Perk3", true)
					and not w.gui.Windows:FindFirstChild("Perk4", true)
			)
			w.client("Bridge").open:Fire(nil)
			w.colony:set({ "stats", "earn" }, 5e9)
			w.h:advance(0.6)
			t.eq(way.Text, "Ready!")
			t.ok(hud.Goal:FindFirstChild("Why", true).Parent:FindFirstChild("TextLabel"))
			local said = false
			for _, d in hud.Goal:GetDescendants() do
				said = said or d:IsA("TextLabel") and d.Text == "Prestige now!"
			end
			t.ok(said, "the next goal is to do it")
			w.h:assertClean()
		end
	end,

	["with every goal done the bar shows the way to prestige"] = function(t)
		local w = boot(function(w)
			w.data.stats.play, w.data.stats.earn = 1e5, 1.2e9
			local Goals = w.h:shared("Config/Goals")
			for _, goal in Goals.list do
				t.ok(#goal.why > 0 and #goal.why <= 32, goal.id)
				w.data.claims[Goals.claimKey(goal.id)] = true
			end
		end)
		local bar, words = w.gui.Hud.Root.Hud.Goal, {}
		for _, d in bar:GetDescendants() do
			if d:IsA("TextLabel") then
				words[d.Text] = true
			end
		end
		t.ok(bar.Visible and words["Sell goods to prestige"] and words["24%"])
		w.h:fire(bar, "Activated")
		w.h:advance(0.6)
		t.ok(w.gui.Windows:FindFirstChild("Perk1", true))
		w.h:assertClean()
	end,

	["a member carries Roblox's Premium symbol on the leaderboard and over the base, no crown"] = function(t)
		local w = boot(nil, roblox.Vector2.new(1920, 1080))
		local sign = utf8.char(0xE001)
		local World = w.h:serverModule("World")
		local function shown(root)
			local found = root:FindFirstChild("Premium", true)
			return found and found.Text
		end
		t.eq(shown(w.gui.Hud), nil)
		World.set({ "plots", w.colony.slot, "member" }, true)
		w.h:advance(1)
		t.eq(shown(w.gui.Hud), sign)
		t.eq(w.gui.Hud:FindFirstChild("Crown", true), nil)
		World.set({ "plots", w.colony.slot, "member" }, nil)
		w.h:advance(1)
		t.eq(shown(w.gui.Hud), nil)
		w.h:assertClean()
	end,
}
