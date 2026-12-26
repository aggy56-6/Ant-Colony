--!strict
-- Shows a player where to press without words: a light on it with everything else darkened, a bouncing arrow and a pulsing
-- frame on any marked part of the interface, and short cheers when something went well.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local Guide = {
	aimed = nil :: string?, -- what the arrow is on
	wish = nil :: { open: string, detail: string? }?, -- the window a lesson is about, and what it should show
	item = nil :: string?, -- the building it wants placed: first on the hotbar
}
local GOLD = Color3.fromRGB(255, 226, 90)
local marked: { [string]: GuiObject } = {}
local drawn: { [GuiObject]: GuiObject } = setmetatable({}, { __mode = "k" }) :: any
local behind: { [string]: { opener: GuiObject, there: () -> boolean } } = {}
local SLIM = 48 -- a line of text this low gets a tight ring, and the arrow beside it, off its neighbours

-- Gives a button a name the tutorial can point at. The newest one with a name counts.
-- `looks`: what to put the light and the ring on, when the area to press is larger than what one sees.
function Guide.mark(name: string, target: GuiObject, looks: GuiObject?)
	marked[name] = target
	drawn[target] = looks or target
end

-- What is only there once `opener` has been pressed: until then the way leads to that.
function Guide.behind(name: string, opener: GuiObject, there: () -> boolean)
	behind[name] = { opener = opener, there = there }
end

-- What a window should show when it is opened by its button.
function Guide.wanted(open: string): string?
	local wish = Guide.wish
	return if wish and wish.open == open then wish.detail else nil
end

-- The part of it one sees.
function Guide.looks(target: GuiObject): GuiObject
	return drawn[target] or target
end

local function seen(target: GuiObject?): boolean
	local at: Instance? = target
	while at do
		if at:IsA("GuiObject") and not (at :: GuiObject).Visible then
			return false
		elseif at:IsA("ScreenGui") then
			return (at :: ScreenGui).Enabled
		elseif at.Name == "Leaving" then
			return false
		end
		at = at.Parent
	end
	return false
end
-- The marked thing, if the player can see it right now; or else the button it is behind.
function Guide.find(name: string): GuiObject?
	local target, way = marked[name], behind[name]
	if seen(target) then
		return target
	end
	return if way and way.there() and seen(way.opener) then way.opener else nil
end

-- Where something is, in the virtual pixels of `layer`. What a list has scrolled out of sight does not count: nil when
-- hardly any of it can be seen.
export type Box = { x: number, y: number, w: number, h: number }
function Guide.box(layer: Frame, target: GuiObject): Box?
	local seen = Guide.looks(target)
	local at, size = seen.AbsolutePosition, seen.AbsoluteSize
	local left, top, right, bottom = at.X, at.Y, at.X + size.X, at.Y + size.Y
	local list = target:FindFirstAncestorWhichIsA("ScrollingFrame") :: any
	if list then
		local corner, room = list.AbsolutePosition, list.AbsoluteSize
		left, right = math.max(left, corner.X), math.min(right, corner.X + room.X)
		top, bottom = math.max(top, corner.Y), math.min(bottom, corner.Y + room.Y)
		if right - left < size.X * 0.6 or bottom - top < size.Y * 0.6 then
			return nil
		end
	end
	local origin = layer.AbsolutePosition
	return {
		x = (left - origin.X) / View.scale,
		y = (top - origin.Y) / View.scale,
		w = (right - left) / View.scale,
		h = (bottom - top) / View.scale,
	}
end

-- Scrolls the list a thing is in until it shows.
function Guide.reveal(target: GuiObject)
	local list = target:FindFirstAncestorWhichIsA("ScrollingFrame") :: any
	if list then
		local off = target.AbsolutePosition.Y
			+ target.AbsoluteSize.Y / 2
			- (list.AbsolutePosition.Y + list.AbsoluteSize.Y / 2)
		list.CanvasPosition = Vector2.new(list.CanvasPosition.X, math.max(0, list.CanvasPosition.Y + off))
	end
end

local function overlaps(a: Box, b: Box): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
Guide.overlaps = overlaps

---------------------------------------------------------------- the light

