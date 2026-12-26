-- lune run tools/preview/ui/walk <out dir> [WxH[t]] [bare, or a pattern of step names, or "colony"] [a lesson from Config/Walkthroughs]
-- "colony": no tutorial, but a grown base with labels, glow and hotbar, from several places.
-- Plays the first minutes for real, server and client together in the real yard, the way someone would who does what the
-- screen asks. Writes what is on the screen at every step (<n>_<step>.ui.json), the yard behind it (.world.json), the
-- camera (.camera) and every word that can be read (.txt). tools/preview/ui/walk.sh turns that into pictures.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Harness = require("../../../tests/harness")
local stall = require("../../../tests/support/stall")
local arrange = require("../../../tests/support/layout")
local visit = require("./tree")(Harness)
local V2, V3 = roblox.Vector2, roblox.Vector3

local out = process.args[1]
local wide, high, touch = (process.args[2] or "812x375t"):match("(%d+)x(%d+)(t?)")
wide, high, touch = tonumber(wide), tonumber(high), touch == "t"
local only = process.args[3]
local lesson = process.args[4]
fs.writeDir(out)

local h = Harness.new({
	fresh = lesson == nil,
	motion = true,
	world = true,
	bots = false,
	viewport = V2.new(wide, high),
})
local input = h:service("UserInputService")._props
input.TouchEnabled, input.MouseEnabled, input.KeyboardEnabled = touch, not touch, not touch
h:runScripts("server")
h:advance(0.1)
local p = h:join("Maple", 7)
h:advance(0.5)
if lesson then
	h:settle(p)
	local colony = h:serverModule("Services/ColonyService").get(p)
	colony:set({ "sugar" }, 40000)
	colony.data.stats.earn = 1e7
	for _, b in { { "crumb_pile", 26, 26 }, { "seed_cache", 34, 26 }, { "egg_chamber", 26, 36 } } do
		colony:set({ "inventory", b[1] }, 1)
		h:request(p, "Place", b[1], b[2], b[3], 0)
		h:advance(1.1)
	end
end
local env = h:env("client", p)
local sheets = h:shared("Config/Pictures", env).sheets
for i in sheets do
	sheets[i] = i -- as if they were uploaded
end
h:runScripts("client", p)
local function client(path)
	return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
end
local State, Facts, Guide = client("State"), client("UI/Facts"), client("UI/Guide")
local camera = h:service("Workspace").CurrentCamera
local slot = "1"
local function step()
	return Facts.tutorial(State.me, State.world, slot)
end

local take = require("./live")(visit, h, p, env, out, wide, high, touch)
local count = 0
local function shot(name)
	count += 1
	local id = string.format("%02d_%s", count, name)
	print(string.format("%5.1f s  %s", h.time, id))
	if only and (only == "bare" or not id:find(only)) then
		return
	end
	take(id)
end

---------------------------------------------------------------- playing

local function settle(seconds) -- lets the interface come to rest, with everything where it would be
	for _ = 1, 3 do
		arrange(h, p)
		h:advance(seconds / 3, 1 / 30)
	end
end
local function colony()
	local own = h:serverModule("Services/ColonyService").get(p)
	own:set({ "settings", "tutorial" }, 100)
	own:set({ "sugar" }, 2e6)
	own:set(
		{ "inventory" },
		{ crumb_pile = 2, egg_chamber = 1, soldier_den = 3, granary = 1, thorn_wall = 2, daisy = 1 }
	)
	local Building = h:serverModule("Services/BuildingService")
	local Grid = h:shared("Logic/Grid")
	for x = 0, Grid.CHUNKS - 1 do
		for z = 0, Grid.CHUNKS - 1 do
			Building.openLand(own, x, z)
		end
	end
	local byId = h:shared("Config/Buildings").byId
	for row, ids in
		{
			{ "crumb_pile", "seed_cache", "clay_pit", "leaf_station", "crumb_pile", "larva_nook" },
			{ "aphid_ranch", "honeypot_vault", "seed_mill", "granary", "seed_mill", "soldier_den" },
			{ "aphid_ranch", "clay_pit", "seed_cache", "honeypot_vault", "nursery", "nursery" },
			{ "nursery", "nursery", "nursery", "nursery", "nursery", "nursery" },
		}
	do
		for i, id in ids do
			own:set({ "inventory", id }, 1)
			local made = Building.digWild(own, id, 4 + i * 12, 16 + row * 14, 0, 1)
			if not made then
				print("no room for " .. id)
			end
		end
	end
	for _, b in own.data.buildings do
		b.work = 0
	end
	h:serverModule("Bus").modifiers:Fire(own)
	h:advance(40, 1 / 10)
	Building.finishDigging(own)
	h:advance(4, 1 / 10)
	local output = State.me.derived.output
	local turn = 0
	for uid, b in own.data.buildings do
		local o = output[uid]
		if o and byId[b.id].material then
			turn += 1
			own:set({ "buildings", uid, "stored" }, o.cap * ({ 0.3, 0.85, 1, 0.1 })[turn % 4 + 1])
		elseif b.id == "granary" then
			own:set({ "buildings", uid, "goods" }, { crumbs = 420, seeds = 90 })
		end
	end
	h:advance(1, 1 / 10)
	local home = h:shared("Config/Territories", env).plotCFrame(1)
	for name, view in
		{
			near = { V3.new(0, 16, 30), V3.new(8, 3, -12) },
			walk = { V3.new(-10, 26, 84), V3.new(4, 0, 0) },
			far = { V3.new(-30, 60, 230), V3.new(0, 0, 0) },
			table = { V3.new(0, 370, 200), V3.new(0, 0, 0) },
		}
	do
		camera.CFrame = roblox.CFrame.lookAt(home * view[1], home * view[2])
		settle(1.5)
		camera.CFrame = roblox.CFrame.lookAt(home * view[1], home * view[2])
		h:advance(0.6, 1 / 30)
		shot(name)
	end
	-- move mode, seen from where one walks
	local Bridge = h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", env)
	Bridge.hammer:Fire(true)
	for name, view in
		{
			move = { V3.new(-10, 30, 90), V3.new(4, 0, 0) },
			move_far = { V3.new(-30, 60, 230), V3.new(0, 0, 0) },
		}
	do
		camera.CFrame = roblox.CFrame.lookAt(home * view[1], home * view[2])
		settle(1.5)
		camera.CFrame = roblox.CFrame.lookAt(home * view[1], home * view[2])
		h:advance(0.6, 1 / 30)
		shot(name)
	end
	Bridge.hammer:Fire(false)
