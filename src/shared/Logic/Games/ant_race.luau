--!strict
local Game = {}
export type State = { tick: number, score: number }
function Game.new(_seed: number, _entry: any?): State
	return { tick = 0, score = 0 }
end
function Game.step(s: State, input: number): boolean
	if input > 7 or Game.done(s) then
		return false
	end
	s.tick += 1
	s.score += if input > 0 then 1 else 0
	return true
end
function Game.score(s: State): number
	return s.score
end
function Game.done(s: State): boolean
	return s.tick >= 300
end
return Game
