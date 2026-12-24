--!strict
-- Shows a queen's spell, for everybody in the yard: the circle that warns, what falls from the sky, and what it leaves on
-- the ground for as long as it works there. Reads the same parts of Config/Spells that the server acts on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Spells = require(Shared.Config.Spells)
local Pieces = require(Shared.Models.Trial.Pieces)
local Powers = require(Shared.Models.Trial.Powers)
local SpellMark = require(Shared.Models.SpellMark)
local Bridge = require(Client.Bridge)
local Movers = require(script.Parent.Movers)
local Particles = require(script.Parent.Particles)
local Shake = require(script.Parent.Shake)

export type Cast = { queen: string, x: number, z: number, homeX: number, homeZ: number, by: string }
-- Something that is on the ground from `from` until `till`
type Scene = { from: number, till: number, show: (number, number) -> (), destroy: () -> () }

local SKY = 150 -- studs up, where things fall from
local FALL = 0.45 -- seconds they need
local SOIL = Color3.fromRGB(150, 116, 82)
local WHITE = Color3.new(1, 1, 1)
local MOST = 6 -- shards for each blow
local HEARD = 420 -- studs from the middle of the view

local Casts = {
	low = false, -- low detail
	jolt = 0, -- how hard something just landed; the view from above shakes with it
}
local rng = Random.new()
local scenes: { Scene } = {}
local moments: { { at: number, run: () -> () } } = {}
local stepping: RBXScriptConnection? = nil

local function step()
	local now = os.clock()
	for i = #moments, 1, -1 do
		if moments[i].at <= now then
			local run = moments[i].run
			table.remove(moments, i)
			run()
		end
	end
	for i = #scenes, 1, -1 do
		local scene = scenes[i]
		if now >= scene.till then
			table.remove(scenes, i)
			scene.destroy()
		elseif now >= scene.from then
			scene.show(now - scene.from, (now - scene.from) / (scene.till - scene.from))
		end
	end
	if #moments == 0 and #scenes == 0 and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

local function on(at: number, run: () -> ())
	table.insert(moments, { at = at, run = run })
end

-- Shows a piece from Models/Trial/Powers from one moment to another. It is built when it is due.
local function lay(at: Vector3, from: number, seconds: number, make: () -> Pieces.Marker)
	on(from, function()
		local marker = make()
		local cf = CFrame.new(at.X, 0.7, at.Z)
		marker.show(cf, 0)
		marker.model.Parent = Workspace
		table.insert(scenes, {
			from = from,
			till = from + seconds,
			show = function(_, k)
				marker.show(cf, k)
			end,
			destroy = marker.destroy,
		})
	end)
end

local function inside(at: Vector3, radius: number): Vector3
	local a, r = rng:NextNumber(0, 2 * math.pi), math.sqrt(rng:NextNumber()) * radius
	return at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

local function lightning(at: Vector3, color: Color3, width: number)
	local low = at + Vector3.new(0, 0.5, 0)
	for i = 1, 5 do
		local high = at + Vector3.new(rng:NextNumber(-9, 9), SKY * 0.7 * i / 5, rng:NextNumber(-9, 9))
		Movers.beam(low, high, width, if i % 2 == 0 then color else color:Lerp(WHITE, 0.6), 0.32, 0)
		low = high
	end
	Movers.flash(at + Vector3.yAxis, width * 5, color:Lerp(WHITE, 0.5), 0.25, 0)
end

-- What a blow of this look does when it touches the ground.
local function impact(spell: Spells.Spell, at: Vector3, times: number)
	local r, color = spell.radius, spell.color
	local ground = Vector3.new(at.X, 0.8, at.Z)
	local heavy = times <= 3
	Movers.ring(ground, r * 1.1, color, if heavy then 0.7 else 0.4, 0, 0.3)
	if spell.look == "bolt" then
		lightning(if times > 1 then inside(at, r * 0.8) else ground, color, if heavy then 2.4 else 1.8)
	elseif spell.look == "beam" then
		Movers.beam(ground, ground + Vector3.new(0, SKY, 0), r * 0.7, color:Lerp(WHITE, 0.4), 0.7, 0)
	elseif spell.look == "star" then
		Movers.flash(ground, r * 1.1, color:Lerp(WHITE, 0.4), 0.3, 0)
	end
	if heavy then
		Movers.ring(ground, r * 0.7, WHITE, 0.5, 0.08, 0.5)
		Particles.burst("dust", ground, SOIL, if Casts.low then 8 else 26, r * 0.4)
		Particles.burst("spark", ground + Vector3.yAxis, color, if Casts.low then 6 else 24, 3)
		for _ = 1, if Casts.low then 3 else 12 do
			local a = rng:NextNumber(0, 2 * math.pi)
			Movers.scatter(
				{ shape = "block", size = Vector3.one * rng:NextNumber(0.8, 1.7), color = SOIL },
				ground,
				Vector3.new(math.cos(a) * 16, rng:NextNumber(18, 28), math.sin(a) * 16),
				1
			)
		end
	end
	Casts.jolt = math.max(Casts.jolt, if heavy then 1 else 0.35)
	Shake.add(if heavy then 0.8 else 0.3, ground, 220)
	Bridge.soundAt:Fire("spellhit", ground)
