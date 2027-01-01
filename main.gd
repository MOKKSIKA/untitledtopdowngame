extends Node2D

const Worlds := preload("res://menu/worlds.gd")
const Inventory := preload("res://inventory/inventory.gd")

const AUTOSAVE_TIME := 30.0  # seconds, stands still while paused

var world = null  # contents of the world file, null when there is nothing safe to save to
var inventory := Inventory.new()
var autosave := Timer.new()

@onready var player: CharacterBody2D = $Player
@onready var day: CanvasModulate = $Day
@onready var terrain := $World
@onready var inventory_screen := $InventoryScreen
@onready var breaker := $Breaker
@onready var drops := $Drops
@onready var crafting_screen := $CraftingScreen
@onready var builder := $Builder
@onready var plans := $Plans
@onready var build_menu := $BuildMenu
@onready var animals := $Animals
@onready var ropes := $Ropes
@onready var room := $Room
@onready var crates := $Crates
@onready var save_note := $SaveNote
@onready var hunger := $Hunger


func _ready() -> void:
	_load_world()
	inventory.changed.connect(func():
		player.clothes.texture = Inventory.CLOTHES.get(inventory.worn)
		player.lantern.texture = inventory.lantern_picture())
	# Without a usable world file, for example when this scene is started on its own, there is always the same world.
	if world:
		var shape = world.get("shape")
		terrain.start(int(world.seed), clampi(int(shape), 1, terrain.Generator.NEWEST_SHAPE) if shape is float else 1)
	else:
		terrain.start(1)
	player.ground_at = func(point): return "wood" if room.is_inside() else terrain.step_sound_at(point)
	var saved = world.get("position") if world else null
	if saved is Array and saved.size() == 2 and saved[0] is float and saved[1] is float:
		player.position = Vector2(saved[0], saved[1])
	else:
		player.position = _middle(terrain.generator.find_spawn())
	if world:
		inventory.load_data(world.get("inventory"))
		if world.get("time") is float:
			terrain.clock = world.time
			terrain.grown_at = world.time
		_load_trees(world.get("trees"))
		_load_picked(world.get("picked"))
		_load_buildings(world.get("buildings"))
		_load_dug(world.get("dug"), world.get("puddles"))
		_load_fields(world.get("fields"))
		_load_crops(world.get("crops"))
		drops.load_data(world.get("drops"))
		crates.load_data(world.get("crates"), not world.has("grid"))
		crafting_screen.load_data(world.get("crafts"))
		plans.load_data(world.get("plans"), not world.has("grid"))
		animals.load_data(animals.shorn, world.get("shorn"))
		animals.load_data(animals.hunted, world.get("hunted"))
		animals.load_kept(world.get("kept"))
		if world.get("hunger") is float:
			hunger.value = world.hunger
		if world.get("saturation") is float:
			hunger.saturation = world.saturation
		if world.get("health") is float:
			hunger.health = world.health
		if world.get("home") is float:
			room.last = _tile(world.home)
	inventory_screen.setup(inventory)
	inventory_screen.map_page.setup(terrain, player, inventory_screen._new_slot())
	if world:
		inventory_screen.map_page.load_data(world.get("map"))
	inventory_screen.thrown.connect(drops.throw)
	terrain.load_now()
	autosave.timeout.connect(save_and_tell)
	add_child(autosave)
	autosave.start(AUTOSAVE_TIME)


# Entries are [tile number, name of the tree, clock time it was a seed], -1 for a stump. Before the broken things, which need them.
func _load_trees(entries: Variant) -> void:
	if entries is Array:
		for entry in entries:
			if entry is Array and entry.size() == 3 and entry[0] is float and entry[1] is String and entry[2] is float and terrain.Generator.GROWTH.has(entry[1]):
				terrain.trees[_tile(entry[0])] = [entry[1], minf(entry[2], terrain.clock)]


