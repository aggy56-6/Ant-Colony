--!strict
-- Everyone in the supercolony, open requests, and neighbours who could be invited.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Logic = require(Shared.Logic.Supercolony)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Common = require(script.Parent.Common)

local ROLES =
	{ matriarch = { "queens", "plum" }, council = { "book", "dew" }, member = { "worker", "bark" } } :: { [string]: { string } }
local BUTTON = 142
local STEP = BUTTON + 8

local function list(page: Frame, doc: Types.Supercolony, width: number)
	local listing = Ui.scroll({ Parent = page }, { Ui.list("y", 14), Ui.pad(5, 5, 8, 5) })
	local rowHeight = View.touch + 22
	local function row(
		order: number,
		role: { string }, -- picture and colour
		name: string,
		detail: string,
		buttons: number,
		ink: Color3?,
		trophies: number?
	): Frame
		local left = rowHeight + 12
		local under = View.upright and buttons > 1 -- they have a line of their own then
		local room = left + 10 + (if under then 0 else buttons * STEP)
		local place: Ui.Props = {
			Position = UDim2.fromOffset(left, rowHeight / 2 + 2),
			Size = UDim2.new(1, -room, 0, 25),
		}
		return Ui.card({
			LayoutOrder = order,
			Size = UDim2.fromOffset(width - 16, rowHeight + (if under then View.touch + 10 else 0)),
			BackgroundColor3 = Art.earth,
			Parent = listing,
		}, {
			Art.hole(role[1], rowHeight, rowHeight, role[2]) :: GuiObject,
			Ui.fit(name, 27, {
				Position = UDim2.fromOffset(left, rowHeight / 2 - 31),
				Size = UDim2.new(1, -room, 0, 31),
			}) :: GuiObject,
			if trophies
				then Common.tally(trophies, detail, place) :: GuiObject
				else Ui.apply(Ui.fit(detail, 21, { TextColor3 = ink or Theme.textDim }), place),
		})
	end
	local function place(parent: Frame, slot: number): Ui.Props
		local tall = parent.Size.Y.Offset
		if tall > rowHeight then
			local wide = (width - 16 - 36) / 3
			return {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -10 - (slot - 1) * (wide + 8), 1, -10),
				Size = UDim2.fromOffset(wide, View.touch),
				TextSize = 25,
				Parent = parent,
			}
		end
		return {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10 - (slot - 1) * STEP, 0.5, 0),
			Size = UDim2.fromOffset(BUTTON, View.touch),
			TextSize = 23,
			Parent = parent,
		}
	end
	local me, rank = Common.uid(), Common.rank()

	for uid, request in doc.requests do
		local detail = `Wants to join, strength {Format.short(request.strength)}`
		local card = row(0, { "allies", "leaf" }, request.name, detail, 2, Theme.amber)
		Ui.button("Accept", "leaf", place(card, 2), function(button)
			Actions.send(button, nil, "AnswerSupercolonyRequest", uid, true)
		end)
		Ui.button("Decline", "bark", place(card, 1), function(button)
			Actions.send(button, nil, "AnswerSupercolonyRequest", uid, false)
		end).setTint("berry")
	end

	local uids: { string } = {}
	for uid in doc.members do
		table.insert(uids, uid)
	end
	table.sort(uids, function(a, b)
		local x, y = Logic.rank(doc, a), Logic.rank(doc, b)
		local m, n = doc.members[a], doc.members[b]
		return if x ~= y then x > y elseif m.trophies ~= n.trophies then m.trophies > n.trophies else a < b
	end)
	for i, uid in uids do
		local member = doc.members[uid]
		local above = rank >= 2 and rank > Logic.rank(doc, uid)
		local role = Common.roleName[member.role]
		local card = row(
			i,
			ROLES[member.role] or ROLES.member,
			if uid == me then `{member.name} (you)` else member.name,
			`{role}, gave {Format.short(member.donated)}`,
			if not above then 0 elseif rank == 3 then 3 else 1,
			nil,
			member.trophies
		)
		if above then
			Common.careful("Send away", "bark", place(card, 1), function(button)
				Actions.send(button, nil, "KickFromSupercolony", uid)
			end).setTint("berry")
		end
		if above and rank == 3 then
			local council = member.role == "council"
			Ui.button(if council then "Demote" else "Promote", "bark", place(card, 2), function(button)
				Actions.send(button, nil, "SetSupercolonyRole", uid, if council then "member" else "council")
			end).setTint("dew")
			Common.careful("Crown", "bark", place(card, 3), function(button)
				Actions.send(button, nil, "SetSupercolonyRole", uid, "matriarch")
			end).setTint("plum")
		end
	end

	if rank < 2 then
		return
	end
	for slot, plot in State.world.plots do
		local owner = plot.owner
		if
			owner
			and not plot.wild
			and not plot.tag
			and not doc.members[owner]
			and not doc.requests[owner]
		then
			local order = 100 + (tonumber(slot) :: number)
			local card = row(
				order,
				{ "home", "honey" },
				plot.name or "Colony",
				`{plot.ownerName or ""}, in this yard`,
				1
			)
			Ui.button("Invite", "bark", place(card, 1), function(button)
				Actions.send(button, function()
					Bridge.toast:Fire("info", `Invited {plot.ownerName or "them"}`)
				end, "InviteToSupercolony", owner)
			end).setTint("leaf")
		end
	end
end

return function(ctx: Window.Context)
	Common.pages(ctx, function(page, doc)
		if doc then
			list(page, doc, ctx.width)
		else
			Common.empty(ctx, page, "allies", "Friends from every yard gather in a clan.")
		end
	end)
end
