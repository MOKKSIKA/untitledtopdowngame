extends Node2D
## What she planned with a blueprint without having the materials. Plans are see-through and in nobody's way.
## A right click pays for one and builds it, a left click takes it away.

const LOOK := Color(1, 1, 1, 0.45)

var pointed: Plan  # under the mouse

@onready var main := get_parent()


class Plan extends Node2D:
	var what: String  # see COSTS in builder.gd
	var home: Vector2i  # tile of the house it is in, see room.gd
	var sheet: bool  # whether it took a primitive blueprint
	var picture := Sprite2D.new()


## foot is the middle of its foot, or of its front tile for a house.
func add(what: String, foot: Vector2, home: Vector2i, sheet: bool) -> void:
	var plan := Plan.new()
	plan.what = what
	plan.position = foot
	plan.home = home
	plan.sheet = sheet
	plan.modulate = LOOK
	if main.builder.house(what) < 0:
		main.crates.Crate.show_picture(plan.picture, what)
	else:
		main.terrain.show_building(plan.picture, main.builder.house(what), Vector2i((foot / main.terrain.TILE).floor()))
		plan.picture.position -= foot
	plan.add_child(plan.picture)
	add_child(plan)
	_update(plan)


## Takes away what is in the way of something new.
func clear(area: Rect2) -> void:
	for plan: Plan in get_children():
		if plan.home == main.room.home and main.builder.area_of(plan.what, plan.position).grow(-1).intersects(area):
			remove(plan)


## Gives back the primitive blueprint it took.
func remove(plan: Plan) -> void:
	if plan.sheet and not main.inventory.add(main.builder.PRIMITIVE):
		main.drops.scatter(main.builder.PRIMITIVE, 1, plan.position)
	_forget(plan)


func finish(plan: Plan) -> void:
	var cost: Dictionary = main.builder.COSTS[plan.what]
	if not main.inventory.can_pay(cost):
		main.inventory_screen.say("Needs " + main.inventory.describe(cost))
	elif not main.builder.has_room(plan.what, plan.position):
		main.builder.say_no_room(plan.what, plan.position)
	else:
		main.inventory.pay(cost)
		_forget(plan)
		main.builder.put_up(plan.what, plan.position)


## A house was moved.
func move_home(from: Vector2i, to: Vector2i, way: Vector2) -> void:
	for plan: Plan in get_children():
		if plan.home == from:
			plan.home = to
			plan.position += way


func to_data() -> Array:
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	return get_children().map(func(plan):
		var home: int = -1 if plan.home == main.room.OUTSIDE else plan.home.x + plan.home.y * main.terrain.Generator.SIZE
		return [plan.what, fposmod(plan.position.x, size), fposmod(plan.position.y, size), home, int(plan.sheet)])


func load_data(data: Variant, is_old := false) -> void:
	if data is not Array:
		return
	for entry in data:
		if entry is Array and entry.size() == 5 and entry[0] is String and main.builder.COSTS.has(entry[0]) and entry.slice(1).all(func(part): return part is float):
			var home: Vector2i = main._tile(entry[3]) if entry[3] >= 0 else main.room.OUTSIDE
			if home == main.room.OUTSIDE or main.terrain.buildings.has(home):
				var shift: float = main.crates.to_line(entry[0]) if is_old and main.builder.house(entry[0]) < 0 else 0.0
				add(entry[0], Vector2(entry[1] + shift, entry[2]), home, entry[4] == 1.0)


# After builder.gd, so a click that puts a plan down does not take it away again.
func _process(_delta: float) -> void:
	for plan: Plan in get_children():
		_update(plan)
	var builder: Node2D = main.builder
	var plans_more: bool = builder.BLUEPRINTS.has(builder.item)
	var busy: bool = main.is_screen_open() or main.inventory_screen.is_on_hotbar(main.breaker.aim) or not main.breaker.target.is_empty() \
			or builder.moving or builder.pointed or (builder.visible and not plans_more)
	var before := pointed
	pointed = null if busy else _at(get_canvas_transform().affine_inverse() * main.breaker.aim)
	if pointed == null:
		return
	if Input.is_action_just_pressed("hit"):
		if not plans_more:
			remove(pointed)
	elif pointed != before:
		var needs: String = main.inventory.describe(main.builder.COSTS[pointed.what])
		main.inventory_screen.say(needs + ". Right-click to build it" + ("" if plans_more else ", left-click to remove it"))


# Before builder.gd and breaker.gd, which are above it in the tree.
func _unhandled_input(event: InputEvent) -> void:
	if pointed and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and not main.is_screen_open():
		finish(pointed)
		get_viewport().set_input_as_handled()


func _at(point: Vector2) -> Plan:
	var best: Plan = null
	for plan: Plan in get_children():
		if plan.home == main.room.home and plan.position.distance_to(main.player.position) < main.builder.REACH and _covers(plan, point):
			if best == null or plan.position.y > best.position.y:
				best = plan
	return best


func _covers(plan: Plan, point: Vector2) -> bool:
	if main.builder.house(plan.what) >= 0:
		return plan.picture.is_pixel_opaque(plan.picture.to_local(point))
	var rect: Rect2 = main.crates.Crate.KINDS[plan.what].rect
	return rect.has_point(point - plan.position)


func _forget(plan: Plan) -> void:
	if pointed == plan:
		pointed = null
	remove_child(plan)
	plan.queue_free()


func _update(plan: Plan) -> void:
	# The world repeats: show it on her side of the edge.
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	var around: Vector2 = ((plan.position - main.player.position) / size).round() * size
	if around:
		plan.position -= around
	plan.visible = plan.home == main.room.home
