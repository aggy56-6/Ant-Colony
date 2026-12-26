# What is heard when: read by cut.ps1, which has $at (the start of every clip), $STRIKE and $SMASH.
# Effect, when, volume, side (-1 left to 1 right), seconds it swells and fades. The effect is a file in sounds, or one of the
# game's own. burrow is the game's too, cut from effects_tunnel.
# Made with ElevenLabs for the fourth edition: sun, press, spell, shatter, gold, count, rare.
$hits = @(
	@('feet', 0.0, 0.5), @('riser', 0.1, 0.4), @('sun', 0.62, 0.9), @('whoosh', 0.86, 0.7), @('whoosh', ($at.build - 0.28), 1),
	@('boom', $at.build, 0.4), @('place', ($at.build + 0.42), 1), @('dig', ($at.build + 0.45), 0.6), @('place', ($at.build + 0.96), 1),
	@('whoosh', ($at.grow - 0.28), 1), @('whoosh2', ($at.grow - 0.05), 0.5),
	@('collect', ($at.grow + 0.5), 0.45, -0.5), @('collect', ($at.grow + 1.05), 0.45, -0.4), @('coin', ($at.grow + 1.5), 0.45), @('whoosh2', ($at.collect - 0.22), 0.8),
	@('collect', ($at.collect + 0.3), 0.9), @('coin', ($at.collect + 0.42), 0.6), @('collect', ($at.collect + 0.93), 0.9), @('coin', ($at.collect + 1.05), 0.6),
	@('tree', $at.tree_colony, 0.8), @('hover', ($at.tree_colony + 0.42), 0.8), @('whoosh', ($at.tree_colony + 0.48), 0.8), @('learn', ($at.tree_colony + 0.8), 0.6),
	@('crack', ($STRIKE - 1.0), 0.9), @('riser', ($STRIKE - 1.05), 0.45), @('bolt', $STRIKE, 1.0), @('boom', $STRIKE, 0.5),
	@('power', ($STRIKE + 0.15), 0.8), @('wings', ($STRIKE + 0.35), 0.45), @('queen', ($STRIKE + 0.45), 0.8), @('cheer', ($STRIKE + 0.6), 0.5), @('zap', ($STRIKE + 0.9), 0.4, 0.6),
	@('count', ($SETTLE - 1.78), 1.0), @('rare', ($SETTLE - 0.1), 0.9),
	@('tree', $at.tree_swarm, 0.8), @('hover', ($at.tree_swarm + 0.42), 0.8), @('whoosh', ($at.tree_swarm + 0.45), 0.8), @('march', ($at.attack - 0.2), 0.6), @('press', $PRESS, 1.1), @('horn', ($PRESS + 0.06), 0.9), @('march', ($PRESS + 0.2), 0.9), @('whoosh2', ($at.watch - 0.08), 0.7),
	@('spell', $SPELL, 1.0), @('boom', $SPELL, 0.5), @('zap', ($SPELL + 0.55), 0.5, 0.4), @('bolt', ($SPELL + 0.95), 0.5),
	@('whoosh', ($at.clash - 0.12), 0.7), @('slam', $at.clash, 0.8), @('boom', $at.clash, 0.5), @('battle', $at.clash, 0.7), @('bite', ($at.clash + 0.3), 0.8, -0.4), @('spit', ($at.clash + 0.6), 0.7, 0.5),
	@('splat', ($at.clash + 0.9), 0.8, -0.3),
	@('flag', ($at.flag + 0.02), 0.7), @('capture', ($at.flag + 0.05), 0.9), @('cloth', ($at.market - 0.22), 1),
	@('travel', $at.market, 0.7), @('coin', ($at.market + 1.0), 0.6, 0.5), @('purchase', ($at.market + 1.3), 0.5), @('fall', ($at.race - 0.62), 0.7), @('whoosh', ($at.race - 0.2), 0.8),
	@('go', $at.race, 0.9), @('jump', ($at.race + 0.1), 0.9), @('zoom', ($at.race + 0.35), 0.7),
	@('zoom', ($at.dash + 0.02), 0.6), @('burrow', $at.dash, 1.1), @('burrow', ($at.dash + 0.2), 1.0, -0.2), @('burrow', ($at.dash + 0.4), 1.1, 0.2), @('burrow', ($at.dash + 0.6), 1.0),
	@('boom', $at.arena, 0.6), @('crowd', $at.arena, 0.6), @('battle', ($at.arena + 0.05), 0.55), @('bolt', ($at.trial + 0.0), 0.55), @('whoosh', ($at.trial + 0.6), 0.8),
	@('splat', ($at.arena + 0.5), 0.7, 0.4), @('zap', ($at.trial + 0.5), 0.6, -0.4),
	@('weather', $at.boss, 0.7), @('roar', ($at.boss + 0.1), 1), @('stomp', ($at.boss + 0.28), 1), @('stomp', ($at.boss + 0.64), 1, -0.3), @('battle', ($at.boss + 0.32), 0.45),
	@('slash', ($at.boss + 0.88), 0.7, -0.4), @('bite', ($at.boss + 0.96), 0.7, -0.3), @('splat', ($at.boss + 1.16), 0.6), @('slash', ($at.boss + 1.36), 0.7, 0.4), @('spit', ($at.boss + 1.48), 0.6, 0.4),
	@('smash', $SMASH, 1.1), @('boom', $SMASH, 0.8), @('slam', $SMASH, 0.7), @('crack', ($SMASH + 0.17), 0.9),
	@('shatter', ($at.prestige - 0.62), 1.0), @('smash', $at.prestige, 0.6), @('power', ($at.prestige + 0.2), 0.7), @('riser', ($BURST - 1.1), 0.7), @('gold', ($BURST - 0.12), 1.0), @('boom', $BURST, 0.6), @('whoosh', ($at.empire - 0.28), 1),
	@('whoosh2', ($at.empire - 0.05), 0.6), @('march', ($at.empire + 0.1), 0.4), @('boom', ($at.empire + 0.3), 0.6), @('reward', ($at.empire + 0.6), 0.9), @('heal', ($at.empire + 1.35), 0.5)
)
# the workers of Acts.luau go by at these seconds of the 4, left and right in turn; each comes nearer and fades again
$side = -1
foreach ($t in 0.55, 0.9, 1.2, 1.5, 1.85, 2.15, 2.45, 2.8, 3.1, 3.4) {
	$when = $at.grow + ($t - $veiled.grow[0] / 4) * ($at.collect - $at.grow) / (4 - $veiled.grow[0] / 4) # its start is cut off
	$hits += , @('feet', ($when - 0.24), 2.2, $side, 0.48)
	$hits += , @(('whoosh', 'whoosh2')[($side + 1) / 2], ($when - 0.1), 0.16, $side)
	$side = -$side
}
# the moth beats its wings 4.2 times a second until it stands, 2.2 seconds into the 4.2; then it folds them slowly
$quick = ($at.race - $at.market) / 4.2
foreach ($n in 0..8) { $hits += , @('flap', ($at.market + (0.1 + $n / 4.2) * $quick), (0.5 + 0.06 * $n), (-0.4 + 0.05 * $n)) }
$hits += @('flap', ($at.market + 2.5 * $quick), 0.7), @('flap', ($at.market + 2.95 * $quick), 0.5)
