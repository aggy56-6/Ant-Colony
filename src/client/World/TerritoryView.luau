--!strict
-- One territory as the player sees it: the flag that climbs and drops, the capture ring, the shield and a tap target.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Types = require(Shared.Types)
local Palette = require(Shared.Config.Palette)
local Flag = require(Shared.Models.Flag)
local Kit = require(Shared.Models.Kit)
local Layout = require(Shared.Models.World.Layout)
local State = require(Client.State)
local TerritoryLabel = require(Client.World.TerritoryLabel)

export type Goal = {
	flag: string?, -- user id whose cloth is on the pole
	raised: number, -- how high it flies, 0..1
	base: string?, -- whose ground it is
	by: string?, -- who is taking it
	fill: number, -- how far along they are, 0..1
}
export type View = {
	def: Types.TerritoryDef,
	update: (pub: Types.PublicTerritory, plots: { [string]: Types.PublicPlot }, now: number) -> (),
	step: (dt: number, t: number) -> (), -- animation; cheap when nothing moves
	label: TerritoryLabel.Label,
	raised: () -> number, -- as drawn
	destroy: () -> (),
}

local SEGMENTS = 24
local RING_Y = 0.75 -- above every floor laid by Models/World
local CLIMB, SWAP = 1.2, 2.5 -- how fast the drawn flag chases the real one, in pole lengths per second

local WAVES = 320 -- studs from the camera within which cloth moves in the wind

local TerritoryView = {}

function TerritoryView.plotOf(plots: { [string]: Types.PublicPlot }, id: string?): Types.PublicPlot?
	if id then
		for _, plot in plots do
			if plot.owner == id then
				return plot
			end
		end
	end
	return nil
end

local function colorOf(plots: { [string]: Types.PublicPlot }, id: string?): Color3
	local plot = TerritoryView.plotOf(plots, id)
	return if plot and plot.color then Palette.colony[plot.color] or Palette.neutral else Palette.neutral
end

-- The server's `progress` is the height of whichever flag is on the pole. A home nobody occupies flies its resident's
-- flag, so a raid plays as that flag coming down over the first half and the raider's going up over the second.
function TerritoryView.goal(
	def: Types.TerritoryDef,
	pub: Types.PublicTerritory,
	plots: { [string]: Types.PublicPlot }
): Goal
	local progress = math.clamp(pub.progress, 0, 1)
	if pub.owner then
		return {
			flag = pub.owner,
			raised = progress,
			base = pub.owner,
			by = pub.capturer,
			fill = if pub.capturer then 1 - progress else 0,
		}
	end
	local plot = if def.kind == "Home" and def.homeSlot then plots[tostring(def.homeSlot)] else nil
	local resident = if plot then plot.owner else nil
	local by = if progress > 0 then pub.capturer else nil
	if resident then
		if by and progress > 0.5 then
			return { flag = by, raised = progress * 2 - 1, base = resident, by = by, fill = progress }
		end
		local lowered = if by then progress * 2 else 0
		return { flag = resident, raised = 1 - lowered, base = resident, by = by, fill = progress }
	end
	return { flag = by, raised = if by then progress else 0, by = by, fill = if by then progress else 0 }
end

