# Run: godot --headless --path . --script res://tests/fade_test.gd
extends SceneTree

const Objects := preload("res://world/objects.gd")
const BIG_OAK := Vector2i(18, 0)  # 5x6 tiles, in source 1

var failed := 0
var layer: Objects


func _initialize() -> void:
	layer = Objects.new()
	layer.tile_set = load("res://world/object_tiles.tres")
	root.add_child(layer)
	var tree := Vector2i(10, 10)
	var trunk := Vector2(10.5, 11) * 16  # where the trunk touches the ground
	layer.set_cell(tree, 1, BIG_OAK)

	_stand(trunk + Vector2(0, -40))
	_check("behind the leaves: see-through", layer.opacity.get(tree, 1.0) == Objects.OPACITY)
	_stand(trunk + Vector2(0, 10))
	_check("in front: fully visible again", layer.opacity.is_empty())
	_stand(trunk + Vector2(25, -3))
	_check("beside the trunk, under no leaves: visible", layer.opacity.is_empty())
	_stand(trunk + Vector2(80, -40))
	_check("next to the tree: visible", layer.opacity.is_empty())

	layer.set_cell(tree + Vector2i(1, 2), 1, BIG_OAK)
	_stand(trunk + Vector2(0, -40))
	_check("two trees in front: both see-through", layer.opacity.size() == 2)

	_stand(trunk + Vector2(0, 100))
	layer.fade_over(trunk + Vector2(0, -40), 0.05)
	_check("fades gradually", layer.opacity[tree] > Objects.OPACITY and layer.opacity[tree] < 1.0)

	# In the game: a tree in the chunk below still fades when the player stands in the chunk above.
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var world: Node2D = current_scene.get_node("World")
	var chunk: Vector2i = Vector2i((world.target.position / world.CHUNK_PIXELS).floor())
	var below: Node2D = world.shown[chunk + Vector2i.DOWN]
	var objects: Objects = below.get_node_or_null("Objects")
	if objects == null:
		objects = Objects.new()
		objects.name = "Objects"
		objects.tile_set = layer.tile_set
		below.add_child(objects)
	objects.set_cell(Vector2i(16, 0), 1, BIG_OAK)
	world.target.position = below.position + Vector2(16.5 * 16, -20)
	for i in 60:
		await process_frame
	_check("works across chunk borders", objects.opacity.has(Vector2i(16, 0)))
	print("failed: ", failed)
	quit(failed)


func _stand(feet: Vector2) -> void:
	for i in 30:
		layer.fade_over(feet, 0.05)


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)
