--!strict
-- What both sides know about the Amber Rain: which wave it is, what tokens are worth, and the packets that carry them.
local Rain = require(script.Parent.Parent.Config.Rain)

export type Token = { id: number, x: number, z: number, at: number, kind: number } -- `at` = lands, seconds into the rain

local HEAD, ROW = 2, 7 -- bytes
local FINE, CENTI = 32, 100 -- steps in a stud, and in a second

local Logic = {}

-- The wave at a moment of the rain, and its number. Before the first one it is nil.
function Logic.wave(time: number): (Rain.Wave?, number)
	local index = 0
	for i, wave in Rain.waves do
		if time >= wave.from then
			index = i
		end
	end
	return Rain.waves[index], index
end

-- Amber for one's own tokens. Whoever caught anything goes home with something.
function Logic.amber(tokens: number): number
	local pay = Rain.pay
	return if tokens <= 0
		then 0
		else math.clamp(math.floor(pay.each * tokens ^ pay.power + 1e-6), 1, pay.most)
end
-- Tokens at which one has that much Amber.
function Logic.tokens(amber: number): number
	return if amber <= 1 then 1 else math.ceil((amber / Rain.pay.each) ^ (1 / Rain.pay.power) - 1e-6)
end
function Logic.bonus(tokens: number, total: number, goal: number): number
	return if total >= goal and tokens >= Rain.pay.helped then Rain.pay.bonus else 0
end

-- Tokens of one packet have numbers in a row.
function Logic.encode(list: { Token }): buffer
	local b = buffer.create(HEAD + ROW * #list)
	buffer.writeu16(b, 0, list[1].id)
	for i, token in list do
		local o = HEAD + (i - 1) * ROW
		buffer.writei16(b, o, math.round(token.x * FINE))
		buffer.writei16(b, o + 2, math.round(token.z * FINE))
		buffer.writeu16(b, o + 4, math.round(token.at * CENTI))
		buffer.writeu8(b, o + 6, token.kind)
	end
	return b
end
function Logic.decode(b: buffer): { Token }
	local list = {}
	local first = buffer.readu16(b, 0)
	for i = 1, (buffer.len(b) - HEAD) // ROW do
		local o = HEAD + (i - 1) * ROW
		list[i] = {
			id = first + i - 1,
			x = buffer.readi16(b, o) / FINE,
			z = buffer.readi16(b, o + 2) / FINE,
			at = buffer.readu16(b, o + 4) / CENTI,
			kind = buffer.readu8(b, o + 6),
		}
	end
	return list
end

function Logic.encodeIds(ids: { number }): buffer
	local b = buffer.create(#ids * 2)
	for i, id in ids do
		buffer.writeu16(b, (i - 1) * 2, id)
	end
	return b
end
function Logic.decodeIds(b: buffer): { number }
	local ids = {}
	for i = 1, buffer.len(b) // 2 do
		ids[i] = buffer.readu16(b, (i - 1) * 2)
	end
	return ids
end
return Logic
