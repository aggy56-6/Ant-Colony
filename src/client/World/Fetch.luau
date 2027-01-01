--!strict
-- The way from an empty stall to the goods: they wait in the foragers until somebody collects them. Takes the player home
-- and points at the building that holds the most, until it was emptied, they are building, or they have had time to see it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Buildings = require(Shared.Config.Buildings)
local Materials = require(Shared.Config.Materials)
local Production = require(Shared.Logic.Production)
local Clock = require(Shared.Util.Clock)
local Types = require(Shared.Types)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Actions = require(Client.UI.Actions)
local Ui = require(Client.UI.Ui)
local Beacon = require(script.Parent.Beacon)

local SHOWN = 45 -- seconds
local Fetch = {}
local stop: (() -> ())? = nil

-- Everything that waits in one building: a forager's own goods and what a granary has gathered. Whole ones only.
local function held(b: Types.Building, output: Types.Output?, now: number): (number, number)
	local def = Buildings.get(b.id)
	local count, worth = 0, 0
	local function add(material: string, n: number)
		count += n
		worth += n * Materials.byId[material].price
	end
	if b.built and def.material then
		add(def.material, math.floor(Production.stored(b, output, now) + 1e-6))
	end
	for material, n in b.goods or {} :: { [string]: number } do
		add(material, math.floor(n))
	end
	return count, worth
end

-- The building with the most to collect, by what it is worth; nil when nothing waits anywhere.
function Fetch.fullest(): string?
	local best: string?, most = nil, 0
	for uid, b in State.me.buildings do
		local count, worth = held(b, State.me.derived.output[uid], Clock.now())
		if count >= 1 and worth > most then
			best, most = uid, worth
		end
	end
	return best
end

function Fetch.point(uid: string)
	if stop then
		stop()
	end
	-- needed late: the renderer knows the interface
	local BuildingRenderer = (require :: any)(Client.Controllers.BuildingRenderer)
	local since = os.clock()
	local beacon = Beacon(Workspace)
	local step: RBXScriptConnection
	local mode: RBXScriptConnection
	local function over()
		if stop == over then
			stop = nil
		end
		step:Disconnect()
		mode:Disconnect()
		beacon.destroy()
	end
	stop = over
	mode = Bridge.mode:Connect(function(name: string?)
		if name then
			over()
		end
	end) :: any
	step = RunService.RenderStepped:Connect(function()
		local b = State.me.buildings[uid]
		local view = BuildingRenderer.view(uid)
		if
			not b
			or os.clock() - since > SHOWN
			or (held(b, State.me.derived.output[uid], Clock.now())) < 1 and os.clock() - since > 1
		then
			over()
		elseif view then
			beacon.aim({ at = view.cframe.Position, height = view.height + 5.5, radius = view.half + 1.5 })
			beacon.step(os.clock())
		end
	end)
end

-- Home, with the fullest one in sight.
function Fetch.go(button: Ui.Button?)
	Actions.send(button, function()
		Bridge.sound:Fire("travel")
		Bridge.open:Fire(nil)
		local uid = Fetch.fullest()
		if uid then
			Fetch.point(uid)
		end
	end, "Teleport", "home")
end
return Fetch
