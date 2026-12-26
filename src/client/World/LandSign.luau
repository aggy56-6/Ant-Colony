--!strict
-- One "Buy Land" sign, on the patch of soil nearest to a player who stands at the edge of their land.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Game = require(Shared.Config.Game)
local Grid = require(Shared.Logic.Grid)
local Kit = require(Shared.Models.Kit)
local Format = require(Shared.Util.Format)
local Marks = require(Client.UI.Marks)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)

export type LandSign = {
	-- `at`: the player's feet, or nil to take the sign away
	update: (plot: CFrame?, at: Vector3?, land: { [string]: boolean }, price: number, sugar: number) -> (),
}

local CHUNK = Game.CHUNK_TILES * Game.TILE
local NEAR = 16 -- studs from the patch
local LOYAL = 4 -- another patch must be this much closer to take the sign over
local POST = Kit.rgb(150, 104, 62)

return function(parent: Instance, onTap: (cx: number, cz: number) -> ()): LandSign
	local model: Model? = nil
	local gui: BillboardGui? = nil
	local shown = ""
	local cx, cz = -1, -1

	local function clear()
		if model then
			model:Destroy()
		end
		if gui then
			gui:Destroy()
		end
		model, gui, shown, cx, cz = nil, nil, "", -1, -1
	end

	local function gap(p: Vector3, x: number, z: number): number
		local dx = math.max(0, math.abs(p.X - ((x + 0.5) * CHUNK - Grid.HALF)) - CHUNK / 2)
		local dz = math.max(0, math.abs(p.Z - ((z + 0.5) * CHUNK - Grid.HALF)) - CHUNK / 2)
		return math.sqrt(dx * dx + dz * dz)
	end

	local function build(plot: CFrame, x: number, z: number, price: number, ready: boolean)
		clear()
		cx, cz = x, z
		local base = plot * CFrame.new((x + 0.5) * CHUNK - Grid.HALF, 0, (z + 0.5) * CHUNK - Grid.HALF)
		local sign = Kit.model("LandSign")
		local top = Kit.block(sign, base * CFrame.new(0, 2.5, 0), Vector3.new(0.7, 5, 0.7), {
			color = POST,
			shadow = false,
		})
		sign.Parent = parent
		model = sign
		local tag = Instance.new("BillboardGui")
		tag.Name = "LandSign"
		tag.Adornee = top
		tag.Size = UDim2.fromScale(9.5, 4.2)
		tag.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
		tag.LightInfluence = 0
		tag.MaxDistance = 160
		tag.AlwaysOnTop = true
		tag.Active = true
		tag.ResetOnSpawn = false
		tag.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		local button, body = Ui.pressable(
			{ Name = "BuyLand", Size = UDim2.fromScale(1, 1), Selectable = false, Parent = tag },
			function()
				onTap(x, z)
			end
		)
		button.Name = "BuyLand"
		-- bright once it can be paid
		local ground, ink = if ready then Theme.light else Theme.ink, if ready then Theme.ink else Theme.light
		Ui.frame({ Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = ground, Parent = body }, {
			Ui.frame({
				Name = "Lip",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.fromScale(1, 0.09),
				BackgroundColor3 = if ready then Theme.clay else Theme.rim,
			}) :: GuiObject,
			Ui.fit("Buy Land", 80, {
				Position = UDim2.fromScale(0.06, 0.05),
				Size = UDim2.fromScale(0.88, 0.44),
				TextColor3 = ink,
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
			Marks.at("sugar", 1, {
				Position = UDim2.fromScale(0.18, 0.5),
				Size = UDim2.fromScale(0.16, 0.36),
			}, { ink, ground, Theme.clay }),
			Ui.fit(Format.short(price), 80, {
				Position = UDim2.fromScale(0.39, 0.48),
				Size = UDim2.fromScale(0.5, 0.4),
				TextColor3 = ink,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
		})
		tag.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
		gui = tag
	end

	return {
		update = function(plot, at, land, price, sugar)
			if not plot or not at then
				clear()
				return
			end
			local p = plot:PointToObjectSpace(at)
			local bestX, bestZ, best = -1, -1, NEAR
			for x = 0, Grid.CHUNKS - 1 do
				for z = 0, Grid.CHUNKS - 1 do
					local far = gap(p, x, z) - (if x == cx and z == cz then LOYAL else 0)
					if far < best and Grid.canBuyChunk(land, x, z) then
						bestX, bestZ, best = x, z, far
					end
				end
			end
			if bestX < 0 then
				clear()
				return
			end
			local key = `{bestX},{bestZ}|{price}|{sugar >= price}`
			if key ~= shown then
				build(plot, bestX, bestZ, price, sugar >= price)
				shown = key
			end
		end,
	}
end
