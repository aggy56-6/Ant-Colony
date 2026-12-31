--!strict
-- The floating sign over a territory: name, holder, what it gives, and a bar while someone is taking it. It is a
-- button, so it can be tapped where the flag itself is too small to hit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Types = require(Shared.Types)
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Protection = require(Shared.Logic.Protection)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local WildBadge = require(Client.UI.WildBadge)

type Goal = { flag: string?, base: string?, by: string?, fill: number, raised: number }
type Plots = { [string]: Types.PublicPlot }
export type Text =
	{ title: string, holder: string, color: Color3?, gives: string, bar: string?, fill: number }
export type Label = {
	update: (pub: Types.PublicTerritory, goal: Goal, plots: Plots, now: number) -> (),
	set: (Text?) -> (), -- nil hides it
	fade: (alpha: number, close: boolean) -> (), -- 0 = gone, 1 = solid; `close` adds the smaller lines
	destroy: () -> (),
}

local WIDTH, HEIGHT = 230, 98
local TerritoryLabel = {}

-- "+15 workers  +20% sales  +5% research"
function TerritoryLabel.gives(kind: Types.TerritoryKindDef): string
	local parts = {}
	if kind.workers > 0 then
		table.insert(parts, `+{kind.workers} workers`)
	end
	if kind.income > 0 then
		table.insert(parts, `+{math.round(kind.income * 100)}% sales`)
	end
	if kind.research > 0 then
		table.insert(parts, `+{math.round(kind.research * 100)}% research`)
	end
	return table.concat(parts, "  ")
end

-- A camp that is closed to all others is there for its own newcomer to take: nothing tells them that it is safe.
function TerritoryLabel.sought(def: Types.TerritoryDef, base: string?, plots: Plots): boolean
	local mine = tostring((Players.LocalPlayer :: Player).UserId)
	local plot = plots[Protection.slotOf(def) or ""]
	return def.kind ~= "Home" and base ~= mine and plot ~= nil and plot.owner == mine
end

local function describe(id: string, pub: Types.PublicTerritory, goal: Goal, plots: Plots, now: number): Text?
	local def = Territories.byId[id]
	local function plotOf(owner: string?): Types.PublicPlot?
		for _, plot in plots do
			if owner and plot.owner == owner then
				return plot
			end
		end
		return nil
	end
	local function nameOf(owner: string?): string
		if owner == "neutral" then
			return "The wild"
		end
		local plot = plotOf(owner)
		return if plot then plot.ownerName or "Someone" else "Someone"
	end
	local title = def.name
	local mine = tostring((Players.LocalPlayer :: Player).UserId)
	if def.kind == "Home" then
		local plot = plots[tostring(def.homeSlot)]
		if not plot or not plot.owner then
			return nil
		end
		title = plot.name or def.name
	end
	local holderPlot = plotOf(goal.base)
	local holder, color = "", nil :: Color3?
	if goal.base then
		holder = if goal.base == mine then "Yours" else `Held by {nameOf(goal.base)}`
		if def.kind == "Home" and not pub.owner then
			holder = if holderPlot and holderPlot.wild
				then WildBadge.words(holderPlot.level or 1)
				else nameOf(goal.base)
		end
		color = if holderPlot and holderPlot.color then Palette.colony[holderPlot.color] else nil
	elseif pub.defenders > 0 then
		holder = if pub.defenders == 1 then "1 guard" else `{pub.defenders} guards`
	else
		holder = "Unclaimed"
	end
	local bar: string? = nil
	if pub.contested then
		bar = if pub.defenders > 0 and not goal.base then "Drive them out!" else "Contested!"
	elseif goal.by then
		bar = if goal.by == mine then "Your flag is going up" else `{nameOf(goal.by)} is taking it`
		local plot = if def.kind == "Home" then plots[tostring(def.homeSlot)] else nil
		if plot and goal.base == mine and plot.owner == goal.by and goal.by ~= mine then
			holder, bar = "", "They are taking it back!" -- not "Yours" between their name and their name
		end
	end
	local kind = Territories.kinds[def.kind]
	-- what stands there matters more than what it gives, until somebody holds it
	local gives = if kind.matches
			and not goal.base
			and pub.defenders > 0
		then "As strong as the best colony here"
		else TerritoryLabel.gives(kind)
	if pub.protectedUntil and not TerritoryLabel.sought(def, goal.base, plots) then
		gives = Protection.sign(pub.protectedUntil, now)
	end
	return { title = title, holder = holder, color = color, gives = gives, bar = bar, fill = goal.fill }
