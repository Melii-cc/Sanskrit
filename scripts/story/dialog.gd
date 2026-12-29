class_name Dialog
extends Resource
## Something a person says, one page after the other. With answers, the last page is a question.

@export var speaker := ""
@export_multiline var pages: Array[String] = []
@export var answers: Array[DialogAnswer] = []
## Said instead of all the pages when the talk comes back to this question.
@export var again := ""
## Without answers: goes back to the last question instead of ending the talk.
@export var asks_again := false
@export_range(0.5, 2.0) var voice := 1.0  ## Pitch of the sound that each letter makes.
