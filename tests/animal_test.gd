# Run: godot --headless --path . --script res://tests/animal_test.gd
# Uses its own folder, so it never touches real worlds.
extends SceneTree

const Worlds := preload("res://menu/worlds.gd")

var folder := "user://test_animal_worlds" + str(OS.get_process_id())
var failed := 0
var main: Node2D
var here := Vector2i.ZERO


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Worlds.current = folder + "/a.json"
	_write('{"name":"A","seed":1}')
	await _play()
	var Animal = main.animals.Animal
	for biome in main.terrain.Generator.BIOMES:
		_check(biome.name + " has known animals", main.animals.LAND.has(biome.name) and main.animals.LAND[biome.name].all(func(kind): return Animal.KINDS.has(kind)))
	var everywhere: Array = main.animals.LAND.values().reduce(func(all, some): return all + some, []) + main.animals.SHORE
	_check("every animal lives somewhere", Animal.KINDS.keys().all(func(kind): return kind in everywhere))
	_check("she is faster than all of them", main.player.speed > Animal.FLIGHT_MOST)
	_check("only known prey", Animal.KINDS.values().all(func(kind): return kind.get("hunts", []).all(func(prey): return Animal.KINDS.has(prey))))

	# The same animals at the same places.
	var first := _all()
	_check("there are some around", first.size() > 3)
	await _play()
	_check("the same in every visit", _all() == first)
	var near: int = main.animals.get_child_count()
	main.player.position.x += 16 * 32 * 6
	main.terrain.load_now()
	await _frames(40)
	_check("they do not pile up", main.animals.herds.size() == main.terrain.shown.size() and main.animals.get_child_count() < near + 60)
	main.player.position.x -= 16 * 32 * 6
	main.terrain.load_now()
	await _frames(40)

	# Free ground with nobody else on it.
	here = Vector2i((main.player.position / 16).floor())
	main.player.position = _middle(here)
	for y in range(-12, 13):
		for x in range(-14, 15):
			var spot := here + Vector2i(x, y)
			var chunk := Vector2i((Vector2(spot) / 32).floor())
			main.terrain.shown[chunk].get_node("Objects").erase_cell(spot - chunk * 32)
	_empty()

	# Shearing.
	var sheep = _new("sheep", Vector2i(1, 0))
	main.breaker.aim = main.get_canvas_transform() * sheep.rect().get_center()
	await _frames(2)
	_check("a sheep can be pointed at", main.breaker.target.get("type") == "sheep")
	main.breaker.interact()
	_check("without a knife nothing happens", main.inventory.count("wool") == 0)
	main.inventory.slots[0] = ["flint knife", 1]
	main.breaker.interact()
	var wool: int = main.inventory.count("wool")
	_check("a knife gives wool", wool in [2, 3] and not main.animals.has_wool(sheep))
	_check("it runs off", sheep.state == sheep.RUN)
	sheep.place = _middle(here + Vector2i(1, 0))
	sheep.position = sheep.place
	for i in 2:
		await physics_frame
	_check("not twice, and it looks shorn", not main.animals.has_wool(sheep) and sheep.picture.region_rect == sheep.SHORN)
	main.terrain.clock += main.animals.WOOL_TIME
	_check("the wool grows back", main.animals.has_wool(sheep))
	main.terrain.clock -= main.animals.WOOL_TIME
	var id: Vector3i = sheep.id
	_empty()

	# Behaviour.
	var deer = _new("deer", Vector2i(3, 0))
	await _seconds(1.0)
	_check("a deer runs from her", deer.place.distance_to(main.player.position) > 75)
	_empty()
	var cow = _new("cow", Vector2i(3, 0))
	cow.left = 0.1
	var begin: Vector2 = cow.place
	await _seconds(2.0)
	_check("a cow just walks a little", cow.place != begin and cow.place.distance_to(begin) < 60 and cow.state != cow.RUN)
	_empty()
	var wolf = _new("wolf", Vector2i(-5, 0))
	var prey = _new("sheep", Vector2i(-2, 0))
	wolf.pause = 0.0
	await _seconds(0.8)
	_check("a wolf runs after a sheep", wolf.state == wolf.HUNTING and prey.state == prey.RUN)
	prey.remove()
	await _seconds(0.5)
	_check("and copes with it being gone", wolf.state != wolf.HUNTING)
	_empty()
	var bear = _new("brown bear", Vector2i(4, 0))
	bear.pause = 0.0
	await _seconds(1.5)
	_check("a bear warns first and stays where it is", bear.state == bear.THREAT and bear.place == bear.home and bear.voice.stream in Animal.SOUNDS["brown bear"] and main.inventory_screen.hint.text == "The brown bear growls. Step back!" and main.hunger.health == 100.0)
	main.player.position.x -= 60
	await _seconds(0.5)
	_check("stepping back is enough", bear.state != bear.THREAT and bear.state != bear.ATTACK)
	main.player.position = _middle(here)
	bear.pause = 0.0
	await _seconds(6.5)
	_check("staying is not", bear.state == bear.ATTACK and main.hunger.health < 85.0)
	_empty()
	main.hunger.health = 100.0
	var close = _new("polar bear", Vector2i(2, 0))
	close.pause = 0.0
	await _seconds(0.7)
	_check("nor is coming too close", close.state == close.ATTACK)
	_empty()
	main.hunger.health = 100.0
	var croc = _new("crocodile", Vector2i(-4, 0))
	croc.pause = 0.0
	await _seconds(1.6)
	_check("a crocodile bites once, hard", absf(main.hunger.health - 75.0) < 2.0)
	await _seconds(1.5)
	_check("then it goes back", croc.state == croc.WALK and croc.goal == croc.home and main.hunger.health > 74.0)
	_empty()
	main.hunger.health = 100.0
	croc = _new("crocodile", Vector2i(-4, 0))
	croc.pause = 0.0
	while croc.state != croc.ATTACK:
		await physics_frame
	for i in 150:
		main.player.position.x += main.player.speed / Engine.physics_ticks_per_second
		await physics_frame
	_check("walking away in time saves her", main.hunger.health == 100.0 and croc.state != croc.ATTACK)
	main.player.position = _middle(here)
	_empty()
	main.hunger.health = 100.0
	var boar = _new("boar", Vector2i(-2, 0))
	var brother = _new("boar", Vector2i(-6, 0))
	boar.pause = 0.0
	await _seconds(0.7)
	_check("a boar does not start a fight", boar.state == boar.VISIT and main.hunger.health == 100.0)
	boar.hit(1)
	_check("only the one that was hit is angry", boar.state == boar.ATTACK and brother.state != brother.ATTACK)
	await _seconds(1.6)
	_check("it charges", absf(main.hunger.health - 88.0) < 1.5)
	main.animals.remove_child(brother)
	brother.remove()
	await _seconds(7.0)
	_check("and calms down", boar.state != boar.ATTACK and boar.picture.offset.x == 0.0)
	_empty()
	main.hunger.health = 100.0
	boar = _new("boar", Vector2i(-2, 0))
	boar.hit(1)
	while boar.wait > 0.0:
		await physics_frame
	var from: Vector2 = boar.place
	main.player.position.y += 36
	await _seconds(1.0)
	_check("stepping aside is enough, it runs straight past her", main.hunger.health == 100.0 and boar.place.x > from.x + 60 and absf(boar.place.y - from.y) < 10)
	main.player.position = _middle(here)
	_empty()
	var ox = _new("ox", Vector2i(3, 0))
	ox.pause = 0.0
	await _seconds(3.5)
	_check("an ox only comes to look, but not too close", ox.state == ox.VISIT and ox.place.distance_to(main.player.position) < 60 and ox.place.distance_to(main.player.position) > 20)
	_empty()

	# Hunting.
	main.inventory.slots.fill(null)
	main.inventory.slots[0] = ["flint knife", 1]
	main.drops.list.clear()
	var pigs = _new("pig", Vector2i(2, 0))
	pigs.set_physics_process(false)
	main.breaker.target = {type = "pig", animal = pigs}
	main.breaker.hit()
	_check("a hit hurts it and it runs", pigs.damage == 2 and pigs.state == pigs.RUN)
	_check("and it squeals", pigs.voice.playing and pigs.voice.stream in Animal.SOUNDS.pig)
	for i in 3:
		main.breaker.target = {type = "pig", animal = pigs}
		main.breaker.hit()
	_check("then it leaves steaks", main.drops.list.any(func(drop): return drop.item == "steak") and main.animals.hunted.has(pigs.id))
	_check("and its hide", main.drops.list.filter(func(drop): return drop.item == "hide").size() == 1)
	_check("and cannot be hit again", main.animals.at(pigs.rect().get_center()) == null)
	await _seconds(0.8)
	_check("and is gone", main.animals.get_child_count() == 0)
	var squirrel = _new("squirrel", Vector2i(1, 0))
	_check("small ones without meat are left alone", main.animals.at(squirrel.rect().get_center()) == null)
	main.animals.hunted.clear()
	_empty()

	# Buckets.
	main.animals.shorn.clear()
	var milked = _new("cow", Vector2i(1, 0))
	milked.set_physics_process(false)
	main.inventory.slots[0] = ["copper bucket", 1]
	main.inventory_screen._select(0)
	main.breaker.aim = main.get_canvas_transform() * milked.rect().get_center()
	await _frames(2)
	main.breaker.interact()
	_check("a cow fills the bucket with milk", main.inventory.slots[0] == ["milk bucket", 1])
	main.inventory.slots[0] = ["copper bucket", 1]
	main.breaker.interact()
	_check("but not twice", main.inventory.slots[0] == ["copper bucket", 1])
	main.breaker.aim = main.get_canvas_transform() * _middle(here + Vector2i(0, 1))
	_empty()
	await _frames(2)
	main.breaker.interact()
	_check("there is no water on land", main.inventory.slots[0] == ["copper bucket", 1])

	# Not through things or into water.
	var pig = _new("pig", Vector2i(3, 3))
	for y in range(2, 5):
		for x in range(2, 5):
			if Vector2i(x, y) != Vector2i(3, 3):
				main.terrain.occupied[here + Vector2i(x, y)] = true
	for i in 300:
		pig.direction = Vector2.from_angle(i)
		pig._step(2.0)
	_check("things are in the way", pig._tile(pig.place) == here + Vector2i(3, 3))
	main.terrain.occupied.clear()
	var water := Vector2i(100, 100)
	while main.terrain.generator.get_tile(water.x, water.y).x != 2:
		water.x += 1
	main.player.position = _middle(water)
	main.terrain.load_now()
	_empty()
	await _frames(3)
	main.breaker.aim = main.get_canvas_transform() * _middle(water)
	await _frames(2)
	main.breaker.interact()
	_check("water fills the bucket", main.inventory.slots[0] == ["water bucket", 1])
	main.breaker.interact()
	_check("and is poured out again", main.inventory.slots[0] == ["copper bucket", 1])
	var shallow := water
	while main.terrain.generator.get_tile(shallow.x, shallow.y).x != 1:
		shallow.x -= 1
	main.player.position = _middle(shallow + Vector2i(12, 0))
	main.terrain.load_now()
	var lurker = main.animals._add("crocodile", shallow, main.animals.herds.keys()[0], Vector3i(1, 2, 3))
	lurker.set_physics_process(false)
	var walks := 0
	var stays := true
	for i in 60:
		lurker.state = lurker.REST
		lurker.left = 0.0
		lurker.pause = 9.0
		lurker._decide()
		if lurker.state == lurker.WALK:
			walks += 1
			stays = stays and lurker._is_water(lurker.goal)
	_check("a crocodile stays in the water", walks > 0 and stays)
	_empty()
	_check("only a duck goes on deep water", main.animals.can_go(water, Animal.KINDS.duck.swims) and not main.animals.can_go(water, Animal.KINDS.crocodile.swims) and not main.animals.can_go(water, -1))
	var duck = main.animals._add("duck", water, Vector2i(999, 999), Vector3i.ZERO)
	_check("where it swims", duck.on_water and duck.picture.texture == duck.DUCK_SWIM)

	# Wolves attack.
	main.player.position = _middle(here)
	main.terrain.load_now()
	await _frames(40)
	_empty()
	_check("none of them around the start", main.animals._is_near_start(main.terrain.generator.find_spawn() + Vector2i(39, 0)) and not main.animals._is_near_start(main.terrain.generator.find_spawn() + Vector2i(41, 0)))
	_check("slower than she is", Animal.CHASE < main.player.speed)
	var hunger = main.hunger
	hunger.value = 100.0
	hunger.health = 100.0
	var hunter = _new("wolf", Vector2i(4, 0))
	var friend = _new("wolf", Vector2i(8, 0))
	hunter.pause = 0.0
	await _seconds(0.5)
	_check("it stands still first, and the pack comes along", hunter.state == hunter.ATTACK and friend.state == friend.ATTACK and hunter.place.distance_to(_middle(here + Vector2i(4, 0))) < 1 and hunger.health == 100.0)
	await _seconds(2.5)
	_check("then it bites", hunger.health < 95.0 and hunger.health > 70.0 and main.inventory_screen.health_bar.value == hunger.health)
	hunger.unhurt = 9.0
	_check("two bites at once count as one", hunger.hurt(1) and not hunger.hurt(1))
	main.player.position += Vector2(0, 200)
	await _seconds(0.5)
	_check("it gives up when she is far away", hunter.state != hunter.ATTACK and hunter.pause > 5)
	main.player.position = _middle(here)
	_empty()
	var angry = _new("wolf", Vector2i(-3, 0))
	angry.pause = 100.0
	angry.hit(1)
	_check("hitting one makes it angry", angry.state == angry.ATTACK)
	var fire = main.crates.place(main.crates.snap(_middle(here + Vector2i(2, 2)), "campfire"), "campfire")
	fire.inventory.add("wood", 5)
	fire.since = main.terrain.clock
	await _seconds(0.5)
	_check("a burning campfire keeps it away", angry.state == angry.RUN)
	angry.pause = 0.0
	angry._rest()
	angry._decide()
	_check("also from starting again", angry.state != angry.ATTACK)
	main.crates.remove(fire)
	_empty()
	var outside = _new("wolf", Vector2i(1, 0))
	outside.set_physics_process(false)
	outside.place = _middle(here) + Vector2(32, 0)
	_check("nothing in between", not outside._is_fenced_off())
	main.terrain.occupied[here + Vector2i(1, 0)] = true
	_check("it does not bite through a fence", outside._is_fenced_off())
	main.terrain.occupied.clear()
	_empty()

	# Sounds.
	main.player.position = _middle(here)
	main.terrain.load_now()
	await _frames(40)
	_empty()
	var pack := [_new("wolf", Vector2i(3, 0)), _new("wolf", Vector2i(3, 1))]
	main.animals.last_call = -100000
	for member in pack:
		member.set_physics_process(false)
		member.pause = 0.0
		member._decide()
	_check("a pack that notices her howls once", pack.all(func(member): return member.state == member.ATTACK) and pack.filter(func(member): return member.voice.playing).size() == 1)
	_empty()
	var caller = _new("duck", Vector2i(2, 0))
	caller.quiet = 0.0
	await _seconds(0.1)
	_check("not right after another call", not caller.voice.playing and caller.quiet > 10)
	main.animals.last_call = -100000
	caller.quiet = 0.0
	await _seconds(0.1)
	_check("they call now and then", caller.voice.playing)
	main.room.home = here
	caller._physics_process(0.01)
	_check("not heard in a house", not caller.voice.playing)
	main.room.home = main.room.OUTSIDE
	_empty()

	# Saved.
	var gone: Vector3i = first[0][0]
	main.animals.hunted[gone] = main.terrain.clock + 500
	main.player.position = _middle(here)
	await _play()
	_check("shorn sheep are saved", main.animals.shorn.has(id) and main.animals.shorn.size() == 1)
	_check("a hunted animal does not come back at once", _all().size() == first.size() - 1 and not _all().any(func(entry): return entry[0] == gone))
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	_write('{"name":"A","seed":1,"shorn":[5,[1,2],[1,2,3,"x"],[1,2,3,9999999]]}')
	change_scene_to_file("res://main.tscn")
	await _frames(4)
	_check("damaged ones are left out", current_scene.animals.shorn.size() == 1 and current_scene.animals.shorn.values()[0] < 1300)

	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	DirAccess.remove_absolute(Worlds.current)
	DirAccess.remove_absolute(folder)
	print("failed: ", failed)
	quit(failed)


func _all() -> Array:
	var list: Array = main.animals.get_children().map(func(animal): return [animal.id, animal.kind, animal.home])
	list.sort()
	return list


# Out of the way, but not gone, or their chunks would be filled again.
func _empty() -> void:
	for animal in main.animals.get_children():
		main.animals.remove_child(animal)
		animal.remove()
	for chunk in main.animals.herds:
		main.animals.herds[chunk] = []


func _new(kind: String, offset: Vector2i) -> Node2D:
	var tile := here + offset
	return main.animals._add(kind, tile, Vector2i((Vector2(tile) / 32).floor()), Vector3i(1, 2, 3))


func _middle(tile: Vector2i) -> Vector2:
	return Vector2(tile) * 16 + Vector2(8, 8)


func _write(text: String) -> void:
	FileAccess.open(Worlds.current, FileAccess.WRITE).store_string(text)


func _play() -> void:
	change_scene_to_file("res://menu/main_menu.tscn")
	await _frames(3)
	change_scene_to_file("res://main.tscn")
	await _frames(30)
	main = current_scene


func _seconds(time: float) -> void:
	await create_timer(time).timeout


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
