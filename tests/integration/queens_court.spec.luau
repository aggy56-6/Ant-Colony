-- Who wears a crown is known to everybody and stands at her Queen's Court; and the queens screen shows them alive.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local V, C = roblox.Vector3, roblox.CFrame

local function boot()
	local h = Harness.new({ bots = false, motion = true })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Monarch", 42)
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
		client = client,
		State = client("State"),
		World = h:serverModule("World"),
		colony = h:serverModule("Services/ColonyService").get(p),
		camera = h:service("Workspace").CurrentCamera,
		folder = h:service("Workspace"):FindFirstChild("Queens"),
	}
	local Game, Grid = h:shared("Config/Game", env), h:shared("Logic/Grid", env)
	local ground = h:shared("Config/Territories", env).plotCFrame(tonumber(w.colony.slot))
	w.at = (ground * C.new(36 * Game.TILE - Grid.HALF, 0, 36 * Game.TILE - Grid.HALF)).Position
	function w.look(away)
		w.camera.CFrame = C.lookAt(w.at + V.new(0, 30, 0.01 + (away or 0)), w.at)
		h:advance(1.5, 1 / 30)
	end
	-- crowns can be given to anybody, thrones too
	function w.crown(...)
		w.colony:set({ "queens", "equipped" }, {})
		w.colony:setSource("test", { { stat = "queen.slots", op = "add", value = 5 } })
		for _, id in { ... } do
			w.colony:set({ "queens", "owned", id }, 1)
			local ok, why = h:request(p, "EquipQueen", id, true)
			assert(ok, why)
			h:advance(0.5)
		end
	end
	function w.court()
		w.World.set({ "plots", w.colony.slot, "buildings" }, {
			["900"] = { id = "queens_court", x = 34, z = 34, rot = 0, built = true },
		})
		h:advance(0.5)
	end
	return w
end

