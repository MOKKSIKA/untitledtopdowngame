extends RefCounted
## What the player carries. Upgrades add slots and are paid with items.

signal changed

const ICONS := "res://assets/sprites/items/"
const ITEMS := {
	"blueberry": preload(ICONS + "food/blueberryitem.png"),
	"raspberry": preload(ICONS + "food/raspberryitem.png"),
	"steak": preload(ICONS + "food/steak.png"),
	"cooked steak": preload(ICONS + "food/cookedsteak.png"),
	"wood": preload(ICONS + "materials/wooditem.png"),
	"rye": preload(ICONS + "food/ryeitem.png"),
	"flour": preload(ICONS + "food/flour.png"),
	"dough": preload(ICONS + "food/dough.png"),
	"rye bread": preload(ICONS + "food/ryebread.png"),
	"flax": preload(ICONS + "materials/flaxitem.png"),
	"flax seeds": preload(ICONS + "seeds/flaxseeds.png"),
	"birch seeds": preload("res://inventory/birch_seeds.tres"),  # these six are from the pictures of the trees
	"acorn": preload("res://inventory/acorn.tres"),
	"pine cone": preload("res://inventory/pine_cone.tres"),
	"redwood cone": preload("res://inventory/redwood_cone.tres"),
	"spruce cone": preload("res://inventory/spruce_cone.tres"),
	"willow seeds": preload("res://inventory/willow_seeds.tres"),
	"flint": preload(ICONS + "minerals/flintitem.png"),
	"stone": preload(ICONS + "minerals/stoneitem.png"),
	"limestone": preload(ICONS + "minerals/limestoneitem.png"),
	"salt": preload("res://inventory/salt.tres"),  # no icon drawn yet, so this is the rock itself
	"cassiterite": preload(ICONS + "ores/cassiteriteitem.png"),
	"pyrite": preload(ICONS + "ores/pyriteitem.png"),
	"malachite": preload(ICONS + "ores/malachiteitem.png"),
	"obsidian": preload(ICONS + "ores/obsidianitem.png"),
	"quartz": preload(ICONS + "ores/quartzitem.png"),
	"sulfur": preload(ICONS + "ores/sulfuritem.png"),
	# Temporary pictures, draw over the files to replace them.
	"rope": preload(ICONS + "materials/ropeitem.png"),
	"linen": preload(ICONS + "materials/flaxcloth.png"),
	"sack": preload(ICONS + "tools/sack.png"),
	"primitive blueprint sheet": preload(ICONS + "materials/blueprintitem.png"),
	"flint knife": preload(ICONS + "tools/stone/flintknife.png"),
	"obsidian knife": preload(ICONS + "tools/obsidianknife.png"),
	"stone hammer": preload(ICONS + "tools/stone/stonehammer.png"),
	"stone shovel": preload(ICONS + "tools/stone/stoneshovel.png"),
	"clay": preload(ICONS + "minerals/pileofclay.png"),
	"unfired brick": preload(ICONS + "materials/unfiredbrick.png"),
	"brick": preload(ICONS + "materials/brick.png"),
	"crate": preload("res://inventory/crate.tres"),
	"map": preload(ICONS + "materials/map.png"),
	"stone chisel": preload(ICONS + "tools/stone/stonechisel.png"),  # temporary picture
	"stone anvil": preload(ICONS + "minerals/stoneanvil.png"),
	"copper shears": preload(ICONS + "tools/copper/coppersheers.png"),
	"copper knife": preload(ICONS + "tools/copper/copperknife.png"),
	"copper hatchet": preload(ICONS + "tools/copper/copperhatchet.png"),
	"copper pickaxe": preload(ICONS + "tools/copper/copperpickaxe.png"),
	"copper shovel": preload(ICONS + "tools/copper/coppershovel.png"),
	"copper hoe": preload(ICONS + "tools/copper/copperhoe.png"),
	"bronze knife": preload("res://inventory/bronze_knife.png"),  # these three are the copper ones in the colors of the bronze ingot, until they are drawn
	"bronze hatchet": preload("res://inventory/bronze_hatchet.png"),
	"bronze pickaxe": preload("res://inventory/bronze_pickaxe.png"),
	"copper watering can": preload(ICONS + "tools/copper/copperwateringcan.png"),
	"full watering can": preload("res://inventory/full_watering_can.png"),  # the same with water in it
	"copper bucket": preload("res://inventory/copper_bucket.tres"),
	"water bucket": preload("res://inventory/water_bucket.tres"),
	"milk bucket": preload("res://inventory/milk_bucket.tres"),
	"leash": preload(ICONS + "tools/leash.png"),
	"hide": preload(ICONS + "materials/hide.png"),
	"wool": preload(ICONS + "materials/woolitem.png"),
	"cloth": preload(ICONS + "materials/clothitem.png"),
	"blueprint": preload(ICONS + "materials/permablueprint.png"),
	"flint and pyrite": preload(ICONS + "tools/stone/flintandpyrite.png"),
	"charcoal": preload(ICONS + "fuel/charcoal.png"),
	"copper ingot": preload(ICONS + "ingots/metalingots/copperingot.png"),
	"tin ingot": preload(ICONS + "ingots/metalingots/tiningot.png"),
	"bronze ingot": preload(ICONS + "ingots/alloyingots/bronzeingot.png"),
	"crafting table": preload("res://inventory/crafting_table.tres"),
	"campfire": preload("res://inventory/campfire.tres"),
	"crucible": preload("res://assets/sprites/world/workbenches/crucible.png"),
	"mold": preload("res://inventory/mold.tres"),
	"loom": preload("res://inventory/loom.tres"),
	"mill": preload("res://assets/sprites/world/workbenches/mill.png"),
	"pottery table": preload("res://inventory/pottery_table.tres"),
	"kiln": preload("res://inventory/kiln.tres"),
	"deer fur bed": preload("res://inventory/deer_fur_bed.tres"),
	"unfired jug": preload(ICONS + "furniture/wetpottery.png"),
	"jug": preload("res://inventory/jug.tres"),
	"half-full jug": preload("res://inventory/water_jug.tres"),
	"full jug": preload("res://inventory/water_jug.tres"),
	"bronze lantern": preload("res://inventory/bronze_lantern.tres"),
	"deer hoodie": preload("res://inventory/deer_hoodie.tres"),  # no icon drawn yet, so this is cut from the one she wears
}
const RENAMED := {"flax cloth": "linen", "flax paper": "linen"}  # in older world files -> what it is now
const CLOTHES := {  # what she can wear -> its pictures, in the same order as those of her walk
	"deer hoodie": preload("res://assets/sprites/characters/clothes/deerhidehoodie.png"),
}
const RECIPES := {  # made at a crafting table, some also at a stump, or at an anvil, a loom or one of ONLY_AT
	"rope": {"flax": 3},
	"linen": {"flax": 6},
	"primitive blueprint sheet": {"linen": 2},
	"sack": {"rope": 1, "linen": 3},  # for the backpack slot, see COSTS
	"flint knife": {"flint": 2, "wood": 1, "flax": 1},
	"obsidian knife": {"wood": 1, "obsidian": 2, "rope": 1},
	"stone hammer": {"stone": 3, "wood": 2, "flax": 1},
	"stone shovel": {"stone": 3, "wood": 2, "flax": 1},
	"crate": {"wood": 8},
	"map": {"linen": 2, "rope": 1},  # for the map tab, see map_page.gd
	"flint and pyrite": {"flint": 1, "pyrite": 1},
	"cloth": {"wool": 2},
	"deer hoodie": {"hide": 3, "rope": 1},
	"flour": {"rye": 2},
	"unfired jug": {"clay": 6},
	"unfired brick": {"clay": 1},
	"leash": {"rope": 2},
	"stone chisel": {"stone": 1, "flint": 1, "wood": 1},
	"copper shears": {"copper ingot": 2},
	"copper knife": {"copper ingot": 1, "wood": 1},
	"copper hatchet": {"copper ingot": 2, "wood": 2},
	"copper pickaxe": {"copper ingot": 3, "wood": 2},
	"copper shovel": {"copper ingot": 1, "wood": 2},
	"copper hoe": {"copper ingot": 2, "wood": 2},
	"copper watering can": {"copper ingot": 3},
	"copper bucket": {"copper ingot": 3},
	"bronze knife": {"bronze ingot": 1, "wood": 1},
	"bronze hatchet": {"bronze ingot": 2, "wood": 2},
	"bronze pickaxe": {"bronze ingot": 3, "wood": 2},
	"bronze lantern": {"bronze ingot": 2, "rope": 1},
	"blueprint": {"cloth": 3, "primitive blueprint sheet": 1, "rope": 1, "copper ingot": 1},
}
const STUMP_RECIPES := [
	"rope", "linen", "flint knife", "obsidian knife", "stone hammer", "stone shovel", "primitive blueprint sheet", "leash", "sack",
]
const STUMP_TOOLS := {"rope": "stone"}  # what she also needs there, but keeps
const ANVIL_RECIPES := ["copper shears", "copper knife", "copper hatchet", "copper pickaxe", "copper shovel", "copper hoe", "copper watering can", "copper bucket", "bronze knife", "bronze hatchet", "bronze pickaxe", "bronze lantern"]
const LOOM_RECIPES := ["rope", "leash", "linen", "cloth", "sack", "deer hoodie"]
const LOOM_ONLY := ["cloth", "deer hoodie"]
const ONLY_AT := {"mill": ["flour"], "pottery table": ["unfired jug", "unfired brick"]}  # workbenches that make nothing else
const CRAFT_TIMES := {"Materials": 2.0, "Tools": 4.0, "Clothes": 4.0, "Building": 3.0}  # seconds for one, by the groups below
const BUCKETS := ["water bucket", "milk bucket", "full watering can", "half-full jug", "full jug"]  # full ones
const RECIPE_GROUPS := {  # tabs of the crafting screen, every recipe is in one of them
	"Materials": ["rope", "linen", "cloth", "leash", "flour"],
	"Tools": ["flint knife", "obsidian knife", "stone hammer", "stone shovel", "stone chisel", "copper shears", "copper knife", "copper hatchet", "copper pickaxe", "copper shovel", "copper hoe", "copper watering can", "copper bucket", "bronze knife", "bronze hatchet", "bronze pickaxe", "bronze lantern", "flint and pyrite", "map", "sack"],
	"Clothes": ["deer hoodie"],
	"Building": ["primitive blueprint sheet", "blueprint", "crate", "unfired jug", "unfired brick"],
}
const STACK := 20  # most of one item in a slot, except tools and clothes
const SLOTS := [8, 16, 24, 32]  # per level
const COSTS := [{"sack": 1}, {"flax": 10, "flint": 3}, {"linen": 2, "hide": 2}]  # to reach the next level. The first is the sack in the backpack slot

