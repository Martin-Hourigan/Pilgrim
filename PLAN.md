# PILGRIM (placeholder name)

A souls-like you watch, and help with cards. The hero walks from one bonfire to the next and fights by themselves.
You never control them: you play cards onto them while they go, and pick the way at forks.

## v0.2: cards (agreed)
- Draw a card every few seconds, up to 5 in hand; a full hand stops the draw. The fight never slows, even with a card held.
- Two sorts of card. MATERIALS: wood, steel. ELEMENTS: fire, ice, lightning.
- Four places to put them: WEAPON, SHIELD, DODGE, SPELL.
- Materials ADD to the weapon: wood + steel = sword, 2 wood + steel = spear, wood + 2 steel = greatsword, 2 wood = bow.
- A made weapon lasts so many hits; any material resets that. Elements stay on when it changes, and don't reset it.
  When it breaks, the element goes too and they're back to the old sword, which never breaks.
- An element put on something REPLACES the one there. Combining happens IN THE HAND:
  fire + ice = water, fire + lightning = explosion, ice + lightning = storm, two the same = a bigger one.
- One combination deep for now. (Later: water + fire = steam, and so on.)
- Wet things: lightning spreads between them, ice freezes them solid.
- Spell casts the moment it's dropped.
- Random path each walk, two forks, a new card from 3 at each, then the Gate Warden.

## Assumptions to check
- One wood alone is a club, one steel alone a knife, two steel are twin daggers.
- Materials don't combine in the hand; they go straight on the weapon or the shield (a wood or steel shield blocks better).
- Materials can't go on the dodge or the spell.
- An element on the old sword lasts 10 hits. Shield: 6 blocks (8 with a material). Dodge: 4 rolls.
- What's loaded changes how they fight: a loaded shield makes them block more, a loaded dodge makes them roll more.
- One way at a fork is harder and has a flask lying in it.
- Starting deck: 3 wood, 3 steel, 2 fire, 2 ice, 2 lightning. Played cards go back round.
- The weapon pick at the fire (v0.1) is gone; everyone starts with the old sword.

## Code
scripts/level.gd builds the path; sim.gd the walk and the cards (no drawing, 20 ticks a second); view.gd the picture;
art.gd the sprites and icons; main.gd pages, hand and dragging. tests/walk.gd; tools/look.gd takes pictures.
