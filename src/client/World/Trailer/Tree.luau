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
local HEIGHT, TALL_HEIGHT = 720, 800 -- of the 16:9 (or 9:16) picture, in the tree's own pixels
local WIDE = 16 / 9
local FAR = 0.62 -- zoom at the top of the arc
local VIEW = 1000 -- any length the zoom is measured against
local WINDOW = 0.84 -- of a chamber; its rim stays

-- Filmed at an even pace and longer than it is shown: tools/trailer/cut.ps1 gives it its easing, and knows the same path.
local Tree = { LENGTH = 4 }

-- One arc from one place to another: up until half way and down again, the picture always changing equally fast (van Wijk
-- and Nuij, "Smooth and efficient zooming and panning"). Returns how far over it is and the zoom, for k from 0 to 1.
local function arc(far: number, from: number, to: number): (number) -> (number, number)
	local w0, w1 = VIEW / from, VIEW / to
	local rho2 = 2 * VIEW / FAR / far
	local square = rho2 * rho2 * far * far
	local b0 = (w1 * w1 - w0 * w0 + square) / (2 * w0 * rho2 * far)
	local b1 = (w1 * w1 - w0 * w0 - square) / (2 * w1 * rho2 * far)
	local r0 = -math.log(b0 + math.sqrt(b0 * b0 + 1))
	local r1 = -math.log(b1 + math.sqrt(b1 * b1 + 1))
	return function(k: number): (number, number)
		local r = r0 + (r1 - r0) * math.clamp(k, 0, 1)
		return w0 / rho2 * (math.cosh(r0) * math.tanh(r) - math.sinh(r0)) / far,
			from * math.cosh(r) / math.cosh(r0)
	end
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
	local tight = math.min(size.Y, size.X / WIDE) -- the picture is cut from the middle of the window
	local scale = if tall then tight * WIDE / TALL_HEIGHT else tight / HEIGHT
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
	local long = if tall then TALL_HEIGHT else HEIGHT * WIDE
	local across = long * math.sqrt(1 + 1 / WIDE ^ 2) * 1.06
	local function near(id: string): number
		return across / (Layout.radius(id) * 2 * WINDOW)
	end
	local path = arc(math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2), near(from), near(to))
	return function(t: number)
		local over, zoom = path(t / Tree.LENGTH)
		local x, y = a.x + (b.x - a.x) * over, a.y + (b.y - a.y) * over
		nest.canvas.place(x, y, zoom)
		-- even where a player could not go, past the edge of the tree
		nest.canvas.ground.Position = UDim2.fromOffset(width / 2 - x * zoom, height / 2 - y * zoom)
	end
end
return Tree