const LIGHTERS := ["flint and pyrite"]
const LIT_LANTERN := preload("res://inventory/bronze_lantern_lit.tres")
const PLACES := {"worn": CLOTHES, "lighter": LIGHTERS, "lantern": ["bronze lantern"]}  # variables below for what has a slot of its own -> what fits

var level := 0
var slots := []  # [item, count] or null
var worn := ""  # one of CLOTHES
var lighter := ""
var lantern := ""
var lit := false  # the lantern


func _init() -> void:
	slots.resize(SLOTS[0])


static func stack_size(item: String) -> int:
	return 1 if item in RECIPE_GROUPS.Tools or item in BUCKETS or CLOTHES.has(item) else STACK


static func craft_time(item: String) -> float:
	return CRAFT_TIMES[RECIPE_GROUPS.keys().filter(func(group): return item in RECIPE_GROUPS[group])[0]]


func has_room(item: String, amount := 1) -> bool:
	var room := 0
	for slot in slots:
		if slot == null:
			room += stack_size(item)
		elif slot[0] == item:
			room += stack_size(item) - slot[1]
	return room >= amount


# A stack that is not full yet, otherwise an empty slot, otherwise -1.
func _slot_for(item: String) -> int:
	for i in slots.size():
		if slots[i] and slots[i][0] == item and slots[i][1] < stack_size(item):
			return i
	return slots.find(null)


