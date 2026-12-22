# Ant Colony (Roblox)

Read `docs/ARCHITECTURE.md` first; its rules apply to every change. Research on the reference game is in `docs/research/`.

- Set up tools once per machine: `tools/setup.sh`. Check everything: `tools/check.sh` (format, types, tests, build).
- Types only: `tools/check.sh` with a path filter, e.g. `tools/check.sh src/server`. Tests only: `lune run tests/run [filter]`.
- See a model: add a scene in `tools/preview/scenes/`, then `lune run tools/preview/export .out/x.json <scene>` and `node tools/preview/render.mjs .out/x.json .out/x.png`, and look at the PNG.
- The type checker uses Luau's old solver. Cast `FindFirstChild...` results; `Instance.new("X")` and typed services are already inferred.
- In the harness, anything not in `tests/harness/init.luau` returns nil and is listed in `h.unimplemented`. Add behaviour there rather than guarding game code.
- New request or event: declare it in `src/shared/Net/Remotes.luau` first. New saved field: add it to `Types.Profile` and `Data/Template.luau`.
- Never copy Mini War names, text, art or assets.