function TerritoryView.new(def: Types.TerritoryDef, parent: Instance, onTap: (fromSign: boolean) -> ()): View
	local folder = Instance.new("Folder")
	folder.Name = def.id
	folder.Parent = parent
	local foot, height = Layout.flag(def)

	local hit = Kit.block(
		folder,
		foot * CFrame.new(0, height / 2, 0),
		Vector3.new(height * 0.8, height, height * 0.8),
		{
			transparency = 1,
			shadow = false,
			name = "Tap",
		}
	)
	hit.CanQuery = true -- ClickDetector needs it; it covers mouse, touch and gamepad
	local detector = Instance.new("ClickDetector")
	detector.MaxActivationDistance = 220
	detector.Parent = hit
	detector.MouseClick:Connect(function()
		onTap(false)
	end)
	local label = TerritoryLabel.new(foot * Vector3.new(0, height + 4, 0), function()
		onTap(true)
	end, def.id)

	local flag: Flag.Flag? = nil
	local flagKey: string? = nil -- owner, colour and emblem of the cloth on the pole; "" = bare
	local shown = 0
	local wantKey, wantRaised = "", 0
	local wantColor: Color3?, wantEmblem: string? = nil, nil
	local settled = false -- the first look is quiet

	local ring: { Part }? = nil
	local shield: Part? = nil
	local contested = false
	local ringKey = ""

	-- Every piece of cloth relative to the foot of the pole with the flag at the top, and how far down the foot is.
	local rest: { CFrame }, drop = {}, 0
	local waved: { CFrame } = {}
	local function wave(t: number)
		local cloth = (flag :: Flag.Flag).cloth
		local at = foot * CFrame.new(0, -drop * (1 - shown), 0)
		local ripple = 13 / height -- a little over one wave along the cloth
		local strength = 0.1 * (0.75 + 0.25 * math.sin(t * 0.6 + foot.X)) * (0.4 + 0.6 * shown)
		for i, r in rest do
			local x = r.X
			local angle = t * 3.4 - x * ripple + foot.Z
			local side = strength * x * math.sin(angle)
			local slope = strength * (math.sin(angle) - x * ripple * math.cos(angle))
			waved[i] = at
				* CFrame.new(x, r.Y - 0.25 * math.abs(side), r.Z + side)
				* CFrame.Angles(0, -math.atan(slope), 0)
				* r.Rotation
		end
		Workspace:BulkMoveTo(cloth :: any, waved, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local function hang()
		if flag then
			flag.model:Destroy()
		end
		local built = Flag.build(wantColor, wantEmblem, height)
		built.model:PivotTo(foot)
		table.clear(rest)
		table.clear(waved)
		if #built.cloth > 0 then
			built.setRaised(0)
			local low = built.cloth[1].Position.Y
			built.setRaised(1)
			drop = built.cloth[1].Position.Y - low
			for i, part in built.cloth do
				rest[i] = foot:ToObjectSpace(part.CFrame)
			end
		end
		built.setRaised(shown)
		built.model.Parent = folder
		flag = built
		flagKey = wantKey
	end

	local function drawRing(goal: Goal, base: Color3, taker: Color3)
		if not goal.base and not goal.by then
			if ring then
				for _, part in ring do
					part:Destroy()
				end
				ring = nil
				ringKey = ""
			end
			return
		end
		local parts: { Part } = ring or {}
		if not ring then
			local width = 2 * math.pi * def.radius / SEGMENTS * 0.86
			Kit.ring(
				CFrame.new(def.position + Vector3.new(0, RING_Y, 0)),
				SEGMENTS,
				def.radius,
				function(i, spot)
					parts[i] = Kit.block(folder, spot, Vector3.new(width, 0.3, 2.6), {
						material = Enum.Material.Neon,
						shadow = false,
						transparency = 0.12,
						name = "Ring",
					})
				end
			)
			ring = parts
		end
		local filled = if goal.by then math.ceil(goal.fill * SEGMENTS) else 0
		local key = `{filled};{base:ToHex()};{taker:ToHex()}`
		if key ~= ringKey then
			ringKey = key
			for i, part in parts do
				part.Color = if i <= filled then taker else base
			end
		end
	end

	local function drawShield(on: boolean)
		if on and not shield then
			shield = Kit.ball(folder, CFrame.new(def.position), def.radius * 2.3, {
				color = Color3.fromRGB(120, 210, 255),
				material = Enum.Material.ForceField,
				transparency = 0.12,
				shadow = false,
				name = "Shield",
			})
		elseif not on and shield then
			shield:Destroy()
			shield = nil
		end
	end

	return {
		def = def,
		label = label,
		update = function(pub, plots, now)
			local goal = TerritoryView.goal(def, pub, plots)
			local plot = TerritoryView.plotOf(plots, goal.flag)
			wantColor = if goal.flag then colorOf(plots, goal.flag) else nil
			wantEmblem = if plot then plot.emblem else nil
			wantKey = if wantColor then `{goal.flag}{wantColor:ToHex()}{wantEmblem}` else ""
			wantRaised = goal.raised
			if not settled then
				settled = true
				shown = wantRaised
				hang()
			end
			contested = pub.contested
			-- an untouched home needs no ring; its plot already says whose it is
			local quiet = def.kind == "Home" and not pub.owner and not goal.by
			local by = if quiet then { raised = 0, fill = 0 } :: Goal else goal
			drawRing(by, colorOf(plots, goal.base), colorOf(plots, goal.by))
			drawShield(pub.protectedUntil ~= nil and pub.protectedUntil > now)
			label.update(pub, goal, plots, now)
		end,
		step = function(dt, t)
			local swapping = flagKey ~= wantKey
			local target = if swapping then 0 else wantRaised
			if shown ~= target then
				local most = dt * if swapping then SWAP else CLIMB
				shown += math.clamp(target - shown, -most, most)
				if flag then
					flag.setRaised(shown)
				end
			end
			if swapping and (shown <= 0.02 or flagKey == "") then
				shown = 0
				hang()
			end
			if #rest > 0 and not GuiService.ReducedMotionEnabled then
				local camera = Workspace.CurrentCamera
				if
					camera
					and (camera.CFrame.Position - foot.Position).Magnitude < WAVES
					and not State.get("me.settings.lowDetail")
				then
					wave(t)
				end
			end
			if ring then
				local see = if contested then 0.35 + 0.3 * math.sin(t * 7) else 0.12
				if ring[1].Transparency ~= see then
					for _, part in ring do
						part.Transparency = see
					end
				end
			end
		end,
		raised = function()
			return shown
		end,
		destroy = function()
			label.destroy()
			folder:Destroy()
		end,
	}
end
return TerritoryView
