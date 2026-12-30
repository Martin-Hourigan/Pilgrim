# NEW GAME (no name yet): the plan

COHORT was scrapped 2026-12-31; this project (folder, phone updates, menu, settings) is kept for the new game.
Nothing gets built until this plan is agreed.

## What Martin asked for (DECIDED)
- A Salt and Sanctuary-style side-scrolling Dark Souls-like, but turn based.
- Basically a 2D side-scroller version of Pack-hero: time in steps like Pack-hero, so it plays close to real time;
  free movement, not tiles.
- Weapons and swinging; cards give you weapons and cast spells.
- Not all the druid stuff.
- A grungy pixel art style like Pack-hero's.

## How it would work (taken from Pack-hero, side-on)
- Time goes in STEPS, everyone together (0.07 s a step on screen). The world only moves while you're doing
  something; let go and it waits. Holding walk keeps it going, so it plays nearly real time.
- An attack is a clip on the puppet, one frame a step: wind-up, swing, way back. The blade hits where the puppet's
  blade actually is, swept between steps, so a dodge can be planned against the real swing.
- Movement in pixels: walk, run, roll (safe for its first steps), all at Pack-hero's numbers to start.
- Health, stamina, GUARD, FLASK, WAIT, LOCK, as in Pack-hero.
- The cards as in Pack-hero's CARDS mode: ATTACK always there; a hit with ATTACK draws a card; HEAVY is a card;
  weapon cards give you that weapon for a while; spell cards cast (thrown fire, areas on the floor, readied shots).
- The look: a 384x216 pixel screen scaled up, outlined puppets, dithered shading, dark with lit areas; Pack-hero's
  side columns for the buttons and cards (landscape), its thumbstick for walking.

## My calls, for you to check (nothing below is decided)
1. JUMPING. Salt and Sanctuary has jumps, ledges and falls. I'd add JUMP as an action of a few steps (an arc), with
   platforms you can drop through, and falls that hurt past a height. Or no jumping at first, just flat floors,
   slopes and stairs?
2. WHO YOU ARE. A plain human (hooded wanderer, like Pack-hero's hero) with a sword to start?
3. FIRST WEAPON AND CARDS. Start with a sword. A first deck taken from Pack-hero, renamed off the druid:
   HEAVY x3, GREATSWORD, SPEAR, SHIELD, FIRE (held then thrown, or put on the blade), POISON, a BOW (one shot),
   a readied BOLT. Or would you rather name the first cards yourself?
4. SIDE-ON RULES THAT DON'T EXIST IN PACK-HERO: you face left or right only (no turning to any angle); swings are
   high/middle/low arcs; an enemy behind you has to be turned to (1 step). Rolling passes through enemies.
5. FIRST SLICE. One stretch of level: a rest spot (a bonfire-like place), a few rooms joined left and right with a
   ladder or two, 2 enemies (a soldier with a sword, an archer), and the big knight from Pack-hero at the end as a
   boss. Dying sends you back to the rest spot with enemies back. No levelling up yet.
6. ART. New side-on puppets made the same way as Pack-hero's (rig files you can edit in the puppet editor);
   Pack-hero's puppets are top-down so they can't be reused as they are.
7. CODE. Written fresh in this project, copying Pack-hero's pieces that carry over (the puppet drawing, the step
   clock, the pixel screen and buttons) rather than its whole top-down fight code.
8. NAME. Still none; the menu says NEW GAME and the app keeps its current name until you pick one.

## Code now
scripts/main.gd: the menu and settings only. update.gd / updater.gd: phone updates. tests/menu.gd.
