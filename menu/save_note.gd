extends CanvasLayer
## Tells at the top of the screen that the world is being saved, also while paused.

const SAVING_TIME := 0.7  # seconds. Saving itself is too quick to see.

var tween: Tween

@onready var label: Label = $Label


func tell(worked: bool) -> void:
	label.text = "Saving..."
	label.modulate = Color.WHITE
	show()
	if tween:
		tween.kill()
	tween = create_tween()
	tween.tween_interval(SAVING_TIME)
	tween.tween_callback(_finish.bind(worked))
	tween.tween_property(label, "modulate:a", 0.0, 0.5).set_delay(1.0 if worked else 4.0)
	tween.tween_callback(hide)


func _finish(worked: bool) -> void:
	label.text = "Saved" if worked else "Could not save!"
	label.modulate = Color.WHITE if worked else Color(1, 0.5, 0.45)
