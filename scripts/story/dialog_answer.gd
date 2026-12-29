class_name DialogAnswer
extends Resource
## One choice in the question menu.

@export var text := ""
@export var then: Dialog  ## What is said next. The talk ends if this is empty.