# Entries are [tile number, time it grows back, stump], with -1 for never and the stump only where there is one.
func _load_picked(entries: Variant) -> void:
	if entries is not Array:
		return
	for entry in entries:
		if entry is float:  # saved before plants grew back: they do so right away
			entry = [entry, 0.0 if terrain.object_at(_tile(entry)).x <= terrain.Objects.LAST_PLANT else -1.0]
		if entry is Array and entry.size() in [2, 3] and entry[0] is float and entry[1] is float:
			terrain.picked[_tile(entry[0])] = entry[1] if entry[1] >= 0 else INF
			var source: int = terrain.object_at(_tile(entry[0])).x
			if terrain.trees.has(_tile(entry[0])):
				source = terrain.Generator.GROWTH[terrain.trees[_tile(entry[0])][0]][-1].x
			var states: Array = [terrain.STUMP, terrain.CRAFTING] if terrain.Objects.STUMPS.has(source) else [terrain.EMPTY] if source in terrain.Objects.BERRIES else []
			if entry.size() == 3 and entry[2] is float and int(entry[2]) in states:
				terrain.stumps[_tile(entry[0])] = int(entry[2])


# Entries are [tile number, index in Objects.BUILDINGS].
func _load_buildings(entries: Variant) -> void:
	if entries is not Array:
		return
	for entry in entries:
		if entry is Array and entry.size() == 2 and entry[0] is float and entry[1] is float:
			if entry[1] >= 0 and entry[1] < terrain.Objects.BUILDINGS.size():
				terrain.buildings[_tile(entry[0])] = int(entry[1])


# Entries are [tile number, clock time], see dug and puddles in world.gd. Older holes have only the number.
func _load_dug(entries: Variant, puddles: Variant) -> void:
	if entries is not Array:
		return
	for entry in entries:
		if entry is float:
			entry = [entry, INF]
		if entry is Array and entry.size() == 2 and entry[0] is float and entry[1] is float:
			terrain.dug[_tile(entry[0])] = minf(entry[1], terrain.clock + terrain.CLOSE_TIME)
	terrain.find_channels()
	if puddles is Array:
		for entry in puddles:
			if entry is Array and entry.size() == 2 and entry[0] is float and entry[1] is float and terrain.dug.has(_tile(entry[0])) and not terrain.flooded.has(_tile(entry[0])):
				terrain.puddles[_tile(entry[0])] = minf(entry[1], terrain.clock + terrain.PUDDLE_TIME)


# Entries are [tile number, time it is dry again], see fields in world.gd.
func _load_fields(entries: Variant) -> void:
	if entries is Array:
		for entry in entries:
			if entry is Array and entry.size() == 2 and entry[0] is float and entry[1] is float:
				terrain.fields[_tile(entry[0])] = clampf(entry[1], 0, terrain.clock + terrain.WET_TIME)


func is_screen_open() -> bool:
	return inventory_screen.screen.visible or crafting_screen.visible or build_menu.visible


## Puts her next to the bed she slept in last, otherwise in front of the house she was in last, otherwise where the world began, or as close as possible if something is there.
func return_home() -> void:
	if room.is_inside():
		room.leave()
		room.door.stop()
	breaker.target = {}
	var bed: Node2D = crates.last_bed()
	if bed and bed.home != room.OUTSIDE:
		player.position = _middle(bed.home + Vector2i(0, 1))
		terrain.load_now()
		var chunk: Vector2i = bed.home / terrain.Generator.CHUNK
		room.enter({type = "door", chunk = chunk, cell = bed.home % terrain.Generator.CHUNK})
		room.door.stop()
		crates._physics_process(0.0)  # the game stands still, and those in the room have to show
		player.position = crates.beside(bed)
		return
	var start: Vector2i = room.last + Vector2i(0, 1) if terrain.buildings.has(room.last) else terrain.generator.find_spawn()
	if bed:
		start = terrain.inside(Vector2i((bed.position / terrain.TILE).floor()))  # right below its foot
	player.position = _middle(start)
	terrain.load_now()
	for distance in terrain.Generator.CHUNK:
		for y in range(-distance, distance + 1):
			for x in range(-distance, distance + 1):
				if maxi(absi(x), absi(y)) == distance and terrain.is_free(start + Vector2i(x, y)):
					player.position = _middle(start + Vector2i(x, y))
					return


func _middle(tile: Vector2i) -> Vector2:
	return (Vector2(tile) + Vector2(0.5, 0.5)) * terrain.TILE


func _tile(number: float) -> Vector2i:
	var size: int = terrain.Generator.SIZE
	return Vector2i(posmod(int(number), size), posmod(int(number) / size, size))


