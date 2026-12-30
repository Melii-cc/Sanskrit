# Enemy system

The enemy, his patrol tiles and his walkable map are one scene that fits itself to any level.
Nothing in it belongs to the test room, so that map can be deleted.

## Adding it to a new map

1. Put `scenes/player/player.tscn` into the level.
2. Put `scenes/enemy/enemy_system.tscn` into the level, standing on the floor where he should start.
3. Start the game and press the key left of 1 (`^` or `` ` ``) to see the tiles.

4. Add an empty node with `scripts/world/thrift.gd` to the level. Rooms behind walls are then no longer drawn, and
   furniture is joined into fewer pieces. It only affects the picture. Things made of small parts which should be
   joined as well can be added to `JOINED` at the top of that file. Nothing in there may move by itself.

The tiles are laid over every floor he can walk on. If there is a mistake, such as no floor under
him, a warning shows up in Godot's debugger.

## What the map has to provide

| Part | How |
| --- | --- |
| Floors and walls | Anything solid with collision on **layer 1**: CSG shapes with "Use Collision", StaticBody3D, GridMap |
| Doors | `scenes/world/door.tscn` in a hole 1.1 m wide and 2.1 m high. The door's origin is the hinge, 5 cm inside of the hole |
| Boards in front of a door | `scenes/world/planks.tscn`, with its origin in the middle of the door on the floor and +Z towards the player. It finds the door by itself. A wrench takes them off |
| Ground outside | Put it in the group `dirt`. That changes the sound of footsteps, and what is below it counts as underground |
| Lockers | `scenes/world/locker.tscn`, with 1.5 m of free floor in front |
| Stairs | `scenes/world/stairs.tscn`. The origin is the bottom edge and they climb towards -Z. Set `length`, `width` and `height` in the inspector |
| Ladders | `scenes/world/ladder.tscn`. The origin is the bottom, climbers are on the +Z side and get off at -Z. Set `height`. Leave a hole of 1.3 x 1.3 m in a ceiling above, from 0.1 m behind the ladder forwards. Turn `for_enemy` off for ladders he must not use |
| Windows | `scenes/world/window.tscn`, or any body in the group `see_through`. He sees through these |
| Things to walk around | Put anything without collision, such as a campfire, in the group `walk_around` |

- He needs 0.75 m of width and 1.9 m of height to get through. Anything lower is a safe place for the player.
- An open door that leaves no way around it is no obstacle: he steps back and shoves it shut.
- Surfaces smaller than 8 square metres count as furniture and get no tiles.
- Stairs that take up part of a tile split it: the stairs get one part, the floor the other.
- A ceiling above stairs needs its hole to start where the stairs are 0.4 m high, so that heads fit.
- He always starts by going to a random tile inside of a building, and patrols from there.
- He climbs ladders very slowly, so he only takes them if the way around is much longer. He hits whoever is on the
  same ladder.
- The longer he stays on one floor, the more he wants to look at the others.
- Rooms behind locked doors are grey until the door is unlocked. The same goes for doors with boards in front.
- If he sees the player but no way leads there, he goes at least 10 tiles away and comes back once. If there is still
  no way, he leaves for good, all tiles within 5 of the player get 90% more, and he doesn't care for 45 seconds.
- Somebody in a mask who stands still passes for a mannequin, once he has been patrolling for 10 seconds. Looking
  around is fine. Walking, using anything or taking the mask off is not.
- Whoever sits in a locker hears their heart when he is within 5 tiles, and faster within 2 (`scripts/player/heartbeat.gd`).
- When he loses the player, he looks into the lockers right around the last place he saw them, whatever the percentages say.
- If somebody in a locker breathes wrongly or is too loud while he is on the same tile, he goes to look into that locker.
  From further away he only comes to search.
- After a door is unlocked he looks at the tiles again, a little in each frame, which takes up to a second or so.
- Nothing beyond the end of the fog is drawn. The distance is taken from the level's fog by itself.

## Settings

On the EnemySystem node:

| Setting | Meaning |
| --- | --- |
| `tile_size` | Size of a tile in metres. Works best if walls lie on the edges of tiles |
| `patrol_area` | Limits the tiles to a rectangle (X and Z). Empty means everywhere |
| `walk_area` | Limits where he can go at all. Empty means everywhere |

His speeds and eyesight are on the Stalker node. The rest are constants at the top of these files:

| What | Where |
| --- | --- |
| How loud somebody in a locker may be: `MIC_LIMIT` | `scripts/player/breathing.gd` |
| How the microphone is heard: `HEADROOM_DB`, `RANGE_DB` | `scripts/player/microphone.gd` |
| Percentages: gain, fading, noise | `scripts/enemy/patrol_grid.gd` |
| Hit: distance, `STRIKE_COOLDOWN`, `SLOW_TIME`, `SLOW_PACE` | `scripts/enemy/stalker.gd` |
| Being stabbed: `STAB_TIME` (4 s, all in all) | `scripts/enemy/stalker.gd` |
| When he shoves an open door shut instead of walking around: `DETOUR` | `scripts/world/walkable.gd` |
| No way to the player: `LEAVE_TILES`, `TRUST_TILES`, `TRUST_GAIN`, `BORED_TIME` | `scripts/enemy/stalker.gd` |
| Masks: `FOOLED_AFTER`, `STIR_RANGE`. How long to stand still: `POSE_TIME` in `scripts/player/player.gd` | `scripts/enemy/stalker.gd` |
| Being shot: `FALL_TIME`, `DOWN_TIME` (6 s on the floor), `RISE_TIME` | `scripts/enemy/stalker.gd` |
| Doors: `HEARD_FROM` (4 tiles) | `scripts/world/door.gd` |
| Hearing: `HEARING` (3 tiles), `LOCKER_HEARING` (2 tiles), `LOUD` and `EARSHOT` for loud sounds | `scripts/enemy/stalker.gd` |
| Staring through windows: `STARE_TIME`, `STARE_PAUSE` | `scripts/enemy/stalker.gd` |
| Climbing: `CLIMB_SPEED`. How far he goes to avoid ladders: `LADDER_COST` in `scripts/world/walkable.gd` | `scripts/enemy/stalker.gd` |
| Changing floors: `FLOOR_TIME` | `scripts/enemy/patrol_grid.gd` |
| Eating people: `PREY_SIGHT`, `FEED_PRIVACY` and the times below | `scripts/enemy/stalker.gd` |
| Mosaic over his face: size `CENSOR_RADIUS` in `stalker.gd`, coarseness `censor_block` | `shaders/ps2_filter.gdshader` |
| Locker and running limits (35% and 30%) | `scripts/enemy/stalker.gd` |
| Player's speed after a hit: `RUSH_PACE`, `RUSH_TIME` | `scripts/player/player.gd` |

## Files to keep

- `scenes/enemy`, `scripts/enemy`
- `scenes/player`, `scripts/player`, `scripts/ui`, `scripts/sounds.gd`, `shaders`, `assets/sounds`
- `scenes/world`, `scripts/world`: the enemy's scripts use doors, lockers, stairs and ladders,
  even if a map has none of them
- `scripts/story`: he eats people, and the dialog box is part of the player
- `items`, `scripts/items`, and from `scenes/items` the files ending in `_model.tscn`: the player's hands
  and the fires use them. Items lying in a level can be deleted freely

## Debug keys

- Key left of 1: map of the tiles, with a free mouse. Clicking a tile sets it to 0%.
- Shift and that key: he ignores the player.
