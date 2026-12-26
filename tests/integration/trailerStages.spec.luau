-- The trailer's scenes: the base stands, and every scene shows what it should.
local Harness = require("../harness")

local function boot(studio, marked)
	local h = Harness.new({ motion = true })
	h.studio = studio
	local yard = h:service("Workspace")
	if marked then
		yard:SetAttribute("Trailer", true)
	end
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Star", 7)
	h:advance(0.5)
	h:runScripts("client", p)
	h:advance(0.5)
	return h, p, yard
end

return {
	["every building of the base has its place"] = function(t)
		local h, p, yard = boot(true, true)
		yard:SetAttribute("TrailerStage", "crumb")
		h:advance(12)
		local Base = h:serverModule("Services/TrailerService/Base")
		local colonies = h:serverModule("Services/ColonyService")
		for _, colony in { colonies.get(p), colonies.bySlot("2") } do
			local wanted, there = {}, {}
			for _, spot in Base.list do
				wanted[spot.id] = (wanted[spot.id] or 0) + 1
			end
			for _, b in colony.data.buildings do
				there[b.id] = (there[b.id] or 0) + 1
			end
			for id, n in wanted do
				t.eq(there[id], n, id)
			end
		end
		h:assertClean()
	end,

	["every scene can be staged, one after the other"] = function(t)
		local h, p, yard = boot(true, true)
		local colony = h:serverModule("Services/ColonyService").get(p)
		local World = h:serverModule("World")
		local function film(scene, look)
			yard:SetAttribute("TrailerStage", scene)
			local seen, waited = false, 0
			repeat
				local filming = p.PlayerGui:FindFirstChild("Trailer")
				h:advance(if filming then 0.1 else 0.3, if filming then 1 / 30 else 0.1)
				waited += if filming then 0.1 else 0.3
				if p.PlayerGui:FindFirstChild("Trailer") then
					seen = (look and look()) or seen
				end
			until not yard:GetAttribute("TrailerStage") or waited > 240
			t.ok(waited < 240, scene .. " ends")
			h:advance(1, 1 / 30)
			t.eq(p.PlayerGui:FindFirstChild("Trailer"), nil, scene .. " tidies up")
			t.eq(yard:GetAttribute("FilmRate"), 1)
			t.ok(not look or seen, scene .. " shows what it should")
		end
		local function built()
			local n = 0
			for _, b in colony.data.buildings do
				n += if b.built then 1 else 0
			end
			return n
		end
		for _, opening in { "crumb_reveal", "crumb_giant" } do
			film(opening, function()
				local walkers = yard:FindFirstChild("Trailer")
				return walkers and #walkers:GetDescendants() > 5
			end)
		end
		film("build", function()
			return built() >= 20
		end)
		for _, scene in { "tree_colony", "tree_swarm" } do
			film(scene, function()
				local gui = p.PlayerGui:FindFirstChild("TrailerTree")
				return gui and gui.Enabled and gui:FindFirstChild("Window2", true) ~= nil
			end)
		end
		film("storm", function()
			local storm = yard:FindFirstChild("Storm")
			return storm and #storm:GetDescendants() > 200
		end)
		for scene, id in { race = "ant_race", catch = "leaf_catch", dash = "tunnel_dash" } do
			local rules = h:shared("Logic/Games/" .. id, h:env("client", p))
			local step = rules.step
			film(scene, function()
				local slate = p.PlayerGui.Trailer:FindFirstChildWhichIsA("Frame")
				return yard:FindFirstChild("MiniGame") and p.PlayerGui.MiniGame.Enabled and not slate.Visible
			end)
			t.eq(rules.step, step, id .. " has its rules back")
		end
		film("collect", function()
			return p.PlayerGui.Hud.Enabled
		end)
		film("send", function()
			return p.PlayerGui.Hud.Enabled
		end)
		film("attack", function()
			for _, army in colony.data.armies do
				if army.target then
					return p.PlayerGui.Hud.Enabled
				end
			end
			return false
		end)
		film("watch", function()
			return colony.data.spells.cast > 0 and p.PlayerGui.ContextBar.Enabled
		end)
		film("prestige", function()
			local gold = yard:FindFirstChild("Prestige")
			return gold and #gold:GetDescendants() > 150
		end)
		film("arena", function()
			return yard:FindFirstChild("Trial") and p.PlayerGui.Trial.Enabled
		end)
		film("clash", function()
			return World.root.territories["stump_" .. colony.slot].contested
		end)
		film("flag", function()
			return World.root.territories["stump_" .. colony.slot].owner == colony.id
		end)
		film("market", function()
			return World.root.nightMarket.open
		end)
		film("trial", function()
			local arena = yard:FindFirstChild("Trial")
			return arena and #arena:GetDescendants() > 200 and p.PlayerGui.Trial.Enabled
		end)
		film("boss", function()
			return World.root.boss ~= nil
		end)
		t.eq(World.root.boss, nil, "the last blow fell")
		h:assertClean()
	end,
}
