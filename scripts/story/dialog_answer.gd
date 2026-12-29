class_name DialogAnswer
extends Resource
## One choice in the question menu.

@export var text := ""
@export var then: Dialog  ## What is said next. The talk ends if this is empty.
@export var goes_back := false  ## To the question before this one, instead of ending the talk.
