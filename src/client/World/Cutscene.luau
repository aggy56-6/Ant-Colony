--!strict
-- The opening: five seconds from the Picnic, over the yard and down to the player's own mound, ending exactly where the
-- game camera takes over. It only ever plays for a colony that has done nothing yet. World/Film plays it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Palette = require(Shared.Config.Palette)
local Ants = require(Shared.Models.Ants)
local State = require(Client.State)
local Film = require(script.Parent.Film)

type Key = { t: number, at: Vector3, look: Vector3, fov: number }

local Cutscene = {}
Cutscene.LENGTH = 5
local HOLD = 0.3 -- seconds the first picture stands still while the loading screen fades

-- In the plot's own frame: the Picnic is at z = -620, the Twig Camp at -205, the plot's front edge at -96.
-- Two shots with a cut between them. The last key is added at run time: it depends on where the avatar stands.
local FEAST: { Key } = {
	{ t = 0, at = Vector3.new(34, 7, -580), look = Vector3.new(-16, 18, -642), fov = 56 },
	{ t = 0.7, at = Vector3.new(22, 16, -566), look = Vector3.new(-12, 17, -636), fov = 60 },
	{ t = 1.4, at = Vector3.new(4, 34, -544), look = Vector3.new(-6, 14, -624), fov = 66 },
}
local FLIGHT: { Key } = {
	{ t = 1.4, at = Vector3.new(-26, 74, -520), look = Vector3.new(0, 14, -300), fov = 72 },
	{ t = 2.25, at = Vector3.new(-10, 58, -370), look = Vector3.new(0, 8, -200), fov = 82 },
	{ t = 3.05, at = Vector3.new(4, 30, -226), look = Vector3.new(0, 4, -140), fov = 86 },
	{ t = 3.85, at = Vector3.new(17, 7, -146), look = Vector3.new(-2, 5, -88), fov = 72 },
}
local CUT = 1.4
local LINES = {
	{ from = 0.1, to = 1.35, text = "A yard full of food..." },
	{ from = 1.5, to = 3.3, text = "...and it's up for grabs!" },
}
local TITLE_AT = 3.5

local function spline(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: number): Vector3
	return (b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u * u + (b * 3 - a - c * 3 + d) * u ^ 3) * 0.5
end

-- Where the camera is `t` seconds in. `home` is the view the film ends on, in world space.
function Cutscene.view(plot: CFrame, home: CFrame, homeFov: number, t: number): (CFrame, number)
	local keys = FEAST
	if t >= CUT then
		local last = plot:ToObjectSpace(home)
		keys = table.clone(FLIGHT)
		table.insert(keys, {
			t = Cutscene.LENGTH,
			at = last.Position,
			look = last.Position + last.LookVector * 28,
			fov = homeFov,
		})
	end
	local i = 1
	while i < #keys - 1 and t >= keys[i + 1].t do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local before, after = keys[math.max(1, i - 1)], keys[math.min(#keys, i + 2)]
	local u = math.clamp((t - a.t) / (b.t - a.t), 0, 1)
	if keys[i + 1].t == Cutscene.LENGTH then
		u = 1 - (1 - u) ^ 2 -- settles into place
	end
	local at = spline(before.at, a.at, b.at, after.at, u)
	local look = spline(before.look, a.look, b.look, after.look, u)
	return plot * CFrame.lookAt(at, look), a.fov + (b.fov - a.fov) * u
end

---------------------------------------------------------------- the marching column

local LOOKS = { "worker_crumb", "worker_leaf", "worker_crumb", "worker" }
local GAP, SPEED, FROM = 9, 11, -196
type Actor = { rig: Ants.Rig, x: number, z: number }

-- Workers carrying their loads home along the lane. Returns how to move them on.
function Cutscene.column(plot: CFrame, color: Color3, count: number, parent: Instance): (number) -> ()
	local actors: { Actor } = {}
	for i = 1, count do
		local rig = Ants.build(LOOKS[i % #LOOKS + 1], color, 1.05)
		rig.model.Parent = parent
		table.insert(
			actors,
			{ rig = rig, x = if i % 2 == 0 then 3.4 else -3.4, z = FROM + (i - 1) // 2 * GAP + i % 2 * 4 }
		)
	end
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local pose: Ants.State = { moving = 1, attack = 0, fly = false, gait = 0 }
	return function(t: number)
		table.clear(parts)
		table.clear(frames)
		local used = 0
		for i, actor in actors do
			local gone = t * SPEED
			pose.gait = gone / actor.rig.stride + i * 0.37
			local sway = math.sin(t * 2 + i) * 0.4
			local root = plot
				* CFrame.new(actor.x + sway, 0.24, actor.z + gone)
				* CFrame.Angles(0, math.pi, 0)
			Ants.pose(actor.rig, root, t + i, pose, frames, used)
			table.move(actor.rig.parts, 1, #actor.rig.parts, used + 1, parts)
			used += #actor.rig.parts
		end
		Workspace:BulkMoveTo(parts :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---------------------------------------------------------------- playing it

-- Yields until it has ended or was skipped. The first picture waits for as long as `covered` says that nobody sees it.
function Cutscene.play(plot: CFrame, colony: Color3?, covered: (() -> boolean)?)
	Film.play({
		length = Cutscene.LENGTH,
		hold = HOLD,
		title = "Build your colony!",
		under = (Players.LocalPlayer :: Player).DisplayName .. "'s Mound",
		titleAt = TITLE_AT,
		skip = "Skip Intro",
		tap = true,
		lines = LINES,
		sounds = { { at = CUT, name = "horn" }, { at = TITLE_AT, name = "queen" } },
		plot = plot,
		stage = function(folder)
			local ants = if State.me.settings.lowDetail == true then 6 else 12
			return Cutscene.column(plot, colony or Palette.colony[1], ants, folder)
		end,
		view = function(home, homeFov, t)
			return Cutscene.view(plot, home, homeFov, t)
		end,
		covered = covered,
	})
end
return Cutscene
