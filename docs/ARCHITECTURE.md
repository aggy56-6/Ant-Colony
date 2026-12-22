# Architecture

Working title: **Ant Colony**. A persistent six-player yard: dig a mound, forage, sell at the Market Log, hatch soldiers, and hold territories around the Picnic. Mechanics follow Mini War (see `docs/research/`); names, art, map, UI and code are original.

## Rules of the codebase

- `--!strict` everywhere. Data is in `src/shared/Config`; code never hard-codes a balance number.
- **The server decides, the client draws.** Clients send intents (`Net/Remotes.luau`); the server validates ownership, price, state and rate. Collecting and selling work from anywhere on purpose.
- **No Instances for simulation.** Units, buildings and workers are plain data on the server. Clients build the visuals from `src/shared/Models`.
- **One modifier stack.** Research, queens, territories, passes and events only change stats through `colony:setSource(key, modifiers)` and are read through `colony:stat(name, tag)`.
- **Time is timestamps.** Production, digs, research and crafting are computed from `Clock.now()`, so offline progress is the same code path.
- Saved and replicated maps use **string keys** (`"1"`, user ids as strings) and arrays are dense. Mixed or sparse tables break Roblox remotes.
- Services talk down by `require` and up or sideways through `Bus`. The order is in `Main.server.luau`.
- Comments explain why, not what. No dead code, no placeholder functions.

## Layout

| Path | What |
| --- | --- |
| `src/shared/Types.luau` | Every shared type: config rows, saved profile, replicated world state |
| `src/shared/Config/` | Catalogue and balance. `Game.luau` holds constants and modifier bases |
| `src/shared/Logic/` | Pure functions used by both sides (`Modifiers`, `Grid`, `Pick`) |
| `src/shared/Net/` | `Remotes` (the full network surface), `Guard` validators, `Patch` replication, `UnitCodec` packets |
| `src/shared/Models/` | 3D built in code from `Kit` primitives |
| `src/server/Data/` | `ProfileStore` (session-locked saves), `Template` (defaults, migrations) |
| `src/server/Services/` | One module per system, `Init()` then `Start()` |
| `src/server/Sim/` | Pure combat simulation, no Roblox services |
| `src/server/World.luau`, `Bus.luau` | Public state; server events |
| `src/client/State.luau` | Read-only mirror with `observe("me.sugar", fn)` |
| `src/client/Controllers/`, `UI/` | Input, rendering, screens |
| `tests/` | `lune run tests/run [filter]`; `harness/` is a headless Roblox on virtual time |
| `tools/` | `setup.sh`, `check.sh`, type checker, 3D and UI previews |

## State flow

`ColonyService` loads a profile, assigns a plot slot and exposes a `Colony`. Writes go through `colony:set({"sugar"}, n)` or mutate-then-`touch`. Every 0.1 s, changes are batched into patches: private state to its owner, `World` state to everyone. On `Ready` the client gets a full snapshot first. `derived` (caps, counts) is sent but never saved.

## World frame

Everything stands on y = 0. Sector 1 points to -Z; plots sit 620 studs out facing the centre, 64x64 tiles of 3 studs. `Territories.plotCFrame(slot) * Grid.localCFrame(def, x, z, rot)` is a building's ground CFrame. Models face -Z with their pivot at the ground centre.

## Units

The server simulates at 10 Hz and sends:

- `Units` (reliable): spawn and death buffers. On `Bus.ready`, a new client gets every live unit as spawns.
- `UnitMoves` (unreliable, 5 Hz): changed units plus a slow rotating refresh, at most `UnitCodec.MAX_MOVES` per packet.
- `UnitShots` (unreliable): attacker and target ids, for effects only.

Slots in packets: 1-6 = player plots, 0 = neutral defenders, 7 = event enemies.

## Design decisions (owner's answers and defaults)

| Topic | Decision | Source |
| --- | --- | --- |
| Capturing a held territory | The old flag is lowered and the new owner's flag raised | Owner |
| New-player protection | Only the front outpost (Twig Camp) of that plot, for a set time | Owner |
| Territories after leaving | Released | Owner |
| Army control | Pick a territory, "Send Army 1". Barracks are assigned to armies | Owner |
| Unit stats | Damage, speed and range rise along the progression curve | Owner |
| HUD, starting values | $500, 5 builders, 20 soldiers, 50 workers, 7 territories, hotbar, side buttons | Owner's screenshot |
| Home mound captured | Occupier's flag flies and skims 15% of sale income until retaken; nothing is destroyed | Default |
| Shop stock | Per player, so rare stock can't be sniped | Default |
| Market prices | Per server, shared by everyone | Default |
| Swarm visuals | One model per unit; no humanoids | Default |
| Late game | Giant insects, no machines | Default |

## Verified how

Type-checked against the Roblox API, unit- and integration-tested headlessly, models rendered with three.js. **Not yet run in Roblox Studio**: physics, real rendering, input feel, performance and DataStores need a Studio pass.
