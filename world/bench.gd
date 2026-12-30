extends "res://world/crate.gd"
## A workbench. It is used with a right click and what she holds, and keeps working while she is away.
## Its inventory is what lies in it: wood, charcoal and steak, the metals to melt, or the finished ingot.

const LIGHTER := "flint and pyrite"
const FUEL := "charcoal"
const METALS := {"malachite": "copper", "copper ingot": "copper", "cassiterite": "tin", "tin ingot": "tin"}
const WOOD := 10  # most in the campfire, together with its charcoal
const BURN_TIME := 15.0  # seconds for each wood
const RAW := "steak"
const COOKED := "cooked steak"
const COOK_TIME := 10.0  # seconds for each steak
const STEAKS := 5  # most on the fire
const MELT_TIME := 20.0
const FLAME_FRAME := 0.15  # seconds per picture
const FLAMES := 7  # pictures, after the logs and the ash
const POUR_FRAME := 0.25
const POUR_FRAMES := 14
const POUR_DELAY := 2 * POUR_FRAME  # until the metal reaches the mold
const FULL := 12  # picture of the mold when the metal starts to cool
const COOLED := 18
const EMPTY := 19
const COOL_FRAME := 1.5
const FILL_TIME := FULL * POUR_FRAME
const OPEN_CRUCIBLE := preload("res://assets/sprites/world/workbenches/crucible.png")

var since := -1.0  # clock time when the wood started to burn, or the metal to melt or to flow in. Below 0 while nothing happens
var cooking := -1.0  # clock time when the current steak was put on the burning fire
var poured := -INF  # clock time

@onready var main: Node2D = get_parent().main
@onready var meal := Sprite2D.new()  # the steak on the fire


func _ready() -> void:
	super()
	meal.position = Vector2(0, -13)
	meal.scale = Vector2(0.5, 0.5)
	add_child(meal)


func _physics_process(_delta: float) -> void:
	var now: float = main.terrain.clock
	match item:
		"campfire":
			_cook(now)
			while since >= 0 and now - since >= BURN_TIME and inventory.count("wood") > 0:
				inventory.remove_from(_slot("wood"), 1)
				inventory.add(FUEL)
				since += BURN_TIME
			if inventory.count("wood") == 0:
				since = -1.0
			picture.frame = 2 + int(now / FLAME_FRAME) % FLAMES if since >= 0 else 1 if inventory.count(FUEL) else 0
		"crucible":
			if since >= 0 and now - since >= MELT_TIME:
				_pour()
			var pours := now - poured < POUR_FRAMES * POUR_FRAME
			var is_open := not pours and _metals().is_empty()
			picture.texture = OPEN_CRUCIBLE if is_open else KINDS.crucible.picture
			picture.hframes = 1 if is_open else KINDS.crucible.frames.x
			picture.vframes = 1 if is_open else KINDS.crucible.frames.y
			picture.frame = int((now - poured) / POUR_FRAME) if pours else 0
		"mold":
			var time := now - since
			if since < 0 or time < 0:
				picture.frame = EMPTY
			elif time < FILL_TIME:
				picture.frame = int(time / POUR_FRAME)
			else:
				picture.frame = mini(FULL + int((time - FILL_TIME) / COOL_FRAME), COOLED)


func hint() -> String:
	return _action()[0]


func use() -> void:
	var action := _action()
	if action.size() == 2:
		action[1].call()
	else:
		main.inventory_screen.say(action[0])


# What a right click does now, as [message, what to call], or only a message when it does nothing.
func _action() -> Array:
	var held: String = main.inventory_screen.selected_item()
	match item:
		"campfire":
			return _campfire_action(held)
		"crucible":
			return _crucible_action(held)
		"mold":
			return _mold_action()
	if is_rock():
		return ["Tie a rope to it, and an animal can pull it"]
	return ["Right-click to craft", func(): main.crafting_screen.open(rect().get_center(), item)]


