--!strict
-- What is being learned (top left) and what comes after it (along the bottom), over the tree.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local State = require(script.Parent.Parent.Parent.State)
local Game = require(Shared.Config.Game)
local Research = require(Shared.Config.Research)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Worlds = require(script.Parent.Worlds)
local Art = require(script.Parent.Parent.Art)
local Facts = require(script.Parent.Parent.Facts)
local Theme = require(script.Parent.Parent.Theme)
local Ui = require(script.Parent.Parent.Ui)
local View = require(script.Parent.Parent.View)

export type Line = {
	strip: Frame,
	busy: Frame,
	refresh: () -> (),
	tick: () -> (),
}

local HEADING = 128
local Line = {}
local ABOVE = 32 -- upright: the heading has a line of its own
-- How far what is at the top has to make way for the strip, which is there upright.
function Line.top(strip: Frame): number
	return if View.upright and strip.Visible then strip.Size.Y.Offset + 24 else 12
end
-- `left` is where the strip begins.
function Line.new(parent: Instance, branch: string, left: number, pick: (string) -> ()): Line
	local upright = View.upright
	local strip = Ui.frame({
		Name = "UpNext",
		AnchorPoint = Vector2.new(0, if upright then 0 else 1),
		Position = if upright then UDim2.fromOffset(12, 12) else UDim2.new(0, left, 1, -12),
		Size = if upright
			then UDim2.new(1, -24, 0, ABOVE + View.touch + 8)
			else UDim2.new(1, -left - 12, 0, View.touch + 8),
		Active = true,
		BackgroundColor3 = Theme.ink,
		Visible = false,
		ZIndex = 5,
		Parent = parent,
	}, { Ui.stroke(4) })
	Ui.floor(strip)
	local inLine = Ui.frame({
		Position = if upright then UDim2.fromOffset(6, ABOVE + 4) else UDim2.fromOffset(HEADING + 14, 4),
		Size = if upright then UDim2.new(1, -6, 1, -ABOVE - 8) else UDim2.new(1, -HEADING - 18, 1, -8),
		Parent = strip,
	}, { Ui.list("x", 6) })
	Ui.fit("Up next", 24, {
		Name = "Heading",
		Position = UDim2.fromOffset(12, 5),
		Size = if upright then UDim2.fromOffset(200, 28) else UDim2.new(0, HEADING - 6, 0.5, -5),
		Parent = strip,
	})
	local reason = Ui.fit("", 18, {
		Name = "Reason",
		Position = UDim2.fromScale(0, 0.5) + UDim2.fromOffset(12, 1),
		Size = UDim2.new(0, HEADING - 6, 0.5, -6),
		Parent = strip,
	})
	if upright then
		reason.Position, reason.Size = UDim2.new(1, -262, 0, 5), UDim2.fromOffset(250, 28)
		reason.TextXAlignment = Enum.TextXAlignment.Right
	end

	local rowHeight = if View.compact then 68 else 46
	local busy = Ui.frame({
		Name = "Learning",
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(if View.compact then 250 else 216, 0),
		ZIndex = 5,
		Parent = parent,
	}, { Ui.list("y", 6) })
	local bars: { [string]: Ui.Bar } = {}

	local self = { strip = strip, busy = busy } :: Line
	function self.tick()
		for id, bar in bars do
			local doneAt = State.me.research.active[id]
			if doneAt then
				local time = doneAt - Clock.now()
				bar.set(1 - time / math.max(1, Research.byId[id].time), Format.time(time))
			end
		end
	end
	local busyKey, lineKey = "", ""
	local function paintBusy()
		local ids: { string } = {}
		local all = 0
		for id in State.me.research.active do
			all += 1
			-- a phone has no room for what the tree shows anyway
			if not View.compact or Research.byId[id].branch ~= branch then
				table.insert(ids, id)
			end
		end
		table.sort(ids, function(a, b)
			return State.me.research.active[a] < State.me.research.active[b]
		end)
		local slots = State.me.derived.researchSlots
		local key = `{all}/{slots} {table.concat(ids, " ")}`
		if key == busyKey then
			return
		end
		busyKey = key
		Ui.clear(busy)
		table.clear(bars)
		busy.Size = UDim2.fromOffset(busy.Size.X.Offset, 32 + #ids * (rowHeight + 6))
		local title = Ui.fit(`Learning {all} of {slots}`, 23, {
			LayoutOrder = 0,
			Size = UDim2.fromOffset(if View.compact then 200 else 172, 32),
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 0,
			TextColor3 = Theme.light,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = busy,
		})
		title.Name = "Count"
		for i, id in ids do
			local def = Research.byId[id]
			local _, body = Ui.pressable({
				Name = "Learning_" .. id,
				LayoutOrder = i,
				Size = UDim2.new(1, 0, 0, rowHeight),
				Parent = busy,
			}, function()
				pick(id)
			end)
			local plate = Ui.frame({
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.ink,
				Parent = body,
			}, {
				Ui.stroke(4),
				Ui.fit(def.name, if View.compact then 25 else 19, {
					Position = UDim2.fromOffset(9, 3),
					Size = UDim2.new(1, -18, 0.5, -3),
				}),
			})
			bars[id] = Art.meter(Worlds.busy.light, {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 9, 1, -5),
				Size = UDim2.new(1, -18, 0.62, 0),
				Parent = plate,
			}, if View.compact then 22 else 16)
		end
		self.tick()
	end
	local function paintLine()
		local line = Facts.queue(State.me)
		local waits = Facts.queueWaits(State.me)
		local key = `{waits}{table.concat(line, " ")}`
		if key == lineKey then
			return
		end
		lineKey = key
		strip.Visible = #line > 0
		busy.Position = UDim2.fromOffset(12, Line.top(strip))
		reason.Text = if waits then "Waiting for Sugar" else `{#line} of {Game.RESEARCH_QUEUE}`
		reason.TextColor3 = if waits then Theme.amber else Theme.textDim
		Ui.clear(inLine)
		for i, id in line do
			local def = Research.byId[id]
			local _, body = Ui.pressable({
				Name = "Next_" .. id,
				LayoutOrder = i,
				Size = UDim2.new(1 / Game.RESEARCH_QUEUE, -6, 1, 0),
				Parent = inLine,
			}, function()
				pick(id)
			end)
			Ui.frame({
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Worlds.list[def.branch].tone.lip,
				Parent = body,
			}, {
				Ui.fit(`{i}. {def.name}`, if View.compact then 22 else 19, {
					Position = UDim2.fromOffset(7, 3),
					Size = UDim2.new(1, -14, 1, -6),
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Center,
				}),
			})
		end
	end
	function self.refresh()
		paintBusy()
		paintLine()
	end
	return self
end
return Line
