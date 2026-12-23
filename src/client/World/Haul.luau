--!strict
-- Goods on their way from a forager to the player: small copies of the item hop out and home in on the avatar.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local State = require(Client.State)
local Icons = require(Client.UI.Icons)

type Item = {
	model: Model,
	from: Vector3,
	over: Vector3, -- the top of its arc
	born: number,
	spin: number,
	landed: (() -> ())?,
}

local LIMIT = 40 -- in the air at once
local SIZE = 1.5 -- studs across
local LIFE, GAP = 0.6, 0.05
local GOLDEN = 2.4

local Haul = {}
local templates: { [string]: Model } = {}
local items: { Item } = {}
local running: RBXScriptConnection? = nil

local function template(material: string): Model
	local found = templates[material]
	if found then
		return found
	end
	local m = Icons.model("m:" .. material)
	local cf, size = m:GetBoundingBox()
	local k = SIZE / math.max(size.X, size.Y, size.Z)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			local at = part.CFrame
			part.Size *= k
			part.CFrame = at.Rotation + (at.Position - cf.Position) * k
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		end
	end
	m.WorldPivot = CFrame.new()
	templates[material] = m
	return m
end

local function chest(): Vector3?
	local character = (Players.LocalPlayer :: Player).Character
	return if character then character:GetPivot().Position else nil
end

local function step()
	local now = os.clock()
	local to = chest()
	for i = #items, 1, -1 do
		local item = items[i]
		local k = (now - item.born) / LIFE
		if k >= 1 or not to then
			item.model:Destroy()
			items[i] = items[#items]
			items[#items] = nil
			if item.landed then
				item.landed()
			end
		elseif k >= 0 then
			if not item.model.Parent then
				item.model.Parent = Workspace.CurrentCamera -- local, and never streamed
			end
			-- out and up quickly, then faster and faster to wherever the avatar is by now
			local e = k * k * (1.6 - 0.6 * k)
			local a, b = item.from:Lerp(item.over, e), item.over:Lerp(to :: Vector3, e)
			item.model:PivotTo(CFrame.new(a:Lerp(b, e)) * CFrame.Angles(0, item.spin + k * 7, 0.3))
		end
	end
	if #items == 0 and running then
		running:Disconnect()
		running = nil
	end
end

-- Calls `first` when the first item arrives and `last` with the last one; both at once when nothing flies.
function Haul.fly(
	material: string,
	amount: number,
	from: Vector3,
	first: () -> (),
	last: (flew: boolean) -> ()
)
	local count = math.clamp(math.floor(2 + 2.2 * math.log10(math.max(1, amount)) + 0.5), 4, 12)
	if State.me.settings.lowDetail then
		count = math.ceil(count / 3)
	end
	count = math.min(count, LIMIT - #items)
	if count <= 0 or GuiService.ReducedMotionEnabled or not chest() then
		first()
		last(false)
		return
	end
	local source, now = template(material), os.clock()
	for i = 1, count do
		local a = i * GOLDEN
		local away = Vector3.new(math.cos(a), 0, math.sin(a))
		table.insert(items, {
			model = source:Clone() :: Model,
			from = from + away * 0.8,
			over = from + away * 5 + Vector3.new(0, 7 + i % 3 * 1.5, 0),
			born = now + (i - 1) * GAP,
			spin = a,
			landed = if i == count
				then function()
					if count == 1 then
						first()
					end
					last(true)
				end
				elseif i == 1 then first
				else nil :: any,
		})
	end
	if not running then
		running = RunService.RenderStepped:Connect(step)
	end
end
return Haul
