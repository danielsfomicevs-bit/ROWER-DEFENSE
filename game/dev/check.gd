extends Node
## Loads every script so parse errors show at their source.
func _ready() -> void:
	for f in ["data", "sim", "save", "run", "models", "snd", "glyph", "ui", "board", "battle", "main"]:
		var s = load("res://scripts/%s.gd" % f); print("OK " if s and s.can_instantiate() else "BAD ", f)
	get_tree().quit()
