# PILGRIM (placeholder name)

A souls-like you watch. The hero goes from one bonfire to the next by themselves. No dodge button.
Your choices: which way at a fork, which weapon when one turns up, and what they leave the fire with.

## v0.1, first pass
- One level: bonfire, first room, a spear, the fork (Kennels / Barracks, each with its own weapon), the Gate Warden, bonfire.
- 4 weapons, and each changes HOW the hero fights: sword & shield blocks, spear backs off, greatsword trades, daggers roll behind.
- Top-down, on a grid, portrait and landscape.

## Assumptions to check
- No luck: the same choices always go the same way, so a death teaches something.
- Any weapon passed on a walk can be left with from then on, even after dying.
- A death goes all the way back to the first fire.
- The walk stops and waits at every choice.
- The hero drinks their 2 flasks when they think best.
- x1/x2 speed button.
- A mark stays where each of the last 5 walks ended.

## Later, if it's fun to watch
Armour and rings, more fires, more forks, the story, sound.

## Code
scripts/level.gd the map and words; sim.gd the walk (no drawing, 20 ticks a second); view.gd the picture;
art.gd the sprites; main.gd pages and buttons. tests/walk.gd; tools/look.gd takes pictures.
