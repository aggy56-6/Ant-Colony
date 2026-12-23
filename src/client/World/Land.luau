--!strict
-- The owned part of one plot: a moss carpet over the soil bed, a low kerb around it, and the build grid on demand.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Game = require(Shared.Config.Game)
local Grid = require(Shared.Logic.Grid)
local Kit = require(Shared.Models.Kit)
local Layers = require(Shared.Models.World.Layers)

local CHUNK = Game.CHUNK_TILES * Game.TILE
local TOP = Layers.LAND
local MOSS = { Kit.rgb(112, 156, 70), Kit.rgb(120, 164, 76) }
local KERB = Kit.rgb(190, 146, 98)
local LINE = Kit.rgb(255, 252, 226)

export type Land = {
	update: (land: { [string]: boolean }, colony: Color3) -> (),
	grid: (boolean) -> (),
	destroy: () -> (),
}

local Land = {}

-- Contiguous owned chunks along one axis: fn(row, first, count)
local function runs(land: { [string]: boolean }, alongX: boolean, fn: (number, number, number) -> ())
	for row = 0, Grid.CHUNKS - 1 do
		local first: number? = nil
		for i = 0, Grid.CHUNKS do
			local owned = if alongX then land[`{i},{row}`] else land[`{row},{i}`]
			if owned and not first then
				first = i
			elseif not owned and first then
				fn(row, first, i - first)
				first = nil
			end
		end
	end
end

function Land.new(frame: CFrame, parent: Instance): Land
	local carpet: Model? = nil
	local lines: Model? = nil
	local shown = false
	local owned: { [string]: boolean } = {}
	local signature = ""

	-- Chunk-space point (0..8) to the plot's world frame.
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x * CHUNK - Grid.HALF, y, z * CHUNK - Grid.HALF)
	end

	local function drawLines()
		if lines then
			lines:Destroy()
			lines = nil
		end
		if not shown then
			return
		end
		local model = Kit.model("Grid")
		local look = { color = LINE, transparency = 0.72, shadow = false }
		for _, alongX in { true, false } do
			runs(owned, alongX, function(row, first, count)
				for i = 1, Game.CHUNK_TILES - 1 do
					local side, mid = row + i / Game.CHUNK_TILES, first + count / 2
					local length = count * CHUNK
					if alongX then
						Kit.block(
							model,
							at(mid, Layers.GRID - 0.03, side),
							Vector3.new(length, 0.06, 0.14),
							look
						)
					else
						Kit.block(
							model,
							at(side, Layers.GRID - 0.03, mid),
							Vector3.new(0.14, 0.06, length),
							look
						)
					end
				end
				-- chunk seams are a little stronger; any wider and they flicker with the soil under a building
				if alongX and owned[`{first},{row - 1}`] then
					Kit.block(
						model,
						at(first + count / 2, Layers.GRID - 0.037, row),
						Vector3.new(count * CHUNK, 0.046, 0.2),
						look
					)
				end
			end)
		end
		model.Parent = parent
		lines = model
	end

	local function draw(colony: Color3)
		if carpet then
			carpet:Destroy()
		end
		local model = Kit.model("Land")
		for cx = 0, Grid.CHUNKS - 1 do
			for cz = 0, Grid.CHUNKS - 1 do
				if owned[`{cx},{cz}`] then
					Kit.block(model, at(cx + 0.5, TOP - 0.5, cz + 0.5), Vector3.new(CHUNK, 1, CHUNK), {
						color = MOSS[(cx + cz) % 2 + 1],
						studs = "top",
						collide = true,
						shadow = false,
					})
				end
			end
		end
		local function kerb(x: number, z: number, w: number, d: number)
			Kit.block(
				model,
				at(x, 0.2, z),
				Vector3.new(w, 0.8, d),
				{ color = KERB, material = Enum.Material.Ground, shadow = false }
			)
		end
		local placed: { [string]: boolean } = {}
		local function stone(x: number, z: number)
			if not placed[`{x},{z}`] then
				placed[`{x},{z}`] = true
				Kit.ball(model, at(x, 0.5, z), 1.9, { color = colony, shadow = false })
			end
		end
		runs(owned, true, function(row, first, count)
			for i = first, first + count - 1 do
				for side = 0, 1 do
					if not owned[`{i},{row - 1 + side * 2}`] then
						kerb(i + 0.5, row + side, CHUNK + 1, 1)
					end
				end
			end
			for side = 0, 1 do
				kerb(first + side * count, row + 0.5, 1, CHUNK + 1)
				stone(first + side * count, row)
				stone(first + side * count, row + 1)
			end
		end)
		model.Parent = parent
		carpet = model
	end

	return {
		update = function(land: { [string]: boolean }, colony: Color3)
			local keys = {}
			for key in land do
				table.insert(keys, key)
			end
			table.sort(keys)
			local now = table.concat(keys, ";") .. colony:ToHex()
			if now ~= signature then
				signature = now
				owned = table.clone(land)
				draw(colony)
				drawLines()
			end
		end,
		grid = function(on: boolean)
			if on ~= shown then
				shown = on
				drawLines()
			end
		end,
		destroy = function()
			for _, model in { carpet or false, lines or false } :: { any } do
				if model then
					model:Destroy()
				end
			end
			carpet, lines = nil, nil
		end,
	}
end
return Land
