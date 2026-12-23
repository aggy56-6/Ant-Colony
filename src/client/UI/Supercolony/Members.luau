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
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Common = require(script.Parent.Common)

local ROLE_ICON = { matriarch = "queens", council = "supercolony", member = "worker" } :: { [string]: string }
local BUTTON = 142
local STEP = BUTTON + 8

local function list(page: Frame, doc: Types.Supercolony)
	local listing = Ui.scroll({ Parent = page }, { Ui.list("y", 9), Ui.pad(4, 8, 8, 4) })
	local rowHeight = View.touch + 22
	local function row(
		order: number,
		icon: string,
		name: string,
		detail: string,
		buttons: number,
		tone: Color3?
	): Frame
		local room = rowHeight + 20 + buttons * STEP
		return Ui.card({ LayoutOrder = order, Size = UDim2.new(1, -6, 0, rowHeight), Parent = listing }, {
			Icons.at(icon, rowHeight - 20, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 12, 0.5, 0),
			}) :: GuiObject,
			Ui.fit(name, 25, {
				Position = UDim2.new(0, rowHeight + 6, 0.5, -30),
				Size = UDim2.new(1, -room, 0, 30),
			}),
			Ui.fit(detail, 21, {
				FontFace = Theme.body,
				TextColor3 = tone or Theme.textDim,
				Position = UDim2.new(0, rowHeight + 6, 0.5, 2),
				Size = UDim2.new(1, -room, 0, 25),
			}),
		})
	end
	local function place(parent: Frame, slot: number): Ui.Props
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
		local card = row(0, "allies", request.name, detail, 2, Theme.amber)
		Ui.button("Accept", "leaf", place(card, 2), function(button)
			Actions.send(button, nil, "AnswerSupercolonyRequest", uid, true)
		end)
		Ui.button("Decline", "bark", place(card, 1), function(button)
			Actions.send(button, nil, "AnswerSupercolonyRequest", uid, false)
		end)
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
			ROLE_ICON[member.role],
			if uid == me then `{member.name} (you)` else member.name,
			`{role}  -  {Format.short(member.trophies)} trophies  -  gave {Format.short(member.donated)}`,
			if not above then 0 elseif rank == 3 then 3 else 1
		)
		if above then
			Common.careful("Send away", "berry", place(card, 1), function(button)
				Actions.send(button, nil, "KickFromSupercolony", uid)
			end)
		end
		if above and rank == 3 then
			local council = member.role == "council"
			Ui.button(
				if council then "Demote" else "Promote",
				if council then "bark" else "dew",
				place(card, 2),
				function(button)
					Actions.send(
						button,
						nil,
						"SetSupercolonyRole",
						uid,
						if council then "member" else "council"
					)
				end
			)
			Common.careful("Crown", "plum", place(card, 3), function(button)
				Actions.send(button, nil, "SetSupercolonyRole", uid, "matriarch")
			end)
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
			local card = row(order, "home", plot.name or "Colony", `{plot.ownerName or ""}, in this yard`, 1)
			Ui.button("Invite", "honey", place(card, 1), function(button)
				Actions.send(button, function()
					Bridge.toast:Fire("info", `Invited {plot.ownerName or "them"}`)
				end, "InviteToSupercolony", owner)
			end)
		end
	end
end

return function(ctx: Window.Context)
	Common.pages(ctx, function(page, doc)
		if doc then
			list(page, doc)
		else
			Common.empty(ctx, page, "allies", "Friends from every yard gather in a supercolony.")
		end
	end)
end
