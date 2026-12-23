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
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local SHARES = { 0.1, 0.5, 1 }

local function allied(id: string): boolean
	local mine = State.world.allies[tostring((Players.LocalPlayer :: Player).UserId)]
	return mine ~= nil and mine[id] == true
end

local function yard(ctx: Window.Context)
	local me = tostring((Players.LocalPlayer :: Player).UserId)
	local listing = Ui.scroll({ Parent = ctx.body }, { Ui.list("y", 10), Ui.pad(4, 6, 8, 4) })
	local rowHeight = View.touch + 34
	local function addRow(order: number, plot: Types.PublicPlot)
		local id = plot.owner :: string
		local color = Palette.colony[plot.color or 0] or Palette.neutral
		local leader = State.world.leaders[id]
		local isAlly, asked = allied(id), AllyRequests.pending(id)
		local detail = if id == me
			then "This is you"
			elseif plot.wild then "No player runs it. Its land is yours to take"
			elseif isAlly then "Allied with you"
			elseif asked then "Wants an alliance!"
			elseif leader then `{Format.short(leader.sugar)} Sugar, holds {leader.conquered}`
			else "Neighbour"
		local row = Ui.card(
			{ LayoutOrder = order, Size = UDim2.new(1, -6, 0, rowHeight), Parent = listing },
			{
				Ui.frame({
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 10, 0.5, 0),
					Size = UDim2.fromOffset(94, rowHeight - 22),
					BackgroundColor3 = color,
				}, {
					Ui.corner(12),
					Ui.stroke(3),
					Icons.emblem(plot.emblem or "leaf", Theme.cream, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromOffset(rowHeight - 36, rowHeight - 36),
					}),
				}) :: GuiObject,
				Ui.fit(plot.name or "Colony", 26, {
					Position = UDim2.new(0, 118, 0.5, -30),
					Size = UDim2.new(1, -470, 0, 30),
				}),
				Ui.fit(if plot.wild then detail else `{plot.ownerName or ""}  -  {detail}`, 22, {
					FontFace = Theme.body,
					TextColor3 = if isAlly
						then Theme.good
						elseif asked then Theme.tones.honey.lip
						else Theme.textDim,
					Position = UDim2.new(0, 118, 0.5, 2),
					Size = UDim2.new(1, -470, 0, 26),
				}),
			}
		)
		if id == me or plot.wild then
			return
		end
		local function action(slot: number, text: string, tone: string, name: string, done: string?)
			Ui.button(text, tone, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10 - (slot - 1) * 168, 0.5, 0),
				Size = UDim2.fromOffset(160, View.touch),
				TextSize = 24,
				Parent = row,
			}, function(button)
				Actions.send(button, function(result: any)
					AllyRequests.clear(id)
					if done and result == "asked" then
						Bridge.toast:Fire("info", done)
					end
				end, name, id)
			end)
		end
		if isAlly then
			action(1, "Break", "berry", "BreakAlly")
			Ui.button("Send", "leaf", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -178, 0.5, 0),
				Size = UDim2.fromOffset(160, View.touch),
				TextSize = 24,
				Parent = row,
			}, function()
				ctx.select("send")
			end)
		elseif asked then
			action(2, "Accept", "leaf", "RequestAlly")
			action(1, "Decline", "bark", "BreakAlly")
		else
			action(1, "Ask to ally", "dew", "RequestAlly", `Asked {plot.name}. They have a minute to accept`)
		end
	end
	local function paint()
		Ui.clear(listing)
		local others = 0
		for slot, plot in State.world.plots do
			if plot.owner then
				addRow(if plot.owner == me then 0 else tonumber(slot) :: number, plot)
				others += if plot.owner == me or plot.wild then 0 else 1
			end
		end
		if others == 0 then
			Ui.body("No neighbours yet. Invite friends for +10% Sugar each!", 25, {
				LayoutOrder = 50,
				Size = UDim2.new(1, -20, 0, 70),
				TextColor3 = Theme.textDim,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				Parent = listing,
			})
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
		Icons.at(if hasPost then "allies" else "lock", 130, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			Parent = ctx.body,
		})
		Ui.body(
			if hasPost
				then "Make an ally first, then you can send them materials."
				else "Build a Swap Post to send materials by moth courier. The Night Market sells them.",
			25,
			{
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0.5, 16),
				Size = UDim2.new(0.75, 0, 0, 70),
				TextColor3 = Theme.textDim,
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = ctx.body,
			}
		)
		return
	end
	local target = targets[1]
	local tabs = Ui.frame({ Size = UDim2.new(1, 0, 0, View.touch), Parent = ctx.body }, { Ui.list("x", 10) })
	local buttons: { Ui.Button } = {}
	local function paintTargets()
		for i, button in buttons do
			button.setTone(if targets[i] == target then "honey" else "bark")
		end
	end
	for i, plot in targets do
		buttons[i] = Ui.button(plot.name or "Ally", "bark", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(260, View.touch),
			Parent = tabs,
		}, function()
			target = plot
			paintTargets()
		end)
	end
	paintTargets()
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, View.touch + 10),
		Size = UDim2.new(1, 0, 1, -View.touch - 10),
		Parent = ctx.body,
	}, { Ui.list("y", 8), Ui.pad(4, 6, 8, 4) })
	local rowHeight = View.touch + 14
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
				local amount = Ui.fit("", 22, {
					TextColor3 = Theme.textDim,
					Position = UDim2.new(0.36, 0, 0.5, -13),
					Size = UDim2.fromOffset(110, 26),
				})
				local root = Ui.card(
					{ LayoutOrder = -def.order, Size = UDim2.new(1, -6, 0, rowHeight), Parent = listing },
					{
						Icons.at("m:" .. def.id, rowHeight - 12, { Position = UDim2.fromOffset(10, 6) }) :: GuiObject,
						Ui.fit(def.name, 24, {
							Position = UDim2.new(0, rowHeight + 8, 0.5, -14),
							Size = UDim2.new(0.36, -rowHeight - 14, 0, 28),
						}),
						amount,
					}
				)
				for i, share in SHARES do
					Ui.button(if share == 1 then "All" else string.format("%d%%", share * 100), "leaf", {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -8 - (#SHARES - i) * 116, 0.5, 0),
						Size = UDim2.fromOffset(108, View.touch),
						Parent = root,
					}, function(button)
						local count =
							math.clamp(math.floor((State.me.materials[def.id] or 0) * share), 1, 1000000)
						Actions.send(button, function()
							Bridge.toast:Fire(
								"good",
								`Sent {Format.short(count)} {def.name} to {target.name}`
							)
						end, "SendMaterials", target.owner, def.id, count)
					end)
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
