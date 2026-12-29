--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Materials = require(Shared.Config.Materials)
local Palette = require(Shared.Config.Palette)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local AllyRequests = require(UI.AllyRequests)
local Art = require(UI.Art)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local WildBadge = require(UI.WildBadge)
local Window = require(UI.Window)
local Common = require(UI.Supercolony.Common)

local SHARES = { 0.1, 0.5, 1 }

local function allied(id: string): boolean
	local mine = State.world.allies[tostring((Players.LocalPlayer :: Player).UserId)]
	return mine ~= nil and mine[id] == true
end

local function yard(ctx: Window.Context)
	local ending: string? = nil -- the ally whose row asks whether to end it
	local tell = true -- and whether they get to know
	local paint: () -> ()
	local me = tostring((Players.LocalPlayer :: Player).UserId)
	local listing = Ui.scroll({ Parent = ctx.body }, { Ui.list("y", 14), Ui.pad(5, 5, 8, 5) })
	local rowHeight = View.touch + 34
	local function addRow(order: number, plot: Types.PublicPlot)
		local id = plot.owner :: string
		local color = Palette.colony[plot.color or 0] or Palette.neutral
		local leader = State.world.leaders[id]
		local isAlly, asked = allied(id), AllyRequests.pending(id)
		local detail = if id == me
			then "This is you"
			elseif plot.wild then `{WildBadge.words(plot.level or 1)}. Beat it and it evolves!`
			elseif isAlly then "Allied with you"
			elseif asked then "Wants an alliance!"
			elseif leader then `{Format.short(leader.sugar)} Sugar, holds {leader.conquered}`
			else "Neighbour"
		local left = rowHeight + 14
		local sure = isAlly and ending == id
		local taken = if sure then 528 else 350 -- by the buttons
		-- Upright two buttons have a line of their own under the names; a single one leaves them more room.
		local under = View.upright and (isAlly or asked) and id ~= me
		if View.upright then
			taken = if under then 14 elseif id == me then 14 elseif plot.wild then rowHeight + 10 else 186
		end
		local row = Art.row(
			color,
			ctx.width - 16,
			rowHeight,
			Common.flag(color, plot.emblem or "leaf", rowHeight - 20),
			{ LayoutOrder = order, Parent = listing },
			{
				Ui.fit(plot.name or "Colony", 28, {
					Position = UDim2.fromOffset(left, rowHeight / 2 - (if View.upright then 42 else 33)),
					Size = UDim2.new(1, -left - taken, 0, 32),
				}) :: GuiObject,
				Ui.fit(
					if sure
						then "End this alliance?"
						elseif plot.wild then detail
						else `{plot.ownerName or ""}. {detail}`,
					22,
					{
						TextColor3 = if sure
							then Theme.tones.honey.light
							elseif isAlly then Theme.good
							elseif asked then Theme.tones.honey.light
							else Theme.textDim,
						-- upright a long one takes a second line
						Position = UDim2.fromOffset(left, rowHeight / 2 + (if View.upright then -8 else 3)),
						Size = UDim2.new(1, -left - taken, 0, if View.upright then 50 else 26),
						TextWrapped = View.upright,
					}
				),
			}
		)
		if under then
			row.Size += UDim2.fromOffset(0, View.touch + 8)
		end
		local level = WildBadge.level(plot)
		if level then
			WildBadge.build(level, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -20, 0.5, 0),
				Size = UDim2.fromOffset(rowHeight - 12, rowHeight - 12),
				ZIndex = 3,
				Parent = row,
			})
		end
		if id == me or plot.wild then
			return
		end
		local function at(slot: number): Ui.Props
			if under then
				local count = if sure then 3 else 2
				local wide = (ctx.width - 16 - 20 - 8 * (count - 1)) / count
				return {
					AnchorPoint = Vector2.new(1, 1),
					Position = UDim2.new(1, -10 - (slot - 1) * (wide + 8), 1, -8),
					Size = UDim2.fromOffset(wide, View.touch),
					TextSize = 26,
					Parent = row,
				}
			end
			return {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10 - (slot - 1) * 168, 0.5, 0),
				Size = UDim2.fromOffset(160, View.touch),
				TextSize = 24,
				Parent = row,
			}
		end
		local function action(slot: number, text: string, tone: string, name: string, done: string?)
			Ui.button(text, tone, at(slot), function(button)
				Actions.send(button, function(result: any)
					AllyRequests.clear(id)
					if done and result == "asked" then
						Bridge.toast:Fire("info", done)
					end
				end, name, id)
			end).setTint(if name == "BreakAlly" then "berry" else "leaf")
		end
		if sure then
			local place = at(3)
			if not under then
				place = {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -346, 0.5, 0),
					Size = UDim2.fromOffset(176, View.touch),
					Parent = row,
				}
			end
			Ui.checkbox("Tell them", tell, place, function(on)
				tell = on
			end)
			Ui.button("Keep", "bark", at(2), function()
				ending = nil
				paint()
			end)
			Ui.button("End it", "berry", at(1), function(button)
				Actions.send(button, nil, "BreakAlly", id, tell)
			end)
		elseif isAlly then
			Ui.button("Break", "bark", at(1), function()
				ending, tell = id, true
				paint()
			end).setTint("berry")
			Ui.button("Send", "leaf", at(2), function()
				ctx.select("send")
			end)
		elseif asked then
			action(2, "Accept", "leaf", "RequestAlly")
			action(1, "Decline", "bark", "BreakAlly")
		else
			action(1, "Ask to ally", "bark", "RequestAlly", `Asked {plot.name}. They have a minute to accept`)
		end
	end
	function paint()
		Ui.clear(listing)
		if ending and not allied(ending) then
			ending = nil
		end
		local others = 0
		for slot, plot in State.world.plots do
			if plot.owner then
				addRow(if plot.owner == me then 0 else tonumber(slot) :: number, plot)
				others += if plot.owner == me or plot.wild then 0 else 1
			end
		end
		if others == 0 then
			local holder = Ui.frame({ LayoutOrder = 50, Size = UDim2.new(1, -6, 0, 300), Parent = listing })
			Art.empty(
				"leaf",
				"allies",
				"No neighbours yet. Invite friends for +10% Sugar each!",
				{ Parent = holder }
			)
		end
	end
	-- Plots change with every building placed, so repaint at most once per tick.
	local dirty = true
	local function mark()
		dirty = true
	end
	ctx.observe("world.allies", mark)
	ctx.observe("world.plots", mark)
	ctx.trove:add(AllyRequests.changed:Connect(mark))
	local key = ""
	ctx.tick(function()
		if dirty then
			dirty = false
			local now = ""
			for slot = 1, 6 do
				local plot = State.world.plots[tostring(slot)]
				if plot.owner then
					now ..= `{plot.owner}{plot.name}{plot.color}{plot.emblem}{allied(plot.owner)}{AllyRequests.pending(
						plot.owner
					)};`
				end
			end
			if now ~= key then
				key = now
				paint()
			end
		end
	end)
