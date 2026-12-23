--!strict
-- Search by tag, those in this yard, and the global ranking.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Logic = require(Shared.Logic.Supercolony)
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

type Rows = { Types.SupercolonySummary }
type Results = { found: Rows?, yard: Rows?, top: Rows? }
local MEDALS = { Theme.amber, Color3.fromRGB(214, 220, 236), Color3.fromRGB(222, 146, 92) }

return function(ctx: Window.Context)
	local results: Results? = nil
	local problem: string? = nil
	local ticket = 0
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, View.touch + 12),
		Size = UDim2.new(1, 0, 1, -View.touch - 12),
		Parent = ctx.body,
	}, { Ui.list("y", 9), Ui.pad(4, 8, 8, 4) })
	local rowHeight = View.touch + 26

	local function note(order: number, text: string)
		Art.section(text, Theme.tones.honey.face, {
			LayoutOrder = order,
			Size = UDim2.new(1, -10, 0, 36),
			Parent = listing,
		})
	end
	local function joinButton(s: Types.SupercolonySummary, card: Frame)
		local mine = State.me.supercolony
		local weak = Logic.strength(State.me.buildings) < s.minStrength
		local full = s.members >= s.size
		local text = if mine.request == s.id
			then "Asked"
			elseif full then "Full"
			elseif weak then "Too weak"
			elseif s.open then "Join"
			else "Ask to join"
		Ui.button(text, if s.open then "leaf" else "dew", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(166, View.touch),
			Parent = card,
		}, function(button)
			Actions.send(button, function(how: any)
				Bridge.sound:Fire("reward")
				if how == "joined" then
					Bridge.toast:Fire("good", `Welcome to {s.name}!`)
					ctx.select("home")
				else
					Bridge.toast:Fire("good", `Asked {s.name}. Their council decides`)
				end
			end, "JoinSupercolony", s.id)
		end).setEnabled(not mine.request and not full and not weak)
	end
	local function row(order: number, s: Types.SupercolonySummary, place: number?)
		local textLeft = rowHeight + (if place then 70 else 14)
		local detail = `{Format.short(s.trophies)} trophies  -  {s.members} / {s.size} members`
		if s.minStrength > 0 then
			detail ..= `  -  strength {Format.short(s.minStrength)}`
		end
		local card = Art.row(
			Palette.colony[s.color] or Palette.neutral,
			ctx.width - 16,
			rowHeight,
			Icons.emblem(s.emblem, Theme.white, { Size = UDim2.fromOffset(rowHeight - 14, rowHeight - 14) }),
			{ LayoutOrder = order, Parent = listing },
			{
				Ui.fit(`[{s.tag}] {s.name}`, 28, {
					Position = UDim2.new(0, textLeft, 0.5, -34),
					Size = UDim2.new(1, -textLeft - 196, 0, 32),
				}, 3) :: GuiObject,
				Ui.fit(detail, 21, {
					FontFace = Theme.body,
					TextColor3 = Theme.textDim,
					Position = UDim2.new(0, textLeft, 0.5, 2),
					Size = UDim2.new(1, -textLeft - 196, 0, 25),
				}),
			}
		)
		if place then
			local medal = MEDALS[place] or Theme.soil
			Ui.frame({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, rowHeight + 12, 0.5, 0),
				Size = UDim2.fromOffset(48, 48),
				BackgroundColor3 = Theme.white,
				Parent = card,
			}, {
				Ui.round(),
				Ui.stroke(3.5),
				Ui.gloss(Ui.shade(medal, 0.35), medal),
				Art.rim(24, 3, 0.35) :: any,
				Ui.fit(tostring(place), 30, {
					Size = UDim2.fromScale(1, 1),
					TextXAlignment = Enum.TextXAlignment.Center,
				}, 3.5),
			})
		end
		if State.me.supercolony.id == s.id then
			Ui.fit("Yours", 24, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -20, 0.5, 0),
				Size = UDim2.fromOffset(150, 28),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = Theme.good,
				Parent = card,
			})
		elseif not State.me.supercolony.id then
			joinButton(s, card)
		end
	end

	local function paint()
		Ui.clear(listing)
		if not results then
			note(1, problem or "Sniffing around...")
			return
		end
		local shown = results
		local near: Rows = shown.found or shown.yard or {} :: Rows
		if shown.found then
			note(1, if #near > 0 then "Found" else "Nobody carries that tag")
		elseif #near > 0 then
			note(1, "In this yard")
		end
		for i, s in near do
			row(1 + i, s)
		end
		if shown.top then
			note(
				100,
				if #shown.top > 0 then "Most trophies anywhere" else "Nobody is ranked yet. Be the first!"
			)
			for i, s in shown.top do
				row(100 + i, s, i)
			end
		end
	end
	local function look(tag: string?)
		ticket += 1
		local mine = ticket
		results, problem = nil, nil
		paint()
		task.spawn(function()
			local ok, answer = Net.request("BrowseSupercolonies", tag)
			if mine ~= ticket then
				return
			elseif ok then
				results = answer
			else
				problem = if type(answer) == "string" then answer else "That didn't work"
			end
			paint()
		end)
	end

	local input = Ui.input("Search by tag", { Size = UDim2.new(1, -332, 0, View.touch), Parent = ctx.body })
	local function search()
		local tag = input.Text:gsub("%A", ""):sub(1, 4)
		look(if tag ~= "" then tag else nil)
	end
	input.FocusLost:Connect(function(entered: boolean)
		if entered then
			search()
		end
	end)
	for i, text in { "Search", "Show best" } do
		Ui.button(text, if i == 1 then "dew" else "honey", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -(2 - i) * 162, 0, 0),
			Size = UDim2.fromOffset(154, View.touch),
			Parent = ctx.body,
		}, function()
			if i == 2 then
				input.Text = ""
			end
			search()
		end)
	end
	look(nil)
	local known = ""
	ctx.observe("me.supercolony", function(mine: Types.SupercolonyMembership)
		local key = `{mine.id} {mine.request}`
		if key ~= known then
			known = key
			paint()
		end
	end)
	ctx.trove:add(function()
		ticket += 1 -- an answer still on its way has nowhere to go
	end)
end
