--!strict
-- Binary packets for units. A unit's network id is 1..65535, reused only long after death.
-- Positions are quantised to 1/16 stud over +-2048; y is implied (0, or hover height for fliers).
local UnitCodec = { MAX_MOVES = 90 } -- keeps one unreliable packet under 900 bytes

export type Spawn = {
	nid: number,
	def: number,
	slot: number,
	army: number,
	x: number,
	z: number,
	hp: number,
	flags: number,
}
-- def = Units.index, slot = plot slot of the owner (0 = neutral, 7 = event enemy), army 0..4, hp = 0..1, flags: bit 0 = hatched by a mutated barracks,
-- bits 1 to 4 = what the unit is under, see STATUS; ELITE = a guard boosted far beyond its species
export type Move = { nid: number, x: number, z: number, hp: number, yaw: number } -- hp 0..1, yaw radians
export type Shot = { from: number, to: number } -- from == to: the unit uses its power
export type Mark = { nid: number, status: number }
-- Bits of a status: glued to the ground, seen by nobody, shielded, raised from the dead.
UnitCodec.STATUS = { pinned = 1, hidden = 2, shield = 4, raised = 8 }
UnitCodec.ELITE = 32

local function q(v: number): number
	return math.clamp(math.round(v * 16), -32768, 32767)
end

function UnitCodec.encodeSpawns(list: { Spawn }): buffer
	local b = buffer.create(#list * 11)
	for i, s in list do
		local o = (i - 1) * 11
		buffer.writeu16(b, o, s.nid)
		buffer.writeu8(b, o + 2, s.def)
		buffer.writeu8(b, o + 3, s.slot * 16 + s.army)
		buffer.writei16(b, o + 4, q(s.x))
		buffer.writei16(b, o + 6, q(s.z))
		buffer.writeu8(b, o + 8, math.clamp(math.ceil(s.hp * 255), 0, 255))
		buffer.writeu8(b, o + 9, s.flags)
	end
	return b
end
function UnitCodec.decodeSpawns(b: buffer): { Spawn }
	local out = {}
	for o = 0, buffer.len(b) - 11, 11 do
		local packed = buffer.readu8(b, o + 3)
		table.insert(out, {
			nid = buffer.readu16(b, o),
			def = buffer.readu8(b, o + 2),
			slot = packed // 16,
			army = packed % 16,
			x = buffer.readi16(b, o + 4) / 16,
			z = buffer.readi16(b, o + 6) / 16,
			hp = buffer.readu8(b, o + 8) / 255,
			flags = buffer.readu8(b, o + 9),
		})
	end
	return out
end

function UnitCodec.encodeDeaths(nids: { number }): buffer
	local b = buffer.create(#nids * 2)
	for i, nid in nids do
		buffer.writeu16(b, (i - 1) * 2, nid)
	end
	return b
end
function UnitCodec.decodeDeaths(b: buffer): { number }
	local out = {}
	for o = 0, buffer.len(b) - 2, 2 do
		table.insert(out, buffer.readu16(b, o))
	end
	return out
end

-- Only units whose status changed.
function UnitCodec.encodeMarks(list: { Mark }): buffer
	local b = buffer.create(#list * 3)
	for i, m in list do
		buffer.writeu16(b, (i - 1) * 3, m.nid)
		buffer.writeu8(b, (i - 1) * 3 + 2, m.status)
	end
	return b
end
function UnitCodec.decodeMarks(b: buffer): { Mark }
	local out = {}
	for o = 0, buffer.len(b) - 3, 3 do
		table.insert(out, { nid = buffer.readu16(b, o), status = buffer.readu8(b, o + 2) })
	end
	return out
end

-- Header: u16 sequence (drop packets older than the newest seen, with wraparound). Then 8 bytes per unit.
function UnitCodec.encodeMoves(seq: number, list: { Move }): buffer
	local b = buffer.create(2 + #list * 8)
	buffer.writeu16(b, 0, seq % 65536)
	for i, m in list do
		local o = 2 + (i - 1) * 8
		buffer.writeu16(b, o, m.nid)
		buffer.writei16(b, o + 2, q(m.x))
		buffer.writei16(b, o + 4, q(m.z))
		buffer.writeu8(b, o + 6, math.clamp(math.ceil(m.hp * 255), 0, 255))
		buffer.writeu8(b, o + 7, math.round(m.yaw / (2 * math.pi) * 256) % 256)
	end
	return b
end
function UnitCodec.decodeMoves(b: buffer): (number, { Move })
	local out = {}
	for o = 2, buffer.len(b) - 8, 8 do
		table.insert(out, {
			nid = buffer.readu16(b, o),
			x = buffer.readi16(b, o + 2) / 16,
			z = buffer.readi16(b, o + 4) / 16,
			hp = buffer.readu8(b, o + 6) / 255,
			yaw = buffer.readu8(b, o + 7) / 256 * 2 * math.pi,
		})
	end
	return buffer.readu16(b, 0), out
end

function UnitCodec.encodeShots(list: { Shot }): buffer
	local b = buffer.create(#list * 4)
	for i, s in list do
		buffer.writeu16(b, (i - 1) * 4, s.from)
		buffer.writeu16(b, (i - 1) * 4 + 2, s.to)
	end
	return b
end
function UnitCodec.decodeShots(b: buffer): { Shot }
	local out = {}
	for o = 0, buffer.len(b) - 4, 4 do
		table.insert(out, { from = buffer.readu16(b, o), to = buffer.readu16(b, o + 2) })
	end
	return out
end
return UnitCodec
