--!strict
-- The player's own supercolony: shared Sugar, donations and the front door. Without one: invitations and founding.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Config = require(Shared.Config.Supercolony)
local Palette = require(Shared.Config.Palette)
local Logic = require(Shared.Logic.Supercolony)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Earth = require(UI.Earth)
local Icons = require(UI.Icons)
local Invites = require(UI.SupercolonyInvites)
local Marks = require(UI.Marks)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Common = require(script.Parent.Common)

local SHARES = { 0.1, 0.25, 0.5 }
local STRENGTHS = { 0, 100, 500, 2500, 10000, 50000, 250000, 1000000 }
local HEAD = 110
local GAP = 14

local function heading(icon: string, tone: string, text: string, parent: Instance)
	Art.hole(icon, 40, 40, tone, { Parent = parent })
	Ui.fit(text, 29, {
		Position = UDim2.fromOffset(54, 5),
		Size = UDim2.new(1, -72, 0, 32),
		TextColor3 = Theme.amber,
		Parent = parent,
	})
end

local function head(ctx: Window.Context, doc: Types.Supercolony, parent: Instance, width: number)
	local card = Art.banner({ width = width - 10, height = HEAD })
	card.Position = UDim2.fromOffset(5, 5)
	card.Parent = parent
	Common.crest(
		doc.color,
		doc.emblem,
		HEAD - 24,
		{ Position = UDim2.fromOffset(12, 12), ZIndex = 3, Parent = card }
	)
	Ui.fit(`[{doc.tag}] {doc.name}`, 38, {
		Position = UDim2.fromOffset(HEAD + 8, 8),
		Size = UDim2.new(1, -HEAD - 24, 0, 44),
		TextColor3 = Theme.light,
		ZIndex = 3,
		Parent = card,
	})
	local line = Ui.frame({
		Position = UDim2.fromOffset(HEAD + 8, 58),
		Size = UDim2.new(1, -HEAD - 24, 0, 40),
		ZIndex = 3,
		Parent = card,
	}, { Ui.list("x", if View.upright then 12 else 24) })
	local me = doc.members[Common.uid()]
	local facts = {
		{ "role", Common.roleName[if me then me.role else "member"] },
		{ "trophy", `{Format.short(doc.trophies)} trophies  >` },
		{ "members", `{Logic.count(doc.members)} / {Config.size(doc.trophies)} members` },
	}
	for i, fact in facts do
		local slot: Instance = line
		local door = fact[1] == "trophy"
		if door then
			-- leads to how they are won; taller than it looks, for thumbs
			local _, face = Ui.pressable({
				Name = "Trophies",
				LayoutOrder = i,
				Size = UDim2.fromOffset(56 + #fact[2] * 9, View.touch),
				Parent = line,
			}, function()
				ctx.select("trophies")
			end)
			slot = face
			local skin = Ui.slab(Theme.buttons.dew.face, 5, { Parent = face })
			skin.Position, skin.Size = UDim2.new(0, 5, 0.5, -15), UDim2.new(1, -10, 0, 30)
		end
		Ui.fit(fact[2], 24, {
			LayoutOrder = i,
			AutomaticSize = if door then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
			Position = UDim2.new(0, 10, 0.5, -16),
			Size = if door then UDim2.new(1, -20, 0, 32) else UDim2.fromOffset(0, 32),
			TextScaled = door,
			TextWrapped = false,
			TextColor3 = if door then Theme.light else Theme.textDim,
			TextXAlignment = if door then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left,
			ZIndex = 2,
			Parent = slot,
		})
	end
end

-- Returns what keeps the numbers current.
local function funds(doc: Types.Supercolony, card: Frame): () -> ()
	heading("stash", "bark", "Shared Sugar", card)
	Marks.at("sugar", 46, { Position = UDim2.fromOffset(18, 52), Parent = card })
	Ui.fit(Format.short(doc.funds), 46, {
		Position = UDim2.fromOffset(78, 50),
		Size = UDim2.new(1, -106, 0, 50),
		TextColor3 = Theme.light,
		Parent = card,
	})
	local note = Ui.fit("", 22, {
		Position = UDim2.fromOffset(18, 112),
		Size = UDim2.new(1, -36, 0, 25),
		Parent = card,
	})
	local buttons = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -12),
		Size = UDim2.new(1, -28, 0, View.touch),
		Parent = card,
	}, { Ui.list("x", 8) })
	local gives: { Ui.Button } = {}
	for i, share in SHARES do
		gives[i] = Ui.button("", if i == 1 then "leaf" else "bark", {
			LayoutOrder = i,
			Size = UDim2.new(1 / #SHARES, -6, 1, 0),
			Parent = buttons,
		}, function(button)
			local amount = math.min(Config.DONATE_MAX, math.floor(State.me.sugar * share))
			Actions.send(button, function()
				Bridge.sound:Fire("reward")
				Bridge.toast:Fire("good", `Donated {Format.short(amount)} Sugar. Thank you!`)
			end, "DonateToSupercolony", amount)
		end)
		gives[i].setTint("dew")
	end
	return function()
		local onTheWay = 0
		for _, batch in State.me.supercolony.outbox do
			onTheWay += batch.sugar
		end
		note.Text = if onTheWay > 0
			then `{Format.short(onTheWay)} of yours is on its way, up to a minute`
			else "Pays for perks that everyone shares"
		for i, share in SHARES do
			local amount = math.floor(State.me.sugar * share)
			gives[i].setText(`Give {Format.short(amount)}`)
			gives[i].setEnabled(amount >= 1)
		end
	end
end

local function door(doc: Types.Supercolony, card: Frame)
	local matriarch = Common.rank() == 3
	local tall = if View.compact then 67 else View.touch
	local second = 46 + tall + 6
	heading("home", "leaf", "Front door", card)
	local function text(y: number, icon: string, title: string)
		Art.hole(icon, 36, 36, nil, { Position = UDim2.fromOffset(14, y + (tall - 36) / 2), Parent = card })
		Ui.fit(title, 23, {
			Position = UDim2.fromOffset(60, y + (tall - 28) / 2),
			Size = UDim2.new(1, -(if matriarch then 240 else 74), 0, 28),
			Parent = card,
		})
	end
	text(
		46,
		if doc.open then "allies" else "lock",
		if doc.open then "Open to everyone" else "The council lets people in"
	)
	text(second, "soldier", `Strength {Format.short(doc.minStrength)} or more`)
	if matriarch then
		Ui.toggle(doc.open, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 46),
			Parent = card,
		}, function(on)
			Actions.send(nil, nil, "SetSupercolonyDoor", on, doc.minStrength)
		end)
		local at = 1
		for i, value in STRENGTHS do
			if doc.minStrength >= value then
				at = i
			end
		end
		for i, sign in { "-", "+" } do
			local step = STRENGTHS[at + (if i == 1 then -1 else 1)]
			Ui.button(sign, "dew", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -14 - (2 - i) * (tall + 8), 0, second),
				Size = UDim2.fromOffset(tall, tall),
				TextSize = 32,
				Parent = card,
			}, function(button)
				Actions.send(button, nil, "SetSupercolonyDoor", doc.open, step)
			end).setEnabled(step ~= nil)
		end
	end
	local leave = Common.careful(if Logic.count(doc.members) == 1 then "Disband" else "Leave", "bark", {
		-- in the free corner: a phone has no room for it under the last row
		AnchorPoint = Vector2.new(if View.compact then 0 else 1, 1),
		Position = if View.compact then UDim2.new(0, 14, 1, -8) else UDim2.new(1, -14, 1, -12),
		Size = UDim2.fromOffset(180, if View.compact then 66 else View.touch),
		Parent = card,
	}, function(button)
		Actions.send(button, nil, "LeaveSupercolony")
	end)
	leave.setTint("berry")
