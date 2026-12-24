--!strict
-- "Go there" on the war map: a dark sheet with the name of the place, the avatar is moved behind it, and the camera
-- looks at the place once the sheet lifts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Game = require(Shared.Config.Game)
local Net = require(Shared.Net)
local Bridge = require(script.Parent.Parent.Bridge)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local CLOSE, LIFT = 0.15, 0.25 -- seconds the sheet takes to come and to go
local THERE = 15 -- studs from the spot that count as having arrived
local PATIENCE = 1 -- seconds to wait until the device sees its avatar there; the answer can be faster than the move

local Travel = {}
local underWay = false
local ready = 0

type Sheet = { lift: () -> () }
-- With reduced motion there is none: a plain cut is calmer than a flash of dark.
local function lower(name: string, icon: string): Sheet
	if Motion.still() then
		return { lift = function() end }
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Travel"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 25 -- over the windows and what pops up over them
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local sheet = Instance.new("CanvasGroup")
	Ui.apply(sheet, {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.ink,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Active = true, -- nothing under it can be pressed meanwhile
		Parent = gui,
	}, {
		Icons.view(icon, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromOffset(110, 110),
		}) :: any,
		Ui.fit(name, 44, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.54),
			Size = UDim2.new(0.8, 0, 0, 52),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 4),
	})
	Ui.tween(sheet, CLOSE, { GroupTransparency = 0 })
	task.wait(CLOSE)
	return {
		lift = function()
			Ui.tween(sheet, LIFT, { GroupTransparency = 1 })
			task.delay(LIFT, function()
				gui:Destroy()
			end)
		end,
	}
end

local function arrive(spot: Vector3)
	local player = Players.LocalPlayer :: Player
	local deadline = os.clock() + PATIENCE
	repeat
		local character = player.Character
		if character and (character:GetPivot().Position - spot).Magnitude < THERE then
			break
		end
		task.wait()
	until os.clock() > deadline
	Bridge.arrived:Fire()
	task.wait() -- the camera turns in the next frame
	task.wait()
end

-- `id`: a territory, somebody's base (home_<slot>) or a termite outpost. The server picks the spot.
function Travel.to(button: Ui.Button, id: string, name: string, icon: string)
	if underWay then
		return
	elseif os.clock() < ready then
		Bridge.toast:Fire("info", "Catch your breath first")
		return
	end
	underWay = true
	task.spawn(function()
		button.setBusy(true)
		Bridge.cancel:Fire() -- a building in hand stays in the Stash
		Bridge.sound:Fire("travel")
		local sheet = lower(name, icon)
		Bridge.warCamera:Fire(false) -- down from the overhead view first: it holds the avatar where it stands
		Bridge.arrived:Fire()
		local ok, result = Net.request("Visit", id)
		if ok then
			ready = os.clock() + Game.TRAVEL.COOLDOWN
			Bridge.did:Fire("Visit", id)
			Bridge.open:Fire(nil)
			arrive(result :: Vector3)
		else
			button.setBusy(false)
			Bridge.sound:Fire("error")
			Bridge.toast:Fire("bad", if type(result) == "string" then result else "That didn't work")
		end
		sheet.lift()
		underWay = false
	end)
end
return Travel