end

-- On its way down, so that it arrives at the moment of the blow.
local function fall(spell: Spells.Spell, at: Vector3)
	local lean = Vector3.new(38, SKY, 22)
	if spell.look == "star" then
		Movers.throw({
			shape = "ball",
			size = Vector3.one * math.clamp(spell.radius * 0.42, 5, 11),
			color = spell.color:Lerp(WHITE, 0.25),
			neon = true,
		}, at + lean, at, 0, lean.Magnitude / FALL, 0)
	elseif spell.look == "shard" then
		for _ = 1, if Casts.low then 2 else MOST do
			local to = inside(at, spell.radius * 0.85)
			Movers.throw(
				{ shape = "block", size = Vector3.new(1, 1, 5), color = spell.color, neon = true },
				to + lean,
				to,
				0,
				lean.Magnitude / FALL,
				rng:NextNumber(0, 0.12)
			)
		end
	end
end

-- `mine`: this player cast it and is watching from above, so it is heard wherever it is.
function Casts.play(cast: Cast, mine: boolean)
	local spell = Spells.byQueen[cast.queen]
	local camera = Workspace.CurrentCamera
	if not spell or not camera then
		return
	end
	local now = os.clock()
	local land = now + Spells.DELAY
	local spots = Spells.spots(spell, cast.x, cast.z, cast.homeX, cast.homeZ)
	if mine then
		Bridge.sound:Fire("spellcast")
		on(land, function()
			Bridge.sound:Fire("spellhit")
		end)
	elseif (Vector3.new(cast.x, 0, cast.z) - camera.CFrame.Position).Magnitude < HEARD then
		Bridge.soundAt:Fire("spellcast", Vector3.new(cast.x, 2, cast.z))
	end
	for i, at in spots do
		local mark = SpellMark(spell.radius, spell.color)
		mark.show(at, 0, 0)
		mark.model.Parent = Workspace
		table.insert(scenes, {
			from = now,
			till = land,
			show = function(t, k)
				mark.show(at, t, k)
			end,
			destroy = mark.destroy,
		})
		local lag = (i - 1) * 0.07 -- a row of them runs along
		for _, part in spell.parts do
			local due = land + (part.wait or 0)
			if part.act == "strike" then
				local times = part.times or 1
				for n = 1, times do
					local hit = due + (n - 1) * (part.gap or 0) + lag
					on(hit - FALL, function()
						fall(spell, at)
					end)
					on(hit, function()
						impact(spell, at, times)
					end)
				end
			elseif part.act == "field" then
				local seconds = part.seconds or 0
				lay(at, due, seconds, function()
					return Powers.field(spell.radius, spell.color)
				end)
				if part.heal then
					lay(at, due, seconds, function()
						return Powers.mend(spell.radius * 0.8, spell.color)
					end)
				end
				on(due, function()
					impact(spell, at, 1)
				end)
			elseif part.act == "hold" then
				lay(at, due, part.seconds or 0, function()
					return Powers.field(spell.radius, spell.color)
				end)
			elseif part.act == "mend" then
				lay(at, due, 1.6, function()
					return Powers.mend(spell.radius, spell.color)
				end)
			elseif part.act == "shield" or part.act == "rally" then
				lay(at, due, 1.4, function()
					return Powers.dome(spell.radius * 0.8, spell.color)
				end)
			else -- pushed, pulled or called
				lay(at, due, 0.8, function()
					return Powers.nova(spell.radius, spell.color)
				end)
			end
		end
	end
	if not stepping then
		stepping = RunService.PreRender:Connect(step)
	end
end

return Casts
