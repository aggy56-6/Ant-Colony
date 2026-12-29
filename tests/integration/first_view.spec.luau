-- What a new player can see on a phone in the first minutes: the fight, the building in the hand and the window a step is
-- about stay clear of the card, nothing points at what is not there yet, and nothing else asks for attention.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local arrange = require("../support/layout")
local V2, V3, Enum = roblox.Vector2.new, roblox.Vector3.new, roblox.Enum
local PHONES = { V2(874, 402), V2(667, 375), V2(375, 667), V2(390, 844) }
local BUTTONS = { x = 0, y = 0, w = 164, h = 58 } -- Roblox's own, at the top left

local function boot(options)
	options.fresh, options.bots = true, false
	local h = Harness.new(options)
	local input = h:service("UserInputService")._props
	input.TouchEnabled, input.MouseEnabled, input.KeyboardEnabled = true, false, false
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Jimmy", 7)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	colony.data.stats.play = 60 -- no film
	if options.before then
		options.before(colony, h, p)
	end
	h:runScripts("client", p)
	h:advance(3.4, 1 / 20)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	local w = {
		h = h,
		player = p,
		colony = colony,
		gui = p.PlayerGui,
		size = options.viewport,
		camera = h:service("Workspace").CurrentCamera,
		client = client,
		State = client("State"),
		Bridge = client("Bridge"),
		Guide = client("UI/Guide"),
	}
	function w.step()
		return client("UI/Facts").tutorial(w.State.me, w.State.world, "1")
	end
	function w.card()
		local root = w.gui:FindFirstChild("Guide") and w.gui.Guide.Root:FindFirstChild("Hint")
		return if root and root.Visible then root else nil
	end
	function w.words()
		local card = w.card()
		return if card then card.Plate.Words.Text else nil
	end
	function w.press(name)
		h:fire(assert(w.Guide.find(name), name), "Activated")
	end
	return w
end
local function box(inst)
	local at, size = inst.AbsolutePosition, inst.AbsoluteSize
	return { x = at.X, y = at.Y, w = size.X, h = size.Y }
end
local function meet(a, b)
	return a.x < b.x + b.w - 1 and b.x < a.x + a.w - 1 and a.y < b.y + b.h - 1 and b.y < a.y + a.h - 1
end
local function show(b)
	return string.format("%.0f,%.0f %.0fx%.0f", b.x, b.y, b.w, b.h)
