-- The mound behind a player's base grows with their buildings, for everybody to see.
local Harness = require("../harness")

local function boot(settled, motion)
	local h = Harness.new({ bots = false, motion = motion ~= false })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Maple", 7)
	h:advance(0.5)
	if settled then
		h:settle(p)
	end
	h:runScripts("client", p)
	h:advance(12, 1 / 10)
	local env = h:env("client", p)
	local Colonies, World = h:serverModule("Services/ColonyService"), h:serverModule("World")
	local Bridge = h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", env)
	local g = { h = h, env = env, p = p, World = World, Bridge = Bridge, toasts = {} }
	g.mounds = h:find("StarterPlayer/StarterPlayerScripts/Client/World/ColonyMounds", env)
	g.config = h:shared("Config/MoundGrowth", env)
	Bridge.toast:Connect(function(_, text)
		if text:find("mound grew") then
			table.insert(g.toasts, text)
		end
	end)
	g.slot = Colonies.get(p).slot
	-- `n` finished buildings on a plot, and two sites that count for nothing yet
	function g.build(slot, n)
		local all = {}
		for i = 1, n + 2 do
			all["t" .. i] = {
				id = "crumb_pile",
				x = i % 10 * 6,
				z = i // 10 * 6,
				rot = 0,
				built = i <= n,
			}
		end
		World.set({ "plots", slot, "buildings" }, all)
	end
	function g.pieces(slot)
		local own = {}
		for _, child in h:service("Workspace"):GetChildren() do
			if child.Name:find("^ColonyMound%d") and child:GetAttribute("Slot") == slot then
				table.insert(own, child)
			end
		end
		return own
	end
	return g
end

