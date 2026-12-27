--!strict
-- Both ends of the owner's look through a player's eyes: a watched client sends its screen, the owner's shows it instead of
-- their own. Who may is decided by the server (AdminService, SpectateService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Net = require(ReplicatedStorage.Shared.Net)
local Trove = require(ReplicatedStorage.Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local Codec = require(Client.Spectate.Codec)
local NewScreen = require(Client.Spectate.Screen)
local Sender = require(Client.Spectate.Sender)
local CameraController = require(script.Parent.CameraController)

local SpectateController = {}
local sending: (() -> ())? = nil
local watching: { trove: Trove.Trove, screen: NewScreen.Screen }? = nil

local function leave()
	local w = watching
	if w then
		watching = nil
		w.trove:clean()
	end
end

local function stop()
	leave()
	Net.request("Admin", "unwatch", tostring((Players.LocalPlayer :: Player).UserId))
end

local function watch(name: string)
	leave()
	local trove = Trove.new()
	local player = Players.LocalPlayer :: Player
	local playerGui = player:WaitForChild("PlayerGui")
	local camera = Workspace.CurrentCamera :: Camera
	local fov = camera.FieldOfView
	Bridge.open:Fire(nil)
	Bridge.warCamera:Fire(false)
	Bridge.cancel:Fire()
	Bridge.play:Fire(true) -- as during one of the Ant Games: notices, tips and cards wait
	trove:add(function()
		Bridge.play:Fire(false)
	end)
	CameraController.hold(true)
	trove:add(function()
		local now = Workspace.CurrentCamera :: Camera
		now.CameraType = Enum.CameraType.Custom
		now.FieldOfView = fov
		CameraController.hold(false)
	end)

	-- The owner's own interface leaves, panels over their buildings included, and whatever of it comes meanwhile.
	local hidden: { [Instance]: boolean } = {}
	trove:add(function()
		for gui in hidden do
			if gui.Parent then
				(gui :: any).Enabled = true
			end
		end
	end)
	local screen = NewScreen(name, function()
		task.spawn(stop)
	end)
	trove:add(screen.close)
	RunService:BindToRenderStep("Spectate", Enum.RenderPriority.Last.Value, function(dt)
		for _, gui in playerGui:GetChildren() :: { any } do
			if
				gui:IsA("LayerCollector")
				and gui.Enabled
				and gui ~= screen.gui
				and not gui:GetAttribute("Spectate")
			then
				hidden[gui] = true
				gui.Enabled = false
			end
		end
		screen.step(dt)
	end)
	trove:add(function()
		RunService:UnbindFromRenderStep("Spectate")
	end)
	trove:add(UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonB then
			stop()
		end
	end))
	watching = { trove = trove, screen = screen }
end

function SpectateController.Init()
	Net.on("Mirror", function(what: string, value: any)
		if what == "share" then
			if sending then
				sending()
			end
			sending = if value then Sender.start() else nil
		elseif what == "watch" then
			watch(value)
		elseif what == "frame" and watching then
			local frame = Codec.unpack(value)
			if frame then
				watching.screen.apply(frame)
			end
		elseif what == "over" and watching then
			leave()
			if value then
				Bridge.toast:Fire("info", value)
			end
		end
	end)
end
return SpectateController