func _campfire_action(held: String) -> Array:
	var wood: int = inventory.count("wood")
	var coals: int = inventory.count(FUEL)
	if held == "wood" and wood + coals < WOOD:
		return ["Right-click to put wood in", _put.bind(WOOD - wood - coals)]
	if held == LIGHTER and wood and since < 0:
		return ["Right-click to light it", _start]
	var steaks: int = inventory.count(RAW)
	var done: int = inventory.count(COOKED)
	if held == RAW and steaks + done < STEAKS:
		return ["Right-click to put the steak on", _put.bind(STEAKS - steaks - done)]
	if done or coals or (steaks and since < 0):
		return ["Right-click to take the " + (COOKED if done else FUEL if coals else RAW), _take]
	if cooking >= 0:
		return ["Cooking, %d seconds left" % ceili(cooking + COOK_TIME - main.terrain.clock)]
	if since >= 0:
		return ["Burning, %d wood left" % wood]
	return ["Light it with flint and pyrite" if wood else "Put wood in to make charcoal"]


# One steak after the other, as long as there is fire.
func _cook(now: float) -> void:
	if since < 0 or inventory.count(RAW) == 0:
		cooking = -1.0
	else:
		if cooking < 0:
			cooking = now
		var burns_until := since + BURN_TIME * inventory.count("wood")
		while minf(now, burns_until) - cooking >= COOK_TIME and inventory.count(RAW) > 0:
			inventory.remove_from(_slot(RAW), 1)
			inventory.add(COOKED)
			cooking += COOK_TIME
	meal.visible = inventory.count(RAW) + inventory.count(COOKED) > 0
	meal.texture = Inventory.ITEMS[COOKED if inventory.count(COOKED) else RAW]


func _crucible_action(held: String) -> Array:
	if since >= 0:
		var left: float = since + MELT_TIME - main.terrain.clock
		return ["Melting, %d seconds left" % ceili(left) if left > 0 else "Put an empty mold right under it"]
	var metals := _metals()
	if METALS.has(held) and METALS[held] not in metals:
		return ["Right-click to put the %s in" % held, _put.bind(1)]
	if metals.is_empty():
		return ["Put malachite or cassiterite in"]
	if _product().is_empty():
		return ["Put %s in too, to make bronze" % ("tin" if "copper" in metals else "copper")]
	if held == FUEL:
		return ["Right-click to melt it", _melt]
	return ["Put charcoal in to make a " + _product()]


func _mold_action() -> Array:
	if since < 0:
		return ["Put it right under a crucible"]
	var left: float = since + FILL_TIME + (COOLED - FULL) * COOL_FRAME - main.terrain.clock
	return ["Cooling, %d seconds left" % ceili(left)] if left > 0 else ["Right-click to take the ingot", _take]


func _put(most: int) -> void:
	main.inventory.give(main.inventory_screen.selected, most, inventory)
	main.inventory_screen.say(hint())


func _start() -> void:
	since = main.terrain.clock
	main.inventory_screen.say(hint())


func _melt() -> void:
	main.inventory.remove_from(main.inventory_screen.selected, 1)
	_start()


# The wood of a fire stays in it, and so does what is still cooking.
func _take() -> void:
	var notes := []
	for i in inventory.slots.size():
		if inventory.slots[i] and inventory.slots[i][0] != "wood" and (inventory.slots[i][0] != RAW or since < 0):
			var what: String = inventory.slots[i][0]
			var before: int = main.inventory.count(what)
			inventory.give(i, inventory.slots[i][1], main.inventory)
			var taken: int = main.inventory.count(what) - before
			notes.append("+%d %s" % [taken, what] if taken else "No room for " + what)
	main.inventory_screen.say(",  ".join(notes))
	if item == "mold" and inventory.slots.count(null) == inventory.slots.size():
		since = -1.0


func _metals() -> Array:
	return METALS.keys().filter(func(part): return inventory.count(part)).map(func(part): return METALS[part])


# An ingot on its own would only become itself again.
func _product() -> String:
	var metals := _metals()
	if "copper" in metals and "tin" in metals:
		return "bronze ingot"
	return "copper ingot" if inventory.count("malachite") else "tin ingot" if inventory.count("cassiterite") else ""


func _pour() -> void:
	var product := _product()
	if product.is_empty():  # only from a damaged world file
		since = -1.0
		return
	var mold: StaticBody2D = get_parent().mold_under(self)
	if not mold:
		return
	inventory.slots.fill(null)
	since = -1.0
	poured = main.terrain.clock
	mold.inventory.add(product)
	mold.since = poured + POUR_DELAY


func _slot(what: String) -> int:
	return inventory.slots.find_custom(func(slot): return slot != null and slot[0] == what)