return {
	["it has a stage for every number in the config"] = function(t)
		local h = Harness.new()
		local env = h:env("client", h:join("Preview", 1))
		local at = h:shared("Config/MoundGrowth", env).at
		local Model = h:shared("Models/ColonyMound", env)
		local Territories, Layout = h:shared("Config/Territories", env), h:shared("Models/World/Layout", env)
		t.eq(#at, Model.STAGES)
		t.eq(#Model.TOP, Model.STAGES)
		local total = 0
		for stage = 1, #at do
			t.ok(stage == 1 or at[stage] > at[stage - 1])
			local piece = Model.build(stage, env.genv.Color3.fromRGB(70, 74, 90))
			piece:PivotTo(Layout.mound(1))
			local top = 0
			for _, part in piece:GetDescendants() do
				if part:IsA("BasePart") then
					total += 1
					t.ok(part.Anchored and not (part.CanCollide or part.CanQuery or part.CanTouch))
					local p = Territories.plotCFrame(1):ToObjectSpace(part.CFrame)
					local deep = math.abs(p.RightVector.Z) * part.Size.X
						+ math.abs(p.UpVector.Z) * part.Size.Y
						+ math.abs(p.LookVector.Z) * part.Size.Z
					t.ok(p.Position.Z - deep / 2 > Layout.PLOT_HALF, `stage {stage} reaches the plot`)
					top = math.max(top, part.Position.Y + part.Size.Y / 2)
				end
			end
			t.ok(math.abs(top - Model.TOP[stage]) < 3, `stage {stage} is {top} high`)
		end
		t.ok(total < 190, `{total} parts for a full-grown one`)
	end,
	["it grows with finished buildings, and its owner hears of it once"] = function(t)
		local g = boot(true)
		local h, slot = g.h, g.slot
		g.build(slot, 4)
		h:advance(3, 1 / 30)
		t.eq(#g.pieces(slot), 1)
		g.build(slot, 5)
		h:advance(0.3, 1 / 30)
		t.ok(g.pieces(slot)[2]:GetPivot().Position.Y < -1, "it comes up out of the mound")
		h:advance(3, 1 / 30)
		t.eq(#g.pieces(slot), 2)
		t.eq(table.concat(g.toasts, "|"), "Your mound grew! 5 buildings")
		local home = h:shared("Models/World/Layout", g.env).mound(tonumber(slot))
		for _, piece in g.pieces(slot) do
			t.ok((piece:GetPivot().Position - home.Position).Magnitude < 0.01, "it has come all the way up")
		end

		g.World.set({ "plots", slot, "buildings", "t1", "x" }, 60) -- moved
		h:advance(1, 1 / 30)
		t.eq(#g.pieces(slot), 2)
		g.build(slot, 4) -- one goes to the Stash and comes back
		h:advance(10, 1 / 10)
		t.eq(#g.pieces(slot), 2, "nothing shrinks for that")
		g.build(slot, 5)
		h:advance(30, 1 / 10)
		t.eq(#g.pieces(slot), 2)
		g.build(slot, 4) -- sold for good
		h:advance(g.config.KEEP + 4, 1 / 10)
		t.eq(#g.pieces(slot), 1)
		g.build(slot, 5)
		h:advance(3, 1 / 30)
		t.eq(#g.pieces(slot), 2)
		t.eq(#g.toasts, 1, "the same stage is no news twice")

		g.World.set({ "plots", slot, "color" }, 5)
		h:advance(1, 1 / 30)
		t.eq(#g.pieces(slot), 2)

		g.build(slot, 40)
		h:advance(3, 1 / 30)
		t.eq(#g.pieces(slot), 5)
		t.eq(#g.toasts, 2)
		g.World.set({ "plots", slot, "buildings" }, {}) -- a prestige
		g.World.set({ "plots", slot, "prestige" }, 1)
		h:advance(3, 1 / 30)
		t.eq(#g.pieces(slot), 1, "at once")
		g.build(slot, 5)
		h:advance(3, 1 / 30)
		t.eq(#g.toasts, 3, "and it all counts again")
		h:assertClean()
	end,
	["others' mounds grow without a word, wild ones and empty plots have none"] = function(t)
		local g = boot(true)
		local other, wild = tostring(tonumber(g.slot) % 6 + 1), tostring((tonumber(g.slot) + 1) % 6 + 1)
		g.World.set({ "plots", other, "owner" }, "4711")
		g.build(other, 20)
		g.World.set({ "plots", wild, "wild" }, true)
		g.World.set({ "plots", wild, "owner" }, "wild_9")
		g.build(wild, 20)
		g.h:advance(2, 1 / 30)
		t.eq(#g.pieces(other), 4)
		t.eq(#g.pieces(wild), 0)
		t.eq(#g.toasts, 0)
		g.World.set({ "plots", other }, { land = {}, buildings = {} })
		g.h:advance(1, 1 / 30)
		t.eq(#g.pieces(other), 0)
	end,
	["it says nothing during the tutorial and waits for a film to end"] = function(t)
		local g = boot(false)
		g.build(g.slot, 5)
		g.h:advance(3, 1 / 30)
		t.eq(#g.pieces(g.slot), 2)
		t.eq(#g.toasts, 0)
		local colony = g.h:serverModule("Services/ColonyService").get(g.p)
		colony:set({ "settings", "tutorial" }, 100)
		g.h:advance(1, 1 / 10)
		t.eq(#g.toasts, 0)
		g.Bridge.cinema:Fire(true)
		g.build(g.slot, 10)
		g.h:advance(5, 1 / 10)
		t.eq(#g.pieces(g.slot), 2)
		g.Bridge.cinema:Fire(false)
		g.h:advance(4, 1 / 10)
		t.eq(#g.pieces(g.slot), 3)
		t.eq(#g.toasts, 1)
	end,
	["with reduced motion it simply stands there"] = function(t)
		local g = boot(true, false)
		g.build(g.slot, 10)
		g.h:advance(0.2, 1 / 30)
		local home = g.h:shared("Models/World/Layout", g.env).mound(tonumber(g.slot))
		t.eq(#g.pieces(g.slot), 3)
		for _, piece in g.pieces(g.slot) do
			t.ok((piece:GetPivot().Position - home.Position).Magnitude < 0.01)
		end
		t.eq(#g.toasts, 1)
	end,
}
