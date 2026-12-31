--!strict
-- Plot geometry shared by the server's validation and the client's placement ghost.
-- Tiles are 0-based. Tile (0,0) is the front-left corner seen from the plot centre looking at the Picnic (-Z).
local Types = require(script.Parent.Parent.Types)
local Game = require(script.Parent.Parent.Config.Game)

local TILE, N, CHUNK = Game.TILE, Game.PLOT_TILES, Game.CHUNK_TILES
local HALF = N * TILE / 2

type Placed = { id: string, x: number, z: number, rot: number }
type Defs = { [string]: Types.BuildingDef }

local Grid = { CHUNKS = N // CHUNK, HALF = HALF }

function Grid.footprint(def: Types.BuildingDef, rot: number): (number, number)
	if rot % 2 == 1 then
		return def.size[2], def.size[1]
	end
	return def.size[1], def.size[2]
end

function Grid.chunkKey(x: number, z: number): string
	return `{x // CHUNK},{z // CHUNK}`
end

-- Plot-space CFrame of a building's ground centre. rot 0 faces the front (-Z); each step turns 90 degrees clockwise from above.
function Grid.localCFrame(def: Types.BuildingDef, x: number, z: number, rot: number): CFrame
	local w, d = Grid.footprint(def, rot)
	return CFrame.new((x + w / 2) * TILE - HALF, 0, (z + d / 2) * TILE - HALF)
		* CFrame.Angles(0, -math.pi / 2 * rot, 0)
end

-- Plot-space CFrame of the middle of one tile.
function Grid.tileCFrame(x: number, z: number): CFrame
	return CFrame.new((x + 0.5) * TILE - HALF, 0, (z + 0.5) * TILE - HALF)
end

-- Min-corner tile that centres a footprint on a plot-space point.
function Grid.tileAt(def: Types.BuildingDef, rot: number, localPoint: Vector3): (number, number)
	local w, d = Grid.footprint(def, rot)
	return math.round((localPoint.X + HALF) / TILE - w / 2), math.round((localPoint.Z + HALF) / TILE - d / 2)
end

function Grid.onLand(land: { [string]: boolean }, x: number, z: number, w: number, d: number): boolean
	if x < 0 or z < 0 or x + w > N or z + d > N then
		return false
	end
	for cx = x // CHUNK, (x + w - 1) // CHUNK do
		for cz = z // CHUNK, (z + d - 1) // CHUNK do
			if not land[`{cx},{cz}`] then
				return false
			end
		end
	end
	return true
end

-- Returns nil when the placement is legal, otherwise a short reason to show the player, and the uid of what is there.
function Grid.blocked(
	defs: Defs,
	land: { [string]: boolean },
	buildings: { [string]: any },
	def: Types.BuildingDef,
	x: number,
	z: number,
	rot: number,
	ignoreUid: string?
): (string?, string?)
	local w, d = Grid.footprint(def, rot)
	if not Grid.onLand(land, x, z, w, d) then
		return "Outside your land"
	end
	for uid, b: Placed in buildings do
		local other = defs[b.id]
		if uid ~= ignoreUid and other then
			local ow, od = Grid.footprint(other, b.rot)
			if x < b.x + ow and b.x < x + w and z < b.z + od and b.z < z + d then
				return "Something is in the way", uid
			end
		end
	end
	return nil
end

-- The legal spot closest to a tile, or nil within `reach` tiles of it. `ignoreUid`: the building being moved.
function Grid.nearestFree(
	defs: Defs,
	land: { [string]: boolean },
	buildings: { [string]: any },
	def: Types.BuildingDef,
	x: number,
	z: number,
	rot: number,
	reach: number?,
	ignoreUid: string?
): (number?, number?)
	for r = 0, reach or 24 do
		local bestX: number?, bestZ: number?, best = nil, nil, math.huge
		for dx = -r, r do
			for dz = -r, r, if math.abs(dx) == r then 1 else math.max(1, 2 * r) do
				local far = dx * dx + dz * dz
				if
					far < best
					and not Grid.blocked(defs, land, buildings, def, x + dx, z + dz, rot, ignoreUid)
				then
					bestX, bestZ, best = x + dx, z + dz, far
				end
			end
		end
		if bestX then
			return bestX, bestZ
		end
	end
	return nil, nil
end

-- Tiles between footprint centres along the longer side, used by auras: their reach is a square.
function Grid.distance(defs: Defs, a: Placed, b: Placed): number
	local aw, ad = Grid.footprint(defs[a.id], a.rot)
	local bw, bd = Grid.footprint(defs[b.id], b.rot)
	return math.max(math.abs(a.x + aw / 2 - b.x - bw / 2), math.abs(a.z + ad / 2 - b.z - bd / 2))
end

-- A chunk can be bought when it exists, isn't owned, and touches owned land.
function Grid.canBuyChunk(land: { [string]: boolean }, cx: number, cz: number): boolean
	if
		cx % 1 ~= 0
		or cz % 1 ~= 0
		or cx < 0
		or cz < 0
		or cx >= Grid.CHUNKS
		or cz >= Grid.CHUNKS
		or land[`{cx},{cz}`]
	then
		return false
	end
	return land[`{cx - 1},{cz}`]
		or land[`{cx + 1},{cz}`]
		or land[`{cx},{cz - 1}`]
		or land[`{cx},{cz + 1}`]
		or false
end

function Grid.chunkPrice(land: { [string]: boolean }, multiplier: number?): number
	local owned = 0
	for _ in land do
		owned += 1
	end
	local price = Game.LAND_BASE_COST
		* Game.LAND_GROWTH ^ math.max(0, owned - #Game.START_CHUNKS)
		* (multiplier or 1)
	local step = 10 ^ math.max(0, math.floor(math.log10(price)) - 1)
	return math.ceil(price / step) * step
end
return Grid
