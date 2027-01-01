extends "res://world/crate.gd"
## A workbench, or a jug that holds water. A right click opens its screen (bench_page.gd, or crafting_screen.gd to craft), and it keeps working while she is away.
## Its inventory is what lies in it: wood, charcoal and food, the metals to melt, the finished ingots, or bricks and jugs to fire.

const LIGHTER := "flint and pyrite"
const FUEL := "charcoal"
const METALS := {"malachite": "copper", "copper ingot": "copper", "cassiterite": "tin", "tin ingot": "tin"}
const WOOD := 10  # most in the campfire, together with its charcoal
const BURN_TIME := 15.0  # seconds for each wood
const RAW := ["steak", "dough"]
const COOKED := ["cooked steak", "rye bread"]  # what becomes of them
const COOK_TIME := 10.0  # seconds for each
const MEALS := 5  # most on the fire, all of one kind
const BATCH := 5  # most of each metal or of bricks in the crucible, and of jugs in the kiln
const MELT_TIME := 20.0  # for all of it together, bricks too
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
const UNFIRED := "unfired jug"
const FIRED := "jug"
const UNFIRED_BRICK := "unfired brick"  # for the crucible, because the kiln is made of bricks
const BRICK := "brick"
const FIRE_TIME := 30.0  # for all the jugs in the kiln together
const JUGS := {"jug": 0, "half-full jug": 5, "full jug": 10}  # item -> its water
const BUCKETFUL := 3
const DIPS := {"copper bucket": ["water bucket", BUCKETFUL], "copper watering can": ["full watering can", 1], "flour": ["dough", 1]}  # what she holds -> what the jug makes of it, and the water that takes
const PARTS := {  # what the slots of its screen are for
	"campfire": [["wood"], [FUEL], RAW, COOKED],
	"crucible": [["malachite", "copper ingot"], ["cassiterite", "tin ingot"], [UNFIRED_BRICK], [BRICK]],
	"mold": [["copper ingot", "tin ingot", "bronze ingot"]],
	"kiln": [[UNFIRED], [FIRED]],
}
const OPEN_CRUCIBLE := preload("res://assets/sprites/world/workbenches/crucible.png")

const BED := "deer fur bed"
const Day := preload("res://world/day.gd")
const GLOWS := ["campfire", "crucible", "kiln"]  # while they burn

var since := -1.0  # clock time when she last slept in this bed, or when the wood started to burn, the metal to melt or to flow in, or the jugs to be fired. Below 0 while nothing happens
var cooking := -1.0  # clock time when the current meal was put on the burning fire
var poured := -INF  # clock time
var water := 0  # in a jug

@onready var main: Node2D = get_parent().main
@onready var meal := Sprite2D.new()  # the food on the fire
var glow: PointLight2D  # only for GLOWS


func _init(kind: String) -> void:
	super("jug" if JUGS.has(kind) else kind)
	water = JUGS.get(kind, 0)


func _ready() -> void:
	super()
	meal.position = Vector2(0, -13)
	meal.scale = Vector2(0.5, 0.5)
	add_child(meal)
	if item in GLOWS:
		glow = Day.new_light()
		glow.position = Vector2(0, -8)
		add_child(glow)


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
				if inventory.count(UNFIRED_BRICK):
					_fire(UNFIRED_BRICK, BRICK)
				else:
					_pour()
			var pours := now - poured < POUR_FRAMES * POUR_FRAME
			var is_open := not pours and _metals().is_empty() and not _has_bricks()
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
		"kiln":
			if since >= 0 and now - since >= FIRE_TIME:
				_fire(UNFIRED, FIRED)
			picture.frame = 1 if since >= 0 else 0
		"jug":
			picture.frame = ceili(water * 2.0 / JUGS["full jug"])
		"loom":
			picture.frame = int(now / SPIN_FRAME) % 2 if main.crafting_screen.jobs.has(self) else 0
	if item in GLOWS:
		main.day.shine(glow, since >= 0)


func is_container() -> bool:
	return item == "jug" or PARTS.has(item)


func amount() -> String:
	return "Water %d/%d" % [water, JUGS["full jug"]] if item == "jug" else super()


func hint() -> String:
	if is_rock():
		return "Tie a rope to it, and an animal can pull it"
	if item == UNFIRED:
		return "Fire it in a kiln, then it holds water"
	if item == "jug":
		return _jug_hint()
	if item == BED:
		return "Right-click to sleep until morning" if main.day.is_night() else "You can sleep here at night"
	if not PARTS.has(item):
		return "Right-click to craft"
	return status() if since >= 0 else "Right-click to use it"


func use() -> void:
	if item == "jug":
		_use_jug()
	elif item == BED and main.day.is_night():
		since = main.terrain.clock
		main.hunger.sleep()
	elif is_rock() or item in [UNFIRED, BED]:
		main.inventory_screen.say(hint())
	elif PARTS.has(item):
		get_parent().open(self)
	else:
		main.crafting_screen.open(rect().get_center(), item, self)


func _jug_hint() -> String:
	var held: String = main.inventory_screen.selected_item()
	if held == "water bucket":
		return "Right-click to pour it in" if water < JUGS["full jug"] else "No more fits in"
	if DIPS.has(held) and water < DIPS[held][1]:
		return "It needs %d water" % DIPS[held][1]
	if DIPS.has(held):
		return "Right-click to make dough" if held == "flour" else "Right-click to fill it"
	return "" if water else "Pour a water bucket into it"