local ROUND = 24 -- radius of the hole
local BEYOND = 3000 -- the dark reaches past the safe area and the top bar
local FOLLOW, DARKEN = 16, 9 -- how fast the hole and the dark change, per second
local SETTLED = 8 -- pixels from its goal within which the hole counts as being there
export type Light = {
	-- What to leave bright, how dark the rest is (0 = off), and whether the dark takes the presses that miss.
	aim: (Box?, number, boolean) -> (),
	step: (number) -> (),
	hole: () -> Box?, -- what is bright right now, if the dark is on
}
-- Darkens the screen around one bright spot. The dark is four plates and four rounded corners around the hole, so nothing
-- ever lies over the thing to press; it lifts by itself when there is nothing to show. `missed` = a press on the dark.
function Guide.light(layer: Frame, missed: () -> ()): Light
	local plates: { Frame } = {}
	for i = 1, 4 do
		plates[i] = Ui.frame({
			Name = "Dark",
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 1,
			Parent = layer,
		})
		plates[i].InputBegan:Connect(function(input: InputObject)
			if
				plates[i].Active
				and (
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				missed()
			end
		end)
	end
	-- a corner: a square that shows a quarter of a thick ring
	local corners: { { cell: Frame, rim: UIStroke } } = {}
	for i = 1, 4 do
		local rim = Ui.stroke(ROUND, Theme.ink, 1) :: UIStroke
		local cell = Ui.frame({
			Name = "DarkCorner",
			Size = UDim2.fromOffset(ROUND, ROUND),
			ClipsDescendants = true,
			Visible = false,
			ZIndex = 1,
			Parent = layer,
		}, {
			Ui.frame({
				Position = UDim2.fromOffset(if i % 2 == 0 then -ROUND else 0, if i > 2 then -ROUND else 0),
				Size = UDim2.fromOffset(ROUND * 2, ROUND * 2),
			}, { Ui.round(), rim }),
		})
		corners[i] = { cell = cell, rim = rim }
	end
	local goal: Box? = nil
	local now: Box? = nil
	local wanted, dark, swallow = 0, 0, false
	local drawn = ""
	local function edge(value: number): number -- whole real pixels, or a bright seam shows between two plates
		return math.round(value * View.scale) / View.scale
	end
	local function draw()
		local box = now
		local on = dark > 0.01
		local x, y, w, h = View.width / 2, View.height / 2, 0, 0
		if box then
			x, y = edge(box.x), edge(box.y)
			w, h = edge(box.x + box.w) - x, edge(box.y + box.h) - y
		end
		local to = goal
		local there = to == nil
			or box ~= nil
				and math.abs(box.x - to.x) + math.abs(box.y - to.y) < SETTLED
				and math.abs(box.w - to.w) + math.abs(box.h - to.h) < SETTLED
		local active = on and wanted > 0 and swallow and there
		local key = `{x} {y} {w} {h} {math.round(dark * 200)} {active}`
		if key == drawn then
			return
		end
		drawn = key
		local wide = View.width + BEYOND * 2
		local places = {
			{ -BEYOND, -BEYOND, wide, y + BEYOND },
			{ -BEYOND, y + h, wide, View.height - y - h + BEYOND },
			{ -BEYOND, y, x + BEYOND, h },
			{ x + w, y, View.width - x - w + BEYOND, h },
		}
		for i, plate in plates do
			local p = places[i]
			plate.Visible = on and p[3] > 0 and p[4] > 0
			plate.Position = UDim2.fromOffset(p[1], p[2])
			plate.Size = UDim2.fromOffset(math.max(0, p[3]), math.max(0, p[4]))
			plate.BackgroundTransparency = 1 - dark
			plate.Active = active
		end
		for i, corner in corners do
			corner.cell.Visible = on and w > ROUND * 2 and h > ROUND * 2
			corner.cell.Position =
				UDim2.fromOffset(if i % 2 == 0 then x + w - ROUND else x, if i > 2 then y + h - ROUND else y)
			corner.rim.Transparency = 1 - dark
		end
	end
	return {
		aim = function(box: Box?, strength: number, takes: boolean)
			goal, swallow = box, takes
			wanted = strength
		end,
		step = function(dt: number)
			local still = Motion.still()
			local to = goal
			if to then
				local from = now
				local k = if still or not from or dark < 0.05 then 1 else 1 - math.exp(-FOLLOW * dt)
				local f = from or to
				now = {
					x = f.x + (to.x - f.x) * k,
					y = f.y + (to.y - f.y) * k,
					w = f.w + (to.w - f.w) * k,
					h = f.h + (to.h - f.h) * k,
				}
			elseif dark < 0.05 or wanted > 0 then
				now = nil
			end
			dark += (wanted - dark) * (if still then 1 else 1 - math.exp(-DARKEN * dt))
			draw()
		end,
		hole = function(): Box?
			return if dark > 0.05 then now else nil
		end,
	}
end

-- `avoid`: a part of the screen the arrow must not lie on.
export type Pointer = { aim: (string?) -> boolean, step: (number, Box?) -> () }
type Way = { sign: string, x: number, y: number }
-- One arrow for the whole tutorial. `aim` returns whether there was something to point at.
-- `small`: a hint nobody has to follow, so it takes less room and leaves a gamepad's selection alone.
function Guide.pointer(layer: Frame, small: boolean?): Pointer
	local scale = if small then 0.55 else 1.25
	local ring = Ui.frame(
		{ Name = "Ring", Visible = false, ZIndex = 2, Parent = layer },
		{ Ui.corner(ROUND) }
	)
	local rim = Ui.stroke(if small then 5 else 7, GOLD) :: UIStroke
	rim.Parent = ring
	local arrow = Ui.label("▼", 120 * scale, {
		Name = "Arrow",
		ZIndex = 4,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(150 * scale, 140 * scale),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		Visible = false,
		Parent = layer,
	}, 6 * scale)
	Motion.flow(arrow, "gold", 1.4, 90)
	arrow.TextColor3 = Theme.white
	local target: GuiObject? = nil
	local function hide()
		ring.Visible, arrow.Visible = false, false
	end
	return {
		aim = function(name: string?): boolean
			local found = if name then Guide.find(name) else nil
			if found ~= target then
				target = found
				if
					found
					and not small
					and UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
				then
					GuiService.SelectedObject = if (found :: any).Selectable then found else nil :: any
				end
			end
			if not small then
				Guide.aimed = if found then name else nil
			end
			if not found then
				hide()
			end
			return found ~= nil
		end,
		step = function(t: number, avoid: Box?)
			local inst = target
			local box = if inst and inst:IsDescendantOf(Players.LocalPlayer :: Player)
				then Guide.box(layer, inst)
				else nil
			if not box then
				hide()
				return
			end
			local beat = if Motion.still() then 0 else math.sin(t * 6)
			local slim = box.h < SLIM
			local grow = if slim then 5 + beat else 10 + 4 * beat
			ring.Position = UDim2.fromOffset(box.x - grow, box.y - grow)
			ring.Size = UDim2.fromOffset(box.w + grow * 2, box.h + grow * 2)
			rim.Transparency = 0.15 + 0.15 * beat
			local gap = (72 + 12 * math.abs(beat)) * scale
			local middle = { x = box.x + box.w / 2, y = box.y + box.h / 2 }
			local above: Way = { sign = "▼", x = middle.x, y = box.y - gap }
			local below: Way = { sign = "▲", x = middle.x, y = box.y + box.h + gap }
			local ways: { Way } = if middle.y
					< View.height * 0.42 -- near the top there is only room underneath
				then { below, above }
				else { above, below }
			table.insert(ways, if slim then 1 else 3, { sign = "►", x = box.x - gap, y = middle.y })
			table.insert(ways, { sign = "◄", x = box.x + box.w + gap, y = middle.y })
			local way = ways[1]
			local half = 48 * scale
			for _, w in ways do
				local spot = { x = w.x - half, y = w.y - half, w = half * 2, h = half * 2 }
				if
					spot.x >= 0
					and spot.y >= 0
					and spot.x + spot.w <= View.width
					and spot.y + spot.h <= View.height
					and not (avoid and overlaps(spot, avoid))
				then
					way = w
					break
				end
			end
			arrow.Text = way.sign
			arrow.Position = UDim2.fromOffset(way.x, way.y)
			ring.Visible, arrow.Visible = true, true
		end,
	}
end

-- A word in big moving letters that pops up over the game and is gone again. Never in the way of a tap.
-- `height`: how far down the screen, where it covers nothing one has to read.
function Guide.cheer(layer: Frame, text: string, big: boolean?, height: number?)
	local old = layer:FindFirstChild("Cheer")
	if old then
		old:Destroy()
	end
	local holder = Ui.frame({
		Name = "Cheer",
		ZIndex = 5,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, height or 0.36),
		Size = UDim2.new(0.8, 0, 0, if big then 130 else 100),
		Parent = layer,
	})
	if big then
		Motion.halo(holder, 560, GOLD, { ZIndex = 0 })
	end
	Ui.title(text, if big then 112 else 84, if big then "rainbow" else "gold", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Parent = holder,
	}, 7)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local pop = Motion.spring(holder, 1, 3, 0.38, function(value)
		scale.Scale = math.max(0.01, value)
	end)
	pop.set(0.2)
	pop.to(1)
	task.delay(if big then 2 else 1, function()
		if holder.Parent then
			pop.to(0)
			task.wait(0.35)
			holder:Destroy()
		end
	end)
end
return Guide
