--!strict
-- What a player needs now and then: a small panel beside the menus with the rest of them, opened by "Help & More". It is
-- built each time it opens, so it costs nothing while it is closed. What waits in there is counted on that button.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Bridge = require(script.Parent.Parent.Bridge)
local Guide = require(script.Parent.Guide)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Trove = require(game:GetService("ReplicatedStorage").Shared.Util.Trove)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Item = {
	icon: string,
	text: string,
	tone: string,
	screen: string,
	free: () -> boolean, -- whether the player has got that far
	press: () -> (),
}
-- As the HUD draws its own tiles; the second value sets the badge
type Draw = (string, string, number, string?, Ui.Props, () -> ()) -> (TextButton, (string?) -> ())
export type More = {
	badge: (string, string?) -> (), -- what waits behind a menu: a number, "!" or nothing
	total: () -> string?, -- all of it
	toggle: () -> (),
	close: () -> (),
	panel: () -> Frame?,
}
local PAD = 14
local More = {}

-- `extra` adds rows under the tiles.
function More.mount(
	trove: Trove.Trove,
	root: Frame,
	opener: GuiObject,
	place: { at: Vector2, tile: number, gap: number },
	items: { Item },
	draw: Draw,
	changed: () -> (),
	extra: (Frame) -> ()
): More
	local COLUMNS = if View.compact then 4 else 3 -- short on a phone, narrow elsewhere: clear of the next goal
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
		beside.Activated:Connect(more.close)
		beside.Parent = layer
		local new = Ui.frame({
			Name = "More",
			Active = true,
			Position = UDim2.fromOffset(place.at.X, place.at.Y),
			Size = UDim2.fromOffset(place.tile * COLUMNS + place.gap * (COLUMNS - 1) + PAD * 2, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.soilDark,
			BackgroundTransparency = 0.1,
			ZIndex = 2,
			Parent = layer,
		}, {
			Ui.corner(22),
			Ui.stroke(4),
			Ui.pad(PAD),
			Ui.list("y", place.gap),
		})
		panel = new
		local shown: { Item } = {}
		for _, item in items do
			if item.free() then
				table.insert(shown, item)
			end
		end
		local rows = math.ceil(#shown / COLUMNS)
		local grid = Ui.frame({
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, rows * place.tile + (rows - 1) * place.gap),
			Parent = new,
		}, { Ui.grid(UDim2.fromOffset(place.tile, place.tile), place.gap) })
		local first: TextButton? = nil
		for i, item in shown do
			local button, set = draw(
				item.icon,
				item.text,
				place.tile,
				item.tone,
				{ LayoutOrder = i, Parent = grid },
				function()
					more.close()
					item.press()
				end
			)
			first = first or button
			setters[item.screen] = set
			set(waiting[item.screen])
			Guide.mark("menu:" .. item.screen, button)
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
		Guide.behind("menu:" .. item.screen, opener, item.free)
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
