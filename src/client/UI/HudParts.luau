--!strict
-- What the main screen is built of: earth with a ragged lit edge, and flat marks with a word under them.
local GuiService = game:GetService("GuiService")
local Earth = require(script.Parent.Earth)
local Marks = require(script.Parent.Marks)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local HudParts = {}

export type Measures = {
	drop: number, -- the strip hangs so much lower, where Roblox's own buttons leave no room beside them
	start: number, -- where its content begins, right of those
	ceiling: number, -- how far down it reaches
	goal: number, -- how high the goal is that hangs under it
	ground: number, -- how high the ground is
	wall: number, -- how wide the wall is
}
local MARGIN = 14
-- Where the earth is on this screen; cards and lessons keep clear of it.
function HudParts.measure(): Measures
	local compact = View.compact
	local taken = GuiService.TopbarInset.Min.X / View.scale + 8
	local drop = if View.width - taken < 960 then View.top else 0
	return {
		drop = drop,
		start = if drop > 0 then MARGIN else math.max(MARGIN, taken),
		ceiling = drop + (if compact then 82 else 74),
		goal = if compact then 46 else 54,
		ground = if compact then 104 else 118,
		wall = if compact then 104 else 96,
	}
end

-- A piece of earth that fills `parent` and is drawn again only when `shape` changes. Its lit sides are given by name; the
-- others reach `beyond` pixels past the parent, over the edge of the screen. It takes presses, so nobody walks by it.
export type Sides = { top: boolean?, bottom: boolean?, left: boolean?, right: boolean? }
local BEYOND = 400
function HudParts.earth(parent: GuiObject, lit: Sides, rough: number?): (Vector2) -> ()
	local drawn = Vector2.new(-1, -1)
	local old: Frame? = nil
	return function(size: Vector2)
		if size == drawn then
			return
		end
		drawn = size
		if old then
			old:Destroy()
			old = nil
		end
		if size == Vector2.zero then
			return
		end
		local left = if lit.left then 0 else BEYOND
		local top = if lit.top then 0 else BEYOND
		local root = Ui.frame({ Name = "Earth", Size = UDim2.fromOffset(size.X, size.Y), ZIndex = 0 }, {
			Ui.frame({
				Name = "Body",
				Active = true,
				Position = UDim2.fromOffset(-left, -top),
				Size = UDim2.fromOffset(
					size.X + left + (if lit.right then 0 else BEYOND),
					size.Y + top + (if lit.bottom then 0 else BEYOND)
				),
				BackgroundColor3 = Theme.ink,
				ZIndex = 4,
			}),
		})
		local deep: Earth.Edge = { rough = rough or 5, z = 1 }
		local long: Earth.Edge = { rough = rough or 5, z = 1, upright = true }
		if lit.bottom then
			Earth.edge(root, 0, size.Y, size.X, 1, deep)
		end
		if lit.top then
			Earth.edge(root, 0, 0, size.X, -1, deep)
		end
		if lit.left then
			Earth.edge(root, 0, 0, size.Y, -1, long)
		end
		if lit.right then
			Earth.edge(root, size.X, 0, size.Y, 1, long)
		end
		root.Parent = parent
		old = root
	end
end

export type Badge = (string?) -> ()
-- The red block with a number at the top left of a mark; the function sets what it says.
function HudParts.badge(body: Instance, at: UDim2): Badge
	local words = Ui.label("", 19, {
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
	})
	local badge = Ui.frame({
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = UDim2.fromOffset(28, 26),
		BackgroundColor3 = Theme.rust,
		Visible = false,
		ZIndex = 6,
		Parent = body,
	}, { words })
	return function(value: string?)
		badge.Visible = value ~= nil
		words.Text = value or ""
		badge.Size = UDim2.fromOffset(math.max(28, 14 + #words.Text * 11), 26)
	end
end

export type Look = { mark: string, text: string, picture: number, letters: number }
-- A flat mark with a word under it, and nothing around it. Returns the button, its badge and the word.
function HudParts.button(look: Look, props: Ui.Props, onPress: () -> ()): (TextButton, Badge, TextLabel)
	local own = table.clone(props)
	own.Name = own.Name or look.text
	local button, body = Ui.pressable(own, onPress)
	local tall = look.picture + 3 + look.letters
	Marks.at(look.mark, look.picture, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, -tall / 2),
		ZIndex = 2,
		Parent = body,
	})
	local word = Ui.label(look.text, look.letters, {
		Name = "Word",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.5, tall / 2 + 2),
		Size = UDim2.new(1, 4, 0, look.letters + 4),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 3,
		Parent = body,
	})
	return button, HudParts.badge(body, UDim2.new(0.5, -look.picture / 2, 0.5, -tall / 2 + 5)), word
end

-- A small dark slab with a mark and a few words. `hit` is the height one can press, `tall` what one sees.
function HudParts.chip(mark: string, tall: number, hit: number, onPress: () -> ()): (TextButton, TextLabel)
	local button, body = Ui.pressable({ Size = UDim2.fromOffset(120, hit) }, onPress)
	local words = Ui.label("", 21, {
		Position = UDim2.fromOffset(tall + 1, 0),
		Size = UDim2.new(1, -tall - 4, 1, 0),
		TextColor3 = Theme.light,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 2,
	})
	Ui.frame({
		Name = "Plate",
		Size = UDim2.new(1, 0, 0, tall),
		Parent = body,
	}, {
		Ui.slab(Theme.ink, 5) :: GuiObject,
		Marks.at(mark, tall - 14, { Position = UDim2.fromOffset(8, 7), ZIndex = 2 }),
		words,
	})
	return button, words
end
return HudParts
