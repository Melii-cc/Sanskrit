# Texts, people and pickups

Drag any of these scenes into a level. Click the node to change its settings in the inspector.

## Yellow text: `scenes/story/text_trigger.tscn`

An invisible box. When the player walks in, its text shows up in yellow at the bottom.

| Setting | Meaning |
| --- | --- |
| `pages` | The texts, shown one after the other |
| `size` | Size of the box in metres. Its origin is on the floor |
| `only_once` | Off: the text comes back every time the player walks in |

It doesn't stop the player and moves on by itself. A click (without the pistol) or E speeds it up.

## Somebody to talk to: `scenes/story/talker.tscn`

Has a `dialog`, which is a new **Dialog** resource with:

| Setting | Meaning |
| --- | --- |
| `speaker` | The name on the box |
| `pages` | What he says. Long texts are split up by themselves |
| `answers` | Optional. Makes the last page a question with a menu |
| `again` | Said instead of all the pages when the talk comes back to this question |
| `asks_again` | Without answers: goes back to the last question instead of ending the talk |
| `voice` | Pitch of the letter sound |

Each answer is a **DialogAnswer** with its `text` and `then`, another Dialog that comes next.
That one can ask a question again. If `then` is empty, the talk ends, or goes back one question
if `goes_back` is on. Answers that were chosen before are darker.
The stranger's whole talk is in `dialogs/stranger.tres`.

E, click or Space: show the whole text, then go on. W, S or the mouse wheel: choose an answer.
Esc leaves. The enemy doesn't wait during a talk, and a hit ends it.

With `can_be_eaten` on, the enemy comes for him some seconds after the first talk and eats him.
Before that he leaves him alone, unless he is hunting the player: then he takes whoever is easier to get,
even in the middle of a talk. While he eats, he ignores the player, except for shots or touching him.
The hat falls off and can be worn.

## Pickups

| Scene | Settings |
| --- | --- |
| `scenes/items/coins.tscn` | `amount` |
| `scenes/items/book.tscn` | `title`, `description` and `pages`. Long pages are split up by themselves |
| `scenes/items/bandage.tscn` | None. Heals one level |
| `scenes/items/syringe.tscn` | None. Heals everything |
| `scenes/items/wrench.tscn` | None. Holding E at boards takes out their screws |
| `scenes/items/knife.tscn` | None. Stabs the enemy by itself when he would hit. Works once |
| `scenes/items/mask.tscn` | A hockey mask lying around. Mannequins wear them too, see below |
| `scenes/items/map.tscn` | None. The floor plan, also on the key M. Its picture is `assets/ui/map_house.png` |

The texts of bandages, syringes, wrench and knife are in the folder `items`.

## The house

| Part | How |
| --- | --- |
| Lamps | `scripts/world/ceiling_lamp.gd` on a Node3D at the ceiling. `kind`: fluorescent or hanging. `trouble`: how often it flickers |
| Light without lamps | The `Shade...` probes in the level keep the inside of buildings dark. Nothing depends on where the player is |
| Mannequins | `scenes/world/mannequin_1.tscn` to `mannequin_3.tscn`. `design` 1 to 4 is the mask, each with signs in its own colour |
| Furniture | `scenes/world/furniture` |
| Wall colours and wallpapers | `shaders/rooms.gdshader`, by the position of each room |
| Closets | `scenes/world/furniture/wardrobe.tscn`. Items go on its shelf, 0.94 m above its base. They can only be taken while it is open |
| Letters | `scripts/ui/pixel_text.gd` writes everything in the game, pixelated or as plain sans-serif (setting `plain_font`). A picture with letters can have a second version whose name ends in `_plain`, such as `map_house_plain.png` |
| Fog | The Environment node, for outside. `CLEARER` and `DARKER` in `scripts/player/surroundings.gd` change it inside |
| Grass, bushes, small trees | The Undergrowth node. `keep_free` lists the places where nothing grows |
| Wood around the map | The Forest node. The invisible wall is the node Edge, on layer 7, which only stops the player |

## The way through the demo

Wrench (table in the right room of the house, next to the eye key), boards of the shed, hand key, hand door on the first floor, star key, star doors to the side
building, boards of its storeroom, heart key, heart door on the second floor, ladder to the roof.
There `scenes/story/ending.tscn` lies in the opening of the edge: +Z leads out, `drop` is the height. It erases
the run, and the credits lead back to the main menu.

## Menu

| Key | What it does |
| --- | --- |
| Tab | Opens and closes the menu. The game is paused behind every menu |
| Mouse, wheel, W, S | Choose |
| E or click | Use, read or open. F looks at the 3D model |
| Drag, wheel | Turn the model and zoom |
| A, D or click | Turn the pages of a book |
| Esc | Leaves a talk or a menu. Anywhere else it opens Resume, Settings and Main menu, which saves first |

## Main menu

`scenes/ui/main_menu.tscn` is what the game starts with.

| What | Where |
| --- | --- |
| Picture behind it | `assets/ui/menu_background.png`. Any other PNG with that name fits itself to the screen |
| Version | Project settings, `application/config/version` |
| Level of a new game | `first_level` on the MainMenu node |
| Names in the credits | `ROLES` in `scripts/ui/credits.gd` |
| Logos | `icon.svg`, `assets/ui/logo_2.png` and `logo_3.png` |
| Loading screen | `scenes/ui/stage.tscn`. `Stage.go_to("res://...")` changes to any scene |
| "What is wrong with me?" | The text in `scripts/ui/main_menu.gd`. Only for new games |

## Sounds

Several files of the same sound are called `name_01.wav`, `name_02.wav` and so on, in `assets/sounds`. A
different one plays each time. New recordings are cut with `tools/slice_sounds.py`:
`python tools/slice_sounds.py --recipes tools/sound_recipes.json <folder with the recordings>`.
What the house does by itself inside is in `NOISES` in `scripts/player/surroundings.gd`.

## Saved run

`scripts/run_save.gd` in the player's scene saves every 5 seconds, when Esc is pressed and when the game is
closed: position, health, everything carried, doors, and what was taken or eaten. The game goes on from there.
After dying the player starts at the beginning, but keeps what they have. Settings > Advanced > Reset run
starts all over. Things in a level are recognised by their node names, so renamed ones come back.

Settings are in `scripts/settings.gd`, and the colours for colour blindness in `scripts/ui/palette.gd`.
There is no music yet. Its volume in the settings is ready for it.

Using a bandage or syringe takes a few seconds without moving. A hit stops it and nothing is used up.

The font knows A to Z, Ä, Ö, Ü, digits and `. , ! ? ' " : + - / ( ) [ ] < > % _ \`.
