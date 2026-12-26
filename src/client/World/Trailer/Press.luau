--!strict
-- The Attack button, pressed by a drawn cursor. The order is the one the button gives (UI/March).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent.Parent
local Shared = ReplicatedStorage.Shared
local Territories = require(Shared.Config.Territories)
local Clock = require(Shared.Util.Clock)
local Trove = require(Shared.Util.Trove)
local State = require(Client.State)
local Facts = require(Client.UI.Facts)
local March = require(Client.UI.March)

local ARROW = "rbxasset://textures/Cursors/KeyboardMouse/ArrowFarCursor.png"
local Press = { AT = 0.7 } -- seconds into the take

local function button(): GuiObject?
	local gui = (Players.LocalPlayer :: Player):FindFirstChild("PlayerGui")
	local hud = gui and gui:FindFirstChild("Hud")
	return if hud then (hud:FindFirstChild("Attack", true) :: any) :: GuiObject? else nil
end

function Press.order()
	local id = tostring((Players.LocalPlayer :: Player).UserId)
	local slot = tonumber(Facts.slotOf(State.world, id) or "")
	if not slot then
		return
	end
	local plan = March.plan(State.me, State.world, id, Clock.now(), Territories.plotCFrame(slot).Position)
	if plan.act == "attack" and plan.place then
		March.order(plan.place, plan.name, plan.keys)
	else
		warn(`Trailer: the Attack button says "{plan.act}"`)
	end
end

function Press.start(trove: Trove.Trove, screen: Instance): (number) -> ()
	local cursor = Instance.new("ImageLabel")
	cursor.Name = "Cursor"
	cursor.Image = ARROW
	cursor.BackgroundTransparency = 1
	cursor.AnchorPoint = Vector2.new(0.5, 0.5)
	cursor.Size = UDim2.fromOffset(110, 110)
	cursor.ZIndex = 5
	cursor.Parent = screen
	local target = button()
	local press = Instance.new("UIScale")
	press.Parent = target
	trove:add(press)
	return function(t: number)
		local tall = workspace:GetAttribute("TrailerTall") == true
		cursor.Visible = target ~= nil and not tall
		if not target then
			return
		end
		local size = (workspace.CurrentCamera :: Camera).ViewportSize
		-- the screen's own corner lies above the one positions are counted from
		local middle = target.AbsolutePosition
			+ target.AbsoluteSize * Vector2.new(0.6, 0.6)
			+ (game:GetService("GuiService"):GetGuiInset())
		local k = math.clamp(t / (Press.AT - 0.15), 0, 1)
		k = 1 - (1 - k) ^ 3
		local at = (size * Vector2.new(0.55, 0.5)):Lerp(middle, k)
		cursor.Position = UDim2.fromOffset(at.X, at.Y)
		local down = math.max(0, 1 - math.abs(t - Press.AT) / 0.12)
		press.Scale = 1 - 0.1 * down
		cursor.Size = UDim2.fromOffset(110 - 22 * down, 110 - 22 * down)
	end
end

return Press
