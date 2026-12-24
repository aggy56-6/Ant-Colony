-- Walkthroughs: a player who only does what the light shows gets a queen, and nobody is nagged or stuck.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local PHONE = roblox.Vector2.new(812, 375)

local function boot(options)
	options = options or {}
	local h = Harness.new({ viewport = PHONE, bots = false })
	local input = h:service("UserInputService")._props
	input.TouchEnabled, input.MouseEnabled, input.KeyboardEnabled = true, false, false
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Wanda", 7)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	h:settle(p)
	colony.data.settings.tipsShown = "abcdefghijklmnopqrstuvwxyzAB"
	if options.before then
		options.before(colony, h)
	end
	h:runScripts("client", p)
	h:advance(0.5)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	return {
		h = h,
		player = p,
		colony = colony,
		data = colony.data,
		gui = p.PlayerGui,
		State = client("State"),
		Bridge = client("Bridge"),
		Guide = client("UI/Guide"),
		Walks = h:shared("Config/Walkthroughs", env),
	}
end
-- What the card says, or nil.
local function card(w)
	local screen = w.gui:FindFirstChild("Guide")
	local hint = screen and screen.Root:FindFirstChild("Hint")
	return if hint and hint.Visible then hint:FindFirstChild("Words", true).Text else nil
end
local function until_(w, seconds, test)
	local from = w.h.time
	while w.h.time - from < seconds do
		local found = test()
		if found then
			return found
		end
		w.h:advance(0.5, 1 / 20)
	end
	return nil
end
local function press(w, target)
	w.h:fire(target, "Activated")
end
local function named(root, name)
	local found = root:FindFirstChild(name, true)
	return if found and found.Visible then found else nil
end
-- One thing an obedient player does.
local function obey(w)
	for _, child in w.gui.Overlay.Root:GetChildren() do
		if child:IsA("TextButton") and child.Modal and child.Visible then
			press(w, named(child, "Glint") or child)
			return
		end
	end
	local action = named(w.gui.Guide.Root, "Action")
	if w.Guide.aimed then
		press(w, w.Guide.find(w.Guide.aimed))
	elseif action then
		press(w, action)
	end
