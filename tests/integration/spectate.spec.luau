-- The owner watches a player's screen: what arrives is built again piece by piece, and has to match what the player has.
local Harness = require("../harness")

local function boot()
	local h = Harness.new({ fresh = true })
	h.studio = false
	h.game._props.CreatorId = 1
	h:runScripts("server")
	h:advance(0.5)
	local function come(name, id)
		local p = h:join(name, id)
		h:advance(1)
		h:runScripts("client", p)
		h:advance(3)
		return p
	end
	return h, come
end

local LOOKS = {
	"Text",
	"Position",
	"Size",
	"BackgroundColor3",
	"TextColor3",
	"TextXAlignment",
	"Visible",
	"Image",
	"BackgroundTransparency",
	"ZIndex",
	"Thickness",
	"Scale",
	"Padding",
}
local function told(v)
	local kind = Harness.typeof(v)
	if kind == "Color3" then
		return v:ToHex()
	elseif kind == "number" then
		return string.format("%.2f", v)
	elseif kind == "UDim2" then
		return string.format("%.2f %.1f %.2f %.1f", v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset)
	end
	return tostring(v)
end

-- Both trees as lines of text, so that a difference can be read.
local function trace(inst, depth, lines)
	for _, child in inst:GetChildren() do
		if (child:IsA("GuiObject") or child:IsA("UIBase")) and child.Name ~= "Pointer" then
			local line =
				{ string.rep(" ", depth), child.ClassName, if child:IsA("GuiObject") then child.Name else "" }
			for _, key in LOOKS do
				if child._info.p[key] then
					table.insert(line, told(child[key]))
				end
			end
			table.insert(lines, table.concat(line, " "))
			trace(child, depth + 1, lines)
		end
	end
	return lines
end

local function compare(t, theirs, copy, what)
	local a, b = trace(theirs, 0, {}), trace(copy, 0, {})
	t.ok(#a > 0, `{what}: something is there`)
	for i = 1, math.max(#a, #b) do
		if a[i] ~= b[i] then
			t.eq(b[i], a[i], `{what}, line {i} of {#a}`)
			return
		end
	end
end

local function ask(h, owner, what, id)
	h.warnings = {}
	local ok, text = h:request(owner, "Admin", what, tostring(id))
	if text == "Something went wrong" then
		error(table.concat(h.warnings, " | "))
	end
	return ok, text
end

return {
	["the owner sees a new player's screen, and it follows"] = function(t)
		local h, come = boot()
		local owner, guest = come("Boss", 1), come("Newbie", 2)
		h:advance(12)
		local before = h.traffic.Mirror
		t.eq(before, nil, "nobody sends anything unasked")
		local own = owner.PlayerGui.Hud
		t.ok(ask(h, owner, "spectate", 2))
		h:advance(6)
		local screen = owner.PlayerGui:FindFirstChild("Spectate")
		t.ok(screen)
		local root = screen.Room.Root
		t.eq(own.Enabled, false, "the owner's own interface is away")
		local function same(what)
			for _, name in { "Hud", "Windows", "Overlay" } do
				local theirs = guest.PlayerGui[name]
				local copy = root:FindFirstChild(name)
				t.ok(copy, name)
				t.eq(copy.Visible, theirs.Enabled)
				if #theirs.Root:GetChildren() > 1 then
					compare(t, theirs, copy, `{what} {name}`)
				end
			end
		end
		-- moving pictures change between two frames, so both are held still
		local env = h:env("client", guest)
		h:find("StarterPlayer/StarterPlayerScripts/Client/UI/Motion", env).plain = true
		h:advance(1)
		same("at first")
		local panels = 0
		for _, gui in owner.PlayerGui:GetChildren() do
			if gui:IsA("BillboardGui") and gui:GetAttribute("Spectate") then
				panels += 1
				t.ok(gui.Adornee)
			end
		end
		t.ok(panels > 0, "what hangs over their buildings is there too")

		local Bridge = h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", env)
		Bridge.open:Fire("shop")
		h:advance(4)
		same("with the shop")
		t.ok(#trace(root.Windows, 0, {}) > 50)
		local models = 0
		for _, inst in root.Windows:GetDescendants() do
			if inst:IsA("ViewportFrame") and inst.CurrentCamera and inst:FindFirstChildWhichIsA("Model") then
				models += 1
			end
		end
		t.ok(models > 3, "the models in it as well")
		Bridge.open:Fire(nil)
		h:advance(3)
		same("closed again")

		t.ok(ask(h, owner, "unwatch", 1))
		h:advance(1)
		t.eq(owner.PlayerGui:FindFirstChild("Spectate"), nil)
		t.eq(own.Enabled, true)
		for _, gui in owner.PlayerGui:GetChildren() do
			t.eq(gui:GetAttribute("Spectate"), nil, "no panel stays behind")
		end
		local sent = h.traffic.Mirror
		h:advance(3)
		t.eq(h.traffic.Mirror, sent, "and nothing is sent any more")
		h:assertClean()
	end,

	["it ends when they leave, nonsense breaks nothing, and nobody else can do it"] = function(t)
		local h, come = boot()
		local owner, guest = come("Boss", 1), come("Newbie", 2)
		h:advance(2)
		t.eq((ask(h, guest, "spectate", 1)), false)
		t.eq((ask(h, owner, "spectate", 1)), false, "not oneself")
		t.eq(
			(h:request(guest, "ShareScreen", buffer.create(8))),
			false,
			"nobody watches, nothing is passed on"
		)
		h:advance(1)
		t.ok(ask(h, owner, "spectate", 2))
		h:advance(5)
		-- nonsense from a tampered client breaks nothing
		for _, junk in
			{ "", "[]", "5", '{"a":[[1]],"s":7}', '{"a":[[9,0,"Script",[]]],"v":[0,0]}', '{"c":["x"]}' }
		do
			h:request(guest, "ShareScreen", buffer.fromstring(junk))
			h:advance(0.3)
		end
		h.warnings = {}
		local env = h:env("client", guest)
		t.ok(env)
		h:leave(guest)
		h:advance(2)
		t.eq(owner.PlayerGui:FindFirstChild("Spectate"), nil)
		t.eq(owner.PlayerGui.Hud.Enabled, true)
	end,
}
