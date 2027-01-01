extends Node2D
## Puts animals into the chunks around her. Which ones live where depends only on the seed, like the rest of the world,
## so they are back at their places when she returns. Shorn sheep, hunted animals and those she put a leash or rope on are saved.

const Animal := preload("res://world/animal.gd")
const LAND := {  # biome -> who lives there. Listing one twice makes it more common.
	"highland": ["sheep", "sheep", "sheep", "wolf", "polar bear", "boar"],
	"pine forest": ["deer", "fawn", "squirrel", "brown bear", "wolf"],
	"spruce forest": ["deer", "squirrel", "wolf", "polar bear"],
	"birch forest": ["deer", "fawn", "squirrel", "fox"],
	"autumn forest": ["squirrel", "squirrel", "fox", "boar", "deer"],
	"redwood forest": ["deer", "squirrel", "brown bear"],
	"steppe": ["sheep", "sheep", "cow", "ox", "fox"],
	"plains": ["sheep", "sheep", "cow", "pig", "chicken", "ox"],
	"willow meadow": ["sheep", "sheep", "cow", "pig", "frog", "chicken"],
	"desert": [],
	"savanna": ["ox", "cow", "fox", "peacock"],
	"jungle": ["peacock", "frog", "boar", "raccoon"],
	"forest": ["deer", "fawn", "boar", "fox", "raccoon"],
	"savanna forest": ["peacock", "ox", "boar", "raccoon"],
}
const SHORE := ["duck", "duck", "duck", "flamingo", "crocodile"]
const HERDS := 3  # at most in a chunk
const CHANCE := 0.45  # for each of them
const SPREAD := 3  # tiles around the middle of a herd
const MILK_TIME := 300.0
const WOOL_TIME := 600.0  # seconds until a sheep can be shorn again
const RETURN_TIME := 1200.0  # seconds until another one lives where one was hunted
const WAY_REACH := 14  # tiles to each side that an animal looks for a way in
const WAY_TILES := 220  # it looks at, before it takes the best way so far
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const WAY_PAUSE := 2  # frames between two searches of all animals together, so many at once do not make the game stutter
const CALL_PAUSE := 8000  # milliseconds between the calls of all animals together
const PEACE := 40  # tiles around the starting point without animals that attack
const FIRE_REACH := 80.0  # pixels around a burning campfire where they do not come
const REACH := 40.0  # pixels from her feet

var herds := {}  # chunk, as in terrain.shown -> its animals
var shorn := {}  # (chunk x, chunk y, number in the chunk) -> clock time when the wool is back, or the milk of a cow
var last_search := -WAY_PAUSE  # frame
var start := Vector2i(-1, -1)  # where the world begins
var last_call := -CALL_PAUSE
var kept := {}  # the same -> animal that she led away. It stays where she leaves it
var hunted := {}  # the same -> clock time when another one is there

@onready var main := get_parent()


func _process(_delta: float) -> void:
	visible = not main.room.is_inside()
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	for animal in kept.values():  # the world repeats: on her side of the edge
		var around: Vector2 = ((animal.place - main.player.position) / size).round() * size
		if around:
			animal.move_by(-around)
	for chunk in herds.keys():
		if not main.terrain.shown.has(chunk):
			for animal in herds[chunk]:
				animal.remove()
			herds.erase(chunk)
	for chunk in main.terrain.shown:
		if not herds.has(chunk):
			_settle(chunk)
			return  # one per frame is enough


func _settle(chunk: Vector2i) -> void:
	herds[chunk] = []
	var inside: Vector2i = main.terrain._wrap(chunk)
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector3i(main.terrain.generator.world_seed, inside.x, inside.y))
	var number := 0
	for i in HERDS:
		var size: int = main.terrain.Generator.CHUNK
		var middle := chunk * size + Vector2i(random.randi_range(0, size - 1), random.randi_range(0, size - 1))
		var ground := ground_at(middle)
		var kinds: Array = []
		if ground.x == main.terrain.Generator.SHALLOW:
			kinds = SHORE
		elif ground.x >= main.terrain.Generator.SOIL:
			kinds = LAND[main.terrain.Generator.BIOMES[ground.z].name]
		if random.randf() > CHANCE or kinds.is_empty():
			continue
		var kind: String = kinds[random.randi_range(0, kinds.size() - 1)]
		var herd: Array = Animal.KINDS[kind].herd
		for member in random.randi_range(herd[0], herd[1]):
			number += 1
			var tile := middle + Vector2i(random.randi_range(-SPREAD, SPREAD), random.randi_range(-SPREAD, SPREAD))
			if Vector3i(inside.x, inside.y, number) in kept or (Animal.KINDS[kind].has("bite") and not Animal.KINDS[kind].has("charge") and _is_near_start(tile)):
				continue
			if main.terrain.clock >= hunted.get(Vector3i(inside.x, inside.y, number), 0.0) and can_go(tile, Animal.KINDS[kind].get("swims", -1)):
				_add(kind, tile, chunk, Vector3i(inside.x, inside.y, number))


