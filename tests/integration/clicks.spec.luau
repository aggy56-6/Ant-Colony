-- Clicks go where Roblox would send them: nothing on a window, question or card may let one through to what is under it.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local Pointer = require("../support/pointer")

local V2, Enum = roblox.Vector2, roblox.Enum
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"
local SIZES = { V2.new(1366, 768), V2.new(812, 375), V2.new(375, 667) }

local function boot(viewport)
	local h = Harness.new({ viewport = viewport })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Maple", 7)
	h:advance(0.5)
	h:settle(p)
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	local function client(path)
		return h:find(CLIENT .. path, env)
	end
	return {
		h = h,
		player = p,
		client = client,
		env = env,
		Bridge = client("Bridge"),
		windows = p.PlayerGui.Windows.Root,
		overlay = p.PlayerGui.Overlay.Root,
	}
end

-- Every point of `panel` belongs to something in it.
local function sealed(t, pointer, panel, what)
	local points = pointer.grid(panel, 20)
	t.ok(#points > 60, what .. " is on the screen")
	for _, at in points do
		local hit = pointer.at(at.X, at.Y)
		local home = hit
		while home and home ~= panel do
			home = home.Parent
		end
		if not home then
			local name = if hit then hit:GetFullName() else "nothing"
			error(`{what}: a click at {at} goes through to {name}`)
		end
	end
	return points
end

return {
	["an empty spot in a window never closes it, one beside it does"] = function(t)
		for _, size in SIZES do
			local w = boot(size)
			local whole = size.Y > size.X -- on an upright phone nothing is beside a window: its X closes it
			for _, module in w.h:service("StarterPlayer").StarterPlayerScripts.Client.UI.Screens:GetChildren() do
				local name = module.Name
				local tabs = w.client("UI/Screens/" .. name).tabs or { {} }
				for _, tab in tabs do
					local what = `{name} {tab.id or ""} at {size}`
					w.Bridge.open:Fire(name, tab.id)
					w.h:advance(0.3)
					local panel = t.ok(w.windows:FindFirstChild("Panel"), what)
					local pointer = Pointer.new(w.h, w.player)
					local points = sealed(t, pointer, panel, what)
					local beside = V2.new(4, size.Y - 4)
					local empty = {}
					for _, at in points do
						if pointer.at(at.X, at.Y).Parent == panel then -- the panel's own floor
							table.insert(empty, at)
						end
					end
					for i, at in { empty[1], empty[#empty // 2] } do
						pointer.press(at)
						t.ok(panel.Parent and panel.Name == "Panel", what .. ": a click inside closed it")
						if i == 1 and tab == tabs[1] and not whole then
							pointer.press(at, beside)
							pointer.press(beside, at)
							t.ok(
								panel.Parent and panel.Name == "Panel",
								what .. ": a drag over its edge closed it"
							)
						end
					end
				end
				local pointer = Pointer.new(w.h, w.player)
				if whole then
					local close = w.windows.Panel:FindFirstChild("Close", true)
					local out = close.AbsolutePosition + close.AbsoluteSize / 2
					t.eq(pointer.press(out).Name, "Close", name)
				else
					t.eq(pointer.press(V2.new(4, size.Y - 4)).Name, "Shade", name)
				end
				w.h:advance(0.5)
				t.eq(w.windows:FindFirstChild("Panel"), nil, name .. ": closed")
			end
			w.h:assertClean()
		end
	end,
	["the Instinct Tree is dragged by its empty ground and stays open"] = function(t)
		for _, kind in { Enum.UserInputType.MouseButton1, Enum.UserInputType.Touch } do
			local w = boot(SIZES[2])
			w.Bridge.open:Fire("research")
			w.h:advance(2, 1 / 30)
			local ground = w.windows:FindFirstChild("Ground", true)
			local tree = ground.Parent
			local pointer = Pointer.new(w.h, w.player)
			local before = ground.Position
			local n = 0
			for _, at in pointer.grid(tree, 30) do
				if n < 6 and pointer.at(at.X, at.Y).Parent.Name == "Panel" then
					n += 1
					pointer.press(at, at + V2.new(if n % 2 == 1 then 60 else -60, 30), kind)
					w.h:advance(0.3)
					t.ok(w.windows:FindFirstChild("Panel"), "a drag closed the window")
					t.ok(ground.Position ~= before, `a drag from {at} moves the ground`)
					before = ground.Position
					pointer.look()
				end
			end
			t.eq(n, 6)
			w.h:assertClean()
		end
	end,
	["the yard map is dragged and zoomed, a drag selects nothing, and a turned phone keeps what was selected"] = function(
		t
	)
		for i, kind in { Enum.UserInputType.MouseButton1, Enum.UserInputType.Touch } do
			local w = boot(SIZES[i])
			w.Bridge.open:Fire("colony", "map")
			w.h:advance(2, 1 / 30)
			local function at(name)
				return w.windows:FindFirstChild(name, true)
			end
			local function titled(text)
				for _, d in w.windows:GetDescendants() do
					if d:IsA("TextLabel") and d.Text == text then
						return true
					end
				end
				return false
			end
			local ground, scale = at("Ground"), at("Ground"):FindFirstChildOfClass("UIScale")
			t.ok(at("You") and at("Here").Visible, "you are on the map")
			local began = scale.Scale
			w.h:fire(at("ZoomIn"), "Activated")
			w.h:advance(1, 1 / 30)
			t.ok(scale.Scale > began * 1.3, `closer: {scale.Scale}`)
			t.near(at("You"):FindFirstChildOfClass("UIScale").Scale * scale.Scale, 1, 0.01)
			local pointer = Pointer.new(w.h, w.player)
			local picnic = at("picnic")
			local from = picnic.AbsolutePosition + picnic.AbsoluteSize / 2
			local name = w.h:shared("Config/Territories").byId.picnic.name
			if i == 1 then
				local before = ground.Position
				pointer.press(from, from + V2.new(60, 30), kind)
				w.h:advance(0.3)
				t.ok(ground.Position ~= before, "dragged by a place")
				t.eq(titled(name), false, "which is not selected by that")
			end
			w.h:fire(picnic, "Activated")
			w.h:advance(0.2)
			t.ok(titled(name), "a press selects it")
			w.h:fire(at("Recenter"), "Activated")
			w.h:advance(2, 1 / 30)
			t.ok(scale.Scale <= 1.01, "all of it again")
			w.Bridge.open:Fire(nil)
			w.Bridge.open:Fire("colony", "map")
			w.h:advance(0.5)
			t.ok(titled(name), "remembered for a moment")
			w.h:assertClean()
		end
	end,
	["questions, rewards, the welcome and the minigame's door let nothing through"] = function(t)
		for _, size in SIZES do
			local w = boot(size)
			w.Bridge.open:Fire("research")
			w.h:advance(0.5)
			local function check(what, layer)
				w.h:advance(0.5)
				local dialog = t.ok(layer:FindFirstChild("Dialog", true), what)
				local points = sealed(t, Pointer.new(w.h, w.player), dialog, `{what} at {size}`)
				local pointer = Pointer.new(w.h, w.player)
				for i, at in points do
					if i % 40 == 1 and pointer.at(at.X, at.Y).Name == "Floor" then
						pointer.press(at)
					end
				end
				t.ok(dialog.Parent, what .. " is still there")
				t.ok(dialog:FindFirstChild("Close", true), what .. " has an X")
				pointer.press(V2.new(3, 3)) -- beside it: that leaves it, and nothing under it
				w.h:advance(0.5)
				t.eq(layer:FindFirstChild("Dialog", true), nil, what .. " can be left")
				t.ok(w.windows:FindFirstChild("Panel"), "the window under it stays")
			end
			w.Bridge.ask:Fire({
				title = "Sell it?",
				icon = "stash",
				text = "?",
				yes = "Sell",
				onYes = function() end,
			})
			check("a question", w.overlay)
			w.Bridge.gift:Fire({ amber = 25, buildings = { sentry_mound = 2 }, boosts = {} })
			check("a gift", w.overlay)
			w.Bridge.daily:Fire(1, { sugar = 1500 })
			check("a day's reward", w.overlay)
			w.client("UI/Welcome")
				.open(w.overlay, { seconds = 4000, sugar = 12, goods = { crumbs = 12 } }, function() end)
			check("the welcome", w.overlay)
			w.client("State").me.queens.owned = { nettle = 1 } -- it stays shut without a queen
			w.client("Trial/Door").open(function() end)
			check("the mound's door", w.player.PlayerGui.TrialDoor)
			w.h:assertClean()
		end
	end,
}
