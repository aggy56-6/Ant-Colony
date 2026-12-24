--!strict
-- The real skill tree as the way from one clip to the next: out of one chamber, over to another and into that one. The
-- first chamber shows plain green and the second plain blue; tools/trailer lays the clips into them.
local Client = script.Parent.Parent.Parent
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Layout = require(ReplicatedStorage.Shared.Config.ResearchLayout)
local Trove = require(ReplicatedStorage.Shared.Util.Trove)
local Nest = require(Client.UI.Tree.Nest)

local GREEN, BLUE = Color3.fromRGB(0, 255, 0), Color3.fromRGB(0, 0, 255)
local HEIGHT = 720 -- of the picture, in the tree's own pixels
local TALL_HEIGHT = 1000
local FAR = 0.85 -- zoom on the way over
local OUT, OVER, IN = 0.42, 0.42, 0.42 -- seconds
local WINDOW = 0.84 -- of a chamber; its rim stays

local Tree = { LENGTH = OUT + OVER + IN }

local function ease(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

function Tree.start(
	trove: Trove.Trove,
	branch: string,
	from: string,
	to: string,
	tall: boolean
): (number) -> ()
	local gui = trove:add(Instance.new("ScreenGui"))
	gui.Name = "TrailerTree"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 900
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local size = (Workspace.CurrentCamera :: Camera).ViewportSize
	-- on its side when the camera is
	local scale = if tall then size.X / TALL_HEIGHT else size.Y / HEIGHT
	local width = (if tall then size.Y else size.X) / scale
	local height = (if tall then size.X else size.Y) / scale
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = gui
	local page = Instance.new("Frame")
	page.Name = "Page"
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromOffset(width, height)
	page.Rotation = if tall then 90 else 0
	page.BackgroundTransparency = 1
	page.Parent = root
	local zoomed = Instance.new("UIScale")
	zoomed.Scale = scale
	zoomed.Parent = page
	gui.Parent = (game:GetService("Players").LocalPlayer :: Player):WaitForChild("PlayerGui")

	local nest = Nest.new({
		parent = page,
		width = width,
		height = height,
		inset = 0,
		trove = trove,
		later = function(job)
			task.defer(job)
		end,
		branch = branch,
		start = to,
		covered = function()
			return true
		end,
		picked = function() end,
	})
	for _, thing in page:GetDescendants() do -- its dark edges would lie over the clips
		if thing.Name == "Dusk" and thing:IsA("Frame") then
			(thing :: Frame).Visible = false
		end
	end
	local a, b = Layout.places[from], Layout.places[to]
	for i, id in { from, to } do
		local place = Layout.places[id]
		local disc = Instance.new("Frame")
		disc.Name = "Window" .. i
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.fromOffset(place.x, place.y)
		disc.Size = UDim2.fromOffset(Layout.radius(id) * 2 * WINDOW, Layout.radius(id) * 2 * WINDOW)
		disc.BackgroundColor3 = if i == 1 then GREEN else BLUE
		disc.BorderSizePixel = 0
		disc.ZIndex = 50
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = disc
		disc.Parent = nest.canvas.ground
	end
	-- so near that a window is larger than the picture
	local across = math.sqrt(width * width + height * height) * 1.06
	local function near(id: string): number
		return across / (Layout.radius(id) * 2 * WINDOW)
	end
	local nearA, nearB = near(from), near(to)
	return function(t: number)
		local out, into = ease(t / OUT), ease((t - OUT - OVER) / IN)
		-- it is on its way before it is all the way out, and a zoom is even when every step multiplies
		local over = ease((t - OUT * 0.55) / (OVER + (OUT + IN) * 0.45))
		local zoom = if into > 0 then FAR * (nearB / FAR) ^ into else nearA * (FAR / nearA) ^ out
		nest.canvas.place(a.x + (b.x - a.x) * over, a.y + (b.y - a.y) * over, zoom)
	end
end
return Tree
