--!strict
-- What a player needs now and then: a small panel beside the menus with the rest of the menus, opened by "More". It is
-- built each time it opens, so it costs nothing while it is closed. What waits in there is counted on that button.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Bridge = require(script.Parent.Parent.Bridge)
local Guide = require(script.Parent.Guide)
local HudParts = require(script.Parent.HudParts)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Trove = require(game:GetService("ReplicatedStorage").Shared.Util.Trove)
local Tap = require(script.Parent.Tap)
local Ui = require(script.Parent.Ui)

export type Item = {
	mark: string,
	text: string,
	screen: string,
	free: () -> boolean, -- whether the player has got that far
	press: () -> (),
	say: (() -> string)?, -- its word, when that changes
	guide: string?, -- what lessons call it, if not "menu:" and the screen
}
export type Place = {
	corner: Vector2, -- its top left one
	columns: number,
	cell: Vector2,
	look: { picture: number, letters: number },
}
export type More = {
	badge: (string, string?) -> (), -- what waits behind a menu: a number, "!" or nothing
	total: () -> string?, -- all of it
	toggle: () -> (),
	close: () -> (),
	panel: () -> Frame?,
}
local PAD = 16
local More = {}

-- `extra` adds rows under the menus.
function More.mount(
	trove: Trove.Trove,
	root: Frame,
	opener: GuiObject,
	place: Place,
	items: { Item },
	changed: () -> (),
	extra: (Frame) -> ()
): More
	local waiting: { [string]: string } = {}
	local setters: { [string]: (string?) -> () } = {}
	local holder: Frame? = nil
	local panel: Frame? = nil
	local more = {} :: More

	function more.badge(screen: string, value: string?)
		if waiting[screen] ~= value then
			waiting[screen] = value :: any
			local set = setters[screen]
			if set then
				set(value)
			end
			changed()
		end
	end
	function more.total(): string?
		local count, any = 0, false
		for _, item in items do
			local value = waiting[item.screen]
			if value and item.free() then
				any = true
				count += tonumber(value) or 1
			end
		end
		return if any then tostring(count) else nil
	end
	function more.panel(): Frame?
		return panel
	end
	function more.close()
		local old = holder
		if old then
			holder, panel = nil, nil
			table.clear(setters)
			local chosen = GuiService.SelectedObject
			if chosen and chosen:IsDescendantOf(old) then
				GuiService.SelectedObject = opener
			end
			old:Destroy()
		end
	end
	function more.toggle()
		if holder then
			more.close()
			return
		end
		local layer =
			Ui.frame({ Name = "MoreLayer", Size = UDim2.fromScale(1, 1), ZIndex = 40, Parent = root })
		holder = layer
		local beside = Instance.new("TextButton") -- a press anywhere else closes it
		beside.Name = "Beside"
		beside.Text = ""
		beside.BackgroundTransparency = 1
		beside.AutoButtonColor = false
		beside.Selectable = false
		beside.Size = UDim2.fromScale(1, 1)
		beside.Activated:Connect(function()
			if Tap.fresh() then
				more.close()
			end
		end)
		beside.Parent = layer
		local wide = place.cell.X * place.columns
		local new = Ui.frame({
			Name = "More",
			Active = true,
			Position = UDim2.fromOffset(place.corner.X, place.corner.Y),
			Size = UDim2.fromOffset(wide + PAD * 2, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.soil,
			ZIndex = 2,
			Parent = layer,
		}, {
			Ui.stroke(6),
			Ui.pad(PAD - 4, PAD),
			Ui.list("y", 6),
		})
		panel = new
		local shown: { Item } = {}
		for _, item in items do
			if item.free() then
				table.insert(shown, item)
			end
		end
		local rows = math.ceil(#shown / place.columns)
		local grid = Ui.frame({
			LayoutOrder = 1,
			Size = UDim2.fromOffset(wide, rows * place.cell.Y),
			Parent = new,
		}, { Ui.grid(UDim2.fromOffset(place.cell.X, place.cell.Y), 0) })
		local first: TextButton? = nil
		for i, item in shown do
			local button, set = HudParts.button({
				mark = item.mark,
				text = if item.say then item.say() else item.text,
				picture = place.look.picture,
				letters = place.look.letters,
				den = true,
			}, { Name = item.text, LayoutOrder = i, Parent = grid }, function()
				more.close()
				item.press()
			end)
			first = first or button
			setters[item.screen] = set
			set(waiting[item.screen])
			Guide.mark(item.guide or "menu:" .. item.screen, button)
		end
		extra(new)
		Motion.arrive(new, Vector2.new(-60, 0))
		Bridge.sound:Fire("hover")
		if UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
			GuiService.SelectedObject = first :: any
		end
	end
	-- whoever is sent to one of these is sent to the button first
	for _, item in items do
		Guide.behind(item.guide or "menu:" .. item.screen, opener, item.free)
	end
	trove:add(Bridge.open:Connect(more.close))
	trove:add(Bridge.mode:Connect(more.close))
	trove:add(Bridge.selected:Connect(function(uid: string?)
		if uid then
			more.close()
		end
	end))
	return more
end
return More
