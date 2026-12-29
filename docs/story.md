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
The enemy doesn't wait during a talk, and a hit ends it.

## Pickups

| Scene | Settings |
| --- | --- |
| `scenes/items/coins.tscn` | `amount` |
| `scenes/items/book.tscn` | `title`, shown in the pickup message |

The player's `coins` and `books` hold what was collected. Tab doesn't do anything yet.

The font knows A to Z, Ä, Ö, Ü, digits and `. , ! ? ' " : + - / ( ) [ ] >`.