end
TerritoryLabel.describe = describe

function TerritoryLabel.new(at: Vector3, onTap: () -> (), id: string?): Label
	local anchor = Instance.new("Part")
	anchor.Name = "TerritoryAnchor"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = at
	anchor.Parent = Workspace.CurrentCamera -- local, and never streamed
	local gui = Instance.new("BillboardGui")
	gui.Adornee = anchor
	gui.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Name = "TerritorySign"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.Active = true
	gui.Enabled = false
	local group = Ui.frame({ Size = UDim2.fromScale(1, 1), Parent = gui })
	-- Faded one by one: a CanvasGroup per sign would cost a texture each, and all 37 show from above.
	local inks: { { label: TextLabel, rim: UIStroke } } = {}
	local function line(size: number, order: number): TextLabel
		local label = Ui.fit("", size, {
			Size = UDim2.new(1, -8, 0, size + 6),
			TextXAlignment = Enum.TextXAlignment.Center,
			LayoutOrder = order,
			Parent = group,
		}, 2.5)
		table.insert(inks, { label = label, rim = label:FindFirstChildOfClass("UIStroke") :: UIStroke })
		return label
	end
	local stack: any = Ui.list("y", 0, { VerticalAlignment = Enum.VerticalAlignment.Bottom })
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stack.Parent = group
	Ui.pad(2, 4, 5, 4).Parent = group
	local title, holder, gives = line(22, 1), line(16, 2), line(14, 3)
	gives.TextColor3 = Theme.sugar
	local fill = Ui.frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.amber })
	local barText = Ui.fit("", 14, {
		Size = UDim2.fromScale(0.94, 0.9),
		Position = UDim2.fromScale(0.03, 0.05),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 2)
	local bar = Ui.frame({
		Size = UDim2.new(0.86, 0, 0, 18),
		BackgroundColor3 = Theme.soilDark,
		LayoutOrder = 4,
		Visible = false,
		Parent = group,
	}, { Ui.stroke(2), fill, barText })
	local button = Instance.new("TextButton")
	button.Name = "Pick"
	button.Size = UDim2.fromScale(1, 1)
	button.BackgroundTransparency = 1
	button.Text = ""
	button.ZIndex = 5
	button.Selectable = false -- dozens of these would swamp gamepad menu navigation
	button.Activated:Connect(onTap)
	button.Parent = gui
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui") -- not in a folder, which a respawn would empty

	local has, close, alpha, taking = false, false, 0, false
	local function refresh()
		gui.Enabled = has and alpha > 0.02
		for _, ink in inks do
			ink.label.TextTransparency = 1 - alpha
			ink.rim.Transparency = 1 - alpha
		end
		bar.Visible = taking and alpha > 0.35
		holder.Visible = close
		gives.Visible = close and gives.Text ~= ""
	end
	local function set(text: Text?)
		has = text ~= nil
		if text then
			title.Text = text.title
			title.TextColor3 = if text.color then Ui.shade(text.color, 0.35) else Theme.light
			holder.Text = text.holder
			gives.Text = text.gives
			taking = text.bar ~= nil
			barText.Text = text.bar or ""
			fill.Size = UDim2.fromScale(text.fill, 1)
			fill.Visible = text.fill > 0.05
		end
		refresh()
	end
	return {
		set = set,
		update = function(pub, goal, plots, now)
			set(describe(id :: string, pub, goal, plots, now))
		end,
		fade = function(a, near)
			if math.abs(a - alpha) > 0.02 or near ~= close or (a == 0 and alpha ~= 0) then
				alpha, close = a, near
				refresh()
			end
		end,
		destroy = function()
			gui:Destroy()
			anchor:Destroy()
		end,
	}
end
return TerritoryLabel
