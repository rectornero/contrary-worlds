# CQ: Contrary Worlds (playable prototype)

A cozy life sim in the Contrary Quest: Starchasers universe. You play **Aria** on shore leave, settling into
**Soon Row**, a quiet lane on **Sonnet** behind the Station's Lemon Gardens (Nero, 7 Dec: Aria, Sonnet "for now").
Godot 4.5.1, GL Compatibility, same engine and art as Starchasers.

## Run it

- Open `project.godot` in Godot 4.5.1 and press Play, or `./run.sh` (fetches Godot on Linux if missing).
- `./run.sh check`: the rule checks (`tests/check.gd`, headless, about 150 checks).
- `./run.sh shots`: plays a scripted tour and saves screenshots to `shots/` (`tests/shots.gd`; pass your own plan as the
  second argument, the step list is at the top of the file).
- The save is `user://contrary_worlds.json`; delete it to start over. `CW_FRESH=1` starts a new game without loading it.

## Controls

WASD / arrows walk · **E** / Space use, talk, confirm · **B** build & decorate · **I** / Tab bag & friends · Esc back.
In build mode: click a tile (or WASD + E) to place, right-click / Esc to stop, X picks a piece back up. Gamepad: A use,
B back, Y build, X bag.

## What's in the prototype

- **Walk** around Soon Row: a cobbled square with a fountain, three neighbour houses (Chestra town houses from the Sonnet
  kit), a canal basin, lanes and your plot at the end of the south lane.
- **Gather** once a day: shake trees for Wood, chip rocks for Stone, pick Star Shards, Moonberries and Lilac. Everything
  grows back the next morning.
- **Neighbours** Nero, Charlotte and Laura walk a daily routine (out at 7:00, the square at lunch and early evening,
  home at 21:00). Talk once a day for friendship, give one gift a day (each has loves, likes and dislikes), and do their
  daily favour (bring N of something). Five hearts each, 100 points a heart; lines change as you grow closer.
- **Home**: start in a tent, build one of three Sonnet houses (12 Wood, 8 Stone, 3 Star Shards), restyle it later.
- **Decorate** your 12 x 6 plot with 19 pieces (benches, café table, street lamp, flower cart, orange tree tub, piano,
  well, fountain...). Six are unlocked by friendship (one and two hearts with each neighbour). Picking a piece up gives
  back everything it cost.
- **Day and night**: a day runs 6:00 to 2:00 in ten real minutes; the sky warms at dusk, lamps and windows light up, a
  second music layer joins at night. Bed ends the day whenever you like and saves. At 2:00 the clock simply waits.

## Where things are

- `scripts/data.gd`: the map, neighbours and their lines, items, homes and decor (all content).
- `scripts/game.gd`: autoload `Game`, every rule and the save.
- `scripts/main.gd`: the world (ground, scenery, lights, interaction, talking, build mode).
- `scripts/walker.gd`, `scripts/npc.gd`: walking characters and the neighbours' routine.
- `scripts/hud.gd`: clock, bag strip, toasts, talk box, pages, build panel.
- `scripts/sound.gd`: autoload `Sound`, effects and the two music layers.

## Reused from Starchasers

Walk sheets (Aria, Nero, Charlotte, Laura: approved v3 looks), the Sonnet Chestra kit (town houses, street props,
canal pieces, critters, ground fills), Dimwick and Weary Reach props (trees, rocks, crystals, bushes, fountain, lamps,
garden pieces), the Dimwick music stems, UI sounds and the crew's voice blips, and the Nunito, Oxanium and Caveat fonts.
See `LICENSES.md`.
