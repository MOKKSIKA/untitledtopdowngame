# Run: godot --headless --path . --script res://tests/shake_test.gd
extends SceneTree

const Objects := preload("res://world/objects.gd")
const FRAME := 1.0 / 60

var failed := 0
var layer: Objects


func _initialize() -> void:
	layer = Objects.new()
	layer.tile_set = load("res://world/object_tiles.tres")
	root.add_child(layer)
	var bush := Vector2i(10, 10)
	var roots := layer.map_to_local(bush) + Vector2(0, 5)

	for source in Objects.SHRUBS:
		var plant: String = layer.tile_set.get_source(source).resource_name
		layer.set_cell(bush, source, Vector2i(0, 0))
		_walk(roots + Vector2(-30, 0), roots + Vector2(-15, 0))
		_check(plant + " is still before she touches it", layer.shaking.is_empty())
		_walk(roots + Vector2(-15, 0), roots)
		var leaves := layer.get_children().filter(func(child): return child is CPUParticles2D)
		_check(plant + " shakes and drops leaves once", layer.shaking.has(bush) and leaves.size() == 1 and leaves[0].emission_points.size() > 10)
		_check(plant + " leans", absf(layer.shaking[bush].material.get_shader_parameter("bend")) > 0.1)
		for i in 60:
			layer.shake_near(roots, FRAME)
		_check(plant + " settles while she stands in it", layer.shaking.is_empty())
		for leaf in leaves:
			leaf.free()
		_walk(roots + Vector2(0, -20), roots + Vector2(0, -12))
		_check(plant + " ignores her passing behind it", layer.shaking.is_empty())

	for source in layer.tile_set.get_source_count():
		if source not in Objects.SHRUBS:
			layer.set_cell(bush, source, layer.tile_set.get_source(source).get_tile_id(0))
			_walk(roots + Vector2(-8, 0), roots + Vector2(8, 0))
	_check("trees and rocks do not shake", layer.shaking.is_empty() and layer.get_child_count() == 0)

	# The game itself makes it happen, and the leaves clean up after themselves.
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var world: Node2D = current_scene.get_node("World")
	var chunk := Vector2i((world.target.position / world.CHUNK_PIXELS).floor())
	var objects: Objects = world.shown[chunk].get_node("Objects")
	var cell := objects.local_to_map(world.target.position - world.shown[chunk].position)
	objects.set_cell(cell, 6, Vector2i(0, 0))
	var spot: Vector2 = world.shown[chunk].position + objects.roots(cell)
	world.target.position = spot - Vector2(1, 0)
	await process_frame
	await process_frame
	world.target.position = spot
	await process_frame
	await process_frame
	_check("works in the game", objects.shaking.has(cell))
	_check("and is heard", current_scene.terrain.rustle.stream in current_scene.terrain.RUSTLES)
	var before := objects.get_child_count()
	await create_timer(2.5).timeout
	_check("leaves are removed afterwards", before > 0 and objects.get_child_count() < before)
	print("failed: ", failed)
	quit(failed)


func _walk(from: Vector2, to: Vector2) -> void:
	layer.last_feet = from
	var feet := from
	while feet != to:
		feet = feet.move_toward(to, 1.0)
		layer.shake_near(feet, FRAME)


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