func _add(kind: String, tile: Vector2i, chunk: Vector2i, id: Vector3i) -> Animal:
	var animal := _new(kind, (Vector2(tile) + Vector2(0.5, 0.5)) * main.terrain.TILE, id)
	herds.get_or_add(chunk, []).append(animal)
	return animal


func _new(kind: String, place: Vector2, id: Vector3i) -> Animal:
	var animal := Animal.new()
	animal.kind = kind
	animal.id = id
	animal.place = place
	add_child(animal)
	return animal


## From now on it does not belong to its chunk any more.
func keep(animal: Animal) -> void:
	for chunk in herds:
		herds[chunk].erase(animal)
	kept[animal.id] = animal


## Ground, stone and biome of a tile, see world_generator.gd.
func ground_at(tile: Vector2i) -> Vector3i:
	var size: int = main.terrain.Generator.SIZE
	return main.terrain.generator.get_tile(posmod(tile.x, size), posmod(tile.y, size))


## Free land, or water down to the given depth.
func can_go(tile: Vector2i, depth: int) -> bool:
	if main.terrain.is_free(tile):
		return true
	return depth >= 0 and main.terrain.shown.has(Vector2i((Vector2(tile) / main.terrain.Generator.CHUNK).floor())) and main.terrain._code_at(main.terrain.inside(tile)).x <= depth


## Whether it is the turn of an animal to look for a way.
func may_search() -> bool:
	var frame := Engine.get_physics_frames()
	if frame - last_search < WAY_PAUSE:
		return false
	last_search = frame
	return true


func _is_near_start(tile: Vector2i) -> bool:
	if start.x < 0:
		start = main.terrain.generator.find_spawn()
	var size: int = main.terrain.Generator.SIZE
	var offset := Vector2i(posmod(tile.x - start.x + size / 2, size), posmod(tile.y - start.y + size / 2, size)) - Vector2i(size, size) / 2
	return offset.length() < PEACE


func is_by_fire(point: Vector2) -> bool:
	return main.crates.get_children().any(func(crate): return crate.item == "campfire" and crate.since >= 0 and crate.home == main.room.OUTSIDE and crate.position.distance_to(point) < FIRE_REACH)


## Whether it is quiet enough for an animal to call by itself.
func may_call() -> bool:
	if Time.get_ticks_msec() - last_call < CALL_PAUSE:
		return false
	last_call = Time.get_ticks_msec()
	return true


## Where to walk first to get from one tile to another, as tiles in order. When there is no way, to the closest place it finds.
## can_go: whether a tile can be walked on.
func find_way(from: Vector2i, to: Vector2i, can_walk: Callable) -> Array[Vector2i]:
	const WIDTH := WAY_REACH * 2 + 1
	var corner := from - Vector2i(WAY_REACH, WAY_REACH)
	var start := WAY_REACH + WAY_REACH * WIDTH
	var costs := {start: 0}
	var before := {}
	var free := {start: true}
	var done := {}
	var open := PackedInt64Array([start])  # sorted, the most promising at the end: its cost turned around, and the tile
	var best := start
	var least := _distance(from, to)
	var is_goal_free: bool = can_walk.call(to)
	while open and done.size() < WAY_TILES:
		var at := int(open[-1] & 0xFFFF)
		open.resize(open.size() - 1)
		if done.has(at):
			continue
		done[at] = true
		var tile := corner + Vector2i(at % WIDTH, at / WIDTH)
		var rest := _distance(tile, to)
		if rest < least:
			least = rest
			best = at
		if rest == 0 or (not is_goal_free and rest <= 14):
			break
		for way in WAYS:
			var x := at % WIDTH + way.x
			var y: int = at / WIDTH + way.y
			if x < 0 or y < 0 or x >= WIDTH or y >= WIDTH:
				continue
			var next := x + y * WIDTH
			if done.has(next) or not _is_open(next, corner, WIDTH, free, can_walk):
				continue
			# Not through the corner between two things.
			if way.x and way.y and not (_is_open(at + way.x, corner, WIDTH, free, can_walk) and _is_open(at + way.y * WIDTH, corner, WIDTH, free, can_walk)):
				continue
			var cost: int = costs[at] + (14 if way.x and way.y else 10)
			if cost < costs.get(next, 1 << 30):
				costs[next] = cost
				before[next] = at
				# Counting the rest one and a half times finds a way much sooner, that is only a little longer.
				var key := ((1 << 30) - cost - _distance(tile + way, to) * 3 / 2) << 16 | next
				open.insert(open.bsearch(key), key)
	var tiles: Array[Vector2i] = []
	while best != start:
		tiles.append(corner + Vector2i(best % WIDTH, best / WIDTH))
		best = before[best]
	tiles.reverse()
	return tiles


