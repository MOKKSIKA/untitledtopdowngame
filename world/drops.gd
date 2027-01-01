extends Node2D
## Items lying in the world. They hover over the ground, slide together into stacks,
## and fly to the player when she comes close.

const Inventory := preload("res://inventory/inventory.gd")
const PULL := 28.0  # pixels from her feet, items start flying to her
const TAKE := 6.0
const FLY_SPEED := 110.0  # faster than she walks
const AWAKE := 260.0  # items further away are off the screen and stand still
const HOP_TIME := 0.8  # seconds from where it was dropped to where it lands
const HOP_HEIGHT := 6.0
const STACK_RANGE := 28.0  # pixels, the same items this close slide together
const SLIDE_SPEED := 22.0
const SEARCH_TIME := 0.3  # seconds between looking for a stack to join
const PILE := [Vector2(0, 0), Vector2(2, -1), Vector2(-1, -2)]  # where the pictures of a stack are
const HOVER := 3.0  # pixels over the ground
const HOVER_SWAY := 1.5
const HOVER_TIME := 1.6  # seconds up and down
const ICON := 16  # pixels
const SIZE := 0.5  # compared to the item pictures
const SHADOW := Vector2i(3, 1)

var list: Array[Dictionary] = []  # see _add. The amount is 0 once it is gone.
var gained := {item = "", amount = 0, time = 0.0}  # adds up what is collected in quick succession

@onready var main := get_parent()


## Scatters items one by one, for something that broke.
func scatter(item: String, amount: int, from: Vector2) -> void:
	for i in amount:
		_scatter_stack(item, 1, from)


## Scatters whole stacks, for what was in a crate.
func spill(slots: Array, from: Vector2) -> void:
	for slot in slots:
		if slot:
			_scatter_stack(slot[0], slot[1], from)


func _scatter_stack(item: String, amount: int, from: Vector2) -> void:
	var place := from + Vector2(randf_range(-12, 12), randf_range(1, 8))
	_add(item, amount, from, main.room.keep_in(place) if main.room.is_inside() else place, false, main.room.home)


## Puts items next to the player. She only collects them again after walking away from them.
func throw(item: String, amount: int) -> void:
	for drop in list:
		if drop.thrown and drop.home == main.room.home and drop.item == item and drop.amount + amount <= main.inventory.stack_size(item):
			drop.amount += amount
			return
	var feet: Vector2 = main.player.position
	var side := 1.0 if randf() < 0.5 else -1.0
	var place := feet + Vector2(side * randf_range(12, 18), randf_range(-3, 5))
	_add(item, amount, feet, main.room.keep_in(place) if main.room.is_inside() else place, true, main.room.home)


## Moves items out in front of a new building, given in tiles. Nobody could reach them inside.
func clear_area(tiles: Rect2) -> void:
	var area := Rect2(tiles.position * main.terrain.TILE, tiles.size * main.terrain.TILE).grow(4)
	for drop in list:
		if drop.home == main.room.OUTSIDE and area.has_point(drop.place):
			drop.from = drop.place
			drop.place.y = area.end.y + 4
			drop.age = 0.0


## A house was moved.
func move_home(from: Vector2i, to: Vector2i, way: Vector2) -> void:
	for drop in list:
		if drop.home == from:
			drop.home = to
			drop.from += way
			drop.place += way


func to_data() -> Array:
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	return list.map(func(drop):
		var entry := [drop.item, drop.amount, fposmod(drop.place.x, size), fposmod(drop.place.y, size), int(drop.thrown)]
		return entry if drop.home == main.room.OUTSIDE else entry + [drop.home.x + drop.home.y * main.terrain.Generator.SIZE])


func load_data(data: Variant) -> void:
	if data is not Array:
		return
	for entry in data:
		if entry is Array and entry.size() in [5, 6]:
			entry[0] = Inventory.RENAMED.get(entry[0], entry[0])
		if entry is Array and entry.size() in [5, 6] and entry[0] is String and Inventory.ITEMS.has(entry[0]) and entry.slice(1).all(func(part): return part is float) and entry[1] >= 1:
			var place := Vector2(entry[2], entry[3])
			var home: Vector2i = main._tile(entry[5]) if entry.size() == 6 else main.room.OUTSIDE
			if not main.terrain.buildings.has(home):
				home = main.room.OUTSIDE
			_add(entry[0], mini(int(entry[1]), Inventory.STACK), place, place, entry[4] == 1.0, home)
			list[-1].age = HOP_TIME