end

local function send(ctx: Window.Context)
	local targets: { Types.PublicPlot } = {}
	for _, plot in State.world.plots do
		if plot.owner and allied(plot.owner) then
			table.insert(targets, plot)
		end
	end
	local hasPost = false
	for _, b in State.me.buildings do
		hasPost = hasPost or (b.id == "swap_post" and b.built)
	end
	if not hasPost or #targets == 0 then
		Art.empty(
			if hasPost then "leaf" else "plum",
			if hasPost then "allies" else "night",
			if hasPost
				then "Make an ally first, then you can send them goods."
				else "Build a Swap Post to send goods to allies. The Night Market sells them.",
			{ Parent = ctx.body }
		)
		return
	end
	local target = targets[1]
	local tabs = Ui.frame({ Size = UDim2.new(1, 0, 0, View.touch), Parent = ctx.body }, { Ui.list("x", 10) })
	local upright = View.upright
	local wide = if upright -- all of them side by side
		then math.min(260, (ctx.width - 10 * (#targets - 1)) / #targets)
		else 260
	local buttons: { Ui.Button } = {}
	local function paintTargets()
		for i, button in buttons do
			button.setTone(if targets[i] == target then "honey" else "bark")
		end
	end
	for i, plot in targets do
		buttons[i] = Ui.button(plot.name or "Ally", "bark", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(wide, View.touch),
			Parent = tabs,
		}, function()
			target = plot
			paintTargets()
		end)
		local tint = Palette.colony[plot.color or 0] or Palette.neutral
		Ui.apply(Common.flag(tint, plot.emblem or "leaf", 44), {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
			ZIndex = 4,
			Parent = buttons[i].face,
		})
		buttons[i].label.Position = UDim2.fromOffset(62, 4)
		buttons[i].label.Size = UDim2.new(1, -70, 1, -8)
	end
	paintTargets()
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, View.touch + 10),
		Size = UDim2.new(1, 0, 1, -View.touch - 10),
		Parent = ctx.body,
	}, { Ui.list("y", 8), Ui.pad(5, 5, 8, 5) })
	local rowHeight = View.touch + 14
	local STEP = if upright then 96 else 116 -- from one share to the next
	type Row = { root: Frame, amount: TextLabel }
	local rows: { [string]: Row } = {}
	ctx.observe("me.materials", function(held: { [string]: number })
		for _, def in Materials.list do
			local have = held[def.id] or 0
			local row = rows[def.id]
			if have <= 0 then
				if row then
					row.root:Destroy()
					rows[def.id] = nil
				end
				continue
			end
			if not row then
				local amount = Ui.fit("", 26, {
					TextColor3 = Theme.sugar,
					Position = if upright
						then UDim2.new(0, rowHeight + 14, 0.5, 4)
						else UDim2.new(0.38, 0, 0.5, -13),
					Size = UDim2.fromOffset(110, 26),
				})
				local root = Art.row(
					def.color,
					ctx.width - 16,
					rowHeight,
					Icons.at("m:" .. def.id, rowHeight - 8),
					{ LayoutOrder = -def.order, Parent = listing },
					{
						Ui.fit(def.name, 26, {
							Position = UDim2.new(0, rowHeight + 14, 0.5, if upright then -31 else -15),
							Size = if upright
								then UDim2.new(1, -rowHeight - 24 - STEP * #SHARES, 0, 30)
								else UDim2.new(0.38, -rowHeight - 20, 0, 30),
						}) :: GuiObject,
						amount,
					}
				)
				for i, share in SHARES do
					Ui.button(
						if share == 1 then "All" else string.format("%d%%", share * 100),
						if share == 1 then "leaf" else "bark",
						{
							AnchorPoint = Vector2.new(1, 0.5),
							Position = UDim2.new(1, -8 - (#SHARES - i) * STEP, 0.5, 0),
							Size = UDim2.fromOffset(STEP - 8, View.touch),
							Parent = root,
						},
						function(button)
							local count =
								math.clamp(math.floor((State.me.materials[def.id] or 0) * share), 1, 1000000)
							Actions.send(button, function(sent: number)
								local rest = if sent < count then ". They have no room for more!" else ""
								Bridge.toast:Fire(
									"good",
									`Sent {Format.short(sent)} {def.name} to {target.name}{rest}`
								)
							end, "SendMaterials", target.owner, def.id, count)
						end
					)
				end
				row = { root = root, amount = amount }
				rows[def.id] = row
			end
			row.amount.Text = Format.short(have)
		end
	end)
end

return {
	title = "Neighbours",
	icon = "allies",
	width = 1080,
	tabs = {
		{ id = "yard", label = "Colonies", icon = "flag" },
		{ id = "send", label = "Send", icon = "m:leaves" },
	},
	build = function(ctx: Window.Context)
		if ctx.tab == "send" then
			send(ctx)
		else
			yard(ctx)
		end
	end,
} :: Window.Screen
