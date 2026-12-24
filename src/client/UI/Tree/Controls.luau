--!strict
-- The three round buttons over a Canvas: closer, wider, and back to where it began.
local UI = script.Parent.Parent
local Art = require(UI.Art)
local Theme = require(UI.Theme)
local Canvas = require(UI.Tree.Canvas)
local Ui = require(UI.Ui)
local View = require(UI.View)

local GAP = 8

local function control(
	parent: Instance,
	name: string,
	order: number,
	tone: Theme.Tone,
	deep: Color3,
	press: () -> ()
): Frame
	local size = View.touch - 2
	local _, body = Ui.pressable({
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromOffset(size, size),
		Parent = parent,
	}, press)
	return Ui.frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.white,
		Parent = body,
	}, {
		Ui.round(),
		Ui.stroke(3.5),
		Ui.gradient(tone.face:Lerp(deep, 0.25), tone.lip:Lerp(deep, 0.45)),
		Art.rim(math.floor(size / 2), 3, 0.5) :: any,
	})
end
local function mark(parent: Frame, wide: number, tall: number, round: boolean?): Frame
	return Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(wide, tall),
		BackgroundColor3 = Theme.white,
		ZIndex = 3,
		Parent = parent,
	}, { if round then Ui.round() else Ui.corner(3) })
end

local Controls = {}
-- In the lower left corner of `parent`, or with `row` side by side in the upper left one; `home` = the way back.
function Controls.new(
	parent: Instance,
	tone: Theme.Tone,
	deep: Color3,
	canvas: Canvas.Canvas,
	home: () -> (),
	row: boolean?
): Frame
	local short, long = View.touch - 2, (View.touch - 2) * 3 + GAP * 2
	local controls = Ui.frame({
		Name = "Controls",
		AnchorPoint = Vector2.new(0, if row then 0 else 1),
		Position = if row then UDim2.fromOffset(12, 12) else UDim2.new(0, 12, 1, -12),
		Size = if row then UDim2.fromOffset(long, short) else UDim2.fromOffset(short, long),
		ZIndex = 5,
		Parent = parent,
	}, { Ui.list(if row then "x" else "y", GAP) })
	local closer = control(controls, "ZoomIn", 1, tone, deep, function()
		canvas.zoom(Canvas.BUTTON)
	end)
	mark(closer, 26, 7)
	mark(closer, 7, 26)
	local wider = control(controls, "ZoomOut", 2, tone, deep, function()
		canvas.zoom(1 / Canvas.BUTTON)
	end)
	mark(wider, 26, 7)
	local back = control(controls, "Recenter", 3, tone, deep, home)
	for _, bar in { { 34, 5 }, { 5, 34 } } do
		mark(back, bar[1], bar[2])
	end
	local eye = mark(back, 22, 22, true)
	eye.ZIndex, eye.BackgroundColor3 = 4, tone.lip
	Ui.stroke(4, Theme.white).Parent = eye
	mark(back, 8, 8, true).ZIndex = 5
	return controls
end
return Controls
