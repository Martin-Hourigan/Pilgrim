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

## ARENA mode (built 2026-12-23, first pass)
A set battle screen in real time, like a Battle Network fight. (v0.6-0.7: the army was a sliding block puzzle; since
v0.8 it stands in lines you drag like snakes.)
- The army fills a grid near you, with a few empty cells; the foes stand on their own grid across a gap.
- The army stands in lines, joined. Drag either end of a line and the rest trail behind it like a snake, each taking
  the cell the one ahead left. The middle can't be grabbed. A soldier falling mid-line splits it into two lines.
- Ends of lines have a plate under them; the joins show as bars between soldiers.
- Soldiers strike on their own. Foes mark the cells they're about to hit (red, getting brighter and quicker), then hit
  whoever's still in them.
- Waves of foes, one after another, until the army has fallen. Best wave shows on the menu.
- Every blow shows its weapon: a sword swings, a spear thrusts, an arrow flies. A foe holds its weapon over the cells
  it has marked (a rat's open jaws, a rat's paw with claws out, a sword laid over a column, an aimed arrow, a spiked club over a row) and brings it down.
- Each blow has its own sound (made in code, no sound files).
- After a blow, a foe moves to an empty cell beside it.
- No spells or abilities yet.

### My calls, to check (arena)
- Grids: 5 columns x 4 rows each side (was 4 x 3). Army 9 (4 swords front, 3 spears, 2 bows) in 20 cells, so 11 gaps.
- One soldier to a cell. Soldiers only strike up their own column: reach counts rows across the gap, so a sword must be
  in the front row with a foe in theirs, straight ahead or diagonally (one column either side); a spear reaches 2
  (from the second row, or to the foes' second row); a bow the whole column.
  Each strikes once a second. Same damage and health numbers as the crawl.
- Foes' marks: rat - the front cell of its column (1.0 s warning), biting and scratching in turn; skeleton - its whole column (1.4 s); goblin archer -
  one soldier's cell (1.2 s); brute - the fullest row (2.0 s). Then they rest a while.
- Foes step up toward the army when a wave arrives; after each blow a foe moves to a random empty cell beside it
  (any of the four ways).
- Waves: 1 + wave number foes, tougher each wave; skeletons more from wave 3, brutes from wave 5.
  Survivors heal a quarter between waves. No new soldiers join.
- Lines at the start: 4 swords, 3 spears, 2 bows, each kind its own line.
- Moving is instant (no wait between steps); soldiers glide to their new cell on screen. An end can step into the
  cell its own other end is leaving.
- Lines never join back together.
- Camera fixed above and behind the army, looking across at the foes.

## Code
scripts/dungeon.gd makes a floor; sim.gd the turns (no drawing); view.gd the 3D picture; main.gd menu, buttons, HUD.
arena.gd the arena's rules, arena_view.gd its picture, sfx.gd the sounds.
tests/crawl.gd, tests/arena.gd; tools/look.gd and look_arena.gd take pictures. update.gd / updater.gd: phone updates.
