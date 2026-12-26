--!strict
-- Another player's screen, built again from what their client sends (Sender): their interface at their proportions, their
-- camera, where they point. The yard itself is the same for everybody and comes from the watcher's own client. Nothing on it
-- can be pressed.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local Codec = require(script.Parent.Codec)

local STRIP = 40 -- pixels above and below their screen; the upper one says whose it is
local FOLLOW = 16 -- how fast the camera and the pointer glide to where they were last reported, per second
local JUMP = 60 -- studs; farther than that is a teleport
local QUIET = 4 -- seconds without a frame after which it says so
local CLOSE = 2 -- studs from their camera at which their own avatar is out of the way, as for them
local LAID = { "ScrollingFrame.CanvasPosition", "BillboardGui.Size" } -- see `fit`
local TOP = 1e6 -- over everything they may have

type Node = {
	inst: Instance,
	into: Instance, -- where its children go
	class: string,
	raw: { [string]: any }, -- in their pixels, for when the window changes
	picture: { model: Model?, number: number, camera: Camera? }?,
	anchor: BasePart?,
	parent: number,
}
export type Screen = { apply: (any) -> (), step: (number) -> (), close: () -> (), gui: ScreenGui }

return function(name: string, stop: () -> ()): Screen
	local gui = Instance.new("ScreenGui")
	gui.Name = "Spectate"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 200
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.None
	local playerGui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local yard = Instance.new("Folder")
	yard.Name = "Spectate"
	yard.Parent = Workspace

	local room = Ui.frame({
		Name = "Room",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ClipsDescendants = true,
		Parent = gui,
	})
	local zoom = Instance.new("UIScale")
	local root = Ui.frame({ Name = "Root", Parent = room }, { zoom })
	local bars: { Frame } = {}
	for i = 1, 4 do
		bars[i] = Ui.frame({ Name = "Bar", BackgroundColor3 = Theme.soilDark, ZIndex = 2, Parent = gui })
	end
	local shield = Instance.new("TextButton") -- takes every press
	shield.Name = "Shield"
	shield.Text = ""
	shield.BackgroundTransparency = 1
	shield.AutoButtonColor, shield.Selectable = false, false
	shield.Size = UDim2.fromScale(1, 1)
	shield.ZIndex = 3
	shield.Parent = gui
	local title = Ui.fit(name, 24, {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, -60, 0, 4),
		Size = UDim2.new(0.5, 0, 0, STRIP - 8),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
		Parent = gui,
	})
	Ui.button("Stop", "berry", {
		Name = "Stop",
		Position = UDim2.new(0.75, -48, 0, 2),
		Size = UDim2.fromOffset(110, STRIP - 4),
		TextSize = 22,
		ZIndex = 4,
		Parent = gui,
	}, stop)
	gui.Parent = playerGui

	local nodes: { [number]: Node } = {}
	local children: { [number]: { [number]: boolean } } = {}
	local models: { [number]: Model } = {}
	local parts: { [number]: BasePart } = {}
	local wide, tall, k = 1280, 720, 1
	local goal: CFrame?, fov = nil :: CFrame?, 70
	local shown: CFrame? = nil
	local kind = ""
	local since = 0
	local dots: { { frame: Frame, at: Vector2, pressed: boolean } } = {}

	---------------------------------------------------------------- their pixels on this screen

	-- The panels in the yard are outside `root`, so nothing scales them; and Roblox counts scrolling in real pixels.
	local function fit(node: Node)
		local size, scroll = node.raw.Size, node.raw.CanvasPosition
		local inst: any = node.inst
		if node.class == "BillboardGui" then
			if size then
				inst.Size = UDim2.new(size.X.Scale, size.X.Offset * k, size.Y.Scale, size.Y.Offset * k)
			end
			local inner: any = node.into
			inner.Size = UDim2.fromScale(1 / k, 1 / k)
			inner.UIScale.Scale = k
		elseif scroll then
			inst.CanvasPosition = scroll * k
		end
	end

	local seen = Vector2.zero
	local function layout()
		local view = (Workspace.CurrentCamera :: Camera).ViewportSize
		seen = view
		k = math.max(0.05, math.min(view.X / wide, (view.Y - STRIP * 2) / tall))
		zoom.Scale = k
		root.Size = UDim2.fromScale(1 / k, 1 / k)
		room.Size = UDim2.fromOffset(wide * k, tall * k)
		local side, over = math.max(0, (view.X - wide * k) / 2), math.max(0, (view.Y - tall * k) / 2)
		bars[1].Size = UDim2.new(1, 0, 0, over)
		bars[2].Size, bars[2].Position = UDim2.new(1, 0, 0, over + 1), UDim2.new(0, 0, 1, -over)
		bars[3].Size = UDim2.new(0, side, 1, 0)
		bars[4].Size, bars[4].Position = UDim2.new(0, side + 1, 1, 0), UDim2.new(1, -side, 0, 0)
		for _, node in nodes do
			if node.class == "BillboardGui" or node.class == "ScrollingFrame" then
				fit(node)
			end
		end
	end
	layout()

	---------------------------------------------------------------- pieces

	local function write(node: Node, values: { any }, from: number)
		local specs = Codec.classes[node.class]
		local inst: any = node.inst
		for i = from, #values, 2 do
			local spec = specs[values[i]]
			if not spec then
				continue
			end
			-- one odd value must not cost the rest of the piece
			local ok, problem = pcall(function()
				local what: string = spec.name
				local bare = node.class == "ScreenGui" and what ~= "Name" -- a Frame stands in for it
				local v = if bare then values[i + 1] else Codec.value(spec, values[i + 1], inst)
				if bare then
					if what == "Enabled" then
						inst.Visible = v
					else
						inst.ZIndex = v
					end
				elseif table.find(LAID, `{node.class}.{what}`) then
					node.raw[what] = v
					fit(node)
				else
					inst[what] = v
				end
			end)
			if not ok then
				warn(`[Spectate] {node.class}.{spec.name}: {problem :: any}`)
			end
		end
	end

	local function drop(id: number)
		local node = nodes[id]
		if not node then
			return
		end
		nodes[id] = nil
		for child in table.clone(children[id] or {}) :: any do
			drop(child)
		end
		children[id] = nil
		if children[node.parent] then
			children[node.parent][id] = nil
		end
		node.inst:Destroy()
		if node.anchor then
			node.anchor:Destroy()
		end
	end

	local function add(row: { any })
		local id, under, class = row[1], row[2], row[3]
		local parent = nodes[under]
		if nodes[id] or not Codec.classes[class] or (under ~= 0 and not parent) then
			return
		end
		local inst: any
		local into: Instance
		if class == "ScreenGui" then
			inst = Ui.frame({ Size = UDim2.fromScale(1, 1) })
			into = inst
		else
			inst = Instance.new(class)
			into = inst
		end
		local node: Node = {
			inst = inst,
			into = into,
			class = class,
			raw = {},
			picture = nil,
			anchor = nil,
			parent = under,
		}
		if class == "BillboardGui" then
			local scale = Instance.new("UIScale")
			node.into = Ui.frame({ Name = "Inside", Parent = inst }, { scale })
			local anchor = Instance.new("Part")
			anchor.Anchored = true
			anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
			anchor.Transparency = 1
			anchor.Size = Vector3.one * 0.2
			anchor.Position = Vector3.new(0, -500, 0)
			anchor.Parent = yard
			node.anchor = anchor
			inst.Adornee = anchor
			inst.ResetOnSpawn = false
			inst.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			inst:SetAttribute("Spectate", true)
			fit(node)
		elseif class == "TextButton" or class == "ImageButton" then
			inst.AutoButtonColor, inst.Selectable = false, false
		elseif class == "TextBox" then
			inst.TextEditable, inst.Selectable = false, false
		elseif class == "ScrollingFrame" then
			inst.ScrollingEnabled = false
		end
		write(node, row[4], 1)
		nodes[id] = node
		children[under] = children[under] or {}
		children[under][id] = true
		inst.Parent = if class == "BillboardGui"
			then playerGui -- the only place where it shows
			elseif parent then parent.into
			else root
	end

	local function clear()
		for id in table.clone(nodes) do
			drop(id)
		end
		for _, part in parts do
			part:Destroy()
		end
		table.clear(parts)
		table.clear(models)
		table.clear(children)
	end

	local function picture(row: { number })
		local node = nodes[row[1]]
		local template = models[row[2]]
		if not node or not template or node.class ~= "ViewportFrame" then
			return
		end
		local p = node.picture
		if not p then
			local camera = Instance.new("Camera")
			camera.Parent = node.inst;
			(node.inst :: ViewportFrame).CurrentCamera = camera
			p = { model = nil, number = 0, camera = camera }
			node.picture = p
		end
		local now = p :: any
		if now.number ~= row[2] then
			if now.model then
				now.model:Destroy()
			end
			now.number, now.model = row[2], template:Clone()
			now.model.Parent = node.inst
		end
		now.camera.CFrame = Codec.cframe(row, 3)
		now.camera.FieldOfView = row[9]
	end

	local function point(list: { { any } })
		for i, row in list do
			local dot = dots[i]
			if not dot then
				local ring = Ui.stroke(3, Theme.ink)
				dot = {
					frame = Ui.frame({
						Name = "Pointer",
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundColor3 = Theme.light,
						ZIndex = TOP,
						Parent = root,
					}, { ring }),
					at = Vector2.new(row[1], row[2]),
					pressed = false,
				}
				dots[i] = dot
			end
			dot.at, dot.pressed = Vector2.new(row[1], row[2]), row[3] == true
			dot.frame.Visible = true
		end
		for i = #list + 1, #dots do
			dots[i].frame.Visible = false
		end
	end

	---------------------------------------------------------------- frames

	local function apply(frame: any)
		if frame.n then
			clear()
		end
		if frame.v and (frame.v[1] ~= wide or frame.v[2] ~= tall) and frame.v[1] > 0 and frame.v[2] > 0 then
			wide, tall = frame.v[1], frame.v[2]
			layout()
		end
		kind = frame.k or kind
		for _, id in frame.r or {} do
			drop(id)
		end
		for _, row in frame.m or {} do
			local model = Instance.new("Model")
			for _, v in row[2] do
				Codec.build(v).Parent = model
			end
			models[row[1]] = model
		end
		for _, row in frame.a or {} do
			add(row)
		end
		for _, row in frame.s or {} do
			local node = nodes[row[1]]
			if node then
				write(node, row, 2)
			end
		end
		for _, row in frame.f or {} do
			local node = nodes[row[1]]
			if node and node.class == "ScreenGui" then
				local whole = node.inst :: Frame
				whole.Position = UDim2.fromOffset(row[2], row[3])
				whole.Size = UDim2.fromOffset(row[4], row[5])
			end
		end
		for _, row in frame.b or {} do
			local node = nodes[row[1]]
			if node and node.anchor then
				node.anchor.Position = Vector3.new(row[2], row[3], row[4])
			end
		end
		for _, row in frame.q or {} do
			picture(row)
		end
		for _, id in frame.y or {} do
			if parts[id] then
				parts[id]:Destroy()
				parts[id] = nil
			end
		end
		for _, row in frame.w or {} do
			local part = Codec.build(row[2])
			part.Parent = yard
			parts[row[1]] = part
		end
		for _, row in frame.x or {} do
			if parts[row[1]] then
				Codec.shape(parts[row[1]], row[2])
			end
		end
		if frame.c then
			goal, fov = Codec.cframe(frame.c, 1), frame.c[7]
		end
		point(frame.p or {})
	end

	local DEVICES =
		{ mouse = "computer", touch = "phone or tablet", gamepad = "gamepad" } :: { [string]: string }
	return {
		gui = gui,
		apply = function(frame)
			-- It comes from somebody else's machine: whatever is wrong in it must not break anything here.
			local ok, problem = pcall(function()
				apply(frame)
			end)
			if not ok then
				warn(`[Spectate] {problem :: any}`)
			end
			since = 0
		end,
		step = function(dt)
			since += dt
			local camera = Workspace.CurrentCamera :: Camera
			if camera.ViewportSize ~= seen then
				layout()
			end
			title.Text = if not goal
				then `Loading the screen of {name}`
				elseif since > QUIET then `Nothing comes from {name}`
				else `{name}, {DEVICES[kind] or kind}, {wide} x {tall}`
			local want = goal
			if want then
				local now = shown
				local share = 1 - math.exp(-FOLLOW * dt)
				local view = if now and (now.Position - want.Position).Magnitude < JUMP
					then now:Lerp(want, share)
					else want
				shown = view
				camera.CameraType = Enum.CameraType.Scriptable -- a new avatar takes it back
				camera.CFrame = view
				-- Their screen is only a part of this window, so the window sees that much more.
				camera.FieldOfView =
					math.deg(2 * math.atan(math.tan(math.rad(fov) / 2) * seen.Y / (tall * k)))
				for _, player in Players:GetPlayers() :: { any } do
					local head = player.Character and player.Character:FindFirstChild("Head")
					if head and (head.Position - view.Position).Magnitude < CLOSE then
						for _, part in player.Character:GetDescendants() do
							if part:IsA("BasePart") then
								part.LocalTransparencyModifier = 1 -- Roblox sets it anew in every frame
							end
						end
					end
				end
			end
			for _, dot in dots do
				local size = (if kind == "mouse" then 14 else 34) * (if dot.pressed then 1.5 else 1)
				local at = dot.frame.Position
				dot.frame.Position =
					at:Lerp(UDim2.fromOffset(dot.at.X, dot.at.Y), 1 - math.exp(-FOLLOW * 2 * dt))
				dot.frame.Size = UDim2.fromOffset(size, size)
				dot.frame.BackgroundTransparency = if dot.pressed then 0 else 0.35
			end
		end,
		close = function()
			clear()
			gui:Destroy()
			yard:Destroy()
		end,
	}
end
