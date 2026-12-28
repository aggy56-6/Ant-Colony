--!strict
-- Lets the mound behind every player's base grow with their finished buildings (Config/MoundGrowth, Models/ColonyMound).
-- Every client works it out from the public plots, so all see the same. The owner gets a small celebration, once for
-- each stage: a new one waits until no window, film or game is in front of it. Wild colonies have WildMounds instead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local MoundGrowth = require(Shared.Config.MoundGrowth)
local Palette = require(Shared.Config.Palette)
local ColonyMound = require(Shared.Models.ColonyMound)
local Layout = require(Shared.Models.World.Layout)
local Types = require(Shared.Types)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local Movers = require(Client.Effects.Movers)
local Particles = require(Client.Effects.Particles)
local State = require(Client.State)
local Motion = require(Client.UI.Motion)

type Grown = {
	owner: string,
	color: number,
	prestige: number,
	stage: number,
	best: number, -- the highest one already celebrated
	pieces: { Model },
	smallerAt: number?, -- since when it has too few buildings for its stage
}
type Rise = { model: Model, home: CFrame, depth: number, since: number, down: boolean }

local RISE = 1.4 -- seconds a new piece takes to come up out of the mound
local AGAIN = 1 -- seconds until something that had to wait is looked at again
local SOIL, GOLD = Color3.fromRGB(176, 130, 88), Color3.fromRGB(255, 208, 92)

local ColonyMounds = {}
local grown: { [string]: Grown } = {} -- by plot
local rises: { Rise } = {}
local moving: RBXScriptConnection? = nil
local waiting = false

function ColonyMounds.stage(buildings: number): number
	local stage = 1
	for i, least in MoundGrowth.at do
		if buildings >= least then
			stage = i
		end
	end
	return stage
end

function ColonyMounds.count(plot: Types.PublicPlot): number
	local n = 0
	for _, b in plot.buildings do
		n += if b.built then 1 else 0
	end
	return n
end

local function step()
	local now = os.clock()
	for i = #rises, 1, -1 do
		local r = rises[i]
		local u = math.clamp((now - r.since) / RISE, 0, 1)
		if not r.model.Parent or u == 1 then
			table.remove(rises, i)
			if r.down then
				r.model:Destroy()
				continue
			end
		end
		if r.model.Parent then
			local left = if r.down then u * u else (1 - u) ^ 3
			r.model:PivotTo(r.home * CFrame.new(0, -r.depth * left, 0))
		end
	end
	if #rises == 0 and moving then
		moving:Disconnect()
		moving = nil
	end
end

local function move(model: Model, stage: number, down: boolean)
	for i = #rises, 1, -1 do
		if rises[i].model == model then
			table.remove(rises, i)
		end
	end
	-- no deeper than it takes to hide it inside the mound
	local depth = ColonyMound.TOP[stage] - (if stage > 3 then 32 elseif stage > 1 then 16 else 0)
	table.insert(rises, {
		model = model,
		home = Layout.mound(tonumber(model:GetAttribute("Slot") :: any) :: number),
		depth = depth,
		since = os.clock(),
		down = down,
	})
	if not moving then
		moving = RunService.PreRender:Connect(step)
	end
end

local function resize(slot: string, g: Grown, stage: number, smooth: boolean)
	smooth = smooth and not Motion.still()
	for i = #g.pieces, stage + 1, -1 do
		if smooth then
			move(g.pieces[i], i, true)
		else
			g.pieces[i]:Destroy()
		end
		g.pieces[i] = nil
	end
	for i = #g.pieces + 1, stage do
		local model = ColonyMound.build(i, Palette.colony[g.color] or Palette.colony[1])
		model:SetAttribute("Slot", slot)
		model:PivotTo(Layout.mound(tonumber(slot) :: number))
		model.Parent = Workspace
		g.pieces[i] = model
		if smooth then
			move(model, i, false)
		end
	end
	g.stage, g.smallerAt = stage, nil
	if smooth then
		step() -- not for one frame where it will end up
	end
end

local function celebrate(slot: string, buildings: number)
	Bridge.toast:Fire("reward", `Your mound grew! {buildings} buildings`)
	if Motion.still() then
		Bridge.sound:Fire("step")
		return
	end
	local low = State.me.settings.lowDetail == true
	local mound = Layout.mound(tonumber(slot) :: number)
	local foot, top = mound * Vector3.new(0, 0.4, -20), mound * Vector3.new(0, 36, -8)
	Bridge.soundAt:Fire("built", top)
	Movers.ring(foot, 66, GOLD, 1, 0, 0.45)
	Particles.burst("dust", mound * Vector3.new(0, 20, -32), SOIL, if low then 8 else 22, 9)
end

local sync: () -> ()
local function later()
	if not waiting then
		waiting = true
		task.delay(AGAIN, function()
			waiting = false
			sync()
		end)
	end
end

local function clear(slot: string)
	local g = grown[slot]
	if g then
		for _, model in g.pieces do
			model:Destroy()
		end
		grown[slot] = nil
	end
end

local function look(slot: string, plot: Types.PublicPlot, owner: string)
	local mine = owner == tostring((Players.LocalPlayer :: Player).UserId)
	local color, prestige = plot.color or 1, plot.prestige or 0
	local buildings = ColonyMounds.count(plot)
	local stage = ColonyMounds.stage(buildings)
	local g = grown[slot]
	if not g or g.owner ~= owner or g.color ~= color then
		local same = if g and g.owner == owner then g else nil
		clear(slot)
		local new: Grown = {
			owner = owner,
			color = color,
			prestige = if same then same.prestige else prestige,
			stage = 0,
			best = if same then same.best else stage,
			pieces = {},
			smallerAt = if same then same.smallerAt else nil,
		}
		grown[slot] = new
		resize(slot, new, if same then same.stage else stage, false)
		g = new
	end
	if g.prestige ~= prestige then -- everything begins again
		g.prestige, g.best = prestige, 1
		if stage < g.stage then
			resize(slot, g, stage, true)
		end
	end
	if stage < g.stage then
		local now = os.clock()
		g.smallerAt = g.smallerAt or now
		if now - (g.smallerAt :: number) >= MoundGrowth.KEEP then
			resize(slot, g, stage, true)
		else
			later()
		end
		return
	end
	g.smallerAt = nil
	if stage == g.stage then
		return
	end
	local party = mine and stage > g.best and not Calm.learning()
	if party and (Calm.away or Calm.covered(true)) then
		later()
		return
	end
	resize(slot, g, stage, true)
	g.best = math.max(g.best, stage)
	if party then
		celebrate(slot, buildings)
	end
end

function sync()
	for slot, plot in State.world.plots do
		if plot.owner and not plot.wild then
			look(slot, plot, plot.owner)
		else
			clear(slot)
		end
	end
end

function ColonyMounds.Start()
	State.observe("world.plots", sync)
end
return ColonyMounds