end

---------------------------------------------------------------- without a supercolony

local function answers(ctx: Window.Context, card: Frame)
	local body = Ui.scroll({
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, -20, 1, -20),
		Parent = card,
	}, { Ui.list("y", 10), Ui.pad(2, 12, 2, 2) })
	local function say(order: number, text: string, height: number)
		Ui.body(text, 25, {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		})
	end
	if State.me.supercolony.request then
		say(2, "Your request is waiting for an answer.", 58)
		Ui.button("Take it back", "bark", { LayoutOrder = 3, Parent = body }, function(button)
			Actions.send(button, nil, "CancelSupercolonyRequest")
		end)
		return
	end
	for i, invite in Invites.list() do
		say(i * 2, `{invite.from} invites you`, 28)
		Ui.button(
			`Join [{invite.tag}] {invite.name}`,
			"leaf",
			{ LayoutOrder = i * 2 + 1, Parent = body },
			function(button)
				Actions.send(button, function()
					Invites.clear(invite.id)
					Bridge.sound:Fire("reward")
				end, "JoinSupercolony", invite.id)
			end
		)
	end
	say(100, "Join forces across every yard: shared perks, weekly quests and trophies.", 92)
	Ui.button(
		"Find a clan",
		if #Invites.list() > 0 then "bark" else "leaf",
		{ LayoutOrder = 101, Parent = body },
		function()
			ctx.select("find")
		end
	)
