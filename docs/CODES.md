# Codes

What players can type in the shop, tab Codes. Each code works once for each player, from the first minute, and survives a prestige.

| Code | Reward | Where to share it |
| --- | --- | --- |
| `FIRSTDIG` | 50 Amber | Game page description, first Discord post |
| `SUGARRUSH` | 2,500 Sugar | Discord, group wall |

## Adding or ending a code

1. Open `src/shared/Config/Shop.luau` and find `codes`. A line looks like `NEWCODE = { amber = 25 },`. It can hold `amber`, `sugar` or both. Write codes in capitals; players may type them in any case.
2. Change the table above in the same commit (`codes.spec` compares the two).
3. Publish. Running servers keep the old list until they restart.

To end a code, delete its line. Whoever used it keeps the reward.

Cheaters can read the codes in the game's files, so a code should never be worth much. 25 to 100 Amber is plenty: an active player earns several hundred a day.
