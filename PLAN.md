# SHADOW: the plan

COHORT was scrapped 2026-12-31; this project (folder, phone updates, menu, settings) is kept for SHADOW.

## DECIDED (Martin)
- A Salt and Sanctuary-style side-scrolling Dark Souls-like, turn based: basically a 2D side-scroller version of
  Pack-hero. Time in steps like Pack-hero so it plays close to real time; free movement, not tiles.
- Weapons and swinging; cards give you weapons and cast spells. Not the druid stuff.
- A grungy pixel art style like Pack-hero's.
- Jumping, in some form: a lot of cards will play with verticality.
- You're a suit of armour, with a sallet for a helmet.
- Most attacks can be aimed somewhat: a light attack has an arc you aim it in, and then its swing arc.
- You only face one way (left or right).
- You can dodge (roll) through most enemies, but some block you.
- The name is SHADOW.
- Cards, and everything else below: my assumptions, accepted.

## BUILT (first pass, 2026-12-31)
- Steps of 0.07 s, everyone together; the world waits when you stop. Holding walk keeps it going.
- Walk, jump (an arc of steps), drop through ledges, roll (safe for its first 4 steps), GUARD, FLASK, WAIT.
- ATTACK: tap or click the picture and he swings toward that point: aimed up to 75 degrees up or down, the swing's
  arc laid round the aim. A point behind him turns him first (a step). The blade is the puppet's real blade, swept
  between steps. The ATTACK button swings straight ahead.
