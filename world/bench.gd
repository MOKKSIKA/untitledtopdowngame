extends "res://world/crate.gd"
## A workbench. A right click opens its screen (bench_page.gd, or crafting_screen.gd to craft), and it keeps working while she is away.
## Its inventory is what lies in it: wood, charcoal and steak, the metals to melt, or the finished ingots.

const LIGHTER := "flint and pyrite"
const FUEL := "charcoal"
const METALS := {"malachite": "copper", "copper ingot": "copper", "cassiterite": "tin", "tin ingot": "tin"}
const WOOD := 10  # most in the campfire, together with its charcoal
const BURN_TIME := 15.0  # seconds for each wood
const RAW := "steak"
const COOKED := "cooked steak"
const COOK_TIME := 10.0  # seconds for each steak
const STEAKS := 5  # most on the fire
const BATCH := 5  # most of each metal in the crucible
const MELT_TIME := 20.0  # for all of it together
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
const SPIN_FRAME := 0.15
const PARTS := {  # what the slots of its screen are for
	"campfire": [["wood"], [FUEL], [RAW], [COOKED]],
	"crucible": [["malachite", "copper ingot"], ["cassiterite", "tin ingot"]],
	"mold": [["copper ingot", "tin ingot", "bronze ingot"]],
}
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
		"loom":
			picture.frame = int(now / SPIN_FRAME) % 2 if main.crafting_screen.jobs.has(self) else 0


func hint() -> String:
	if is_rock():
		return "Tie a rope to it, and an animal can pull it"
	if not PARTS.has(item):
		return "Right-click to craft"
	return status() if since >= 0 else "Right-click to use it"


func use() -> void:
	if is_rock():
		main.inventory_screen.say(hint())
	elif PARTS.has(item):
		get_parent().open(self)
	else:
		main.crafting_screen.open(rect().get_center(), item, self)


## What it does, or what it waits for.
func status() -> String:
	match item:
		"campfire":
			if cooking >= 0:
				return "Cooking, %d seconds left" % ceili(cooking + COOK_TIME - main.terrain.clock)
			if since >= 0:
				return "Burning, %d wood left" % inventory.count("wood")
			return "Light it with flint and pyrite" if inventory.count("wood") else "Put wood in to make charcoal"
		"crucible":
			if since >= 0:
				var melts: float = since + MELT_TIME - main.terrain.clock
				return "Melting, %d seconds left" % ceili(melts) if melts > 0 else "Put an empty mold right under it"
			if _metals().is_empty():
				return "Put malachite or cassiterite in"
			if _product().is_empty():
				return "Put %s in too, to make bronze" % ("tin" if "copper" in _metals() else "copper")
			return "One charcoal makes %d %s" % [_amount(), _product()]
	if since < 0:
		return "Put it right under a crucible"
	var cools: float = _cooled_at() - main.terrain.clock
	return "Cooling, %d seconds left" % ceili(cools) if cools > 0 else "Ready to take out"


## Name of each bar of its screen -> how full it is, from 0 to 1.
func progress() -> Dictionary:
	var now: float = main.terrain.clock
	match item:
		"campfire":
			return {
				"Burning": (now - since) / BURN_TIME if since >= 0 else 0.0,
				"Cooking": (now - cooking) / COOK_TIME if cooking >= 0 else 0.0,
			}
		"crucible":
			return {"Melting": clampf((now - since) / MELT_TIME, 0, 1) if since >= 0 else 0.0}
	return {"Cooling": clampf((now - since) / (_cooled_at() - since), 0, 1) if since >= 0 else 0.0}


## Where in its inventory the item for a slot of its screen is, or -1.
func slot_of(part: int) -> int:
	return inventory.slots.find_custom(func(slot): return slot != null and slot[0] in PARTS[item][part])


## How many more of an item can be put in.
func room_for(what: String) -> int:
	if item == "campfire" and what == "wood":
		return WOOD - inventory.count("wood") - inventory.count(FUEL)
	if item == "campfire" and what == RAW:
		return STEAKS - inventory.count(RAW) - inventory.count(COOKED)
	if item == "crucible" and since < 0 and METALS.has(what) and (inventory.count(what) or METALS[what] not in _metals()):
		return BATCH - inventory.count(what)
	return 0


## What burns, cooks, melts or is still hot stays in.
func can_take(what: String) -> bool:
	match item:
		"campfire":
			return since < 0 or what not in ["wood", RAW]
		"crucible":
			return since < 0
	return main.terrain.clock >= _cooled_at()


## From one of her slots.
func put(slot: int, amount: int) -> void:
	var what: String = main.inventory.slots[slot][0]
	var room := room_for(what)
	if room <= 0:
		main.inventory_screen.say("No room for %s here" % what)
		return
	main.inventory.give(slot, mini(amount, room), inventory)


## From one of its own slots.
func take(slot: int, amount: int) -> void:
	var what: String = inventory.slots[slot][0]
	if not can_take(what):
		main.inventory_screen.say(status())
		return
	if not main.inventory.has_room(what):
		main.inventory_screen.say("No room for " + what)
		return
	inventory.give(slot, amount, main.inventory)
	if item == "mold" and slot_of(0) < 0:
		since = -1.0


## The item that starting it takes and whether it is used up, or empty when there is nothing to start.
func start_needs() -> Array:
	if since < 0 and item == "campfire" and inventory.count("wood"):
		return [LIGHTER, false]
	if since < 0 and item == "crucible" and _product():
		return [FUEL, true]
	return []


func start() -> void:
	var needs := start_needs()
	if needs.is_empty() or main.inventory.count(needs[0]) == 0:
		return
	if needs[1]:
		main.inventory.pay({needs[0]: 1})
	since = main.terrain.clock


func _cooled_at() -> float:
	return since + FILL_TIME + (COOLED - FULL) * COOL_FRAME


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


func _parts() -> Array:
	return METALS.keys().filter(func(part): return inventory.count(part))


func _metals() -> Array:
	return _parts().map(func(part): return METALS[part])


# How many ingots it makes. Bronze takes as much copper as tin, the rest stays in.
func _amount() -> int:
	return _parts().map(func(part): return inventory.count(part)).min()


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
	var amount := _amount()
	for part in _parts():
		inventory.remove_from(_slot(part), amount)
	since = -1.0
	poured = main.terrain.clock
	mold.inventory.add(product, amount)
	mold.since = poured + POUR_DELAY


func _slot(what: String) -> int:
	return inventory.slots.find_custom(func(slot): return slot != null and slot[0] == what)
