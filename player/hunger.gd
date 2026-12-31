extends CanvasLayer
## Gets less while playing. She eats what is selected in the hotbar, and faints when nothing is left.

const FULL := 100.0
const LASTS := 1200.0  # seconds of play from full to empty
const FOOD := {"blueberry": 10.0, "raspberry": 10.0, "rye": 15.0, "steak": 10.0, "milk bucket": 25.0, "cooked steak": 40.0}
const WARNINGS := {25.0: "Getting hungry. Right-click with food to eat", 10.0: "About to faint from hunger"}
const AFTER_FAINTING := 50.0
const FADE_TIME := 1.5  # seconds, to black and back again
const DARK_TIME := 0.8

var fainting := false
var value := FULL:
	set(new):
		value = clampf(new, 0.0, FULL)
		main.inventory_screen.hunger_bar.value = value

@onready var black: ColorRect = $Black
@onready var main := get_parent()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var last := value
	value -= FULL / LASTS * delta
	for level in WARNINGS:
		if last > level and value <= level:
			main.inventory_screen.say(WARNINGS[level])
	if value <= 0.0:
		_faint()


## Keys and clicks do nothing while she lies there. Letting go still counts, so nothing stays held or dragged.
func _input(event: InputEvent) -> void:
	if fainting and event.is_pressed():
		get_viewport().set_input_as_handled()


## Eats one of the selected item, if it is food.
func eat() -> void:
	var item: String = main.inventory_screen.selected_item()
	if not FOOD.has(item):
		return
	if value + FOOD[item] > FULL:
		main.inventory_screen.say("Not hungry")
		return
	value += FOOD[item]
	if item == "milk bucket":
		main.inventory.change(main.inventory_screen.selected, "copper bucket")
		main.inventory_screen.say("Drank the milk")
		return
	main.inventory.remove_from(main.inventory_screen.selected, 1)
	main.inventory_screen.say("Ate 1 " + item)


func _faint() -> void:
	fainting = true
	get_tree().paused = true
	main.inventory_screen.close()
	main.crafting_screen.hide()
	main.build_menu.hide()
	black.modulate.a = 0.0
	black.show()
	var tween := create_tween()
	tween.tween_property(black, "modulate:a", 1.0, FADE_TIME)
	tween.tween_callback(_wake)
	tween.tween_interval(DARK_TIME)
	tween.tween_property(black, "modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(_stand_up)


func _wake() -> void:
	main.return_to_start()
	value = AFTER_FAINTING


func _stand_up() -> void:
	black.hide()
	fainting = false
	get_tree().paused = false
	main.inventory_screen.say("You fainted from hunger")
