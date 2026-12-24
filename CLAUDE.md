# Ant Colony (Roblox)

**This is the `trailer` branch: it films the trailer and is never merged into the main game.** Game updates may be merged into it, never the other way. `servePlaceIds` in `default.project.json` lets Rojo connect only to the trailer copy of the place; keep it.

New here? `docs/HANDOFF.md` says where things stand and what the owner prefers. Read `docs/ARCHITECTURE.md` first; its rules apply to every change. Research on the reference game is in `docs/research/`.

- Set up tools once per machine: `tools/setup.sh`. Check everything: `tools/check.sh` (format, types, tests, build).
- Types only: `tools/typecheck/run.sh [path filter]`. Tests only: `tools/test.sh [filter]` (four at a time), or `lune run tests/run [filter]` for one spec.
- See a model: add a scene in `tools/preview/scenes/`, then `lune run tools/preview/export .out/x.json <scene>` and `node tools/preview/render.mjs .out/x.json .out/x.png`, and look at the PNG.
- Changed a text, a name or a screen? `lune run tools/readable [name patterns] [667x375t]` lists what a player could not read; `tests/integration/reading.spec` fails on it.
- The type checker uses Luau's old solver. Cast `FindFirstChild...` results; `Instance.new("X")` and typed services are already inferred.
- In the harness, anything not in `tests/harness/init.luau` returns nil and is listed in `h.unimplemented`. Add behaviour there rather than guarding game code.
- Changed prices, rates or research? Run `lune run tools/pacing` (24 h of simulated play). Changed server state handling? Run the chaos test longer: `CHAOS_MINUTES=120 CHAOS_SEED=3 lune run tests/run chaos`.
- New request or event: declare it in `src/shared/Net/Remotes.luau` first. New saved field: add it to `Types.Profile` and `Data/Template.luau`.
- Changed the yard (`Models/World`)? Raise its `VERSION` and update `tests/unit/map.spec.luau` with the values it prints.
- Never copy Mini War names, text, art or assets.
