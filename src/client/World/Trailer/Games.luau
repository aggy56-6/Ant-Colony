--!strict
-- The small Ant Games for the film: the game's own code and picture, played with the presses of one recorded run. The
-- server knows nothing about it. After a change to the rules of a game, record new runs: tests/support/gamers plays them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent.Parent
local Trove = require(Shared.Util.Trove)

export type Run = { seed: number, from: number, presses: string } -- one digit a tick; the take starts at tick `from`

local Games = {}
Games.runs = {
	ant_race = {
		seed = 27,
		from = 220,
		presses = "0000000000000000000000000000000000000000000000000000000000000000000000000000000004444000000000000000000000000000000000444400000000000000000000000000000000000004444000000000000000000000000000000000000000000000000000000004444000000000000000000000000000000444400000000000000000000000000000000000444",
	},
	leaf_catch = {
		seed = 21,
		from = 140,
		presses = "00000000000000000022222222222222222222220011110022222200111111002222220011111100000000000000000000000000000000111111002222220011110000000000222200111111002222220011111100110022220000000000000000000022222222220011110",
	},
	tunnel_dash = {
		seed = 53,
		from = 170,
		presses = "00000000000000000000000000000000000000000000000000000000000000000000000000000000001000000000000000000000000000000000000000000000000200000000000000000000000200000000000000000000000100000000000000000000002000000000000000000000000000000000000000000",
	},
} :: { [string]: Run }

-- Returns the take's step, and whether the run has come to where the take starts.
function Games.start(trove: Trove.Trove, id: string, tall: boolean): ((number) -> (), () -> boolean)
	local run = Games.runs[id]
	local rules = (require :: any)(Shared.Logic.Games[id])
	local step, tick = rules.step, 0
	rules.step = function(s: any, _: number, listen: any): boolean
		tick += 1
		return step(s, tonumber(string.sub(run.presses, tick, tick)) or 0, listen)
	end
	trove:add(function()
		rules.step = step
	end)
	local playing = (require :: any)(Client.Games[id]).start({ id = "film", seed = run.seed }, {
		input = function() end,
		halted = function()
			return false
		end,
		over = function() end,
	})
	trove:add(playing.stop)
	local function clean()
		-- words would lie on their side in a tall picture
		local yard = workspace:FindFirstChild("MiniGame")
		if tall and yard then
			for _, thing in yard:GetDescendants() do
				if thing:IsA("BillboardGui") then
					(thing :: BillboardGui).Enabled = false
				end
			end
		end
		local gui = (Players.LocalPlayer :: Player):FindFirstChild("PlayerGui")
		local game_ = gui and gui:FindFirstChild("MiniGame")
		local hint = game_ and game_:FindFirstChild("Hint", true)
		if hint and hint:IsA("GuiObject") then
			(hint :: GuiObject).Visible = false
		end
		for _, label in if game_ then game_:GetDescendants() else {} do -- nor what it teaches on the way
			if label:IsA("TextLabel") and (label.Text == "Water!" or label.Text == "Hold to fly over it") then
				label.TextTransparency = 1
				local edge = label:FindFirstChildWhichIsA("UIStroke")
				if edge then
					edge.Transparency = 1
				end
			end
		end
	end
	return clean, function()
		return tick >= run.from
	end
end
return Games