return {
	["a new queen's card closes with a tap beside it; one that asks something waits for the answer"] = function(
		t
	)
		local w = boot()
		local layer = w.player.PlayerGui.Overlay.Root
		local Reveal = w.client("UI/Reveal")
		local function play(more)
			local roll = { id = "clove", level = 1, amber = 10 }
			for k, v in more or {} do
				roll[k] = v
			end
			Reveal.play(layer, roll)
			w.h:advance(12)
			local result = t.ok(layer:FindFirstChild("Result", true), "the card")
			local shade = result.Parent
			w.h:fire(shade, "Activated")
			w.h:advance(0.5)
			return layer:FindFirstChild("Result", true) == nil
		end
		t.eq(play({ duplicate = true }), false)
		layer:FindFirstChild("Result", true).Parent:Destroy()
		t.eq(play(), true)
		w.h:assertClean()
	end,
	["the plot tells everybody who is crowned, and only when it changes"] = function(t)
		local w = boot()
		local plot = w.World.root.plots[w.colony.slot]
		t.eq(plot.queens, nil)
		w.crown("goldie", "breeze")
		t.eq(w.World.root.plots[w.colony.slot].queens, { "goldie", "breeze" })
		t.eq(w.State.world.plots[w.colony.slot].queens, { "goldie", "breeze" })
		local same = w.World.root.plots[w.colony.slot].queens
		w.colony:setSource("test2", { { stat = "income", op = "mult", value = 1.1 } })
		w.h:advance(5)
		t.ok(w.World.root.plots[w.colony.slot].queens == same, "sent again without need")
		t.ok(w.h:request(w.player, "EquipQueen", "goldie", false))
		t.ok(w.h:request(w.player, "EquipQueen", "breeze", false))
		w.h:advance(1)
		t.eq(w.State.world.plots[w.colony.slot].queens, nil)
		w.h:assertClean()
	end,
	["crowned queens stand at the court, move in view only, and leave with their crowns"] = function(t)
		local w = boot()
		w.crown("aurora", "clove", "cobble", "sage")
		w.look()
		t.eq(#w.folder:GetChildren(), 0, "no court, no queens")
		w.court()
		w.look()
		t.eq(#w.folder:GetChildren(), 3, "three places")
		local parts = 0
		for _, d in w.folder:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				t.ok((d.Position - w.at).Magnitude < 40, `{d.Name} is far from the court`)
			end
		end
		t.ok(parts <= 320, `{parts} parts`)

		local function moved()
			local before, n = {}, 0
			for _, d in w.folder:GetDescendants() do
				if d:IsA("BasePart") then
					before[d] = d.CFrame
				end
			end
			w.h:advance(0.7, 1 / 30)
			for d, cf in before do
				n += if d.CFrame ~= cf then 1 else 0
			end
			return n
		end
		t.ok(moved() > 50, "alive")
		w.camera.CFrame = C.lookAt(w.at + V.new(0, 10, 60), w.at + V.new(0, 10, 200))
		w.h:advance(0.5, 1 / 30)
		t.eq(moved(), 0, "behind the camera nobody moves")
		w.look()

		t.ok(w.h:request(w.player, "EquipQueen", "aurora", false))
		w.look()
		t.eq(#w.folder:GetChildren(), 3, "the fourth takes a place")
		w.look(400)
		t.eq(#w.folder:GetChildren(), 0, "far away nobody stands")
		w.look()
		t.eq(#w.folder:GetChildren(), 3)
		w.World.set({ "plots", w.colony.slot, "buildings" }, {})
		w.look()
		t.eq(#w.folder:GetChildren(), 0, "the court is gone")
		w.h:assertClean()
	end,
	["the crown brings a queen's card to life, and the list puts anybody on the stage"] = function(t)
		local w = boot()
		w.crown("goldie")
		w.colony:set({ "queens", "owned", "breeze" }, 1)
		local gui = w.player.PlayerGui
		-- how many model parts move beside or under the given ancestor
		local function moving(within, act)
			local before, n = {}, 0
			for _, d in within:GetDescendants() do
				if d:IsA("BasePart") then
					before[d] = d.CFrame
				end
			end
			w.h:advance(act or 0.6, 1 / 30)
			for d, cf in before do
				n += if d.CFrame ~= cf then 1 else 0
			end
			return n
		end
		local function card(title)
			for _, d in gui.Windows:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == title then
					return d.Parent
				end
			end
			error("no card " .. title)
		end
		local Queens = w.h:shared("Config/Queens").byId
		local function title(id)
			return `{Queens[id].name}, {Queens[id].title}`
		end
		local open = w.client("Bridge").open
		open:Fire("queens", "queens")
		w.h:advance(1)
		t.ok(moving(card(title("goldie"))) > 40, "the crowned one is alive")
		t.eq(moving(card(title("breeze"))), 0, "the others are pictures")
		t.ok(w.h:request(w.player, "EquipQueen", "goldie", false))
		t.ok(w.h:request(w.player, "EquipQueen", "breeze", true))
		w.h:advance(0.3)
		t.eq(moving(card(title("goldie"))), 0)
		t.ok(moving(card(title("breeze"))) > 40)

		open:Fire("queens", "court")
		w.h:advance(1)
		local function find(name)
			for _, d in gui.Windows:GetDescendants() do
				if d.Name == name and d:IsA("TextButton") then
					return d
				end
			end
			return nil
		end
		local stage = find("Poke").Parent
		t.eq(find("sage"), nil, "the rarities first")
		w.h:fire(find("Epic"), "Activated")
		w.h:advance(0.2)
		local list = t.ok(find("sage"), "her rarity shows her")
		local function named()
			for _, d in stage.Page:GetDescendants() do
				if d.Name == "Title" then
					return d.Text
				end
			end
			return nil
		end
		t.eq(named(), Queens.breeze.title, "the reigning queen has the stage")
		w.h:fire(list, "Activated")
		w.h:advance(0.2)
		t.eq(named(), Queens.sage.title)
		t.ok(moving(stage) > 40)
		w.h:fire(stage.Poke, "Activated")
		t.ok(moving(stage) > 40)
		w.h:assertClean()
	end,
	["with nobody crowned the guests take turns on the stage"] = function(t)
		local w = boot()
		w.client("Bridge").open:Fire("queens", "court")
		w.h:advance(1)
		local function guests()
			local out = {}
			for _, d in w.player.PlayerGui.Windows:GetDescendants() do
				if d.Name == "Guest" then
					table.insert(out, d)
				end
			end
			return out
		end
		local first = guests()[1]
		w.h:advance(9)
		t.eq(#guests(), 1)
		t.ok(first ~= guests()[1], "nobody came after the first")
		w.h:assertClean()
	end,
}