- Enemies: soldier (walks up, cuts aimed at you), archer (draws, then shoots where you were when it started), the
  knight (boss, big, can't be rolled through: sweep, overhead, and a low sweep you can jump). A red arc shows where
  an enemy's blade will sweep while it winds up; a red dotted line shows where the archer's aiming.
- Cards: hold 5, dealt 3, an ATTACK that hits draws one, the deck reshuffles from used cards when it runs out.
  HEAVY x3 (aimed: harder, wider, slower swing stepping in), GREATSWORD and SPEAR (yours for 5 swings, then the sword
  is back; the spear stabs along the aim), SHIELD (in the off hand, stops 5 blows from the front while GUARD's up),
  FIRE and POISON (held in the off hand: tap the picture to throw it in an arc, or BLADE to put it on the sword for 3
  hits; burning / poison hurt over time), BOW (one arrow, aimed, drops a little), BOLT (aimed, flies straight).
- The level: a rest spot (fire with a sword stuck by it), a step up, a pit, the archer on a high ledge, ledges up to a
  raised floor, a drop into the knight's arena; the door shuts behind you until he's dead.
- Dying: YOU DIED, tap to rise at the fire. Resting at the fire (REST when next to it, no enemy after you): healed,
  flasks back, the deck shuffled and dealt, every enemy back (the knight stays dead once slain).
- Looks: 384x216 pixels scaled up; dark, lit by the fire, torches, you (a little) and fire/bolts, in dithered steps
  with grain (shaders/light.gdshader). Puppets are rig files (art/*.rig.json) drawn like Pack-hero's.
- Controls (landscape): walk/jump/drop bottom left, actions bottom right, cards top right, bars top left.
  Keys: A/D walk, W/Space jump, S drop, Shift roll, F guard, R flask, Q wait, B blade, E rest, 1-5 cards, Esc.

## My calls, to check (all numbers placeholder)
- Sizes: he's about 20 px tall on the 384x216 screen; the knight 1.7x.
- He walks 3 px a step; jumps about 43 px high; rolls 7 steps x 5 px; stamina 100, back 4 a step (2 with GUARD).
- Sword: 20 damage, wind-up 3 steps, swing 3, back 4, arc from 60 above the aim to 50 below.
- GUARD with the sword: half a blow gets through, 15 stamina. Attacking, rolling, drinking or casting drops GUARD.
- No running yet. No fall damage. No ladders. The pit isn't deadly.
- Soldier 60 hp, archer 40, knight 520. Being hit stops you 3 steps and pushes you back 5 px.
- Enemies wake when they see you (150 px soldier, 220 archer), won't walk off edges, and the knight wakes when
  the door shuts.
- 3 flasks, each gives back 60% over 4 steps.
- The rest spot's REST button only shows with no enemy after you.
- No levelling up, no souls/salt to drop yet.

## Code
scripts/shadow.gd the rules (no drawing); shadow_view.gd the picture; main.gd menu, buttons, HUD, input;
level_map.gd the map (tools/make_level.py writes it); rig_art.gd draws rigs (copied from Pack-hero).
art/*.rig.json from tools/make_rigs.py (one-off: don't run it again once a rig's been edited in the puppet editor).
tests/shadow.gd (python tools/test.py shadow); tools/look.gd takes pictures; tools/previews/gif.gd + gif.py make GIFs of the game as it plays (shown before a release); anims.bat / tools/anims.gd loops every attack side by side on a plain floor.

ATTACKS AS MOVES (2026-12-31)
DECIDED (Martin): a slower wind-up then a fast swing of a few steps (as
Pack-hero); not every attack a swipe: stabs and horizontal swipes too. The
greatsword rests on the shoulder, diagonal back; from there a swing down, a
charged swing down, and a stab: a couple of steps forward, from lower down.
The longsword's held more to the side, angled diagonally up.
BUILT: shadow.gd MOVES / HOLDS: each attack is key poses (the hand, the
blade's angle, how far it's turned round him, the body's lean), w / s / r
parts; the arm bends itself to reach the hand; a blade turned toward or away
from us is drawn shorter (away: behind him). anims.bat shows them all.
MY CALLS (all numbers placeholder)
- SWORD: ATTACK = horizontal swipe (4 wind, 2 strike, 4 back); ATTACK
  straight after = a stab (3, 2, 3, steps in 6 px); HEAVY = an overhead chop
  (6, 2, 4).
- GREATSWORD card: ATTACK = chop down (4, 2, 5); straight after = the stab
  (4, 3, 5, 12 px forward); HEAVY = the charged chop (9 with 2 held at the
  top, 2, 6).
- SPEAR: ATTACK a stab, HEAVY a lunging stab (15 px).
- "Straight after" = pressed during the move, or the step it ends.
- Soldier: swipe or stab at random, 2 steps more wind-up than yours.
- Knight: chop, charged, stab, and a low horizontal sweep (jump it); more
  wind-up than yours (4 / 1 / 3 / 2 steps); chop or charged when you're up.
- The archer's other hand draws the string back to its chin.

## JUMP (2026-12-31)
DECIDED (Martin): 60% of the old height, and faster.
MY CALLS: twice the pull down (0.6 -> 1.2 px a step), so ~25 px up (3 squares) and
~13 steps in the air instead of ~24. The ledge before the raised ground moved down to
one jump high so the level's still passable; the archer's ledge and the arena ledges
are now out of reach until there are staircases.

## STRIDE AND JUMP LEGS (2026-12-31)
DECIDED (Martin): up and down in the step, walking vs running feel; more leg frames in the jump.
MY CALLS: the hip drops until the lower foot touches the ground, so the bob comes from
the legs themselves (whole pixels). Anything moving 2.5 px a step or more (for its size)
gets the quicker stride (wider legs, knees up, a slight lean), twice as slow as first built: 6 steps a leg (12 a full stride), smooth between steps: that's the hero; soldiers
and the knight get the slow walk. Jump legs blend by rising/falling speed: push off
(back leg trailing), tucked over the top, reaching down; 2 steps of crouch on landing.

## SHIELD HELD UP (2026-12-31)
DECIDED (Martin): a shield-held-up animation for blocking.
MY CALLS: GUARD with a SHIELD raises it in front of his face and chest (0.15 s, in real
time, since GUARD costs no steps), turned toward the blow (drawn wider), the sword drawn
back behind it, legs braced, a slight lean in. A blocked blow knocks the shield back for
2 steps. Lowering is the same in reverse. GUARD without a shield (sword upright) now also
moves in real time instead of waiting for the next step.

## PACK-HERO CONTROLS AND SCREEN (2027-01-01)
DECIDED (Martin): feel like turn-based tactics, not an action platformer; copy Pack-hero's
controls/UI; left and right columns; JUMP is a command aimed at a direction, the angle
set at the start, no steering in the air.
BUILT: left column = health/stamina bars, commands with key letters (W Move, J Jump,
R Roll, E Attack, F Guard, T Flask, Spc Wait; V Throw / B Blade with a flame, Z Rest by
the fire), settings cog. Right column = the hand, a strip a card, the picked (else last)
one opened with its picture and steps; deck count. Picture in the middle, 216 px tall at
a whole-pixel scale, as wide as the room between the columns. Pick a command, the
picture previews it where you point (green; grey if it can't be done now), phone: tap
to aim, tap the same spot to do it; mouse: click. The tool stays picked.
MY CALLS: MOVE = walk to the tapped x (stops if blocked or an enemy that's seen him
starts an attack). JUMP always the same height; the aim sets how far sideways (up to
4 px a step, about 7 squares); aimed below him on a ledge = drop through. Jump key J.
A/D still step. Eagle Lake font and Pack-hero's greens. Card pictures are placeholder
blocks. Portrait: picture on top, the two columns under it.

## DASH (replaces the roll)
The roll looked bad side-on, so it's a low slide along the ground with afterimages, like a backdash.
MY CALLS:
- He keeps facing the way he faced; aiming behind him is the backdash, aiming ahead slides forward.
- Same steps, stamina, safe steps and distance as the roll (35 px over 7 steps), but fast at the start and easing out (9,8,7,5,3,2,1 px a step).
- Passes through soldiers and the knight (the knight blocked it until asked otherwise; nothing blocks the dash now).
- Three afterimages in dark reds (was greens; red for now, may change) where he really was on the last steps.
- Key stays R.

## HERO IS A SKELETON
The hero is drawn as a skeleton (art/skeleton.rig.json) in place of the knight in the sallet. Same joints, so all moves and weapons carry over. knight.rig.json kept.

## SUMMONING, BURNING AND POISON LOOKS
MY CALLS:
- Summoning plays in real time (0.45 s), like the shield going up, so it shows even though the card costs only 2-3 steps.
- Summoning sparks: weapons and shield deep primary reds (a80c0c, 6a0606, flare c81414); FIRE orange, POISON green. FIRE / POISON: the off hand comes up; motes spiral in to it, the flame forms and flares. Fire held licks with embers; poison held is a bubbling, dripping ball.
- Weapons (greatsword, spear): motes gather along the blade, which is lit white from hilt to tip and fades. Shield: motes gather to the off hand and flare.
- Putting the flame on the blade: it runs from the off hand to the hilt and up to the tip. Fire on the blade burns with embers; poison lines the edge and drips.
- Burning: flames flicker over the body, embers rise, it gives off light. Poisoned: bubbles rise and pop, drops fall.
- Over the head of anyone burning or poisoned: a small flame or drop, with a line under it for the time left. Each tick shows its damage in the status colour.
- Thrown fire leaves an ember trail; thrown poison a drip trail.

## MORE PACK-HERO: SYMBOL GRID, CARD TEXT, BARS ON TOP
- SETTINGS BUTTONS: Symbols (default) or Words (the old list). Symbols: commands are square buttons in a grid, 3 across, a pixel symbol each (boot MOVE, arrow JUMP, chevrons DASH, your weapon ATTACK, shield GUARD, flask FLASK, hourglass WAIT, flame THROW, flamed sword BLADE, fire REST). Pips along the bottom (swings, flasks, blocks). Key letter in the corner, not on a phone.
- Portrait: health and stamina over the picture, full width.
- Card number keys hidden on a phone too.
- The picked card opens out with what it does written under it, as Pack-hero's does.
MY CALLS:
- A card that needs no aim (weapon, shield, fire, poison) is picked on the first tap (to read it) and played on a second tap on it, or a tap on the picture. Was: played at once.
- The card words (edit freely): HEAVY "Your weapon's heavy attack, aimed where you tap." GREATSWORD / SPEAR "A <weapon> in your hand for 5 swings, then back to your sword." SHIELD "A shield on your arm. Guard to block 5 blows." FIRE / POISON "<Fire/Poison> in your off hand. Throw it, or put it on your blade for 3 hits. Burns/Poisons." BOW "Shoot an arrow where you tap." BOLT "Loose a bolt where you tap."
- Symbols are placeholders drawn by me.
- Landscape keeps health and stamina atop the left column (the picture runs the full height there).

## BOW CARD SUMMONS A BOW
BOW is no longer an aimed one-shot: it puts a bow in his hand with 3 arrows. While he holds it, ATTACK draws and shoots where you tap (the arrow as before), the pips count the arrows, and after the 3rd the sword's back.
MY CALLS:
- The draw is held: press (tap) where to shoot and keep the finger / button down; steps go by while it's drawn; let go to loose. Fully drawn takes 14 steps (BOW_DRAW); held past that it stays drawn. Costs 10 stamina.
- Damage by how far drawn: let go at once 25% (BOW_LEAST) up to all of it fully drawn (the arrow's 40).
- He braces while drawing: feet apart, front knee a little bent (archers too).
- The aim is where you pressed; it doesn't follow the finger while held.
- Drawn: the string runs from both ends of the bow to the drawing hand, the arrow lies on it, the limbs bend further. The archer draws the same way.
- HEAVY does nothing while the bow's in hand (the card stays).
- BOLT is unchanged (an aimed card).

## ARROW SPEED BY DRAW; DUCK
- The hero's arrows fly faster the further drawn: let go at once half speed (BOW_SLOWEST), fully drawn full speed (18 px a step, doubled).
- DUCK (C, a button by GUARD): ducks down or stands up, costs no steps (like GUARD). Ducked he's 14 px high (standing 20), his hip 6 px down, bent right over; his swings and shots come from lower. Walking, jumping or dashing stands him up.
MY CALLS:
- Archers now aim at his chest (0.8 of his height) instead of his middle, so an arrow loosed at him standing goes over him if he ducks in time. Loosed at him ducked, it hits.
- DECIDED: DUCK only lowers his hitbox; it isn't a dodge (the dash is). Whatever reaches the lower box still hits.
- The ducked pose is a first pass.
- A fully drawn arrow leaves a red line from the bow to where it lands, like a railgun shot: it lingers 0.35 s after it lands (RAIL_T), thick at first, then fades (only fully drawn ones; MY CALL).

## MAP TIDY, STAIRS
- Flatter: the 3-high step near the start is now a 2-high rise with stairs up and down; the pit is 2 deep (was 3); the ledges up to the raised ground are gone (stairs instead); the drop into the arena is stairs down.
- The archer's ledge is a square lower (4 above the floor) with a new ledge beside it, 2 above the floor, to jump up by.
- The boss door is 5 squares further in (past the foot of the arena stairs).
MY CALLS:
- Stairs are 45 degrees, / and \ in the map (: is rock behind them, not solid). You just walk up and down them (no up press), soldiers too; you can jump onto them and land on them, and jump off them.
- Drawn as two 4 px steps a square.
- MOVE's preview follows the way he'd walk: along the ground, up or down stairs, off an edge, to the point you pick.

## PIXEL FONT (as Pack-hero)
- The text's font (Eagle Lake) is drawn unsmoothed at half a game pixel and scaled up whole, so it's chunky like the game.
- SETTINGS' FONT, as Pack-hero: Pixel (its 3x5 blocky letters), Eagle Lake, Grenze, Metamorphous (default). Each button named in its own font, a sample line under them. Saved.
MY CALLS: the fonts sized so their capitals come out the same height; text keeps its small letters in the fonts (Pack-hero starts every word with a capital); a few letters added to the pixel font (, ' ! ( )).
