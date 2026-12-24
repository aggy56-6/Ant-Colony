--!strict
-- Chance for the minigames: whole numbers only, so a phone and the server always throw the same.
local Dice = {}
local MOST = 2147483647

function Dice.seed(seed: number): number
	return math.floor(math.abs(seed)) % (MOST - 1) + 1
end
-- The next number of a sequence.
function Dice.turn(dice: number): number
	return dice * 48271 % MOST
end
-- 0 .. count - 1. Drops the last bits, which repeat too soon in this kind of sequence.
function Dice.pick(dice: number, count: number): number
	return dice // 64 % count
end
return Dice
