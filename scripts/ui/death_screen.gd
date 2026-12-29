class_name DeathScreen
extends Control
## "You died" and the look of the respawn button. The clicks are caught by a real button that
## hud.gd lays over it, because the mouse can't reach into the tiny screen this is drawn on.

const BUTTON_SIZE := Vector2(46, 13)
const BUTTON_DROP := 10.0  ## Distance below the middle of the screen.
const INK := Color(0.88, 0.85, 0.74)
const HOVER := Color(0.55, 0.05, 0.04)

var hovered := false:
	set(value):
		hovered = value
		queue_redraw()


func button_rect() -> Rect2:
	var corner := (size * 0.5).floor() + Vector2(-BUTTON_SIZE.x * 0.5, BUTTON_DROP)
	return Rect2(corner, BUTTON_SIZE)


func _draw() -> void:
	var rect := button_rect()
	draw_rect(rect, INK)
	draw_rect(rect.grow(-1.0), HOVER if hovered else Color.BLACK)
