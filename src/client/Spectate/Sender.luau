--!strict
-- Sends what is on this player's screen while the owner of the game watches: the whole interface once, piece by piece, then
-- only what changes. It reads and never touches. Nothing of it runs while nobody watches.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Net = require(ReplicatedStorage.Shared.Net)
local Trove = require(ReplicatedStorage.Shared.Util.Trove)
local Pointer = require(script.Parent.Parent.World.Pointer)
local Codec = require(script.Parent.Codec)

local EVERY = 1 / 12 -- seconds between two frames
local ROOM = 260 -- pieces in one frame, so that neither the phone nor its connection has to take it all at once
local PART = 0.4 -- what a part of a model counts as
local AHEAD = 6 -- frames on the way at once; on a slow connection the rest waits
local YARD_EVERY = 0.4 -- seconds between two looks for parts only this player has
local YARD_MOST = 1500
local SKIP = "Spectate" -- the owner's own screen of somebody else

type Known = {
	id: number,
	specs: { Codec.Spec },
	index: { [string]: number },
	dirty: { [number]: boolean }?,
	last: string, -- where it was, for screens and panels in the yard
}
type Own = { id: number, sent: boolean, at: CFrame, size: Vector3, color: Color3, clear: number }
local Sender = {}

local defaults: { [string]: { [number]: any } } = {}
local indexes: { [string]: { [string]: number } } = {}
local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	elseif #a ~= #b then
		return false
	end
	for i, v in a do
		if b[i] ~= v then
			return false
		end
	end
	return true
end
local function prepare(class: string)
	if defaults[class] then
		return
	end
	local values, index = {}, {}
	-- a bare one of this kind: what is as it comes from Roblox needs no sending
	local plain = Instance.new(class :: any)
	for i, spec in Codec.classes[class] do
		index[spec.name] = i
		values[i] = Codec.get(plain, spec)
	end
	plain:Destroy()
	defaults[class], indexes[class] = values, index
end

