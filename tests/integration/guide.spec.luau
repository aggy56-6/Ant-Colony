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
			local help = t.ok(w.client("UI/Guide").find("menu:help"))
			w.h:fire(help, "Activated")
			w.h:advance(1)
			t.ok(w.gui.Windows:FindFirstChild("queen", true), "How do I get a queen?")
			t.ok(w.gui.Windows:FindFirstChild("outpost", true), "How do I use my army?")
			w.h:assertClean()
		end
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

	["the way to prestige shows once the interface is whole, in numbers, and opens the window"] = function(t)
		for _, size in { roblox.Vector2.new(667, 375), roblox.Vector2.new(1920, 1080) } do
			local w = boot(nil, size)
			local hud = w.gui.Hud
			t.eq(hud:FindFirstChild("Prestige", true), nil, "not among the first things")
			w.colony:set({ "stats", "play" }, 720)
			w.colony:set({ "stats", "earn" }, 1.2e9)
			w.h:advance(0.6)
			local bar = t.ok(hud:FindFirstChild("Prestige", true))
			local text = bar:FindFirstChildWhichIsA("TextLabel", true).Text
			t.ok(text:find("Prestige: 1.2B / 5B", 1, true), text)
			t.near(bar:FindFirstChild("Fill", true).Size.X.Scale, 0.24, 0.001)
			if size.X > 1000 then
				t.ok(text:find("24%%"), text)
			end
			w.h:fire(bar, "Activated")
			w.h:advance(0.6)
			local words = {}
			for _, d in w.gui.Windows:GetDescendants() do
				if d:IsA("TextLabel") then
					table.insert(words, d.Text)
				end
			end
			local all = table.concat(words, "|")
			t.ok(all:find("Sell goods for 5B Sugar in all, then start over stronger!", 1, true), all)
			t.ok(all:find("1.2B / 5B Sugar (24%)", 1, true), all)
			w.colony:set({ "stats", "earn" }, 5e9)
			w.h:advance(0.6)
			t.eq(bar:FindFirstChildWhichIsA("TextLabel", true).Text, "You can prestige!")
			w.h:assertClean()
		end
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
