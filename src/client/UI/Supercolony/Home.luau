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
local Icons = require(UI.Icons)
local Invites = require(UI.SupercolonyInvites)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Common = require(script.Parent.Common)

local SHARES = { 0.1, 0.25, 0.5 }
local STRENGTHS = { 0, 100, 500, 2500, 10000, 50000, 250000, 1000000 }
local HEAD = 128
local GAP = 12

local function heading(text: string, parent: Instance)
	Ui.fit(
		text,
		29,
		{ Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 32), Parent = parent },
		3
	)
end

local function head(ctx: Window.Context, doc: Types.Supercolony, parent: Instance, width: number)
	local tint = Palette.colony[doc.color] or Palette.neutral
	local card = Ui.frame({
		Size = UDim2.new(1, 0, 0, HEAD),
		BackgroundColor3 = Theme.white,
		Parent = parent,
	}, { Ui.corner(18), Ui.gradient(Ui.shade(tint, 0.05), Ui.shade(tint, -0.5)), Ui.glow(4, "gold") })
	Art.dress(card, Ui.shade(tint, -0.15), width, HEAD, {
		corner = 18,
		light = Vector2.new(64 / width, 0.5),
		sign = "+",
		rim = 0.4,
	})
	Motion.drift(card, 18, 7, 0.14)
	Common.crest(
		doc.color,
		doc.emblem,
		104,
		{ Position = UDim2.fromOffset(12, 12), ZIndex = 3, Parent = card }
	)
	Ui.title(`[{doc.tag}] {doc.name}`, 42, "gold", {
		Position = UDim2.fromOffset(132, 14),
		Size = UDim2.new(1, -150, 0, 46),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
		Parent = card,
	}, 3)
	local line = Ui.frame({
		Position = UDim2.fromOffset(132, 74),
		Size = UDim2.new(1, -146, 0, 40),
		ZIndex = 3,
		Parent = card,
	}, { Ui.list("x", 10) })
	local me = doc.members[Common.uid()]
	local facts = {
		{ "queens", Common.roleName[if me then me.role else "member"] },
		{ "trophy", `{Format.short(doc.trophies)} trophies  >` },
		{ "worker", `{Logic.count(doc.members)} / {Config.size(doc.trophies)}` },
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
		end
		Ui.frame(
			{
				LayoutOrder = i,
				AnchorPoint = if door then Vector2.new(0, 0.5) else nil,
				Position = if door then UDim2.fromScale(0, 0.5) else nil,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 38),
				BackgroundColor3 = if door then Theme.tones.honey.lip else Theme.soilDark,
				Parent = slot,
			},
			{
				Ui.round(),
				if door then Ui.stroke(2.5, Theme.tones.honey.light) else Ui.round(),
				Ui.pad(0, 14, 0, 6),
				Ui.list("x", 5),
				Icons.at(fact[1], 32, { LayoutOrder = 1 }),
				Ui.label(fact[2], 22, {
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, 30),
					TextTruncate = Enum.TextTruncate.None,
				}, 2),
			} :: { any }
		)
	end
end

