--!strict
-- What the player does during a take: a drawn cursor, buildings placed by hand, menus opened. All of it goes through the
-- functions the real buttons call. Times are seconds into the take.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent.Parent
local Territories = require(Shared.Config.Territories)
local Ants = require(Shared.Models.Ants)
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local BuildingRenderer = require(Client.Controllers.BuildingRenderer)
local PrestigeFilm = require(Client.World.PrestigeFilm)
local ContextBar = require(Client.World.ContextBar)
local Pointer = require(Client.World.Pointer)
local Stores = require(Client.World.Stores)
local Fight = require(script.Parent.Fight)
local Games = require(script.Parent.Games)
local Play = require(script.Parent.Play)
local Storm = require(script.Parent.Storm)
local Tree = require(script.Parent.Tree)
local Shots = require(script.Parent.Shots)
local Press = require(script.Parent.Press)

export type Act = {
	layers: { [string]: number }, -- interface layers left on, and how much larger than life
	show: number?, -- when they come
	hide: number?, -- when they go
	-- (trove, plot, screen, colony colour); returns its step, and whether the take may begin
	start: ((Trove.Trove, CFrame, Instance, Color3) -> ((number) -> (), (() -> boolean)?))?,
	lead: number?, -- seconds behind the plain frame before the take
	rush: boolean?, -- gets ready at full speed
	camera: boolean?, -- brings a camera of its own; else the one in Shots is used
	play: boolean?, -- as the player sees it: avatar, buttons, labels
	tall: boolean?, -- its layers can stand upright in a tall picture
	aside: number?, -- studs its own camera steps to the right in a tall picture, which would cut off the one it is about
	cues: { { at: number, run: () -> () } },
}

local ARROW = "rbxasset://textures/Cursors/KeyboardMouse/ArrowFarCursor.png"
local V = Vector3.new
local GOLDEN = 1.2 -- seconds of the film of a prestige that are over when its take starts

type Aim = { t: number, at: Vector3 }
local HAND: { Aim } = { -- on the ground of the plot
	{ t = 0, at = V(2, 0, -36) },
	{ t = 0.55, at = V(-5, 0, -52) },
	{ t = 0.85, at = V(-5, 0, -52) },
	{ t = 1.25, at = V(10, 0, -47) },
	{ t = 1.45, at = V(10, 0, -47) },
	{ t = 1.75, at = V(1, 0, -34) },
	{ t = 3.5, at = V(1, 0, -34) },
}
local function aim(t: number): Vector3
	for i = #HAND - 1, 1, -1 do
		local a, b = HAND[i], HAND[i + 1]
		if t >= a.t then
			local k = math.min(1, (t - a.t) / (b.t - a.t))
			return a.at:Lerp(b.at, k * k * (3 - 2 * k))
		end
	end
	return HAND[1].at
end

local confirm: (() -> ())? = nil
local function click()
	if confirm then
		confirm()
	end
end
local function take(id: string): () -> ()
	return function()
		Bridge.place:Fire(id)
	end
end
local function tall(): boolean
	return Workspace:GetAttribute("TrailerTall") == true
end
local function tree(branch: string, from: string, to: string): Act
	return {
		layers = { TrailerTree = 1 },
		tall = true,
		lead = 1.2, -- the nest grows out of the ground first
		start = function(trove)
			return Tree.start(trove, branch, from, to, tall())
		end,
		cues = {},
	}
end
local function minigame(id: string, aside: number?): Act
	return {
		layers = { MiniGame = 1 },
		rush = true,
		camera = true,
		aside = aside,
		start = function(trove)
			return Games.start(trove, id, tall())
		end,
		cues = {},
	}
end
local function fight(trove: Trove.Trove): (number) -> ()
	return Fight.start(
		trove,
		"tempest",
		{ bolas_spider = 3, moon_roller = 2, stag_beetle = 3, hornet = 4, soldier = 2 }
	)