func _process(delta: float) -> void:
	gained.time += delta
	var size := float(main.terrain.Generator.SIZE * main.terrain.TILE)
	var feet: Vector2 = main.player.position
	for drop in list.duplicate():
		if drop.amount == 0:
			continue  # joined another one this frame
		drop.node.visible = drop.home == main.room.home
		drop.shadow.visible = drop.node.visible
		if not drop.node.visible:
			continue
		drop.age += delta
		# The world repeats: show it on her side of the edge.
		var around: Vector2 = ((drop.place - feet) / size).round() * size
		drop.place -= around
		drop.from -= around
		if drop.age > HOP_TIME + delta and feet.distance_to(drop.place) > AWAKE:
			continue
		if drop.age >= HOP_TIME:
			if not _come_to(drop, feet, delta):
				_slide_together(drop, delta)
		if drop.amount > 0:
			_show(drop)


# Whether it is on its way to the player.
func _come_to(drop: Dictionary, feet: Vector2, delta: float) -> bool:
	var distance := feet.distance_to(drop.place)
	if distance > PULL:
		drop.thrown = false
		drop.told = false
		return false
	if drop.thrown:
		return false
	if not main.inventory.has_room(drop.item):
		if not drop.told:
			main.inventory_screen.say("No room for " + drop.item)
			drop.told = true
		return false
	if distance > TAKE:
		drop.place = drop.place.move_toward(feet, FLY_SPEED * delta)
	else:
		_take(drop)
	return true


func _slide_together(drop: Dictionary, delta: float) -> void:
	drop.search -= delta
	if drop.search <= 0.0:
		drop.search = SEARCH_TIME
		drop.partner = _nearest(drop)
	var other: Dictionary = drop.partner
	if other.is_empty() or not _can_join(drop, other):
		return
	drop.place = drop.place.move_toward(other.place, SLIDE_SPEED * delta)
	if drop.place.distance_to(other.place) < 1.0:
		other.amount += drop.amount
		drop.amount = 0
		remove(drop)


func _nearest(drop: Dictionary) -> Dictionary:
	var best := {}
	var closest := STACK_RANGE
	for other in list:
		if _can_join(drop, other):
			var distance: float = drop.place.distance_to(other.place)
			if distance < closest:
				closest = distance
				best = other
	return best


func _can_join(drop: Dictionary, other: Dictionary) -> bool:
	return other.item == drop.item and other.node != drop.node and other.amount > 0 and other.age >= HOP_TIME \
			and other.thrown == drop.thrown and other.home == drop.home and drop.amount + other.amount <= main.inventory.stack_size(drop.item)


func _take(drop: Dictionary) -> void:
	if gained.item != drop.item or gained.time > 1.0:
		gained.item = drop.item
		gained.amount = 0
	gained.time = 0.0
	while drop.amount > 0 and main.inventory.add(drop.item):
		drop.amount -= 1
		gained.amount += 1
	main.inventory_screen.say("+%d %s" % [gained.amount, drop.item])
	if drop.amount == 0:
		remove(drop)


func remove(drop: Dictionary) -> void:
	list.erase(drop)
	drop.node.queue_free()
	drop.shadow.queue_free()


func _add(item: String, amount: int, from: Vector2, place: Vector2, thrown := false, home := Vector2i(-1, -1)) -> void:
	var node := Node2D.new()  # stands on the ground, so it is sorted like everything else
	var picture := Sprite2D.new()
	picture.texture = Inventory.ITEMS[item]
	if picture.texture.get_width() > ICON:  # those of workbenches, and salt borrows the one of its rock
		var image := picture.texture.get_image()
		var small := Vector2i((Vector2(image.get_size()) * ICON / maxi(image.get_width(), image.get_height())).round())
		image.resize(small.x, small.y, Image.INTERPOLATE_NEAREST)
		picture.texture = ImageTexture.create_from_image(image)
	picture.scale = Vector2(SIZE, SIZE)
	node.add_child(picture)
	add_child(node)
	list.append({item = item, amount = amount, from = from, place = place, age = 0.0, thrown = thrown, home = home, told = false, partner = {}, search = randf() * SEARCH_TIME,
			sway = randf() * TAU, node = node, shadow = main.terrain.shadows.add_spot(SHADOW)})
	_show(list[-1])


func _show(drop: Dictionary) -> void:
	var hop := minf(drop.age / HOP_TIME, 1.0)
	var ground: Vector2 = drop.from.lerp(drop.place, ease(hop, 0.5)).round()  # comes to rest gently
	var height := HOVER + HOVER_SWAY * sin(drop.age * TAU / HOVER_TIME + drop.sway) + HOP_HEIGHT * sin(hop * PI)
	var pictures: int = drop.node.get_child_count()
	var wanted := mini(drop.amount, PILE.size())
	if pictures < wanted:
		drop.node.add_child(drop.node.get_child(0).duplicate())  # one per frame is quick enough
	elif pictures > wanted:
		drop.node.get_child(-1).free()
	drop.node.position = ground
	drop.shadow.position = ground
	for i in drop.node.get_child_count():
		var picture: Sprite2D = drop.node.get_child(i)
		picture.position = PILE[i] - Vector2(0, roundf(height) + picture.texture.get_height() * SIZE / 2)