func _is_open(at: int, corner: Vector2i, width: int, free: Dictionary, can_walk: Callable) -> bool:
	if not free.has(at):
		free[at] = can_walk.call(corner + Vector2i(at % width, at / width))
	return free[at]


# With steps to all 8 sides, 10 for each tile.
func _distance(from: Vector2i, to: Vector2i) -> int:
	var x := absi(from.x - to.x)
	var y := absi(from.y - to.y)
	return 10 * maxi(x, y) + 4 * mini(x, y)


func has_wool(animal: Animal) -> bool:
	return animal.kind == "sheep" and main.terrain.clock >= shorn.get(animal.id, 0.0)


## The animal at a point that she can hunt, or put a leash on when she holds one, if she can reach it.
func at(point: Vector2) -> Animal:
	var best: Animal = null
	var has_leash: bool = main.inventory_screen.selected_item() == main.ropes.LEASH
	for animal: Animal in get_children():
		if (animal.data.has("meat") or animal.leashed or has_leash) and animal.id not in hunted and animal.rect().has_point(point) and animal.place.distance_to(main.player.position) < REACH:
			if main.terrain.Objects.is_picked(animal.place.y, best.place.y if best else INF, main.player.position.y):
				best = animal
	return best


## It leaves its meat and hide, and a sheep that was not shorn some wool.
func kill(animal: Animal) -> void:
	main.ropes.release(animal)
	kept.erase(animal.id)
	hunted[animal.id] = main.terrain.clock + RETURN_TIME
	for chunk in herds:
		herds[chunk].erase(animal)
	main.drops.scatter("steak", animal.data.meat, animal.place)
	main.drops.scatter("hide", animal.data.get("hide", 0), animal.place)
	if has_wool(animal):
		main.drops.scatter("wool", 1, animal.place)
	animal.die()


# Uses the same list of times as wool.
func milk(cow: Animal) -> void:
	if main.terrain.clock < shorn.get(cow.id, 0.0):
		main.inventory_screen.say("It has no milk yet")
		return
	shorn[cow.id] = main.terrain.clock + MILK_TIME
	main.inventory.change(main.inventory_screen.selected, "milk bucket")


func shear(sheep: Animal) -> void:
	var amount := randi_range(4, 5) if main.inventory_screen.selected_item() == main.breaker.SHEARS else randi_range(2, 3)
	if not main.inventory.add("wool", amount):
		main.inventory_screen.say("No room for wool")
		return
	main.inventory_screen.say("+%d wool" % amount)
	shorn[sheep.id] = main.terrain.clock + WOOL_TIME
	sheep.run_from(main.player)


## Of the kept ones. The last number is the rock it pulls, by its place in the list of crates.
func kept_to_data() -> Array:
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	return kept.values().map(func(animal): return [
		animal.kind, fposmod(animal.place.x, size), fposmod(animal.place.y, size), animal.id.x, animal.id.y, animal.id.z,
		int(animal.leashed), main.crates.get_children().find(animal.rock) if animal.rock else -1,
	])


## After the crates.
func load_kept(data: Variant) -> void:
	if data is not Array:
		return
	for entry in data:
		if entry is not Array or entry.size() != 8 or not Animal.KINDS.has(entry[0]) or not entry.slice(1).all(func(part): return part is float):
			continue
		var id := Vector3i(int(entry[3]), int(entry[4]), int(entry[5]))
		if kept.has(id):
			continue
		var animal := _new(entry[0], Vector2(entry[1], entry[2]), id)
		kept[id] = animal
		animal.leashed = entry[6] == 1
		if entry[7] >= 0 and entry[7] < main.crates.get_child_count():
			var rock: Node2D = main.crates.get_child(int(entry[7]))
			if rock.is_rock() and not rock.pulled:
				animal.rock = rock
				main.crates.set_pulled(rock, true)


## For one of the two lists of times above.
func to_data(list: Dictionary) -> Array:
	return list.keys().filter(func(id): return list[id] > main.terrain.clock).map(func(id): return [id.x, id.y, id.z, list[id]])


func load_data(list: Dictionary, data: Variant) -> void:
	if data is not Array:
		return
	for entry in data:
		if entry is Array and entry.size() == 4 and entry.all(func(part): return part is float):
			list[Vector3i(int(entry[0]), int(entry[1]), int(entry[2]))] = minf(entry[3], main.terrain.clock + RETURN_TIME)
