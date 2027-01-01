extends CanvasLayer
## Hunger gets less while playing, health when she is bitten. She eats what is selected in the hotbar, and faints when nothing is left of one of them.

const FULL := 100.0
const LASTS := 1200.0  # seconds of play from full to empty
const FOOD := {"blueberry": 5.0, "raspberry": 5.0, "steak": 5.0, "milk bucket": 15.0, "cooked steak": 25.0, "rye bread": 40.0}
const WARNINGS := {25.0: "Getting hungry. Right-click with food to eat", 10.0: "About to faint from hunger"}
const AFTER_FAINTING := 50.0
const HEALS := 300.0  # seconds from no health to full, while she is not hungry
const HUNGRY := 25.0
const FOOD_HEALS := 0.5  # health for each hunger that food fills
const HURT_PAUSE := 0.6  # seconds nothing else can hurt her
const HURT := Color(0.9, 0.1, 0.1, 0.35)
const FADE_TIME := 1.5  # seconds, to black and back again
const DARK_TIME := 0.8
const ASLEEP := 0.5  # how hungry sleeping makes her, compared to being awake
const LEFT_ASLEEP := 15.0  # hunger that is always left after it

var fainting := false  # or asleep
var value := FULL:
	set(new):
		value = clampf(new, 0.0, FULL)
		main.inventory_screen.hunger_bar.value = value

var saturation := 0.0:  # what she ate beyond full. It is used up first, and she cannot eat before it is gone
	set(new):
		saturation = clampf(new, 0.0, FULL)
		main.inventory_screen.saturation_bar.value = saturation

var health := FULL:
	set(new):
		health = clampf(new, 0.0, FULL)
		main.inventory_screen.health_bar.value = health
var unhurt := HURT_PAUSE  # seconds since she was hurt
var red := ColorRect.new()  # flashes over the screen

@onready var black: ColorRect = $Black
@onready var main := get_parent()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	unhurt += delta
	if value > HUNGRY and health > 0.0:
		health += FULL / HEALS * delta
	var last := value
	var used := FULL / LASTS * delta
	var spared := minf(saturation, used)
	saturation -= spared
	value -= used - spared
	for level in WARNINGS:
		if last > level and value <= level:
			main.inventory_screen.say(WARNINGS[level])
	if value <= 0.0:
		_faint("You fainted from hunger")
	elif health <= 0.0:
		_faint("You were knocked out")


func _ready() -> void:
	red.color = HURT
	red.modulate.a = 0.0
	red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	red.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(red)
	move_child(red, 0)


## Whether it hurt: not right after the last time.
func hurt(amount: float) -> bool:
	if fainting or unhurt < HURT_PAUSE:
		return false
	unhurt = 0.0
	health -= amount
	red.modulate.a = 1.0
	create_tween().tween_property(red, "modulate:a", 0.0, HURT_PAUSE)
	return true


## Keys and clicks do nothing while she lies there. Letting go still counts, so nothing stays held or dragged.
func _input(event: InputEvent) -> void:
	if fainting and event.is_pressed():
		get_viewport().set_input_as_handled()


## Eats one of the selected item, if it is food.
func eat() -> void:
	var item: String = main.inventory_screen.selected_item()
	if not FOOD.has(item):
		return
	if saturation > 0.0:
		main.inventory_screen.say("Too full to eat")
		return
	saturation = value + FOOD[item] - FULL
	value += FOOD[item]
	health += FOOD[item] * FOOD_HEALS
	if item == "milk bucket":
		main.inventory.change(main.inventory_screen.selected, "copper bucket")
		main.inventory_screen.say("Drank the milk")
		return
	main.inventory.remove_from(main.inventory_screen.selected, 1)
	main.inventory_screen.say("Ate 1 " + item)


## Until morning. The night makes her half as hungry as being awake, and never lets her faint.
func sleep() -> void:
	_go_dark(_sleep_through, "Good morning")


func _sleep_through() -> void:
	var clock: float = main.terrain.clock
	var morning: float = main.day.next_morning(clock)
	main.terrain.skip_to(morning)
	if value > HUNGRY:
		health += FULL / HEALS * (morning - clock)
	var used := FULL / LASTS * (morning - clock) * ASLEEP
	var spared := minf(saturation, used)
	saturation -= spared
	value = maxf(value - used + spared, minf(value, LEFT_ASLEEP))


func _faint(why: String) -> void:
	_go_dark(_wake, why)


# The game stands still until it is bright again.
func _go_dark(in_the_dark: Callable, message: String) -> void:
	fainting = true
	get_tree().paused = true
	main.inventory_screen.close()
	main.crafting_screen.hide()
	main.build_menu.hide()
	black.modulate.a = 0.0
	black.show()
	var tween := create_tween()
	tween.tween_property(black, "modulate:a", 1.0, FADE_TIME)
	tween.tween_callback(in_the_dark)
	tween.tween_interval(DARK_TIME)
	tween.tween_property(black, "modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(_stand_up.bind(message))


func _wake() -> void:
	main.return_home()
	value = maxf(value, AFTER_FAINTING)
	health = maxf(health, AFTER_FAINTING)


func _stand_up(why: String) -> void:
	black.hide()
	fainting = false
	get_tree().paused = false
	main.inventory_screen.say(why)