-- Returns what keeps the numbers current.
local function funds(doc: Types.Supercolony, card: Frame): () -> ()
	heading("Shared Sugar", card)
	Icons.at("sugar", 64, { Position = UDim2.fromOffset(14, 46), Parent = card })
	Ui.title(Format.short(doc.funds), 46, "gold", {
		Position = UDim2.fromOffset(88, 50),
		Size = UDim2.new(1, -106, 0, 50),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	}, 3)
	local note = Ui.fit("", 22, {
		FontFace = Theme.body,
		Position = UDim2.fromOffset(18, 112),
		Size = UDim2.new(1, -36, 0, 25),
		Parent = card,
	}, 2)
	local buttons = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -12),
		Size = UDim2.new(1, -28, 0, View.touch),
		Parent = card,
	}, { Ui.list("x", 8) })
	local gives: { Ui.Button } = {}
	for i, share in SHARES do
		gives[i] = Ui.button("", "leaf", {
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
	heading("Front door", card)
	local function text(y: number, title: string)
		Ui.fit(title, 23, {
			Position = UDim2.fromOffset(18, y + (tall - 28) / 2),
			Size = UDim2.new(1, -(if matriarch then 210 else 36), 0, 28),
			Parent = card,
		}, 2.5)
	end
	text(46, if doc.open then "Open to everyone" else "The council lets people in")
	text(second, `Strength {Format.short(doc.minStrength)} or more`)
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
	Common.careful(if Logic.count(doc.members) == 1 then "Disband" else "Leave", "berry", {
		-- in the free corner: a phone has no room for it under the last row
		AnchorPoint = Vector2.new(if View.compact then 0 else 1, 1),
		Position = if View.compact then UDim2.new(0, 14, 1, -8) else UDim2.new(1, -14, 1, -12),
		Size = UDim2.fromOffset(180, if View.compact then 66 else View.touch),
		Parent = card,
	}, function(button)
		Actions.send(button, nil, "LeaveSupercolony")
	end)
end

---------------------------------------------------------------- without a supercolony

local function answers(ctx: Window.Context, card: Frame)
	local body = Ui.scroll({
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, -20, 1, -20),
		Parent = card,
	}, { Ui.list("y", 10), Ui.pad(2, 12, 2, 2) })
	local picture = Ui.frame({ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 110), Parent = body })
	Motion.bob(
		Icons.at("supercolony", 104, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Parent = picture,
		}),
		4
	)
	local function say(order: number, text: string, height: number)
		Ui.body(text, 23, {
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
			"honey",
			{ LayoutOrder = i * 2 + 1, Parent = body },
			function(button)
				Actions.send(button, function()
					Invites.clear(invite.id)
					Bridge.sound:Fire("reward")
				end, "JoinSupercolony", invite.id)
			end
		)
	end
	say(100, "Join forces across every yard: shared perks, weekly quests and trophies.", 90)
	Ui.button("Find a supercolony", "leaf", { LayoutOrder = 101, Parent = body }, function()
		ctx.select("find")
	end)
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
	Ui.title("Found your own", 32, "gold", {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = area,
	}, 3)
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
			c.ring.Color = if on then Theme.white else Theme.ink
			c.ring.Thickness = if on then 5 else 3
			c.plate.BackgroundColor3 = Palette.colony[c.color or color] or Palette.neutral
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
				Ui.corner(12),
				ring,
			}
		)
		if itsEmblem then
			Icons.emblem(itsEmblem, Theme.white, {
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
	Ui.button(tostring(Config.PRICE), "honey", {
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
			Bridge.toast:Fire("reward", "Your supercolony is founded!")
		end, "FoundSupercolony", name.Text, tag.Text, color, emblem)
	end, Icons.at("amber", 40)).setEnabled(hasHill and State.me.supercolony.request == nil)
end

return function(ctx: Window.Context)
	local refresh: (() -> ())? = nil
	local repaint = Common.pages(ctx, function(page, doc)
		refresh = nil
		if doc then
			head(ctx, doc, page, ctx.width)
			local function half(i: number): Frame
				local card = Art.banner({
					width = math.floor((ctx.width - GAP) / 2) - 2,
					height = ctx.height - HEAD - GAP - 2,
					tone = if i == 1 then "leaf" else "dew",
					place = if i == 1 then "hoard" else "tunnel",
					lightAt = Vector2.new(if i == 1 then 0.12 else 0.5, 0.3),
				})
				card.Position = UDim2.new(1 - i % 2, if i == 1 then 1 else -1, 0, HEAD + GAP)
				card.AnchorPoint = Vector2.new(1 - i % 2, 0)
				card.Parent = page
				-- the controls sit on a sheet of their own, above the picture
				return Ui.frame({ Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = card })
			end
			refresh = funds(doc, half(1))
			door(doc, half(2))
		elseif State.me.supercolony.id then
			Ui.body("Following the scent trail to your supercolony...", 26, {
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				Parent = page,
			})
		else
			local left = math.floor(ctx.width * 0.4)
			local welcome = Ui.card({
				Size = UDim2.new(0, left, 1, 0),
				BackgroundColor3 = Theme.paper:Lerp(Theme.tones.plum.lip, 0.6),
				Parent = page,
			})
			Art.dress(
				welcome,
				Ui.shade(Theme.tones.plum.face, -0.25),
				left,
				ctx.height,
				{ light = Vector2.new(0.5, 0.16), sign = "+" }
			)
			answers(ctx, welcome)
			local form = Ui.card({
				Position = UDim2.fromOffset(left + GAP, 0),
				Size = UDim2.new(1, -left - GAP, 1, 0),
				BackgroundColor3 = Theme.paper:Lerp(Theme.tones.honey.lip, 0.4),
				Parent = page,
			})
			Art.dress(form, Theme.tones.honey.face, ctx.width - left - GAP, ctx.height, { sign = "•" })
			founding(form, ctx.width - left - GAP)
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