# Pours a bucket in, what does not fit is lost, or takes water out for what she holds.
func _use_jug() -> void:
	var held: String = main.inventory_screen.selected_item()
	var slot: int = main.inventory_screen.selected
	if held == "water bucket" and water < JUGS["full jug"]:
		water = mini(water + BUCKETFUL, JUGS["full jug"])
		main.inventory.change(slot, main.breaker.BUCKET)
	elif DIPS.has(held) and water >= DIPS[held][1]:
		if held == "flour":
			main.inventory.remove_from(slot, 1)
			if not main.inventory.add("dough"):
				main.inventory.add("flour")
				main.inventory_screen.say("No room for dough")
				return
		else:
			main.inventory.change(slot, DIPS[held][0])
		water -= DIPS[held][1]
	main.inventory_screen.say(hint())


## A jug as she carries it. What is above half or full is spilled.
func as_item() -> String:
	return JUGS.keys().filter(func(jug): return JUGS[jug] <= water).back()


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
				if inventory.count(UNFIRED_BRICK):
					return "Firing, %d seconds left" % ceili(melts)
				return "Melting, %d seconds left" % ceili(melts) if melts > 0 else "Put an empty mold right under it"
			if inventory.count(UNFIRED_BRICK):
				return "One charcoal fires them all"
			if inventory.count(BRICK):
				return "Ready to take out"
			if _metals().is_empty():
				return "Put malachite, cassiterite or unfired bricks in"
			if _product().is_empty():
				return "Put %s in too, to make bronze" % ("tin" if "copper" in _metals() else "copper")
			return "One charcoal makes %d %s" % [_amount(), _product()]
		"kiln":
			if since >= 0:
				return "Firing, %d seconds left" % ceili(since + FIRE_TIME - main.terrain.clock)
			if inventory.count(UNFIRED):
				return "One charcoal fires them all"
			return "Ready to take out" if inventory.count(FIRED) else "Put unfired jugs in"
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
			return {"Heating": clampf((now - since) / MELT_TIME, 0, 1) if since >= 0 else 0.0}
		"kiln":
			return {"Firing": clampf((now - since) / FIRE_TIME, 0, 1) if since >= 0 else 0.0}
	return {"Cooling": clampf((now - since) / (_cooled_at() - since), 0, 1) if since >= 0 else 0.0}


## Where in its inventory the item for a slot of its screen is, or -1.
func slot_of(part: int) -> int:
	return inventory.slots.find_custom(func(slot): return slot != null and slot[0] in PARTS[item][part])


## How many more of an item can be put in.
func room_for(what: String) -> int:
	if item == "campfire" and what == "wood":
		return WOOD - inventory.count("wood") - inventory.count(FUEL)
	if item == "campfire" and what in RAW:
		return 0 if _has_other_meal(what) else MEALS - inventory.count(what) - inventory.count(COOKED[RAW.find(what)])
	if item == "kiln" and what == UNFIRED and since < 0:
		return BATCH - inventory.count(UNFIRED) - inventory.count(FIRED)
	if item == "crucible" and what == UNFIRED_BRICK and since < 0 and _metals().is_empty():
		return BATCH - inventory.count(UNFIRED_BRICK) - inventory.count(BRICK)
	if item == "crucible" and since < 0 and not _has_bricks() and METALS.has(what) and (inventory.count(what) or METALS[what] not in _metals()):
		return BATCH - inventory.count(what)
	return 0


## What burns, cooks, melts or is still hot stays in.
func can_take(what: String) -> bool:
	match item:
		"campfire":
			return since < 0 or what not in ["wood"] + RAW
		"crucible", "kiln":
			return since < 0
	return main.terrain.clock >= _cooled_at()


## From one of her slots.
func put(slot: int, amount: int) -> void:
	var what: String = main.inventory.slots[slot][0]
	var room := room_for(what)
	if room <= 0:
		main.inventory_screen.say("Only one kind of food at a time" if item == "campfire" and what in RAW and _has_other_meal(what) else "No room for %s here" % what)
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
	if since < 0 and item == "crucible" and (_product() or inventory.count(UNFIRED_BRICK)):
		return [FUEL, true]
	if since < 0 and item == "kiln" and inventory.count(UNFIRED):
		return [FUEL, true]
	return []


func start() -> void:
	var needs := start_needs()
	if needs.is_empty() or not main.inventory.has(needs[0]):
		return
	if needs[1]:
		main.inventory.pay({needs[0]: 1})
	since = main.terrain.clock


func _cooled_at() -> float:
	return since + FILL_TIME + (COOLED - FULL) * COOL_FRAME


func _has_bricks() -> bool:
	return inventory.count(UNFIRED_BRICK) + inventory.count(BRICK) > 0


# All of it is done.
func _fire(what: String, into: String) -> void:
	var amount := inventory.count(what)
	inventory.pay({what: amount})
	inventory.add(into, amount)
	since = -1.0


func _has_other_meal(what: String) -> bool:
	return (RAW + COOKED).any(func(food): return food not in [what, COOKED[RAW.find(what)]] and inventory.count(food))


# One after the other, as long as there is fire.
func _cook(now: float) -> void:
	var raw := slot_of(2)
	var food: String = inventory.slots[raw][0] if raw >= 0 else ""
	if since < 0 or raw < 0:
		cooking = -1.0
	else:
		if cooking < 0:
			cooking = now
		var burns_until := since + BURN_TIME * inventory.count("wood")
		while minf(now, burns_until) - cooking >= COOK_TIME and inventory.count(food) > 0:
			inventory.remove_from(_slot(food), 1)
			inventory.add(COOKED[RAW.find(food)])
			cooking += COOK_TIME
	var shown := slot_of(3) if slot_of(3) >= 0 else slot_of(2)
	meal.visible = shown >= 0
	if meal.visible:
		meal.texture = Inventory.ITEMS[inventory.slots[shown][0]]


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