end

local function founding(card: Frame, width: number)
	local color, emblem = State.me.identity.color, State.me.identity.emblem
	local hasHill = false
	for _, b in State.me.buildings do
		hasHill = hasHill or (b.id == Config.HILL and b.built)
	end
	local area = Ui.scroll({
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, -20, 1, -View.touch - 34),
		Parent = card,
	}, { Ui.list("y", 9), Ui.pad(3, 12, 6, 4) })
	Ui.fit("Found your own", 30, {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 36),
		TextColor3 = Theme.amber,
		Parent = area,
	})
	local line = Ui.frame({ LayoutOrder = 2, Size = UDim2.new(1, 0, 0, View.touch), Parent = area })
	local name = Ui.input("Name", { Size = UDim2.new(1, -134, 1, 0), Parent = line })
	local tag = Ui.input("Tag", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 122, 1, 0),
		Parent = line,
	})
	tag:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = tag.Text:upper():gsub("%A", ""):sub(1, 4)
		if clean ~= tag.Text then
			tag.Text = clean
		end
	end)

	local perRow = 5
	local wide = (width - 44) // perRow - 8
	local side = math.min(View.touch, wide)
	local function shelf(order: number, count: number): Frame
		local grid =
			Ui.apply(Ui.grid(UDim2.fromOffset(wide, side), 8) :: any, { FillDirectionMaxCells = perRow })
		return Ui.frame({
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, math.ceil(count / perRow) * (side + 8)),
			Parent = area,
		}, { grid })
	end
	local swatches, badges = shelf(3, #Palette.colony), shelf(4, #Palette.emblems)
	type Choice = { plate: Frame, ring: UIStroke, color: number?, emblem: string? }
	local choices: { Choice } = {}
	local function paint()
		for _, c in choices do
			local on = c.color == color or c.emblem == emblem
			c.ring.Color = if on then Theme.light else Theme.ink
			c.ring.Thickness = if on then 5 else 4
			local tint = Palette.colony[c.color or (if on then color else 0)]
			c.plate.BackgroundColor3 = if tint then Art.muted(tint) else Theme.soilLight
		end
	end
	local function choice(parent: Frame, order: number, itsColor: number?, itsEmblem: string?)
		local button, face = Ui.pressable({ LayoutOrder = order, Parent = parent }, function()
			color, emblem = itsColor or color, itsEmblem or emblem
			paint()
		end)
		button.Name = if itsEmblem then itsEmblem else "Color" .. order
		local ring = Ui.stroke(3) :: UIStroke
		local plate = Ui.frame(
			{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.white, Parent = face },
			{
				ring,
			}
		)
		if itsEmblem then
			Icons.emblem(itsEmblem, Theme.ink, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(side - 14, side - 14),
				Parent = plate,
			})
		end
		table.insert(choices, { plate = plate, ring = ring, color = itsColor, emblem = itsEmblem })
	end
	for i in Palette.colony do
		choice(swatches, i, i, nil)
	end
	for i, id in Palette.emblems do
		choice(badges, i, nil, id)
	end
	paint()

	Ui.body(
		if hasHill
			then "Pick a name, a tag and a flag."
			else "Build a Council Hill to found one. Joining is free.",
		22,
		{
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 18, 1, -12),
			Size = UDim2.new(1, -232, 0, View.touch),
			TextColor3 = Theme.textDim,
			TextYAlignment = Enum.TextYAlignment.Center,
			Parent = card,
		}
	)
	Ui.button(tostring(Config.PRICE), "bark", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -14, 1, -12),
		Size = UDim2.fromOffset(190, View.touch),
		TextSize = 28,
		Parent = card,
	}, function(button)
		if name.Text == "" or tag.Text == "" then
			Bridge.toast:Fire("bad", "It needs a name and a tag")
			return
		end
		Actions.send(button, function()
			Bridge.sound:Fire("reward")
			Bridge.toast:Fire("reward", "Your clan is founded!")
		end, "FoundSupercolony", name.Text, tag.Text, color, emblem)
	end, Marks.at("amber", 32)).setEnabled(hasHill and State.me.supercolony.request == nil)
