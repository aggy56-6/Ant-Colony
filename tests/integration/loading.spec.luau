-- The loading screen: which picture somebody gets, and the name of the game that fills with light as it loads.
local Enum = require("@lune/roblox").Enum
local Harness = require("../harness")

local function server()
	local h = Harness.new({ fresh = true })
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function night(h, open)
	h:serverModule("World").set({ "nightMarket", "open" }, open)
end
-- Joins, and starts nothing but the loading screen.
local function visit(h, id)
	local p = h:join("Maple", id)
	h:_spawn(h:env("client", p).load(h:service("ReplicatedFirst"):FindFirstChild("Loading", true)))
	h:advance(0.6, 1 / 30)
	return p, p.PlayerGui.Loading
end
local function scene(gui)
	return gui.CanvasGroup.Scene:GetAttribute("Scene")
end
local function leave(h, p)
	h:advance(2)
	h:leave(p)
	h:advance(2)
end

return {
	["the first visit is to the tunnel, at night too; the moon is for who comes back at night"] = function(t)
		local h = server()
		night(h, true)
		local p, gui = visit(h, 7)
		t.eq(p:GetAttribute("Visit"), "first")
		t.eq(scene(gui), "Tunnel")
		leave(h, p)
		p, gui = visit(h, 7)
		t.eq(p:GetAttribute("Visit"), "night")
		t.eq(scene(gui), "Moonlight")
		leave(h, p)
		night(h, false)
		p, gui = visit(h, 7)
		t.eq(p:GetAttribute("Visit"), "day")
		t.eq(scene(gui), "Tunnel")
		h:assertClean()
	end,
	["until the server has said which visit it is there is only the name; then it is the tunnel for good"] = function(
		t
	)
		local h = Harness.new({ fresh = true })
		local p, gui = visit(h, 7)
		t.ok(gui:FindFirstChild("Title"))
		t.eq(scene(gui), nil)
		t.eq(gui.CanvasGroup.Cover.BackgroundTransparency, 0)
		h:advance(1.5, 1 / 30)
		t.eq(scene(gui), "Tunnel")
		t.eq(gui.CanvasGroup.Cover.BackgroundTransparency, 1)
		p:SetAttribute("Visit", "night")
		h:advance(0.5, 1 / 30)
		t.eq(scene(gui), "Tunnel", "no change of picture under anyone's eyes")
		h:assertClean()
	end,
	["the name fills from left to right, not to the end before the game is there, and is full when it goes"] = function(
		t
	)
		for _, still in { false, true } do
			local h = Harness.new({ fresh = true, motion = not still })
			h:service("GuiService")._props.ReducedMotionEnabled = still
			local p, gui = visit(h, 7)
			local fill = gui.Title.UIGradient
			local last = fill.Offset.X
			t.ok(last > -0.5 and last < 0)
			for _ = 1, 10 do
				h:advance(0.5, 1 / 30)
				t.ok(fill.Offset.X > last)
				last = fill.Offset.X
			end
			t.ok(last < 0.35, "still loading")
			p:SetAttribute("ClientReady", true)
			h:advance(0.1, 1 / 30)
			t.ok(fill.Offset.X >= 0.5, "full")
			h:advance(1, 1 / 30)
			t.eq(p.PlayerGui:FindFirstChild("Loading"), nil)
			h:assertClean()
		end
	end,
	["who taps it away early sees the name full before it is gone"] = function(t)
		local h = Harness.new({ fresh = true })
		local p, gui = visit(h, 7)
		p:SetAttribute("Returning", true)
		p:SetAttribute("ClientReady", true)
		h:advance(0.1, 1 / 30)
		h:input(Enum.UserInputType.Touch, "Begin")
		h:advance(0.35, 1 / 30)
		t.ok(gui.Title.UIGradient.Offset.X >= 0.5)
		t.ok(gui.Title.GroupTransparency < 0.7, "and still to be seen")
		t.near(gui.Title.GroupTransparency, gui.CanvasGroup.GroupTransparency, 1e-6)
		h:advance(1, 1 / 30)
		t.eq(p.PlayerGui:FindFirstChild("Loading"), nil)
		h:assertClean()
	end,
}