## Adds all of it, or nothing and returns false when there is no room.
func add(item: String, amount := 1) -> bool:
	if not has_room(item, amount):
		return false
	for i in amount:
		var free := _slot_for(item)
		if slots[free]:
			slots[free][1] += 1
		else:
			slots[free] = [item, 1]
	changed.emit()
	return true


## Moves a stack to another slot, also of another inventory. The same items are put together, others change places.
func move(from: int, to: int, target := self) -> void:
	if (from == to and target == self) or slots[from] == null:
		return
	var other = target.slots[to]
	if other and other[0] == slots[from][0]:
		var part := mini(slots[from][1], stack_size(other[0]) - other[1])
		other[1] += part
		remove_from(from, part)
	else:
		target.slots[to] = slots[from]
		slots[from] = other
		changed.emit()
	if target != self:
		target.changed.emit()


## Moves up to an amount out of a slot into another inventory, as much as fits there.
func give(from: int, amount: int, target: RefCounted) -> void:
	for i in amount:
		if slots[from] == null or not target.add(slots[from][0]):
			return
		remove_from(from, 1)


func remove_from(slot: int, count: int) -> void:
	if slots[slot] == null:
		return
	slots[slot][1] -= count
	if slots[slot][1] <= 0:
		slots[slot] = null
	changed.emit()