end
-- Follows the lesson to its end; returns every sentence.
local function follow(w, t, seconds)
	local said = {}
	local over = until_(w, seconds, function()
		local text = card(w)
		if text then
			if said[#said] ~= text then
				table.insert(said, text)
			end
		end
		if w.gui:FindFirstChild("Guide") then
			obey(w)
		end
		return w.data.settings.walk == "" and w.data.settings.walksDone ~= ""
	end)
	t.ok(over, "stuck at: " .. tostring(said[#said]))
	return said
end
local function rich(colony)
	colony.data.sugar = 30000
	colony.data.stats.earn = 1e7 -- knows about prices
	colony.data.stats.hourly = 1
	colony.data.stats.trial = 1
	colony.data.research.done.forage_1 = true
end

return {
	["a queen: invited by itself, for a little Sugar, with a free court, to her crown"] = function(t)
		local w = boot({ before = rich })
		local h, data = w.h, w.data
		h:advance(60)
		t.eq(card(w), nil, "a moment to look around first")
		local invitation = until_(w, 30, function()
			return card(w)
		end)
		t.ok(invitation and invitation:find("queen"), invitation)
		t.eq(data.settings.walk or "", "", "not begun yet")
		h:advance(12) -- nobody presses anything
		t.ok(data.settings.walk:find("^a"), "it starts by itself")
		local said = follow(w, t, 400)
		print("  " .. table.concat(said, "\n  "))
		t.ok(data.research.done.royal_court)
		t.ok(next(data.queens.owned), "she came")
		t.eq(#data.queens.equipped, 1, "and wears the crown")
		t.eq(data.amber, 0, "for free")
		t.ok(data.claims.queens_court)
		h:advance(200)
		t.eq(card(w), nil, "and then there is peace")
		h:assertClean()
	end,

	["the court comes once, also to who learned it before, and is not for sale"] = function(t)
		local h = Harness.new({ bots = false })
		h:runScripts("server")
		h:advance(0.1)
		local p = h:join("Old", 9)
		h:advance(0.5)
		local service = h:serverModule("Services/ColonyService")
		local data = service.get(p).data
		t.eq(data.inventory.queens_court, nil)
		service.get(p):set({ "research", "done", "royal_court" }, true)
		h:leave(p)
		h:advance(2)
		p = h:join("Old", 9)
		h:advance(1)
		data = service.get(p).data
		t.eq(data.inventory.queens_court, 1, "a gift")
		t.eq(h:request(p, "SellItem", "queens_court", 1), false)
		local ok, uid = h:request(p, "Place", "queens_court", 28, 2, 0)
		t.ok(ok, uid)
		h:advance(1)
		t.eq(h:request(p, "SellBuilding", uid), false)
		h:leave(p)
		h:advance(2)
		p = h:join("Old", 9)
		h:advance(1)
		t.eq(service.get(p).data.inventory.queens_court, nil, "once")
		h:assertClean()
	end,

	["Later brings it back once; Help and a new visit take it up again"] = function(t)
		local w = boot({ before = rich })
		local h, data = w.h, w.data
		local function offered(seconds)
			return until_(w, seconds, function()
				return card(w)
			end)
		end
		t.ok(offered(100))
		press(w, named(w.gui.Guide.Root, "Skip"))
		h:advance(2)
		t.eq(card(w), nil)
		t.eq(data.settings.walksLater, "a")
		data.stats.play = 0 -- nothing else to offer meanwhile
		t.eq(offered(400), nil, "not for a while")
		t.ok(offered(400), "once more")
		press(w, named(w.gui.Guide.Root, "Skip"))
		h:advance(2)
		t.eq(data.settings.walksDone, "a")
		w.Bridge.walk:Fire("queen")
		h:advance(3)
		t.ok(card(w), "whoever asks is shown")
		t.ok(data.settings.walk:find("^a"))
		press(w, named(w.gui.Guide.Root, "Skip"))
		h:advance(1)
		t.eq(data.settings.walk, "")
		h:assertClean()
	end,

	["a spell: through the Army window to a real cast, also after turning back once"] = function(t)
		local w = boot({
			before = function(colony)
				rich(colony)
				colony.data.queens.owned.nettle = 1
				colony.data.queens.equipped = { "nettle" }
			end,
		})
		local h, data = w.h, w.data
		w.Bridge.walk:Fire("spells")
		t.ok(until_(w, 20, function()
			if w.Guide.aimed == "spell:cast" then
				return true
			elseif w.gui:FindFirstChild("Guide") then
				obey(w)
			end
			return false
		end))
		w.Bridge.cancel:Fire()
		h:advance(2)
		t.ok(w.Guide.aimed, "the way back in")
		local said = follow(w, t, 90)
		print("  " .. table.concat(said, "\n  "))
		t.eq(data.spells.cast, 1)
		t.ok(data.settings.walksDone:find("s"))
		h:assertClean()
	end,

	["every lesson can be asked for at any time and never locks anybody in"] = function(t)
		local w = boot({
			before = function(colony)
				colony.data.settings.walksDone = "abcdefghijklmno"
			end,
		})
		for _, walk in w.Walks.list do
			w.Bridge.walk:Fire(walk.id)
			w.h:advance(3)
			for _ = 1, 12 do
				local text = card(w)
				if text then
					t.ok(#text > 0 and #text <= 110, `{walk.id}: {text}`)
					local way = named(w.gui.Guide.Root, "Skip")
					t.ok(way, `{walk.id}: a way out`)
					obey(w)
				end
				w.h:advance(1)
			end
			w.Bridge.cancel:Fire()
			w.Bridge.open:Fire(nil)
			if card(w) then
				press(w, named(w.gui.Guide.Root, "Skip"))
				w.h:advance(1)
			end
			t.eq(card(w), nil, walk.id)
		end
		w.h:assertClean()
	end,
}