func _load_world() -> void:
	if Worlds.current.is_empty():
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(Worlds.current))
	if data is not Dictionary:
		return  # damaged file: leave it as it is instead of overwriting it
	world = data
	if world.get("seed") is not float:
		# Made before worlds were generated: give it a seed, and forget the position from the old test map.
		world["seed"] = float(randi())
		world["shape"] = float(terrain.Generator.NEWEST_SHAPE)
		world.erase("position")
		_write_world()  # right away: stopping the game from the editor skips _exit_tree, and the next start would pick another seed


# Runs on every way out: main menu, quit button and closing the window.
func _exit_tree() -> void:
	_save()


# Entries are [tile number, seconds it has grown]. After the fields, it only grows on those.
func _load_crops(entries: Variant) -> void:
	if entries is Array:
		for entry in entries:
			if entry is Array and entry.size() == 2 and entry[0] is float and entry[1] is float and terrain.fields.has(_tile(entry[0])):
				terrain.crops[_tile(entry[0])] = maxf(entry[1], 0.0)


func save_and_tell() -> void:
	save_note.tell(_save())


func _save() -> bool:
	if world == null:
		return false
	# The world repeats, so store the matching position inside it.
	var size := float(terrain.Generator.SIZE * terrain.TILE)
	var place: Vector2 = room.doorstep if room.is_inside() else player.position  # she starts outside the house again
	world["position"] = [fposmod(place.x, size), fposmod(place.y, size)]
	world["inventory"] = inventory.to_data()
	world["time"] = terrain.clock
	world["picked"] = terrain.picked.keys().map(func(tile):
		var back: float = terrain.picked[tile]
		var entry := [tile.x + tile.y * terrain.Generator.SIZE, back if is_finite(back) else -1.0]
		return entry + [terrain.stumps[tile]] if terrain.stumps.has(tile) else entry)
	world["trees"] = terrain.trees.keys().map(func(tile):
		var tree: Array = terrain.trees[tile]
		return [tile.x + tile.y * terrain.Generator.SIZE, tree[0], tree[1] if is_finite(tree[1]) else -1.0])
	world["buildings"] = terrain.buildings.keys().map(func(tile):
		return [tile.x + tile.y * terrain.Generator.SIZE, terrain.buildings[tile]])
	world["dug"] = terrain.dug.keys().map(func(tile): return [tile.x + tile.y * terrain.Generator.SIZE, terrain.dug[tile]])
	world["puddles"] = terrain.puddles.keys().map(func(tile): return [tile.x + tile.y * terrain.Generator.SIZE, terrain.puddles[tile]])
	world["fields"] = terrain.fields.keys().map(func(tile): return [tile.x + tile.y * terrain.Generator.SIZE, terrain.fields[tile]])
	world["crops"] = terrain.crops.keys().map(func(tile): return [tile.x + tile.y * terrain.Generator.SIZE, terrain.crops[tile]])
	world["drops"] = drops.to_data()
	world["crates"] = crates.to_data()
	world["grid"] = 2  # what is 2 tiles wide stands between them, see crates.gd
	world["crafts"] = crafting_screen.to_data()
	world["plans"] = plans.to_data()
	world["shorn"] = animals.to_data(animals.shorn)
	world["hunted"] = animals.to_data(animals.hunted)
	world["kept"] = animals.kept_to_data()
	world["hunger"] = hunger.value
	world["saturation"] = hunger.saturation
	world["health"] = hunger.health
	if room.last != room.OUTSIDE:
		world["home"] = room.last.x + room.last.y * terrain.Generator.SIZE
	world["map"] = inventory_screen.map_page.to_data()
	return _write_world()


# Into a second file that then takes the place of the first, so being killed halfway does not damage the world.
func _write_world() -> bool:
	var temporary := Worlds.current + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_error("World could not be saved: " + error_string(FileAccess.get_open_error()))
		return false
	var complete := file.store_string(JSON.stringify(world))
	file.close()
	var error := DirAccess.rename_absolute(temporary, Worlds.current) if complete else ERR_FILE_CANT_WRITE
	if error != OK:
		push_error("World could not be saved: " + error_string(error))
	return error == OK
