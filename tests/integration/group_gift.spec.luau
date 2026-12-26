-- The gift beside the gate, for members of the game's Roblox group.
local Harness = require("../harness")
local GROUP = 77

local function boot(options)
	options = options or {}
	options.bots = false
	local h = Harness.new(options)
	h:shared("Config/GroupGift").GROUP = options.group or GROUP
	h.groups = {}
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function join(h)
	local p = h:join("Maple", 7)
	h:advance(1)
	h:settle(p)
	local c = h:serverModule("Services/ColonyService").get(p)
	c:set({ "settings", "tutorial" }, 100)
	h:advance(0.5)
	return p, c
end
local function walk(h, p, c)
	local CFrame = h:env("server").genv.CFrame
	local at = h:shared("Config/Territories").plotCFrame(tonumber(c.slot))
		* CFrame.new(h:shared("Config/GroupGift").AT)
	p.Character:PivotTo(at * CFrame.new(0, 3, -9))
end

return {
	["when it is ready again a card offers the way there"] = function(t)
		local h = boot()
		local p, c = join(h)
		h.groups["7:77"] = true
		h:runScripts("client", p)
		h:advance(3)
		c:set({ "groupGift", "readyAt" }, h.epoch + h.time + 3)
		p.Character:PivotTo(h:env("server").genv.CFrame.new(0, 4, 0))
		h:advance(1)
		local gui = p.PlayerGui
		local function card()
			local notice = gui:FindFirstChild("Notice")
			return notice and notice:FindFirstChild("GiftNotice", true)
		end
		t.eq(card(), nil)
		h:advance(33) -- the news of the Ant Games had its turn first
		h:fire(t.ok(card(), "the card"):FindFirstChild("Go", true), "Activated")
		h:advance(2)
		local at = h:shared("Config/Territories").plotCFrame(tonumber(c.slot))
			* h:shared("Config/GroupGift").AT
		t.ok((p.Character:GetPivot().Position - at).Magnitude < 16, "beside the gift")
		h:advance(1)
		t.eq(card(), nil)
		t.ok(h:request(p, "ClaimGroupGift"), "near enough to open it")
		h:assertClean()
	end,
	["five minutes to the first, half an hour to the next, and only beside it"] = function(t)
		local h = boot()
		local p, c = join(h)
		h.groups["7:77"] = true
		walk(h, p, c)
		t.eq(c.data.derived.giftGroup, GROUP)
		t.eq(h:request(p, "ClaimGroupGift"), false, "too soon")
		h:advance(301)
		p.Character:PivotTo(h:env("server").genv.CFrame.new(0, 4, 0))
		t.eq(h:request(p, "ClaimGroupGift"), false, "too far")
		h:advance(1.1)
		walk(h, p, c)
		local amber, sugar = c.data.amber, c.data.sugar
		local ok, got = h:request(p, "ClaimGroupGift")
		t.ok(ok, got)
		t.ok(got.first)
		t.eq(c.data.amber, amber + 75)
		t.ok(c.data.sugar >= sugar + 5000)
		t.eq(c.data.inventory.pebble_mine, 1)
		t.eq(c.data.kept.pebble_mine, 1, "prestige leaves it")
		t.ok(c.data.boosts.sugar)
		h:advance(1.1)
		t.eq(h:request(p, "ClaimGroupGift"), false, "once")
		h:advance(1800)
		walk(h, p, c)
		amber, sugar = c.data.amber, c.data.sugar
		ok, got = h:request(p, "ClaimGroupGift")
		t.ok(ok, got)
		t.eq(got.first, false)
		t.eq(#got.prizes, 1)
		t.ok(c.data.sugar >= sugar + 500)
		t.ok(c.data.amber - amber <= 8, "a smaller one")
		h:assertClean()
	end,
	["who isn't in the group is asked to join, and joining during the visit counts at once"] = function(t)
		local h = boot()
		local p, c = join(h)
		h:serverModule("Services/GroupGiftService").ready(c)
		walk(h, p, c)
		local ok, why = h:request(p, "ClaimGroupGift")
		t.eq(ok, false)
		t.eq(why, "join")
		t.eq(c.data.groupGift.count, 0)
		h:advance(1.1)
		h.groupsDown = true
		ok, why = h:request(p, "ClaimGroupGift")
		t.eq(ok, false)
		t.ok(why ~= "join", "no answer is not a no")
		h.groupsDown = false
		h.groups["7:77"] = true
		h:advance(1.1)
		t.eq(h:request(p, "ClaimGroupGift"), true)
		h:assertClean()
	end,
	["the wait goes on while away"] = function(t)
		local h = boot()
		local p, c = join(h)
		h.groups["7:77"] = true
		h:serverModule("Services/GroupGiftService").ready(c)
		walk(h, p, c)
		t.eq(h:request(p, "ClaimGroupGift"), true)
		h:leave(p)
		h:advance(5)
		local h2 = boot({ stores = h.stores, epoch = h.epoch + h.time + 1000 })
		h2.groups["7:77"] = true
		local p2, c2 = join(h2)
		walk(h2, p2, c2)
		t.eq(c2.data.groupGift.count, 1)
		t.eq(h2:request(p2, "ClaimGroupGift"), false)
		h2:advance(900)
		walk(h2, p2, c2)
		t.eq(h2:request(p2, "ClaimGroupGift"), true)
		h2:assertClean()
	end,
	["without a group there is no gift in the published game"] = function(t)
		local h = Harness.new({ bots = false })
		h.studio = false
		h:shared("Config/GroupGift").GROUP = 0
		h:runScripts("server")
		h:advance(0.1)
		local p, c = join(h)
		t.eq(c.data.derived.giftGroup, nil)
		h:serverModule("Services/GroupGiftService").ready(c)
		walk(h, p, c)
		t.eq(h:request(p, "ClaimGroupGift"), false)
		h:assertClean()
	end,
	["it says so, shows what it is for, and joining and opening work from its card"] = function(t)
		local h = boot()
		local p, c = join(h)
		local env = h:env("client", p)
		h:runScripts("client", p)
		h:advance(12)
		local function gui()
			return p.PlayerGui:FindFirstChild("GroupGift")
		end
		local function press(text)
			for _, d in p.PlayerGui:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == text then
					h:fire(d:FindFirstAncestorWhichIsA("TextButton"), "Activated")
					h:advance(1.5)
					return
				end
			end
			error("no button " .. text)
		end
		t.ok(env and gui(), "beside the gate")
		t.ok(gui():FindFirstChild("State", true).Text ~= "Ready to collect!")
		h:serverModule("Services/GroupGiftService").ready(c)
		h:advance(1)
		t.eq(gui():FindFirstChild("State", true).Text, "Ready to collect!")
		walk(h, p, c)
		h:fire(gui():FindFirstChild("Open", true), "Activated")
		h:advance(1.5)
		press("Open gift")
		t.eq(c.data.groupGift.count, 0, "not in the group")
		press("Join group")
		press("Open gift")
		t.eq(c.data.groupGift.count, 1)
		press("Great!")
		h:advance(1)
		t.ok(gui():FindFirstChild("State", true).Text ~= "Ready to collect!")
		h:assertClean()
	end,
	["its keeper waves to whoever comes, cheers when it is opened, and rests out of sight"] = function(t)
		local h = boot({ motion = true })
		local p, c = join(h)
		h.groups["7:77"] = true
		h:runScripts("client", p)
		h:advance(2)
		local genv = h:env("client", p).genv
		local camera = h:service("Workspace").CurrentCamera
		local at = h:shared("Config/Territories").plotCFrame(tonumber(c.slot))
			* genv.CFrame.new(h:shared("Config/GroupGift").AT)
		local function look(far)
			camera.CFrame = genv.CFrame.lookAt(
				at * genv.Vector3.new(0, 9, -far),
				(at * genv.CFrame.new(0, 6, 0)).Position
			)
		end
		local stand = camera:FindFirstChild("GroupGift").GroupGift
		local function part(name)
			return stand:FindFirstChild(name, true):FindFirstChildWhichIsA("BasePart")
		end
		local function highest(name, seconds)
			local top = -math.huge
			for _ = 1, seconds * 15 do
				look(30)
				h:advance(1 / 15, 1 / 30)
				top = math.max(top, part(name).Position.Y)
			end
			return top
		end
		p.Character:PivotTo(at * genv.CFrame.new(0, 3, -80))
		h:advance(15) -- it said hello when they came out of the gate
		local low = highest("HandL", 0.2)
		walk(h, p, c)
		t.ok(highest("HandL", 3) > low + 3, "waves")
		h:serverModule("Services/GroupGiftService").ready(c)
		h:advance(1)
		c:set({ "groupGift", "count" }, 1)
		h:advance(1)
		walk(h, p, c)
		h:fire(p.PlayerGui.GroupGift:FindFirstChild("Open", true), "Activated")
		highest("Lid", 1)
		t.ok(part("Lid").CFrame.UpVector.Y < 0.7, "the lid flies open")
		t.eq(c.data.groupGift.count, 2)
		h:advance(4)
		look(400)
		h:advance(0.2, 1 / 30)
		local before = part("Head").CFrame
		h:advance(1, 1 / 30)
		t.eq(part("Head").CFrame, before, "nobody sees it")
		h:assertClean()
	end,
}
