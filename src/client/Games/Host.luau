--!strict
-- What a game at the ant mound gets from, and has to give to, whoever runs it: see Controllers/GameController.
export type Run = { id: string, seed: number, entry: any? }
export type Host = {
	input: (byte: number) -> (), -- once for every local tick
	halted: () -> boolean, -- asked every frame: paused, or too far ahead of the server
	over: (score: number) -> (), -- once, when the game has ended and its finish has been seen
}
export type Playing = { stop: () -> () } -- behind the closed curtain
return nil