## Makes something else out of what is in a slot, for example fills a bucket.
func change(slot: int, item: String) -> void:
	slots[slot] = [item, 1]
	changed.emit()


## The place is one of PLACES.
func can_wear(slot: int, place := "worn") -> bool:
	return slots[slot][0] in PLACES[place] if slots[slot] else get(place) != ""


## Changes what she wears or lights with for what is in a slot: puts it on, takes it off into an empty one, or swaps. Nothing else fits.
func wear(slot: int, place := "worn") -> void:
	if not can_wear(slot, place):
		return
	var before: String = get(place)
	set(place, slots[slot][0] if slots[slot] else "")
	slots[slot] = [before, 1] if before else null
	lit = lit and lantern != ""
	changed.emit()


func count(item: String) -> int:
	var total := 0
	for slot in slots:
		if slot and slot[0] == item:
			total += slot[1]
	return total


## Whether she has one with her, also in the slot for the lighter.
func has(item: String) -> bool:
	return lighter == item or count(item) > 0


## Of the one in its slot, or null.
func lantern_picture() -> Texture2D:
	return null if not lantern else LIT_LANTERN if lit else ITEMS[lantern]


## Lights the lantern in its slot or puts it out. Returns what to tell her, or "".
func switch_lantern() -> String:
	if not lantern:
		return "Put a lantern in the lantern slot first" if count("bronze lantern") else ""
	if not lit and not LIGHTERS.any(has):
		return "It takes flint and pyrite to light it"
	lit = not lit
	changed.emit()
	return ""


## What the next level costs, empty at the highest one.
func upgrade_cost() -> Dictionary:
	return COSTS[level] if level < COSTS.size() else {}


func can_upgrade() -> bool:
	return not upgrade_cost().is_empty() and can_pay(upgrade_cost())


func upgrade() -> void:
	if not can_upgrade():
		return
	pay(upgrade_cost())
	level += 1
	slots.resize(SLOTS[level])
	changed.emit()


## Makes an item out of its ingredients. Returns false and takes nothing if they are missing or there is no room.
## Only the tests use it, the game takes its time: see crafting_screen.gd.
func craft(item: String) -> bool:
	if not can_pay(RECIPES[item]):
		return false
	var before := slots.duplicate(true)
	pay(RECIPES[item])
	if add(item):
		return true
	slots = before
	changed.emit()
	return false


func can_pay(cost: Dictionary) -> bool:
	return cost.keys().all(func(item): return count(item) >= cost[item])


## For example "Flax 3/5,  Flint 0/3".
func describe(cost: Dictionary) -> String:
	return ",  ".join(cost.keys().map(func(item): return "%s %d/%d" % [item.capitalize(), count(item), cost[item]]))


func pay(cost: Dictionary) -> void:
	for item in cost:
		var left: int = cost[item]
		for i in range(slots.size() - 1, -1, -1):
			if left > 0 and slots[i] and slots[i][0] == item:
				var part := mini(left, slots[i][1])
				left -= part
				remove_from(i, part)


func to_data() -> Dictionary:
	return {"level": level, "slots": slots, "worn": worn, "lighter": lighter, "lantern": lantern, "lit": lit}


## Takes what is usable from a world file, whatever is in there.
func load_data(data: Variant) -> void:
	if data is not Dictionary:
		return
	if data.get("level") is float:
		level = clampi(int(data.level), 0, COSTS.size())
	for place in PLACES:
		set(place, data[place] if data.get(place) is String and data[place] in PLACES[place] else "")
	lit = lantern != "" and data.get("lit") is bool and data.lit
	slots.clear()
	slots.resize(SLOTS[level])
	if data.get("slots") is Array:
		for i in mini(slots.size(), data.slots.size()):
			var slot = data.slots[i]
			if slot is Array and slot.size() == 2:
				slot[0] = RENAMED.get(slot[0], slot[0])
			if slot is Array and slot.size() == 2 and slot[0] is String and ITEMS.has(slot[0]) and slot[1] is float and slot[1] >= 1:
				slots[i] = [slot[0], mini(int(slot[1]), stack_size(slot[0]))]
	changed.emit()
