--!strict
-- What the chosen instinct does, costs and needs, on a small card over the tree.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Game = require(Shared.Config.Game)
local Research = require(Shared.Config.Research)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(script.Parent.Parent.Actions)
local Art = require(script.Parent.Parent.Art)
local Facts = require(script.Parent.Parent.Facts)
local Guide = require(script.Parent.Parent.Guide)
local Icons = require(script.Parent.Parent.Icons)
local Motion = require(script.Parent.Parent.Motion)
local Store = require(script.Parent.Parent.Store)
local Theme = require(script.Parent.Parent.Theme)
local Ui = require(script.Parent.Parent.Ui)
local View = require(script.Parent.Parent.View)
local Chamber = require(script.Parent.Chamber)
local Worlds = require(script.Parent.Worlds)

export type Card = {
	root: Frame,
	width: number,
	show: (string?) -> (), -- an instinct, or nil to put the card away
	refresh: () -> (), -- after the colony's state changed
	tick: () -> (),
	focus: () -> (), -- hands a controller the main button
}

local PAD = 12

local Card = {}
function Card.new(parent: Instance, branch: string, jump: (string) -> (), close: () -> ()): Card
	local world = Worlds.list[branch]
	local width = if View.compact then 350 else 300
	local root = Ui.frame({
		Name = "Card",
		Active = true,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		BackgroundColor3 = Theme.white,
		Visible = false,
		ZIndex = 6,
		Parent = parent,
	}, {
		Ui.corner(20),
		Ui.stroke(4),
		Ui.gradient(Theme.paper:Lerp(world.tone.lip, 0.35), Theme.paperDim:Lerp(world.deep, 0.5)),
		Art.rim(20, 3, 0.55, world.tone.light) :: any,
	})
	Ui.floor(root) -- no chamber under it is meant
	local content = Ui.frame({ Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = root })
	local chosen: string? = nil
	local key = ""
	local bar: Ui.Bar? = nil
	local main: TextButton? = nil

	local function keyOf(def: Types.ResearchDef): string
		local me = State.me
		local missing = 0
		for _, id in def.requires do
			missing += if me.research.done[id] then 0 else 1
		end
		return table.concat({
			def.id,
			Facts.researchState(me, def),
			tostring(missing),
			tostring(me.sugar >= def.cost),
			tostring(Facts.count(me.research.active) >= me.derived.researchSlots),
			tostring(Facts.canQueue(me, def)),
			tostring(table.find(Facts.queue(me), def.id) ~= nil),
			tostring(#Facts.queue(me) < Game.RESEARCH_QUEUE),
		}, " ")
	end

	local function paint(def: Types.ResearchDef)
		Ui.clear(content)
		bar, main = nil, nil
		local me = State.me
		local state = Facts.researchState(me, def)
		local light, face = Chamber.colors(world, state, 1)
		if state == "ready" then
			light, face = world.tone.light, world.tone.face -- white words need some colour behind them
		end
		local hero = if View.compact then 92 else 84
		local y = 0
		local exit = if View.compact then 68 else 42

		local banner = Ui.frame({
			Name = "Banner",
			Size = UDim2.new(1, 0, 0, hero),
			BackgroundColor3 = Theme.white,
			Parent = content,
		}, { Ui.corner(20), Ui.stroke(3), Ui.gradient(light, face), Art.rim(20, 3, 0.45) :: any })
		Motion.drift(banner, 20, 8, 0.18)
		Chamber.picture(def, hero - 4, { Position = UDim2.fromOffset(4, 2), ZIndex = 3, Parent = banner })
		Ui.fit(def.name, 28, {
			Name = "Title",
			Position = UDim2.fromOffset(hero + 4, 10),
			Size = UDim2.new(1, -hero - exit - 12, 1, -20),
			TextWrapped = true,
			ZIndex = 3,
			Parent = banner,
		}, 3)
		local _, plate = Ui.pressable({
			Name = "Dismiss",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -5, 0, 5),
			Size = UDim2.fromOffset(exit, exit),
			ZIndex = 4,
			Parent = banner,
		}, close)
		Ui.frame({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(38, 38),
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 0.45,
			Parent = plate,
		}, {
			Ui.round(),
			Ui.label("x", 26, {
				Size = UDim2.new(1, 0, 1, -4),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.None,
			}, 2),
		})
		y = hero + 8

		local lines = if #def.desc > 26 then 2 else 1
		local size = if View.compact then 27 else 24
		Ui.body(def.desc, size, {
			Position = UDim2.fromOffset(PAD + 4, y),
			Size = UDim2.new(1, -PAD * 2 - 8, 0, lines * size + 4),
			Parent = content,
		})
		y += lines * size + 12

		-- Facts share a line; `at` is the left or right half of it.
		local function fact(half: number, icon: string, text: string, color: Color3, whole: boolean?)
			local w = if whole then width - PAD * 2 else (width - PAD * 2 - 8) / 2
			Ui.frame(
				{
					Position = UDim2.fromOffset(PAD + half * (w + 8), y),
					Size = UDim2.fromOffset(w, 38),
					BackgroundColor3 = Theme.ink,
					BackgroundTransparency = 0.35,
					Parent = content,
				},
				{
					Ui.corner(12),
					Ui.stroke(2, color, 0.55),
					Icons.at(icon, 32, { Position = UDim2.fromOffset(4, 3) }),
					Ui.fit(text, 24, {
						Position = UDim2.fromOffset(40, 4),
						Size = UDim2.new(1, -48, 0, 30),
						TextColor3 = color,
					}, 2.5),
				} :: { any }
			)
		end
		-- The next button; `share` of the width, starting at `from`.
		local function row(from: number, share: number): Ui.Props
			local whole = width - PAD * 2
			return {
				Position = UDim2.fromOffset(PAD + from * (whole + 8), y),
				Size = UDim2.fromOffset(whole * share - (if share < 1 then 4 else 0), View.touch),
				TextSize = 26,
				Parent = content,
			}
		end

		if state == "done" then
			fact(0, "yes", "Learned", Theme.good, true)
			y += 38
		else
			if state == "active" then
				local b = Ui.bar(Theme.tones.dew.face, {
					Position = UDim2.fromOffset(PAD, y),
					Size = UDim2.new(1, -PAD * 2, 0, 38),
					Parent = content,
				}, 24)
				bar = b
			else
				fact(
					0,
					"sugar",
					Format.short(def.cost),
					if me.sugar >= def.cost then Theme.good else Theme.bad
				)
				fact(1, "clock", Format.time(def.time), Theme.white)
			end
			y += 38 + 10

			local full = Facts.count(me.research.active) >= me.derived.researchSlots
			local line = Facts.queue(me)
			local waits = table.find(line, def.id) ~= nil
			local skip = Store.live("finish_research")
			local button: Ui.Button? = nil
			if state == "active" then
				if skip then
					local props = row(0, 1)
					button = Store.button(skip, props, "Finish now", "honey")
				else
					fact(0, "research", "Learning now", Theme.tones.dew.light, true)
				end
			elseif waits then
				button = Ui.button("Remove from queue", "bark", row(0, 1), function(self)
					Actions.send(self, nil, "QueueResearch", def.id, false)
				end)
			elseif Facts.canQueue(me, def) and (full or state == "locked") then
				local room = #line < Game.RESEARCH_QUEUE
				local both = full and skip ~= nil
				local b = Ui.button(
					if room then "Queue" else "Queue is full",
					"dew",
					row(0, if both then 0.5 else 1),
					function(self)
						Actions.send(self, function()
							Bridge.sound:Fire("click")
						end, "QueueResearch", def.id, true)
					end
				)
				b.setEnabled(room)
				Guide.mark("learn:" .. def.id, b.root)
				button = b
				if both then
					local props = row(0.5, 0.5)
					props.TextSize = 21
					Store.button(Store.product("finish_research"), props, "Finish", "honey")
				end
			elseif state == "locked" then
				for _, id in def.requires do
					if not me.research.done[id] then
						local props = row(0, 1)
						props.Name = "Needs_" .. id
						props.TextSize = 23
						local b = Ui.button("Needs " .. Research.byId[id].name, "bark", props, function()
							jump(id)
						end, nil)
						button = button or b
						y += View.touch + 6
					end
				end
				y -= View.touch + 6
			else
				local b = Ui.button("Learn", "leaf", row(0, 1), function(self)
					Actions.send(self, function()
						Bridge.sound:Fire("reward")
					end, "StartResearch", def.id)
				end)
				b.setEnabled(state == "ready")
				Guide.mark("learn:" .. def.id, b.root)
				if state == "poor" then
					b.setText("Not enough Sugar")
				elseif not Motion.plain then
					Motion.glint(b.face, 12)
				end
				button = b
			end
			main = if button then button.root else nil
			y += View.touch
		end
		root.Size = UDim2.fromOffset(width, y + PAD + 2)
	end

	local card = { root = root, width = width } :: Card
	function card.tick()
		local b, id = bar, chosen
		local doneAt = if id then State.me.research.active[id] else nil
		if b and id and doneAt then
			local left = doneAt - Clock.now()
			b.set(1 - left / math.max(1, Research.byId[id].time), Format.time(left))
		end
	end
	function card.focus()
		if main and UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
			GuiService.SelectedObject = main
		end
	end
	function card.refresh()
		local id = chosen
		if not id then
			return
		end
		local now = keyOf(Research.byId[id])
		if now ~= key then
			key = now
			local held = GuiService.SelectedObject :: GuiObject?
			local mine = held ~= nil and (held :: GuiObject):IsDescendantOf(content)
			paint(Research.byId[id])
			card.tick()
			if mine then
				card.focus()
			end
		end
	end
	function card.show(id)
		local fresh = id ~= nil and chosen == nil
		chosen = id
		root.Visible = id ~= nil
		card.refresh()
		if fresh then
			Motion.arrive(root, Vector2.new(70, 0))
		end
	end
	return card
end
return Card
