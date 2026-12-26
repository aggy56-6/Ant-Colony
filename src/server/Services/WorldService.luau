--!strict
-- Lights the yard and makes sure there is one. A yard saved into the place wins, so it can be edited by hand; one from
-- before the challenge, the wishing well, solid mounds or the pass booth gets them added, and one from
-- before the market's bowl gets a new market.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Map = require(script.Parent.Parent.Map)
local WorldModel = require(ReplicatedStorage.Shared.Models.World)

local WorldService = {}

function WorldService.Init()
	Map.light()
	local saved = Workspace:FindFirstChild("World")
	if not saved then
		Map.build()
		return
	end
	WorldModel.renew(saved)
	if not saved:FindFirstChild("Mound") then
		WorldModel.mound(saved)
	end
	if not saved:FindFirstChild("Well") then
		WorldModel.well(saved)
	end
	if not saved:FindFirstChild("SolidMounds") then
		WorldModel.solid(saved)
	end
	if not saved:FindFirstChild("Passes") then
		WorldModel.booth(saved)
	end
	WorldModel.trim(saved)
	local version = saved:GetAttribute("Version")
	if RunService:IsStudio() and version and version ~= WorldModel.VERSION then
		warn(
			`The saved map is version {version}, the code builds version {WorldModel.VERSION}. To renew it (this replaces hand edits), `
				.. "stop, reopen the place and run in the command bar: require(game.ServerScriptService.Server.Map).save()"
		)
	end
end
return WorldService
