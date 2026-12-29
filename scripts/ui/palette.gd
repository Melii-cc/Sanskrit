class_name Palette
## The two colours of the interface that mean something. They change with the colour blindness
## setting, so that they always stand out from everything else and from each other.

const HIGHLIGHTS: Array[Color] = [Color(1.0, 0.83, 0.2), Color(0.4, 0.74, 1.0), Color(0.36, 0.68, 1.0),
		Color(0.3, 0.95, 0.88), Color(1.0, 1.0, 1.0)]
const WARNINGS: Array[Color] = [Color(0.85, 0.16, 0.1), Color(1.0, 0.62, 0.05), Color(1.0, 0.58, 0.1),
		Color(1.0, 0.2, 0.28), Color(0.68, 0.68, 0.68)]

static var highlight := HIGHLIGHTS[0]  ## Whatever is chosen or can be pressed.
static var warning := WARNINGS[0]  ## Danger, loud noises, wounds.


static func use(vision: int) -> void:
	highlight = HIGHLIGHTS[vision]
	warning = WARNINGS[vision]
