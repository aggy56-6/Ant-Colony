--!strict
-- Things that float above every screen: toasts, yes/no questions and reward pop-ups.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Trove = require(ReplicatedStorage.Shared.Util.Trove)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local TOAST_SECONDS = 4
local TOAST_MAX = 4
local Popups = {}

local toneOf: { [string]: { tone: string, icon: string } } = {
	info = { tone = "dew", icon = "flag" },
	good = { tone = "leaf", icon = "yes" },
	bad = { tone = "berry", icon = "no" },
	reward = { tone = "honey", icon = "gift" },
}

export type Toasts = { show: (string, string) -> () }
function Popups.toasts(layer: Instance): Toasts
	local holder = Ui.frame({
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if View.compact then 150 else 214),
		Size = UDim2.fromOffset(620, 0),
		ZIndex = 20,
		Parent = layer,
	}, { Ui.list("y", 8, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local live: { { text: string, frame: Frame, expires: number, label: TextLabel, count: number, pop: Motion.Spring } } =
		{}
	local order = 0
	local function drop(index: number)
		local entry = table.remove(live, index)
		if entry then
			if Motion.still() then
				entry.frame:Destroy()
			else
				entry.pop.to(0)
				task.delay(0.16, function()
					entry.frame:Destroy()
				end)
			end
		end
	end
	return {
		show = function(kind: string, text: string)
			if kind == "info" and State.get("me.settings.notifications") == false then
				return
			end
			for _, entry in live do
				if entry.text == text then -- repeats stack instead of flooding the screen
					entry.count += 1
					entry.pop.kick(3)
					entry.label.Text = `{text}  x{entry.count}`
					entry.expires = os.clock() + TOAST_SECONDS
					return
				end
			end
			if #live >= TOAST_MAX then
				drop(1)
			end
			if kind == "info" then
				Bridge.sound:Fire("notify")
			end
			local style = toneOf[kind] or toneOf.info
			local tone = Theme.tones[style.tone]
			order += 1
			local label = Ui.label(text, 23, {
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 30),
				TextTruncate = Enum.TextTruncate.None,
				LayoutOrder = 2,
			}, 2.5)
			local scale = Instance.new("UIScale")
			local frame = Ui.frame({
				LayoutOrder = order,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 50),
				BackgroundColor3 = Theme.white,
				Parent = holder,
			}, {
				Ui.corner(18),
				Ui.stroke(3),
				Ui.gradient(tone.light, tone.face),
				Ui.pad(0, 20, 0, 10),
				Ui.list("x", 8),
				Icons.at(style.icon, 40, { LayoutOrder = 1 }),
				label,
				scale,
			})
			Motion.sweep(frame, 18)
			local pop = Motion.spring(frame, 0.4, 3, 0.45, function(value)
				scale.Scale = math.max(0.02, value)
			end)
			pop.set(0.4)
			pop.to(1)
			local entry = {
				pop = pop,
				text = text,
				frame = frame,
				label = label,
				count = 1,
				expires = os.clock() + TOAST_SECONDS,
			}
			table.insert(live, entry)
			task.spawn(function()
				repeat
					task.wait(0.2)
				until os.clock() >= entry.expires or not frame.Parent
				local index = table.find(live, entry)
				if index then
					drop(index)
				end
			end)
		end,
	}
end

