--!strict
-- The owner looks through a player's eyes. The player's client sends what is on its screen (client/Spectate/Sender) while
-- somebody watches and only then; this passes it on to whoever does. AdminService decides who may.
local Server = script.Parent.Parent
local Bus = require(Server.Bus)
local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local LOOK = 0.5 -- seconds between two looks at where the watched avatars are

local SpectateService = {}
local watching: { [Player]: Player } = {} -- who watches -> whom

local function watched(target: Player): boolean
	for _, other in watching do
		if other == target then
			return true
		end
	end
	return false
end

-- Roblox sends each player the part of the yard around their avatar; who watches needs the part around the other's.
local function focus()
	for watcher, target in watching do
		local body = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
		if body and watcher.ReplicationFocus ~= body then
			watcher.ReplicationFocus = body :: any
		end
	end
end

local function finish(watcher: Player, reason: string?)
	local target = watching[watcher]
	if not target then
		return
	end
	watching[watcher] = nil
	if watcher.Parent then
		watcher.ReplicationFocus = nil :: any
		Net.fire(watcher, "Mirror", "over", reason)
	end
	if target.Parent and not watched(target) then
		Net.fire(target, "Mirror", "share", false)
	end
end

function SpectateService.begin(watcher: Player, target: Player): (boolean, string)
	if watcher == target then
		return false, "Choose another player first"
	elseif watching[target] then
		return false, "They are watching somebody themselves"
	elseif watched(watcher) then
		return false, "Somebody is watching you"
	end
	finish(watcher)
	watching[watcher] = target
	focus()
	Net.fire(watcher, "Mirror", "watch", `{target.DisplayName} (@{target.Name})`)
	Net.fire(target, "Mirror", "share", true) -- again for a second watcher: it starts with the whole screen
	return true, `Watching {target.DisplayName}`
end

function SpectateService.stop(watcher: Player)
	finish(watcher)
end

function SpectateService.Init()
	Net.handle("ShareScreen", function(player: Player, frame: buffer)
		local seen = false
		for watcher, target in watching do
			if target == player then
				seen = true
				Net.fire(watcher, "Mirror", "frame", frame)
			end
		end
		return seen
	end)
end

function SpectateService.Start()
	Bus.leaving:Connect(function(colony: Colony)
		local player = colony.player
		finish(player)
		for watcher, target in table.clone(watching) do
			if target == player then
				finish(watcher, `{player.DisplayName} left`)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(LOOK)
			focus()
		end
	end)
end
return SpectateService