end
-- Workers that come towards the camera and go by on both sides of it, at the seconds in `PASSES`: tools/trailer/hits.ps1 lets
-- them be heard.
local PASSES = { 0.55, 0.9, 1.2, 1.5, 1.85, 2.15, 2.45, 2.8, 3.1, 3.4 }
local function passersby(trove: Trove.Trove, plot: CFrame, _: Instance, color: Color3): (number) -> ()
	local folder = trove:add(Instance.new("Folder"))
	folder.Name = "Passersby"
	local take = Shots.first("grow") :: Shots.Take
	local home = Territories.plotCFrame(1)
	local list = {}
	for i, when in PASSES do
		local view = plot * home:ToObjectSpace((Shots.view(take, 1, when)))
		local ahead = (view.LookVector * V(1, 0, 1)).Unit
		local side = if i % 2 == 0 then 1 else -1
		local at = view.Position + ahead * 1.5 + ahead:Cross(Vector3.yAxis) * side * (3.6 + i % 3 * 0.7)
		local rig = Ants.build(if i % 3 == 0 then "worker_crumb" else "worker", color, 1.05)
		rig.model.Parent = folder
		table.insert(list, { rig = rig, at = V(at.X, plot.Y + 0.24, at.Z), ahead = ahead, when = when })
	end
	folder.Parent = Workspace
	local pose: Ants.State = { moving = 1, attack = 0, fly = false, gait = 0 }
	return function(t: number)
		for i, ant in list do
			local gone = (ant.when - t) * 11
			local at = ant.at + ant.ahead * gone
			pose.gait = -gone / ant.rig.stride + i * 0.37
			local frames: { CFrame } = {}
			Ants.pose(ant.rig, CFrame.lookAt(at, at - ant.ahead), t + i, pose, frames, 0)
			Workspace:BulkMoveTo(ant.rig.parts :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end
local function collect()
	Stores.collectNearest()
end

local acts: { [string]: Act } = {
	build = {
		layers = { Hud = 1, ContextBar = 1 },
		show = 0.3, -- not over the crumb the camera comes out of
		hide = 2.05,
		start = function(trove, plot, screen)
			-- the player's savings stay out of the film
			local layer = (screen.Parent :: Instance):FindFirstChild("Hud")
			local purse = layer and layer:FindFirstChild("Wallet", true) :: any
			if purse then
				purse.Visible = false
				trove:add(function()
					purse.Visible = true
				end)
			end
			local cursor = Instance.new("ImageLabel")
			cursor.Name = "Cursor"
			cursor.Image = ARROW
			cursor.BackgroundTransparency = 1
			cursor.AnchorPoint = Vector2.new(0.5, 0.5)
			cursor.Size = UDim2.fromOffset(84, 84)
			cursor.Rotation = if Workspace:GetAttribute("TrailerTall") then 90 else 0
			cursor.Parent = screen
			local pointer, bar = Pointer :: any, ContextBar :: any
			local kind, ray, show = pointer.kind, pointer.ray, bar.show
			local now = 0
			local function ground(): Vector3
				return plot * aim(now)
			end
			pointer.kind = function()
				return "mouse"
			end
			pointer.ray = function()
				local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
				return Ray.new(eye, (ground() - eye).Unit)
			end
			-- the bar is handed what a click runs
			bar.show = function(owner: string, text: string, actions: { ContextBar.Action })
				for _, action in actions do
					if action.mark == "confirm" then
						confirm = action.run
					end
				end
				show(owner, text, actions)
			end
			trove:add(function()
				pointer.kind, pointer.ray, bar.show = kind, ray, show
				confirm = nil
				Bridge.cancel:Fire()
			end)
			return function(t: number)
				now = t
				local at, seen = (Workspace.CurrentCamera :: Camera):WorldToViewportPoint(ground())
				cursor.Position = UDim2.fromOffset(at.X, at.Y)
				cursor.Visible = seen and t < 2
			end
		end,
		cues = {
			{ at = 0, run = take("seed_mill") },
			{ at = 0.7, run = click },
			{ at = 0.82, run = take("soldier_den") },
			{ at = 1.35, run = click },
			{ at = 1.47, run = take("seed_cache") },
			{ at = 1.85, run = click },
		},
	},
	grow = {
		layers = {},
		start = passersby,
		cues = {},
	},
	trial = {
		layers = { Trial = 0.95 },
		start = function(trove)
			return fight(trove)
		end,
		cues = {},
	},
	arena = { -- the same fight through the game's own camera
		layers = { Trial = 0.95 },
		camera = true,
		start = fight,
		cues = {},
	},
	storm = {
		layers = {},
		lead = 5, -- the clouds need so long to gather
		rush = true,
		start = function(trove, _, screen, color)
			return Storm.start(trove, Shots.MEADOW, color, screen)
		end,
		cues = {},
	},
	tree_colony = tree("Colony", "crowd_1", "royal_court"),
	tree_swarm = tree("Swarm", "bite_1", "swarm_1"),
	race = minigame("ant_race", -8),
	catch = minigame("leaf_catch", 14),
	dash = minigame("tunnel_dash"),
	collect = {
		layers = { Hud = 1 },
		play = true,
		camera = true,
		start = function(trove, plot)
			return Play.start(trove, plot, { V(-38, 0, -84), V(-38, 0, 10), V(-30, 0, 30) })
		end,
		cues = { { at = 0.35, run = collect }, { at = 1.1, run = collect }, { at = 1.8, run = collect } },
	},
	attack = { -- the big button is pressed and the army goes where it says
		layers = { Hud = 1 },
		play = true,
		camera = true,
		start = function(trove, plot, screen)
			local run = Play.start(trove, plot, { V(0, 0, -118), V(0, 0, -300) }, Press.AT + 0.15)
			local press = Press.start(trove, screen)
			return function(t: number)
				run(t)
				press(t)
			end
		end,
		cues = { { at = Press.AT, run = Press.order } },
	},
	watch = { -- what the game shows while a queen's spell lands
		layers = { ContextBar = 1 },
		start = function(trove)
			ContextBar.show("mode", "Thunderhead!", {
				{ text = "Back", key = "Q", pad = "B", tone = "bark", run = function() end },
			}, true)
			trove:add(function()
				ContextBar.hide("mode")
			end)
			return function() end
		end,
		cues = {},
	},
	prestige = { -- the best part of the game's own film of a prestige
		layers = {},
		camera = true,
		start = function(trove, plot)
			local views = BuildingRenderer.mine() :: any
			local ghosts = PrestigeFilm.ghosts(views, false)
			local folder = trove:add(Instance.new("Folder"))
			folder.Name = "Prestige"
			folder.Parent = Workspace
			local play = PrestigeFilm.stage(plot, ghosts, 1, folder, false)
			-- the yard is empty behind the copies, as it is after a prestige
			local there: { [Model]: Instance } = {}
			local function empty()
				for _, view in views do
					local model = view.model :: Model?
					if model and model.Parent then
						there[model] = there[model] or model.Parent :: Instance
						model.Parent = nil :: any
					end
				end
			end
			trove:add(function()
				for model, parent in there do
					model.Parent = parent
				end
			end)
			return function(t: number)
				empty()
				play(t + GOLDEN)
				local view, fov = PrestigeFilm.view(plot, CFrame.identity, 60, t + GOLDEN)
				local camera = Workspace.CurrentCamera :: Camera
				camera.CFrame, camera.FieldOfView = view, fov
			end
		end,
		cues = {},
	},
	send = {
		layers = { Hud = 1 },
		play = true,
		camera = true,
		start = function(trove, plot)
			return Play.start(trove, plot, { V(0, 0, -96), V(0, 0, -300) })
		end,
		cues = {},
	},
}
return acts