-- A small framed dialog over everything. Returns its body, a footer for buttons, and a close function.
function Popups.dialog(
	layer: Instance,
	title: string,
	icon: string,
	height: number,
	onClosed: (() -> ())?,
	options: { width: number }?
): (Frame, Frame, () -> ())
	local trove = Trove.new()
	local shade = trove:add(Instance.new("TextButton"))
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Selectable = false
	shade.Modal = true
	shade.BackgroundColor3 = Color3.fromRGB(24, 14, 8)
	shade.BackgroundTransparency = 0.4
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 30
	shade.Parent = layer

	local body = Ui.frame({
		Position = UDim2.fromOffset(24, 62),
		Size = UDim2.new(1, -48, 1, -62 - View.touch - 34),
	})
	local footer = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -18),
		Size = UDim2.new(1, -48, 0, View.touch),
	}, { Ui.list("x", 14, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local pop = Instance.new("UIScale")
	local dialog = Ui.frame({
		Name = "Dialog",
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(if options then options.width else 560, height + 62 + View.touch + 34),
		BackgroundColor3 = Theme.cream,
		Parent = shade,
	}, {
		Ui.corner(24),
		Ui.stroke(5),
		pop,
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 8),
			Size = UDim2.fromOffset(400, 58),
			BackgroundColor3 = Theme.white,
			ZIndex = 2,
		}, {
			Ui.corner(18),
			Ui.stroke(4),
			Ui.gradient(Theme.tones.honey.light, Theme.tones.honey.face),
			Icons.at(
				icon,
				88,
				{ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -30, 0.5, -4), ZIndex = 3 }
			),
			Ui.title(title, 34, "silver", {
				Position = UDim2.fromOffset(62, 6),
				Size = UDim2.new(1, -78, 1, -12),
				TextXAlignment = Enum.TextXAlignment.Center,
			}, 3),
		}),
		body,
		footer,
	})
	Motion.arrive(dialog, Vector2.new(0, -70))
	local open = Motion.spring(dialog, 0.7, 2.8, 0.45, function(value)
		pop.Scale = value
	end)
	open.set(0.7)
	open.to(1)
	local closed = false
	local function close()
		if not closed then
			closed = true
			trove:clean()
			if onClosed then
				onClosed()
			end
		end
	end
	return body, footer, close
end

function Popups.selectOnGamepad(button: Ui.Button)
	if UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
		GuiService.SelectedObject = button.root
	end
end

export type Question = {
	title: string,
	text: string,
	icon: string,
	yes: string,
	tone: string?,
	onYes: () -> (),
}
function Popups.confirm(layer: Instance, q: Question): () -> ()
	local body, footer, close = Popups.dialog(layer, q.title, q.icon, 110)
	Ui.body(q.text, 25, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Parent = body,
	})
	local size = UDim2.fromOffset(220, View.touch)
	Ui.button("Cancel", "bark", { LayoutOrder = 1, Size = size, Parent = footer }, close)
	Popups.selectOnGamepad(
		Ui.button(q.yes, q.tone or "leaf", { LayoutOrder = 2, Size = size, Parent = footer }, function()
			close()
			q.onYes()
		end)
	)
	return close
end

export type Reward = { icon: string, text: string }
-- A list of things the player got, with one button.
function Popups.rewards(
	layer: Instance,
	title: string,
	icon: string,
	intro: string,
	items: { Reward }
): () -> ()
	local perRow = 4
	local rows = math.clamp(math.ceil(#items / perRow), 1, 2)
	local body, footer, close = Popups.dialog(layer, title, icon, 44 + rows * 100)
	Ui.body(intro, 24, {
		Size = UDim2.new(1, 0, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = body,
	})
	local grid =
		Ui.scroll({ Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40), Parent = body })
	Ui.apply(Ui.grid(UDim2.fromOffset(116, 92), 10) :: any, {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = grid,
	})
	Ui.pad(3).Parent = grid
	for i, item in items do
		Ui.card({ LayoutOrder = i, Parent = grid }, {
			Icons.at(
				item.icon,
				54,
				{ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5) }
			) :: GuiObject,
			Ui.fit(item.text, 21, {
				Position = UDim2.new(0, 6, 1, -30),
				Size = UDim2.new(1, -12, 0, 24),
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
		})
	end
	Popups.selectOnGamepad(
		Ui.button("Great!", "leaf", { Size = UDim2.fromOffset(240, View.touch), Parent = footer }, close)
	)
	Bridge.sound:Fire("reward")
	return close
end
return Popups