end
if only == "colony" then
	only = nil
	h:advance(14, 1 / 10)
	return colony()
end
local function dismiss(dialog)
	for _, d in dialog:GetDescendants() do
		if d:IsA("TextButton") then
			h:fire(d, "Activated")
		end
	end
end
if lesson then
	h:advance(6, 1 / 30)
	if lesson == "outpost" then -- an army that can win
		local own = h:serverModule("Services/ColonyService").get(p)
		for i = 0, 1 do
			own:set({ "inventory", "bullet_den" }, 1)
			h:serverModule("Services/BuildingService").digWild(own, "bullet_den", 26 + i * 24, 20, 0, 1)
		end
		h:serverModule("Services/BuildingService").finishDigging(own)
		h:advance(30, 1 / 10)
	end
	client("Bridge").walk:Fire(lesson)
	local said, waited = "", 0
	while waited < 120 do
		settle(2)
		waited += 1
		local screen = p.PlayerGui:FindFirstChild("Guide")
		local card = screen and screen.Root:FindFirstChild("Hint")
		local text = if card and card.Visible then card:FindFirstChild("Words", true).Text else ""
		if text ~= "" and text ~= said then
			if said == "" then
				settle(1) -- the first card is on its way
			end
			said = text
			shot(lesson)
			print("  " .. text)
		end
		for _, child in p.PlayerGui.Overlay.Root:GetChildren() do
			if child:IsA("TextButton") and child.Modal then
				h:fire(child, "Activated")
				settle(1)
				dismiss(child)
			end
		end
		local action = card and card:FindFirstChild("Action", true)
		if Guide.aimed then
			h:fire(Guide.find(Guide.aimed), "Activated")
		elseif action and action.Visible then
			h:fire(action, "Activated")
		end
		if State.me.settings.walksDone and State.me.settings.walksDone ~= "" then
			break
		end
	end
	for _, e in h.errors do
		print(e)
	end
	return
end
h:advance(2.6, 1 / 30)
shot("loading")
h:advance(2.35, 1 / 30)
shot("loading_melts")
for _, at in { 1.2, 2.2, 2.6 } do
	h:advance(at, 1 / 30)
	shot("film")
end
h:advance(1.1, 1 / 30)
shot("film_ends")

local function press(target)
	h:fire(target, "MouseButton1Down")
	h:fire(target, "MouseButton1Up")
	h:fire(target, "Activated")
end
local last, scene = "", ""
local spots = { { 28, 2 }, { 28, 12 }, { 40, 2 }, { 40, 14 }, { 16, 2 }, { 16, 14 } }
local started = h.time
while h.time - started < 200 do
	local now = step()
	if not now then
		break
	end
	settle(1.5)
	now = step()
	if not now then
		break
	end
	local dialog = p.PlayerGui.Overlay:FindFirstChild("Dialog", true)
	local aimed = Guide.aimed
	local name = now.key
		.. (
			if dialog
				then "_dialog"
				elseif aimed == "confirm" or now.place and not aimed then "_place"
				elseif aimed and aimed:find("^buy:") or aimed == "sellAll" then "_window"
				elseif aimed == "home" then "_home"
				elseif p.PlayerGui:FindFirstChild("ContextBar") and now.key == "march" then (if now.text:find(
						"You won"
					)
					then "_won"
					elseif now.text:find("More bugs") then "_more"
					else "_watch")
				else ""
		)
	if name ~= last then
		last = name
		if now.point and not aimed then -- it is on its way
			settle(1)
		end
		shot(name)
	end
	if dialog then
		for _, d in dialog:GetDescendants() do
			if d:IsA("TextButton") then
				h:fire(d, "Activated")
			end
		end
	elseif now.answer then
		if now.key == "still" and scene ~= "asked" then
			scene = "asked"
			press(Guide.find("answer:forager"))
			settle(0.9)
			shot("still_wrong_answer")
		end
		press(Guide.find("answer:" .. now.answer))
		settle(0.3)
		shot(now.key .. "_right_answer")
	elseif now.hold then
		h:fire(Guide.find("action"), "MouseButton1Down")
		h:advance(0.6, 1 / 30)
		shot("done_holding")
		h:advance(0.7, 1 / 30)
	elseif now.show then
		press(Guide.find("action"))
	elseif aimed then
		press(Guide.find(aimed))
	elseif now.open and not p.PlayerGui.Windows.Root:FindFirstChild("Panel") then
		stall(h, env, p)
	elseif now.place then -- a mouse has no button for it, it clicks on the spot
		local at = table.remove(spots, 1)
		h:request(p, "Place", now.place, at[1], at[2], 0)
	elseif now.key == "collect" then
		h:fire(p.PlayerGui:FindFirstChild("Collect", true), "Activated")
	end
end
settle(2)
shot("free")
for _, e in h.errors do
	print(e)
end