end
-- A colony that has everything up to `soldiers` or up to the first haul.
local function built(ids)
	return function(colony, h)
		colony.data.claims.welcome = #ids > 2
		colony.data.stats.earn = if #ids > 2 then 200 else 0
		colony:set({ "inventory", "crumb_pile" }, nil)
		for i, id in ids do
			colony:set({ "buildings", tostring(700 + i) }, {
				id = id,
				x = 28,
				z = i * 10 - 8,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				worker = false,
			})
		end
		h:serverModule("Bus").buildingsChanged:Fire(colony)
		h:advance(if #ids > 2 then 25 else 1)
	end
end
local SOLDIERS = { "crumb_pile", "egg_chamber", "soldier_den" }

return {
	["the first fight lies in the clear part of the screen, and the words follow it"] = function(t)
		for _, size in PHONES do
			local w = boot({ viewport = size, before = built(SOLDIERS) })
			local h = w.h
			local Units = w.client("Controllers/UnitRenderer")
			local camp = h:shared("Config/Territories").byId.twig_1.position
			t.eq(w.step().key, "camp")
			h:advance(2)
			w.press("action")
			h:advance(1)
			local said, seen = {}, 0
			for _ = 1, 120 do
				local now = w.step()
				if now.key ~= "march" then
					break
				end
				h:advance(0.25, 1 / 20)
				local words = w.words()
				if w.step().key ~= "march" or not words then
					continue
				end
				if said[#said] ~= words then
					table.insert(said, words)
				end
				t.ok(not words:find("queen"), words)
				arrange(h, w.player)
				local card, skip = box(w.card()), box(w.gui.Guide.Root:FindFirstChild("Skip", true))
				local about = `{size}: {words}: card {show(card)}`
				t.ok(not meet(card, BUTTONS) and not meet(skip, BUTTONS), `{about} off Roblox's buttons`)
				t.ok(card.y >= 0 and card.y + card.h <= size.Y * 0.3, `{about} at the top edge`)
				t.ok(skip.x + skip.w <= size.X and card.x >= 0, `{about} skip {show(skip)}`)
				local close = false
				for _, u in Units.own("1") do
					local p = w.camera:WorldToScreenPoint(u.position)
					local dot = { x = p.X - 4, y = p.Y - 4, w = 8, h = 8 }
					t.ok(not meet(dot, card) and not meet(dot, skip), `{about} on a soldier at {show(dot)}`)
					close = close or (u.position - camp).Magnitude < 25
				end
				if close and now.key == "march" then
					seen += 1
					if seen > 8 then -- the view has arrived
						local p, there = w.camera:WorldToScreenPoint(camp)
						local bar = w.gui.ContextBar:FindFirstChild("Title", true)
						t.ok(
							there and p.Y > card.y + card.h + 20 and p.Y < size.Y * 0.7,
							`{about}: camp {p}, {bar}`
						)
						t.ok(math.abs(p.X - size.X / 2) < size.X * 0.2, `{about}: camp {p}`)
					end
				end
			end
			t.ok(seen > 8, "watched it")
			t.eq(said[1], "There they go! They run to the camp.")
			t.eq(said[2], "Now they fight! Beat all the bugs to take the camp.", table.concat(said, " | "))
			t.eq(said[3], "You won! Your flag goes up.", table.concat(said, " | "))
			t.ok(table.concat(said, " "):find("Reinforcements!", 1, true))
			h:assertClean()
		end
	end,

	["with the building in the hand there is only the strip and Build!, and the view finds it again after a walk"] = function(
		t
	)
		for _, size in PHONES do
			local w = boot({ viewport = size, motion = true })
			local h = w.h
			h:advance(1.5, 1 / 30)
			local Placement = w.client("Controllers/PlacementController")
			t.eq(Placement.mode(), "place")
			t.eq(w.gui.Hud.Enabled, false, "no hotbar behind Build!")
			h:service("GuiService").TopbarInset = roblox.Rect.new(170, 0, size.X, 58) -- the interface is made anew
			h:advance(1, 1 / 30)
			t.eq(w.gui.Hud.Enabled, false, "nor after that")
			arrange(h, w.player)
			local card = box(w.card())
			t.ok(card.y + card.h < size.Y * 0.27, `{size}: {show(card)}`)
			t.ok(not meet(card, { x = 0, y = 0, w = 170, h = 58 }), `{size}: {show(card)}`)
			local humanoid = w.player.Character:FindFirstChildOfClass("Humanoid")
			humanoid.MoveDirection = V3(0, 0, 1)
			h:advance(0.7, 1 / 30)
			t.eq(w.camera.CameraType, Enum.CameraType.Custom, "whoever walks has the view")
			humanoid.MoveDirection = V3(0, 0, 0)
			h:advance(2, 1 / 30)
			t.eq(w.camera.CameraType, Enum.CameraType.Scriptable, "whoever stands sees the building")
			local p, there = w.camera:WorldToScreenPoint(Placement.spot())
			t.ok(there and p.Y > card.y + card.h and p.Y < size.Y * 0.85, `{size}: {p}`)
			h:assertClean()
		end
	end,

	["in a window the strip leaves the title, the first row and the thing to press alone"] = function(t)
		for _, size in PHONES do
			for _, place in { "sell", "shop" } do
				local w = boot({
					viewport = size,
					before = function(colony, h, p)
						built(if place == "sell" then { "crumb_pile", "egg_chamber" } else SOLDIERS)(
							colony,
							h,
							p
						)
						if place == "sell" then
							colony:set({ "materials", "crumbs" }, 40)
						else
							colony.data.stats.capture, colony.data.settings.tutorial = 1, 50
							colony:set({ "sugar" }, 5000)
						end
					end,
				})
				local h = w.h
				t.eq(w.step().open, place)
				w.Bridge.open:Fire(place, w.step().tab)
				h:advance(1.5, 1 / 20)
				arrange(h, w.player)
				h:advance(0.5, 1 / 20)
				arrange(h, w.player)
				local name = t.ok(w.Guide.aimed, place)
				local card = box(t.ok(w.card()))
				local skip = box(w.gui.Guide.Root:FindFirstChild("Skip", true))
				local about = `{size} {place}: card {show(card)}, skip {show(skip)}`
				for _, own in { card, skip } do
					t.ok(not meet(own, BUTTONS), `{about} off Roblox's buttons`)
					t.ok(own.y > size.Y * 0.3, `{about} under the title and the first row`)
					t.ok(own.x >= 0 and own.x + own.w <= size.X and own.y + own.h <= size.Y, about)
					local press = box(w.Guide.looks(w.Guide.find(name)))
					t.ok(not meet(own, press), `{about} off {name} {show(press)}`)
				end
				t.eq(w.gui.Guide.Root.Hint.Tag.Visible, false, "no kind squeezed in at the side")
				h:assertClean()
			end
		end
	end,

	["light and arrow wait until a button has slid in"] = function(t)
		local w = boot({
			viewport = PHONES[1],
			motion = true,
			before = built({ "crumb_pile", "egg_chamber" }),
		})
		local h = w.h
		h:advance(1.5, 1 / 30)
		w.colony:set({ "materials", "crumbs" }, 40)
		local ring = w.gui.Guide.Root:FindFirstChild("Ring")
		local first
		for _ = 1, 60 do
			h:advance(1 / 30, 1 / 30)
			arrange(h, w.player)
			if w.Guide.aimed == "sell" and ring.Visible then
				first = first or box(w.Guide.find("sell"))
				break
			end
		end
		t.ok(first, "it is pointed at")
		h:advance(1.5, 1 / 30)
		arrange(h, w.player)
		local rest = box(w.Guide.find("sell"))
		t.ok(math.abs(first.y - rest.y) < 4, `pointed at {show(first)}, it comes to rest at {show(rest)}`)
		h:assertClean()
	end,

	["after buying, the game brings the player home without a word in between"] = function(t)
		local w = boot({
			viewport = PHONES[1],
			before = function(colony, h, p)
				built(SOLDIERS)(colony, h, p)
				colony.data.stats.capture, colony.data.settings.tutorial = 1, 50
				colony:set({ "sugar" }, 5000)
			end,
		})
		local h = w.h
		t.eq(w.step().key, "buyNext")
		w.player.Character:PivotTo(roblox.CFrame.new(0, 4, 0)) -- at the market
		w.Bridge.open:Fire("shop", "foragers")
		h:advance(1.5, 1 / 20)
		w.press(t.ok(w.Guide.aimed))
		local Placement = w.client("Controllers/PlacementController")
		local bought = 0
		for _ = 1, 120 do
			h:advance(1 / 20, 1 / 20)
			bought += if w.step().key == "placeNext" then 1 else 0
			if bought > 3 and Placement.mode() == nil then
				t.eq(w.words(), nil, "nothing to read on the way")
				t.eq(w.gui.Guide.Root.Ring.Visible, false, "and nothing to press")
			end
		end
		t.eq(Placement.mode(), "place", "home, with the building in the hand")
		t.ok(w.words():find("1 worker has no job. This forager gives it work!", 1, true), w.words())
		h:assertClean()
	end,

	["until the first lesson has ended nothing else asks for attention"] = function(t)
		local w = boot({
			viewport = PHONES[1],
			before = function(colony, h, p)
				built(SOLDIERS)(colony, h, p)
				h:shared("Config/GroupGift").GROUP = 77
				colony:derive("giftGroup", 77)
				colony:set({ "settings", "tutorial" }, 100)
			end,
		})
		local h = w.h
		h:advance(3)
		t.ok(w.colony.data.settings.walk:find("^b"), "the first lesson goes on")
		for _ = 1, 200 do
			h:advance(1, 0.5)
			for _, d in w.gui.Overlay:GetDescendants() do
				if d:IsA("TextLabel") then
					t.ok(not d.Text:find("gift") and not d.Text:find("Amber"), d.Text)
				end
			end
		end
		t.ok(w.colony.data.settings.walk:find("^b"), "still")
		t.eq(w.colony.data.derived.drop, nil, "no Amber")
		t.eq(h:service("Workspace"):FindFirstChild("GroupGift", true), nil, "nor the gift's keeper")
		-- put off: now they may come
		h:fire(w.gui.Guide.Root:FindFirstChild("Skip", true), "Activated")
		h:advance(60, 0.5)
		t.ok(w.colony.data.derived.drop, "the Amber was only late")
		t.ok(h:service("Workspace"):FindFirstChild("GroupGift", true), "and so was the gift")
		h:assertClean()
	end,

	["the card after the fight comes to rest whole, and the arrow and the frame wait for its button"] = function(t)
		for _, size in { PHONES[1], PHONES[3] } do
			local w = boot({ viewport = size, motion = true, before = built(SOLDIERS) })
			local h = w.h
			h:advance(2)
			w.press("action")
			for _ = 1, 400 do
				if w.step().key == "learn_conquered" then
					break
				end
				h:advance(0.1, 1 / 30)
			end
			t.eq(w.step().key, "learn_conquered")
			local guide, first, last = w.gui.Guide.Root, nil, nil
			for i = 1, 90 do
				arrange(h, w.player) -- in every frame, as Roblox does
				h:advance(1 / 30, 1 / 30)
				arrange(h, w.player)
				local button = w.Guide.find("action")
				if guide.Ring.Visible or guide.Arrow.Visible then
					local ring, own = box(guide.Ring), box(button)
					first = first or i
					local off = math.abs(ring.x + ring.w / 2 - own.x - own.w / 2)
						+ math.abs(ring.y + ring.h / 2 - own.y - own.h / 2)
					t.ok(off < 6, `{size}, frame {i}: frame {show(ring)}, button {show(own)}`)
					t.ok(own.y + own.h <= size.Y, `{size}, frame {i}: button {show(own)} is in view`)
				end
				last = box(t.ok(w.card()))
			end
			t.ok(first and first < 60, `{size}: pointed at from frame {first}`)
			t.ok(last.y > 0 and last.y + last.h <= size.Y, `{size}: the card rests at {show(last)}`)
			h:assertClean()
		end
	end,

	["the arrow to the card's button does not lie on the way out"] = function(t)
		for _, size in PHONES do
			local w = boot({ viewport = size, before = built(SOLDIERS) })
			w.h:advance(2)
			arrange(w.h, w.player)
			w.h:advance(0.3, 1 / 20)
			arrange(w.h, w.player)
			t.eq(w.Guide.aimed, "action")
			local guide = w.gui.Guide.Root
			local arrow, skip = box(guide.Arrow), box(guide:FindFirstChild("Skip", true))
			t.ok(
				guide.Arrow.Visible and not meet(arrow, skip),
				`{size}: arrow {show(arrow)}, skip {show(skip)}`
			)
			w.h:assertClean()
		end
	end,

	["the camp a beginner is sent to does not say it is safe"] = function(t)
		local w = boot({ viewport = PHONES[1], before = built(SOLDIERS) })
		t.ok(w.State.world.territories.twig_1.protectedUntil, "it is closed to others")
		local signs = {}
		for _, d in w.gui:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == "Acorn Camp" then
				for _, other in d.Parent:GetDescendants() do
					if other:IsA("TextLabel") then
						signs[other.Text] = true
					end
				end
			end
		end
		t.ok(signs["Acorn Camp"], "its sign")
		t.eq(signs["New here: safe for now"], nil)
		local camp = w.h:shared("Config/Territories").byId.twig_1.position
		for _, d in w.h:service("Workspace"):GetDescendants() do
			t.ok(d.Name ~= "Shield" or (d.Position - camp).Magnitude > 5, "no dome over the fight")
		end
		w.h:assertClean()
	end,
}
