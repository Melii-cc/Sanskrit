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
| `voice` | Pitch of the letter sound |

Each answer is a **DialogAnswer** with its `text` and `then`, another Dialog that comes next.
That one can ask a question again. If `then` is empty, the talk ends.

E, click or Space: show the whole text, then go on. W, S or the mouse wheel: choose an answer.
Esc leaves. The enemy doesn't wait during a talk, and a hit ends it.

With `can_be_eaten` on, the enemy comes for him some seconds after the first talk and eats him.
He doesn't eat anybody the player hasn't talked to yet.

## Pickups

| Scene | Settings |
| --- | --- |
| `scenes/items/coins.tscn` | `amount` |
| `scenes/items/book.tscn` | `title`, `description` and `pages`. Long pages are split up by themselves |
| `scenes/items/map.tscn` | `title`, `description` and `picture`, which can be any image |
| `scenes/items/bandage.tscn` | None. Heals one level |
| `scenes/items/syringe.tscn` | None. Heals everything |

The texts of bandages and syringes are in the folder `items`.

## Menu

| Key | What it does |
| --- | --- |
| Tab | Opens and closes the menu. The game goes on behind it, and a hit closes it |
| Mouse, wheel, W, S | Choose |
| E or click | Use, read or open. F looks at the 3D model |
| Drag, wheel | Turn the model and zoom |
| A, D or click | Turn the pages of a book |
| M | Opens the map once it was picked up |
| Esc | Leaves a talk. Anywhere else it quits the game for now |

Using a bandage or syringe takes a few seconds without moving. A hit stops it and nothing is used up.

The font knows A to Z, Ä, Ö, Ü, digits and `. , ! ? ' " : + - / ( ) [ ] >`.
