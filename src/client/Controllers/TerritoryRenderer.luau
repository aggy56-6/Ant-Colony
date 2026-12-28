--!strict
-- Flags, capture rings, shields and signs for every territory, plus the termite camps that stand during an invasion.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Types = require(Shared.Types)
local Territories = require(Shared.Config.Territories)
local Clock = require(Shared.Util.Clock)
local Kit = require(Shared.Models.Kit)
local buildOutpost = require(Shared.Models.World.Outpost)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local CameraController = require(script.Parent.CameraController)
local TerritoryLabel = require(Client.World.TerritoryLabel)
local TerritoryView = require(Client.World.TerritoryView)
local ColonyMounds = require(Client.World.ColonyMounds)
local HomeSigns = require(Client.World.HomeSigns)
local WildMounds = require(Client.World.WildMounds)
local Sight = require(Client.World.Sight)
local PlacementController = require(script.Parent.PlacementController)

type Camp = { model: Model, label: TerritoryLabel.Label, at: Vector3, height: number, target: number }

local NEAR, FAR = 170, 330 -- signs are solid up to NEAR and gone by FAR
local WAR_FAR = 1300 -- the overhead view shows them all
local SCAN = 0.2
local WAVES, FLAG = 320, 40 -- studs from the camera within which cloth moves in the wind; room a flag takes up
local RISE = 34 -- studs a camp comes up out of the ground
local RISE_SPEED = 30

local TerritoryRenderer = {}
local root: Folder
local views: { [string]: TerritoryView.View } = {}
local camps: { [string]: Camp } = {}
local lowDetail = false

local function tap(id: string)
	-- while placing or managing buildings a tap means something else
	if PlacementController.mode() == nil then
		Bridge.sound:Fire("click")
		Bridge.territoryTapped:Fire(id)
	end
end

function TerritoryRenderer.view(id: string): TerritoryView.View?
	return views[id]
end

local function update(id: string)
	views[id].update(State.world.territories[id], State.world.plots, Clock.now())
end

-- Flags and signs show who lives where. Most news about plots is about buildings, which is none of their business.
local tenants = ""
local function movedIn()
	local list = {}
	for slot, plot in State.world.plots do
		table.insert(
			list,
			`{slot}\0{plot.owner}\0{plot.ownerName}\0{plot.name}\0{plot.color}\0{plot.emblem}\0{plot.wild}\0{plot.level}`
		)
	end
	table.sort(list)
	local now = table.concat(list, "\1")
	if now ~= tenants then
		tenants = now
		for id in views do
			update(id)
		end
	end
end

local function placeCamp(camp: Camp)
	camp.model:PivotTo(CFrame.new(camp.at - Vector3.new(0, RISE - camp.height, 0)))
end

local function syncCamps(public: { [string]: Types.EventOutpost }?)
	local standing: { [string]: Types.EventOutpost } = public or {}
	for id, info in standing do
		local camp: any = camps[id]
		if not camp then
			local at = Vector3.new(info.x, 0, info.z)
			local model = buildOutpost(info.radius)
			local hit = Kit.block(model, CFrame.new(0, 10, 0), Vector3.new(info.radius, 20, info.radius), {
				transparency = 1,
				shadow = false,
				name = "Tap",
			})
			hit.CanQuery = true
			local detector = Instance.new("ClickDetector")
			detector.MaxActivationDistance = 220
			detector.Parent = hit
			local function pick()
				tap(id)
			end
			detector.MouseClick:Connect(function()
				if not CameraController.isOverhead() then -- PlacementController reads ground taps up there
					pick()
				end
			end)
			camp = {
				model = model,
				label = TerritoryLabel.new(at + Vector3.new(0, 34, 0), pick),
				at = at,
				height = 0,
				target = RISE,
			}
			camps[id] = camp
			placeCamp(camp)
			model.Parent = root
		end
		camp.target = RISE
		camp.label.set({
			title = info.name,
			holder = `{info.defenders} termites left`,
			color = Color3.fromRGB(226, 92, 60),
			gives = "Send soldiers to break it",
			fill = 0,
		})
	end
	for id, camp in camps do
		if not standing[id] then
			camp.target = 0 -- sinks, then step() clears it away
			camp.label.set(nil)
		end
	end
end

local function step(dt: number)
	local t = os.clock()
	local eye = Sight.look()
	for _, view in views do
		local at = view.def.position
		local wind = not lowDetail and (at - eye).Magnitude < WAVES and Sight.sees(at, FLAG)
		view.step(dt, t, wind)
	end
	for id, camp in camps do
		if camp.height ~= camp.target then
			camp.height += math.clamp(camp.target - camp.height, -RISE_SPEED * dt, RISE_SPEED * dt)
			placeCamp(camp)
		elseif camp.target == 0 then
			camp.label.destroy()
			camp.model:Destroy()
			camps[id] = nil
		end
	end
end

local function fadeLabels()
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	local overhead = CameraController.isOverhead()
	local near, far = NEAR, FAR
	if overhead then
		near, far = WAR_FAR * 0.8, WAR_FAR
	end
	local function alpha(at: Vector3): number
		return math.clamp((far - (at - eye).Magnitude) / (far - near), 0, 1)
	end
	for _, view in views do
		view.label.fade(alpha(view.def.position), (view.def.position - eye).Magnitude < FAR)
	end
	for _, camp in camps do
		camp.label.fade(alpha(camp.at), true)
	end
end

function TerritoryRenderer.Start()
	root = Instance.new("Folder")
	root.Name = "Territories"
	root.Parent = Workspace
	for _, def in Territories.list do
		views[def.id] = TerritoryView.new(def, root, function(fromSign)
			if fromSign or not CameraController.isOverhead() then
				tap(def.id)
			end
		end)
	end
	State.observe("world.plots", movedIn)
	for id in views do
		State.observe("world.territories." .. id, function()
			update(id)
		end)
	end
	State.observe("me.settings.lowDetail", function(on: any)
		lowDetail = on == true
	end)
	State.observe("world.event.outposts", syncCamps)
	HomeSigns.Start()
	WildMounds.Start()
	ColonyMounds.Start()
	RunService.PreRender:Connect(step)
	task.spawn(function()
		local elapsed = 0
		while true do
			fadeLabels()
			elapsed += task.wait(SCAN)
			if elapsed >= 1 then -- shelter countdowns
				elapsed = 0
				for id in views do
					if State.world.territories[id].protectedUntil then
						update(id)
					end
				end
			end
		end
	end)
end
return TerritoryRenderer
