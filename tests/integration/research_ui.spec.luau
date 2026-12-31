-- The Instinct Tree under real hands: dragging, pinching and tapping the nest, and everything its card can do.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local layout = require("../support/layout")

local V2, V3, Enum = roblox.Vector2, roblox.Vector3, roblox.Enum
local MOUSE, MOVE, WHEEL, TOUCH =
	Enum.UserInputType.MouseButton1,
	Enum.UserInputType.MouseMovement,
	Enum.UserInputType.MouseWheel,
	Enum.UserInputType.Touch

local TABS = { Foraging = "Goods", Swarm = "Army" } -- a branch and what its tab says

local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Maple", 7)
	h:advance(0.5)
	h:settle(p)
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	local w = {
		h = h,
		player = p,
		env = env,
		client = client,
		Bridge = client("Bridge"),
		Layout = h:shared("Config/ResearchLayout", env),
		colony = h:serverModule("Services/ColonyService").get(p),
		windows = p.PlayerGui.Windows,
	}
	-- opens the tree, waits until it is dug and lays it out
	function w.open(detail)
		w.Bridge.open:Fire("research", detail)
		h:advance(2, 1 / 30)
		layout(h, p)
	end
	function w.find(name)
		return w.windows:FindFirstChild(name, true)
	end
	function w.text(name) -- the words on a button of the card
		local button = w.find("Card"):FindFirstChild(name, true)
		return button and button:FindFirstChildWhichIsA("TextLabel", true).Text
	end
	function w.press(text)
		for _, d in w.windows:GetDescendants() do
			if
				(text == "Learn" and d:IsA("TextLabel") and d.Text:find("^Learn .+ for %d")) -- what, and for how much
				or (d:IsA("TextLabel") and d.Text:gsub("  %d+/%d+$", "") == (TABS[text] or text))
				or (d:IsA("TextButton") and d.Name == text)
			then
				local button = if d:IsA("TextButton") then d else d:FindFirstAncestorWhichIsA("TextButton")
				h:fire(button, "Activated")
				h:advance(0.5, 1 / 30)
				layout(h, p)
				return
			end
		end
		error("no button " .. text, 2)
	end
	-- where the ground is and how big it is drawn
	function w.view()
		local ground = w.find("Ground")
		return V2.new(ground.Position.X.Offset, ground.Position.Y.Offset),
			ground:FindFirstChildWhichIsA("UIScale").Scale
	end
	function w.chosen() -- the title of the card, or nil
		local card = w.find("Card")
		return if card.Visible then card:FindFirstChild("Title", true).Text else nil
	end
	-- the middle of a chamber on the screen
	function w.spot(id)
		layout(h, p)
		local tree, place = w.find("Tree"), w.Layout.places[id]
		local at, zoom = w.view()
		local unit = tree.AbsoluteSize.X / tree.Size.X.Offset
		return tree.AbsolutePosition + (at + V2.new(place.x, place.y) * zoom) * unit
	end
	local function v3(at)
		return V3.new(at.X, at.Y, 0)
	end
	-- a press that goes through these points; the button under it is told like Roblox would
	function w.drag(kind, points, button)
		local input = h:input(kind, "Begin", v3(points[1]))
		for i = 2, #points do
			if kind == TOUCH then
				h:input(TOUCH, "Change", v3(points[i]), input)
			else
				h:input(MOVE, "Change", v3(points[i]))
			end
			h:advance(1 / 60, 1 / 60)
		end
		if button then
			h:fire(button, "Activated")
		end
		h:input(kind, "End", v3(points[#points]), input)
	end
	return w
end

local function between(a, b, steps)
	local out = {}
	for i = 0, steps do
		out[i + 1] = a:Lerp(b, i / steps)
	end
	return out
end

return {
	["dragging moves the nest, flicking carries on, and neither chooses anything"] = function(t)
		for _, kind in { MOUSE, TOUCH } do
			local w = boot({ motion = true })
			w.open("bite_1")
			t.eq(w.chosen(), "Sharper Mandibles")
			local node = w.find("army_2")
			local from = w.spot("bite_1")
			local before = w.view()
			w.drag(kind, between(from, from + V2.new(130, 70), 10), node)
			local after = w.view()
			t.ok(after.X - before.X > 60 and after.Y - before.Y > 30, "the ground follows the hand")
			t.eq(w.chosen(), "Sharper Mandibles", "a drag that ends on a chamber is no click")
			w.h:advance(0.5, 1 / 60)
			local later = w.view()
			t.ok(later.X > after.X + 5, "it glides on")
			w.h:advance(4, 1 / 60)
			local rest = w.view()
			w.h:advance(1, 1 / 60)
			t.eq(w.view(), rest, "and comes to rest")
			w.h:assertClean()
		end
	end,
	["a tap may slip a little, and one beside a chamber still counts"] = function(t)
		local w = boot({ viewport = V2.new(812, 375) })
		w.open("bite_1")
		local before = w.view()
		local at = w.spot("bite_2")
		w.drag(TOUCH, { at, at + V2.new(5, 6), at + V2.new(8, 8) }, w.find("bite_2"))
		w.h:advance(0.5)
		t.eq(w.chosen(), "Serrated Mandibles")
		t.ok(w.view() ~= before, "the view goes to it")
		-- just outside the button: nobody is told but the ground
		at = w.spot("bite_1")
		w.drag(TOUCH, { at + V2.new(0, -28) })
		w.h:advance(0.5)
		t.eq(w.chosen(), "Sharper Mandibles")
		-- far from everything: the card goes away
		at = w.spot("bite_2")
		w.drag(TOUCH, { at + V2.new(10, 90) })
		w.h:advance(0.5)
		t.eq(w.chosen(), nil)
		w.h:assertClean()
	end,
	["it zooms between limits, around the pointer, and comes back when pulled over the edge"] = function(t)
		local w = boot({ motion = true })
		w.open("bite_1")
		local at = w.spot("bite_1")
		local _, zoom = w.view()
		w.h:input(WHEEL, "Change", V3.new(at.X, at.Y, 1))
		w.h:advance(1, 1 / 60)
		local _, closer = w.view()
		t.ok(closer > zoom)
		t.ok((w.spot("bite_1") - at).Magnitude < 3, "what is under the pointer stays there")
		for _ = 1, 30 do
			w.h:input(WHEEL, "Change", V3.new(at.X, at.Y, 1))
		end
		w.h:advance(1, 1 / 60)
		local _, most = w.view()
		t.ok(most > 1.3 and most < 2.5, `at most {most}`)
		for _ = 1, 40 do
			w.h:input(WHEEL, "Change", V3.new(at.X, at.Y, -1))
		end
		w.h:advance(2, 1 / 60)
		local _, least = w.view()
		t.ok(least >= 0.39 and least < 0.75, `at least {least}`)
		w.press("ZoomIn")
		local _, stepped = w.view()
		t.ok(stepped > least)
		w.press("ZoomOut")
		-- two fingers apart
		local a = w.h:input(TOUCH, "Begin", V3.new(at.X - 40, at.Y, 0))
		local b = w.h:input(TOUCH, "Begin", V3.new(at.X + 40, at.Y, 0))
		for i = 1, 10 do
			w.h:input(TOUCH, "Change", V3.new(at.X - 40 - i * 8, at.Y, 0), a)
			w.h:input(TOUCH, "Change", V3.new(at.X + 40 + i * 8, at.Y, 0), b)
			w.h:advance(1 / 60, 1 / 60)
		end
		local _, pinched = w.view()
		t.ok(pinched > least * 1.8, "pinched open")
		w.h:input(TOUCH, "End", nil, a)
		w.h:input(TOUCH, "End", nil, b)
		t.eq(w.chosen(), "Sharper Mandibles", "a pinch is no tap")
		-- pulled far away it is heavy, and slides back
		w.press("Recenter")
		w.h:advance(2, 1 / 60)
		for _ = 1, 6 do
			w.drag(MOUSE, between(at, at + V2.new(0, 260), 12))
		end
		w.h:advance(4, 1 / 60)
		local top = w.spot("war_table")
		local tree = w.find("Tree")
		t.ok(top.Y < tree.AbsolutePosition.Y + tree.AbsoluteSize.Y, "the top of the nest is still in view")
		w.press("Recenter")
		w.h:advance(2, 1 / 60)
		local home = w.h:find("StarterPlayer/StarterPlayerScripts/Client/UI/Tree/Nest", w.env).useful("Swarm")
		local middle = tree.AbsolutePosition + tree.AbsoluteSize / 2
		t.ok((w.spot(home) - middle).Magnitude < tree.AbsoluteSize.X * 0.3, "home again")
		w.h:assertClean()
	end,
	["three nests, each with its count"] = function(t)
		local w = boot()
		w.colony:set({ "research", "done" }, { luck_1 = true, bite_1 = true, bite_2 = true })
		w.open("Foraging")
		local Research = w.h:shared("Config/Research", w.env)
		local all = {}
		for _, def in Research.list do
			all[def.branch] = (all[def.branch] or 0) + 1
		end
		local notes = {}
		for _, d in w.windows:GetDescendants() do
			local count = d:IsA("TextLabel") and d.Text:match("%a  (%d+/%d+)$") -- behind the word of a tab
			if count then
				table.insert(notes, count)
			end
		end
		t.eq(notes, { `1/{all.Foraging}`, `2/{all.Swarm}`, `0/{all.Colony}` })
		local foreign = { Foraging = "bite_1", Swarm = "luck_1", Colony = "bite_1" }
		for branch, id in { Foraging = "forage_1", Swarm = "bite_3", Colony = "dig_1" } do
			w.press(branch)
			w.h:advance(1)
			for _ = 1, 5 do -- what is far away is dug when the view comes near
				w.press("ZoomOut")
			end
			w.h:advance(1)
			t.ok(w.find(id), branch)
			local n = 0
			for _, def in Research.list do
				n += if w.find("Ground"):FindFirstChild(def.id) then 1 else 0
			end
			t.ok(n > all[branch] * 0.8, `{n} of {all[branch]} chambers are in view`)
			t.eq(w.find("Ground"):FindFirstChild(foreign[branch]), nil, "and nothing of another nest")
			t.ok(w.find("Tally").Text:find("/" .. all[branch], 1, true))
			t.ok(w.chosen(), "something useful is chosen")
		end
		w.h:assertClean()
	end,
	["learn, queue, take back, and the light runs on when it is done"] = function(t)
		local w = boot({ motion = true })
		w.colony:set({ "sugar" }, 2e6)
		w.h:advance(0.5)
		w.open("bite_1")
		w.press("Learn")
		w.h:advance(0.5)
		t.ok(w.colony.data.research.active.bite_1, "the server has started it")
		t.eq(w.find("bite_1"):FindFirstChild("Bead", true) ~= nil, true, "a ring of beads counts down")
		w.h:fire(w.find("bite_2"), "Activated")
		w.h:advance(0.5)
		w.press("Queue")
		w.h:advance(0.5)
		t.eq(w.colony.data.research.queue, { "bite_2" })
		t.ok(w.find("UpNext").Visible)
		t.ok(w.find("bite_2"):FindFirstChild("Place", true).Visible)
		w.press("Remove from queue")
		w.h:advance(0.5)
		t.eq(#w.colony.data.research.queue, 0)
		t.eq(w.find("UpNext").Visible, false)
		w.press("Learning_bite_1")
		t.eq(w.chosen(), "Sharper Mandibles")
		w.h:advance(40, 1 / 10)
		t.ok(w.colony.data.research.done.bite_1)
		t.eq(w.find("bite_1"):FindFirstChild("Bead", true), nil)
		t.eq(w.find("bite_1"):FindFirstChild("Chip", true).Visible, false)
		w.h:fire(w.find("bite_2"), "Activated")
		w.h:advance(0.5)
		w.press("Learn")
		w.h:assertClean()
	end,
	["a missing instinct is one press away"] = function(t)
		local w = boot()
		w.open("tarantula_pact")
		t.eq(w.chosen(), "Tarantula Pact")
		w.press("Needs Mantis Pact")
		t.eq(w.chosen(), "Mantis Pact")
		w.press("Needs Crushing Jaws")
		t.eq(w.chosen(), "Crushing Jaws")
		local middle = w.find("Tree").AbsolutePosition + w.find("Tree").AbsoluteSize / 2
		t.ok((w.spot("bite_3") - middle).Magnitude < 350, "and the view goes there")
		w.press("Dismiss")
		t.eq(w.chosen(), nil)
		w.h:assertClean()
	end,
	["a controller walks from chamber to chamber, moves and zooms the nest"] = function(t)
		local w = boot({ motion = true })
		w.h.lastInputType = Enum.UserInputType.Gamepad1
		w.open("bite_1")
		local Gui = w.h:service("GuiService")
		w.h:fire(w.find("bite_3"), "SelectionGained")
		w.h:advance(1.5, 1 / 60)
		local middle = w.find("Tree").AbsolutePosition + w.find("Tree").AbsoluteSize / 2
		t.ok((w.spot("bite_3") - middle).Magnitude < 350, "the view follows")
		w.h:fire(w.find("bite_1"), "Activated")
		w.h:advance(0.2, 1 / 60)
		t.ok(Gui.SelectedObject:IsDescendantOf(w.find("Card")), "straight to the button")
		w.h:advance(1, 1 / 60)
		local before, zoom = w.view()
		w.h:input(Enum.KeyCode.Thumbstick2, "Change", V3.new(1, 0, 0))
		w.h:advance(0.3, 1 / 60)
		w.h:input(Enum.KeyCode.Thumbstick2, "Change", V3.new(0, 0, 0))
		t.ok(w.view().X < before.X - 60, "the right stick moves it")
		w.h:input(Enum.KeyCode.ButtonL2, "Begin")
		w.h:advance(1, 1 / 60)
		local _, wider = w.view()
		t.ok(wider < zoom, "the trigger zooms")
		t.ok(w.find("Tree"), "and does not open the window anew")
		w.h:assertClean()
	end,
	["closing it leaves nothing behind, not even half way through the show"] = function(t)
		for _, motion in { true, false } do
			local w = boot({ motion = motion })
			local h = w.h
			local input = h:service("UserInputService")
			local function held()
				local n = #h.actions
				for _, name in { "InputBegan", "InputChanged", "InputEnded", "WindowFocusReleased" } do
					local signal = input[name]
					n += if signal.handlers then #signal.handlers else 0
				end
				return n
			end
			local before = held()
			for _, wait in { 0.05, 0.4, 2 } do
				w.Bridge.open:Fire("research", "bite_2")
				h:advance(wait, 1 / 30)
				t.ok(held() > before)
				h:input(MOUSE, "Begin", V3.new(900, 500, 0)) -- the mouse is still down when it closes
				w.Bridge.open:Fire(nil)
				h:advance(1, 1 / 30)
				h:input(MOVE, "Change", V3.new(700, 300, 0))
				t.eq(held(), before)
				t.eq(#w.windows:GetDescendants(), 2)
			end
			h:assertClean()
		end
	end,
}