end

return function(ctx: Window.Context)
	local refresh: (() -> ())? = nil
	local repaint = Common.pages(ctx, function(page, doc)
		refresh = nil
		if doc then
			head(ctx, doc, page, ctx.width)
			local upright = View.upright -- one under the other
			local tops = { HEAD + GAP + 5, HEAD + GAP * 2 + 5 + 252 }
			local function half(i: number): Frame
				local card = Art.banner({
					width = if upright then ctx.width - 10 else math.floor((ctx.width - 10 - GAP) / 2),
					height = if upright then (if i == 1 then 252 else 286) else ctx.height - HEAD - GAP - 10,
				})
				card.Position = UDim2.new(1 - i % 2, if i == 1 then 5 else -5, 0, HEAD + GAP + 5)
				card.AnchorPoint = Vector2.new(1 - i % 2, 0)
				if upright then
					card.AnchorPoint, card.Position = Vector2.zero, UDim2.fromOffset(5, tops[i])
				end
				card.Parent = page
				-- the controls sit on a sheet of their own, above the picture
				return Ui.frame({ Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = card })
			end
			refresh = funds(doc, half(1))
			door(doc, half(2))
		elseif State.me.supercolony.id then
			Ui.body("Loading your clan...", 26, {
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				Parent = page,
			})
		else
			local left = math.floor(ctx.width * 0.4)
			local upright = View.upright -- the welcome over the form, not beside it
			local tall = if upright then View.touch + 200 else ctx.height - 10
			if upright then
				left = ctx.width - 10
			end
			local welcome = Ui.card({
				Position = UDim2.fromOffset(5, 5),
				Size = UDim2.fromOffset(left, tall),
				BackgroundColor3 = Art.earth,
				Parent = page,
			})
			answers(ctx, welcome)
			local floor = tall - 30 -- a clan on its way
			Ui.frame({
				Position = UDim2.fromOffset(0, floor),
				Size = UDim2.new(1, 0, 1, -floor),
				BackgroundColor3 = Theme.ink,
				Parent = welcome,
			})
			for i = 0, 2 do
				Earth.ant(welcome, left * (0.2 + i * 0.27), floor, if i == 2 then 46 else 34, nil, 2)
			end
			local form = Ui.card({
				Position = if upright
					then UDim2.fromOffset(5, tall + GAP + 5)
					else UDim2.fromOffset(left + GAP + 5, 5),
				Size = if upright
					then UDim2.new(0, left, 1, -tall - GAP - 10)
					else UDim2.new(1, -left - GAP - 10, 1, -10),
				BackgroundColor3 = Art.earth,
				Parent = page,
			})
			founding(form, if upright then left else ctx.width - left - GAP - 10)
		end
	end)
	ctx.tick(function()
		if refresh then
			refresh()
		end
	end)
	ctx.trove:add(Invites.changed:Connect(function()
		if not Common.group() then
			repaint()
		end
	end))
end
