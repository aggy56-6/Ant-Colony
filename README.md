# Ant Colony

A six-player Roblox colony game: dig a mound, forage, trade, hatch an army and fight for the yard.

**Play it in Studio:** install [Rojo](https://rojo.space) 7, then

```bash
rojo build -o AntColony.rbxl
```

and open the file, or run `rojo serve` and connect with the Studio plugin. Turn on *Game Settings > Security > Enable Studio Access to API Services* to test saving.

While playtesting in Studio, chat commands speed things up: `/sugar 5m`, `/amber 500`, `/item mantis_shrine 2`, `/land`, `/learn`, `/rush`, `/event mantis`, and `/dev` for the list. They do nothing in the published game, and Studio saves are kept separate from live ones.

**The permanent Studio place** (Windows, Rojo, map saved into the place): `docs/STUDIO_SETUP.md`.

First time in Studio? Follow `docs/STUDIO_CHECKLIST.md`. Game passes and products show "Coming soon" until their ids are filled in in `src/shared/Config/Shop.luau`.

Developers: `docs/ARCHITECTURE.md`, then `tools/setup.sh` and `tools/check.sh`.
