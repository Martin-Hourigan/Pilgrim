# PILGRIM (placeholder name)

A souls-like you watch, and help with cards. The hero walks from one bonfire to the next and fights by themselves.
You never control them: you play cards onto them while they go, and pick the way at forks.

## Cards (agreed)
- Draw a card every few seconds, up to 5 in hand; a full hand stops the draw. The fight never slows, even with a card held.
- Two sorts of card. MATERIALS: wood, steel. ELEMENTS: fire, ice, lightning.
- Four places to put them: WEAPON, SHIELD, DODGE, SPELL.
- Weapons are made IN THE HAND: wood + steel = sword, 2 wood + steel = spear, wood + 2 steel = greatsword, 2 wood = bow,
  2 steel = twin daggers. Put on by itself, a wood is a wooden club and a steel is a dagger.
- A weapon put on the hero REPLACES the one there; nothing adds to or mends the one they're holding.
- A made weapon lasts so many hits. The element stays on when the weapon changes, and doesn't make it last longer.
  When it breaks, the element goes too and they're back to the old sword, which never breaks.
- An element put on something REPLACES the one there. Combining happens IN THE HAND:
  fire + ice = water, fire + lightning = explosion, ice + lightning = storm, two the same = a bigger one.
- One combination deep for now. (Later: water + fire = steam, and so on.)
- Wet things: lightning spreads between them, ice freezes them solid.
- Spell casts the moment it's dropped.
- Random path each walk, two forks, a new card from 3 at each, then the Gate Warden.

## RUN mode (second mode, chosen at the fire; CARDS kept as it was)
- Like Hades: the weapon is picked at the fire and kept for the walk; enchantments are kept for the whole walk.
- Enchantments go on the ATTACK (weapon), the DODGE or the SPELL. On the weapon they only change what happens to
  whoever is hit; the big effects are the spells' (storm arrows don't call a cloud).
- Steel's spell is a fan of knives. You cast the spell yourself, with a limited number of charges.

| | Weapon | Spell |
|---|---|---|
| Fire | sets them alight | fireball on a group |
| Ice | slows; third hit freezes | freezes a group |
| Lightning | stops the blow they're winding up | bolt that jumps |
| Water | soaks them | wave that pushes back |
| Explosion | plants; third hit sets it off | big blast |
| Storm | sparks on to one other | storm cloud |
| Wood | (none) | roots hold a group; fire burns roots for more |
| Steel | (none) | fan of knives |

### RUN: my calls, to check
- A pick of 3 at the start, after each room and at each fork (8 a walk): one for the weapon, one for the dodge, one for the spell.
- A new one replaces what's on that place; the same one again makes it bigger.
- Spell: 3 charges, tap to cast; one comes back with each pick.
- Shield gone in RUN; weapons that block still block.
- Dodge with wood leaves brambles that hold whoever steps in; with steel, spikes that hurt them. Storm dodge shocks everyone near.
- Weapons to pick: sword, spear, bow, greatsword, twin daggers, wooden club, dagger.
- The new weapon effects (and storm shield/dodge) apply in CARDS too.

## Assumptions to check
- The replaced weapon is simply gone (its cards went round when it was played).
- Three materials at most in a weapon, joined in any order (a bow card + a steel = a spear card).
- A single wood or steel can still go on the shield (it blocks better); a made weapon can't.
- Materials can't go on the dodge or the spell.
- An element on the old sword lasts 10 hits. Shield: 6 blocks (8 with a material). Dodge: 4 rolls.
- What's loaded changes how they fight: a loaded shield makes them block more, a loaded dodge makes them roll more.
- One way at a fork is harder and has a flask lying in it.
- Starting deck: 3 wood, 3 steel, 2 fire, 2 ice, 2 lightning. Played cards go back round.
- The weapon pick at the fire (v0.1) is gone; everyone starts with the old sword.

## Code
scripts/level.gd builds the path; sim.gd the walk and the cards (no drawing, 20 ticks a second); view.gd the picture;
art.gd the sprites and icons; main.gd pages, hand and dragging. tests/walk.gd; tools/look.gd takes pictures.
