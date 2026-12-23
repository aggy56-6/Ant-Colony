--!strict
-- Pieces shared by the tabs of the supercolony screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local State = require(UI.Parent.State)
local Palette = require(Shared.Config.Palette)
local Logic = require(Shared.Logic.Supercolony)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Art = require(UI.Art)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local SURE_SECONDS = 3
local Common = {
	roleName = { matriarch = "Matriarch", council = "Council", member = "Member" } :: { [string]: string },
}

function Common.uid(): string
	return tostring((Players.LocalPlayer :: Player).UserId)
end
function Common.group(): Types.Supercolony?
	return State.me.derived.supercolony
end
function Common.rank(): number
	local doc = Common.group()
	return if doc then Logic.rank(doc, Common.uid()) else 0
end

-- Calls `paint` with a fresh page whenever the shared document or the player's own membership changes.
function Common.pages(ctx: Window.Context, paint: (Frame, Types.Supercolony?) -> ()): () -> ()
	local shown: string? = nil
	local page: Frame? = nil
	local function repaint()
		if page then
			page:Destroy()
		end
		local fresh = Ui.frame({ Size = UDim2.fromScale(1, 1), Parent = ctx.body })
		page = fresh
		paint(fresh, Common.group())
	end
	local function check()
		local doc, mine = Common.group(), State.me.supercolony
		local rev = if doc then `{doc.id} {doc.rev}` else ""
		local key = `{rev}|{mine.id}|{mine.request}|{mine.op ~= nil}|{mine.chestWeek}`
		if key ~= shown then
			shown = key
			repaint()
		end
	end
	ctx.observe("me.derived.supercolony", check)
	ctx.observe("me.supercolony", check)
	return repaint
end

-- Coloured plate with the emblem on it
function Common.crest(color: number, emblem: string, side: number, props: Ui.Props): Frame
	local tint = Palette.colony[color] or Palette.neutral
	return Ui.apply(
		Ui.frame(
			{ Size = UDim2.fromOffset(side, side), BackgroundColor3 = Theme.white },
			{
				Ui.corner(14),
				Ui.stroke(3),
				Ui.gradient(Ui.shade(tint, 0.25), Ui.shade(tint, -0.2)),
				Icons.emblem(emblem, Theme.white, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(side - 14, side - 14),
				}),
			} :: { any }
		),
		props
	)
end

-- What a tab shows to someone without a supercolony.
function Common.empty(ctx: Window.Context, page: Frame, icon: string, text: string)
	Art.empty("plum", "camp", icon, text, { Position = UDim2.new(0.5, 0, 0.5, -44), Parent = page })
	Ui.button("Find a supercolony", "leaf", {
		AnchorPoint = Vector2.new(0.5, 0),
		Name = "Glint",
		Position = UDim2.new(0.5, 0, 0.5, 112),
		Size = UDim2.fromOffset(300, View.touch),
		Parent = page,
	}, function()
		ctx.select("find")
	end)
end

-- A cup with a number beside it, for lists; the words after it always start at the same place.
function Common.tally(trophies: number, words: string, props: Ui.Props, ink: Color3?): Frame
	local line = Ui.frame(
		{ Name = "Tally" },
		{
			Icons.at("trophy", 28, { Position = UDim2.new(0, 0, 0.5, -14) }),
			Ui.fit(Format.short(trophies), 22, {
				Position = UDim2.fromOffset(33, 0),
				Size = UDim2.new(0, 66, 1, 0),
				TextColor3 = Theme.tones.honey.light,
			}, 2),
			Ui.fit(words, 21, {
				FontFace = Theme.body,
				TextColor3 = ink or Theme.textDim,
				Position = UDim2.fromOffset(106, 0),
				Size = UDim2.new(1, -106, 1, 0),
			}),
		} :: { any }
	)
	return Ui.apply(line, props)
end

-- For steps that can't be undone: the first press arms the button, the second one does it.
function Common.careful(text: string, tone: string, props: Ui.Props, onSure: (Ui.Button) -> ()): Ui.Button
	local armed = 0
	return Ui.button(text, tone, props, function(button)
		if os.clock() < armed then
			armed = 0
			button.setText(text)
			onSure(button)
			return
		end
		armed = os.clock() + SURE_SECONDS
		button.setText("Sure?")
		task.delay(SURE_SECONDS, function()
			if button.root.Parent and os.clock() >= armed then
				button.setText(text)
			end
		end)
	end)
end
return Common