-- Returns what ends it.
function Sender.start(): () -> ()
	local trove = Trove.new()
	local gui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local over = false
	local onTheWay = 0

	local known: { [Instance]: Known }
	local placed: { [Instance]: Known } -- those of them with a place of their own, looked at in every frame
	local wires: { [Instance]: RBXScriptConnection } = {}
	local queue: { Instance }
	local first: number -- in the queue
	local changed: { [Instance]: boolean }
	local gone: { number }
	local pictures: { [ViewportFrame]: string } -- what was sent of it
	local models: { [string]: number }
	local count: number, modelCount: number, partCount: number
	local yard: { [BasePart]: Own }
	local yardGone: { number }
	local fresh = true

	local function unwire(inst: Instance)
		local wire = wires[inst]
		if wire then
			wire:Disconnect()
			wires[inst] = nil
		end
	end
	local function restart()
		for inst in table.clone(wires) do
			unwire(inst)
		end
		known, placed, queue, first, changed, gone = {}, {}, {}, 1, {}, {}
		pictures, models, yard, yardGone = {}, {}, {}, {}
		count, modelCount, partCount = 0, 0, 0
		fresh = true
		for _, child in gui:GetChildren() do
			if child.Name ~= SKIP then
				table.insert(queue, child)
				for _, inner in child:GetDescendants() do
					table.insert(queue, inner)
				end
			end
		end
	end

	-- A model picture again when something inside it came or went.
	local function touch(inst: Instance)
		local holder = inst:FindFirstAncestorWhichIsA("ViewportFrame") :: any
		if holder then
			pictures[holder] = nil
			if known[holder] then
				changed[holder] = true
			end
		end
	end

	trove:add(gui.DescendantAdded:Connect(function(inst)
		if Codec.classes[inst.ClassName] then
			table.insert(queue, inst)
		else
			touch(inst)
		end
	end))
	trove:add(gui.DescendantRemoving:Connect(function(inst)
		local k = known[inst]
		if k then
			table.insert(gone, k.id)
			known[inst], placed[inst], changed[inst] = nil, nil, nil
			pictures[inst :: any] = nil
			unwire(inst)
		end
	end))

	---------------------------------------------------------------- one frame

	local function describe(inst: any): { any }
		local values, plain = {}, defaults[inst.ClassName]
		for i, spec in Codec.classes[inst.ClassName] do
			local v = Codec.get(inst, spec)
			if v ~= nil and not same(v, plain[i]) then
				table.insert(values, i)
				table.insert(values, v)
			end
		end
		return values
	end

	local function add(inst: Instance, frame: Codec.Frame): number
		local class = inst.ClassName
		if known[inst] or not Codec.classes[class] or not inst:IsDescendantOf(gui) then
			return 0
		end
		local parent = inst.Parent :: Instance
		local spent = 0
		local under = 0
		if parent ~= gui then
			if not known[parent] then
				spent += add(parent, frame)
			end
			local k = known[parent]
			if not k then
				return spent -- in something that is not part of the interface, or in the owner's own mirror
			end
			under = k.id
		elseif inst.Name == SKIP then
			return 0
		end
		prepare(class)
		count += 1
		local k: Known =
			{ id = count, specs = Codec.classes[class], index = indexes[class], dirty = nil, last = "" }
		known[inst] = k
		table.insert(frame.a :: any, { k.id :: any, under, class, describe(inst) })
		wires[inst] = inst.Changed:Connect(function(name: any)
			local i = k.index[name] or (name == "PlaceholderText" and k.index.Text)
			if i then
				k.dirty = k.dirty or {}
				(k.dirty :: any)[i] = true
				changed[inst] = true
			elseif name == "CurrentCamera" then
				changed[inst] = true
			end
		end)
		if class == "ViewportFrame" then
			changed[inst] = true
		end
		if class == "ViewportFrame" or class == "ScreenGui" or class == "BillboardGui" then
			placed[inst] = k
		end
		return spent + 1
	end

	local function picture(holder: ViewportFrame, k: Known, frame: Codec.Frame): number
		local camera = holder.CurrentCamera
		if not camera then
			return 0
		end
		local spent = 0
		local key: any = pictures[holder]
		if not key then
			local parts = {}
			for _, inner in holder:GetDescendants() do
				if inner:IsA("BasePart") then
					table.insert(parts, Codec.part(inner :: BasePart))
				end
			end
			spent = #parts * PART
			key = buffer.tostring(Codec.pack(parts :: any)) -- the same model on two cards travels once
			if not models[key] then
				modelCount += 1
				models[key] = modelCount
				table.insert(frame.m :: any, { modelCount :: any, parts })
			end
			pictures[holder] = key
		end
		local x, y, z, rx, ry, rz = Codec.place(camera.CFrame)
		local row = { k.id, models[key], x, y, z, rx, ry, rz, Codec.num(camera.FieldOfView) }
		local now = table.concat(row, " ")
		if now ~= k.last then
			k.last = now
			table.insert(frame.q :: any, row)
		end
		return spent
	end

	-- Screens reach from under Roblox's bar or not, and a panel hangs on a part the owner's client does not have.
	local function places(frame: Codec.Frame)
		local inset = (GuiService:GetGuiInset())
		for thing, k in placed do
			local inst: any = thing
			local row: { number }? = nil
			if inst:IsA("ScreenGui") then
				local at, size = inst.AbsolutePosition + inset, inst.AbsoluteSize
				row = { k.id, at.X, at.Y, size.X, size.Y }
			elseif inst:IsA("BillboardGui") then
				local on: any = inst.Adornee
				if on then
					local at = if on:IsA("Attachment")
						then on.WorldPosition
						elseif on:IsA("Model") then on:GetPivot().Position
						else on.Position
					row = { k.id, Codec.num(at.X), Codec.num(at.Y), Codec.num(at.Z) }
				end
			elseif inst:IsA("ViewportFrame") and pictures[inst] then
				picture(inst, k, frame) -- its camera may turn
			end
			if row then
				local now = table.concat(row, " ")
				if now ~= k.last then
					k.last = now
					table.insert((if inst:IsA("ScreenGui") then frame.f else frame.b) :: any, row)
				end
			end
		end
	end

	local function lookAtYard()
		local seen: { [BasePart]: boolean } = {}
		local n = 0
		local function search(place: Instance?)
			local inside: { Instance } = if place then place:GetChildren() else {}
			for _, folder in inside do
				if Codec.personal[folder.Name] and folder:IsA("Folder") then
					for _, inner in folder:GetDescendants() do
						local part = inner :: BasePart
						if inner:IsA("BasePart") and n < YARD_MOST then
							n += 1
							seen[part] = true
							if not yard[part] then
								partCount += 1
								yard[part] = {
									id = partCount,
									sent = false,
									at = part.CFrame,
									size = part.Size,
									color = part.Color,
									clear = part.Transparency,
								}
							end
						end
					end
				end
			end
		end
		search(Workspace)
		search(Workspace.CurrentCamera)
		for part, row in table.clone(yard) do
			if not seen[part] then
				table.insert(yardGone, row.id)
				yard[part] = nil
			end
		end
	end

	local fingers: { [InputObject]: boolean } = {}
	local function finger(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			fingers[input] = true
		end
	end
	trove:add(UserInputService.InputBegan:Connect(finger))
	trove:add(UserInputService.InputEnded:Connect(function(input)
		fingers[input] = nil
	end))

	local function build(): Codec.Frame
		local frame: Codec.Frame = {
			a = {},
			s = {},
			r = gone,
			m = {},
			f = {},
			b = {},
			q = {},
			w = {},
			x = {},
			y = yardGone,
			p = {},
			k = Pointer.kind(),
		}
		gone, yardGone = {}, {}
		if fresh then
			fresh = false
			frame.n = true
		end
		local camera = Workspace.CurrentCamera :: Camera
		local x, y, z, rx, ry, rz = Codec.place(camera.CFrame)
		frame.c = { x, y, z, rx, ry, rz, Codec.num(camera.FieldOfView) }
		frame.v = { camera.ViewportSize.X, camera.ViewportSize.Y }

		local spent = 0
		while first <= #queue and spent < ROOM do
			spent += add(queue[first], frame)
			first += 1
		end
		if first > #queue then
			table.clear(queue)
			first = 1
		end
		for thing in changed do
			local inst: any = thing
			if spent >= ROOM then
				break
			end
			changed[inst] = nil
			local k = known[inst]
			if k then
				local dirty = k.dirty
				if dirty then
					k.dirty = nil
					local row: { any } = { k.id :: any }
					for i in dirty do
						local v = Codec.get(inst, k.specs[i])
						if v ~= nil then
							table.insert(row, i)
							table.insert(row, v)
						end
					end
					table.insert(frame.s :: any, row)
					spent += 0.3
				end
				if inst:IsA("ViewportFrame") then
					spent += picture(inst, k, frame)
				end
			end
		end
		places(frame)

		for part, row in yard do
			if spent >= ROOM then
				break
			end
			local at, size, color, clear = part.CFrame, part.Size, part.Color, part.Transparency
			if
				not row.sent
				or at ~= row.at
				or size ~= row.size
				or color ~= row.color
				or clear ~= row.clear
			then
				table.insert(
					(if row.sent then frame.x else frame.w) :: any,
					{ row.id :: any, Codec.part(part) }
				)
				row.sent, row.at, row.size, row.color, row.clear = true, at, size, color, clear
				spent += PART
			end
		end

		local pointers = frame.p :: { { any } }
		if frame.k == "mouse" then
			local at = UserInputService:GetMouseLocation()
			table.insert(
				pointers,
				{ at.X :: any, at.Y, UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) }
			)
		else
			local inset = (GuiService:GetGuiInset())
			for input in fingers do
				table.insert(
					pointers,
					{ input.Position.X + inset.X :: any, input.Position.Y + inset.Y, true }
				)
			end
		end
		return frame
	end

	restart()
	local since, looked = EVERY, YARD_EVERY
	trove:add(RunService.Heartbeat:Connect(function(dt)
		since += dt
		looked += dt
		if looked >= YARD_EVERY then
			looked = 0
			lookAtYard()
		end
		if since < EVERY or onTheWay >= AHEAD then
			return
		end
		since = 0
		local packed = Codec.pack(build())
		onTheWay += 1
		task.spawn(function()
			local ok = Net.request("ShareScreen", packed)
			onTheWay -= 1
			if not ok and not over and not fresh then
				restart() -- a frame is lost, so the two screens may differ: all of it again
			end
		end)
	end))
	return function()
		over = true
		trove:clean()
		for inst in table.clone(wires) do
			unwire(inst)
		end
	end
end
return Sender
