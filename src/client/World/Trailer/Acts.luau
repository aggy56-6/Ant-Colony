--!strict
-- What the player does during a take: a drawn cursor, buildings placed by hand, menus opened. All of it goes through the
-- functions the real buttons call. Times are seconds into the take.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent.Parent
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local ContextBar = require(Client.World.ContextBar)
local Pointer = require(Client.World.Pointer)
local Fight = require(script.Parent.Fight)

export type Act = {
	layers: { [string]: number }, -- interface layers left on, and how much larger than life
	hide: number?, -- when they go
	start: ((Trove.Trove, CFrame, Instance) -> (number) -> ())?, -- (trove, plot, screen); returns the cursor's step
	cues: { { at: number, run: () -> () } },
}

local ARROW = "rbxasset://textures/Cursors/KeyboardMouse/ArrowFarCursor.png"
local V = Vector3.new

type Aim = { t: number, at: Vector3 }
local HAND: { Aim } = { -- on the ground of the plot
	{ t = 0, at = V(2, 0, -36) },
	{ t = 0.55, at = V(-5, 0, -52) },
	{ t = 0.85, at = V(-5, 0, -52) },
	{ t = 1.25, at = V(10, 0, -47) },
	{ t = 1.45, at = V(10, 0, -47) },
	{ t = 1.75, at = V(1, 0, -34) },
	{ t = 3.5, at = V(1, 0, -34) },
}
local function aim(t: number): Vector3
	for i = #HAND - 1, 1, -1 do
		local a, b = HAND[i], HAND[i + 1]
		if t >= a.t then
			local k = math.min(1, (t - a.t) / (b.t - a.t))
			return a.at:Lerp(b.at, k * k * (3 - 2 * k))
		end
	end
	return HAND[1].at
end

local confirm: (() -> ())? = nil
local function click()
	if confirm then
		confirm()
	end
end
local function take(id: string): () -> ()
	return function()
		Bridge.place:Fire(id)
	end
end
local function open(name: string?, tab: string?): () -> ()
	return function()
		Bridge.open:Fire(name, tab)
	end
end

local acts: { [string]: Act } = {
	build = {
		layers = { Hud = 1, ContextBar = 1 },
		hide = 2.05,
		start = function(trove, plot, screen)
			-- the player's savings and Friend Boost stay out of the film
			local layer = (screen.Parent :: Instance):FindFirstChild("Hud")
			local friend = layer and layer:FindFirstChild("FriendBoost", true)
			local purse = friend and friend.Parent :: any
			if purse then
				purse.Visible = false
				trove:add(function()
					purse.Visible = true
				end)
			end
			local cursor = Instance.new("ImageLabel")
			cursor.Name = "Cursor"
			cursor.Image = ARROW
			cursor.BackgroundTransparency = 1
			cursor.AnchorPoint = Vector2.new(0.5, 0.5)
			cursor.Size = UDim2.fromOffset(84, 84)
			cursor.Rotation = if Workspace:GetAttribute("TrailerTall") then 90 else 0
			cursor.Parent = screen
			local pointer, bar = Pointer :: any, ContextBar :: any
			local kind, ray, show = pointer.kind, pointer.ray, bar.show
			local now = 0
			local function ground(): Vector3
				return plot * aim(now)
			end
			pointer.kind = function()
				return "mouse"
			end
			pointer.ray = function()
				local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
				return Ray.new(eye, (ground() - eye).Unit)
			end
			-- the bar is handed what a click runs
			bar.show = function(owner: string, text: string, actions: { ContextBar.Action })
				for _, action in actions do
					if action.mark == "confirm" then
						confirm = action.run
					end
				end
				show(owner, text, actions)
			end
			trove:add(function()
				pointer.kind, pointer.ray, bar.show = kind, ray, show
				confirm = nil
				Bridge.cancel:Fire()
			end)
			return function(t: number)
				now = t
				local at, seen = (Workspace.CurrentCamera :: Camera):WorldToViewportPoint(ground())
				cursor.Position = UDim2.fromOffset(at.X, at.Y)
				cursor.Visible = seen and t < 2
			end
		end,
		cues = {
			{ at = 0, run = take("seed_mill") },
			{ at = 0.7, run = click },
			{ at = 0.82, run = take("soldier_den") },
			{ at = 1.35, run = click },
			{ at = 1.47, run = take("seed_cache") },
			{ at = 1.85, run = click },
		},
	},
	research = {
		layers = { Windows = 1.12 },
		start = function(trove)
			trove:add(open(nil))
			return function() end
		end,
		cues = {
			{ at = 0, run = open("research", "Foraging") },
			{ at = 0.5, run = open("research", "Swarm") },
			{ at = 1, run = open("research", "Colony") },
		},
	},
	queen = {
		layers = { Overlay = 1.35 },
		start = function(trove, _, screen)
			-- only the reveal: the welcome window or a tip may be open below it
			local layer = (screen.Parent :: Instance):FindFirstChild("Overlay")
			local root = layer and layer:FindFirstChild("Root")
			for _, child in if root then root:GetChildren() else {} do
				if child:IsA("GuiObject") and child.ZIndex ~= 40 and child.Visible then
					child.Visible = false
					trove:add(function()
						child.Visible = true
					end)
				end
			end
			return function() end
		end,
		cues = {},
	},
	trial = {
		layers = { Trial = 0.95 },
		start = function(trove)
			return Fight.start(
				trove,
				"tempest",
				{ bolas_spider = 3, moon_roller = 2, stag_beetle = 3, hornet = 4, soldier = 2 }
			)
		end,
		cues = {},
	},
}
return acts
