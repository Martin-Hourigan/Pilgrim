# COHORT (placeholder name)

A rogue-style dungeon crawl on a grid, with the turning and stepping of a first-person crawler, but you lead an army
(Patapon-sized, not 1 or 4) and see it from above and behind.

## First pass (built)
- Grid dungeon of rooms and one-cell corridors, a new one each floor; stairs down in the room furthest away.
- Six moves as in a grid crawler: turn left/right, forward, back, step left/right, plus WAIT. Keys Q E W S A D, Space.
- The army is a column: the front rank leads, the others follow in its footsteps, one rank to a cell.
- Turn-based: each step, strafe, back-up or wait is a turn. After it, everyone who can reach a foe hits it, then foes act.
- Camera above and behind the front rank, turning with it. Map of what's been seen, turned so ahead is up.
- No progression beyond going deeper; the run ends when the whole army has fallen.

## My calls, to check
- Name COHORT is a placeholder. (The repo, APK and app ID are still Pilgrim's so phones keep updating.)
- Three soldiers to a rank. Start: 4 swords, 3 spears, 2 bows (3 ranks). At most 30.
- Ranks sort themselves: swords in front, spears next, bows at the back.
- Swords hit next to them; spears also hit two cells off in a straight line (over the rank in front); bows shoot the
  nearest foe in sight up to 5 cells. Swords take half damage (shields).
- Turning costs no turn.
- Walking forward into your own column turns the whole army round, with the swords going to the new front.
- Backing up retraces the way you came, still facing on.
- Foes: rat, skeleton, goblin archer (shoots 4 cells), brute (every other turn, hits two). Tougher each floor.
- Cages in some rooms: walk the front rank in and 1-3 soldiers of one kind join.
- Taking the stairs heals everyone a quarter.
- Foes attack whichever rank is next to them, so a column strung out through a room can be hit from the side.

## Code
scripts/dungeon.gd makes a floor; sim.gd the turns (no drawing); view.gd the 3D picture; main.gd menu, buttons, HUD.
tests/crawl.gd; tools/look.gd takes pictures. update.gd / updater.gd: phone updates.
