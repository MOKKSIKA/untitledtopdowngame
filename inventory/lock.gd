extends Control
## Covers a slot that is not bought yet. When it is, the lock shakes and charges up, then breaks open with a small boom.
## Everything is drawn in pixels of the picture, so it stays sharp.

const PICTURE := preload("res://assets/sprites/ui/inventory/inventory.png")
const SCALE := 4
const SLOT := Rect2(125, 39, 24, 24)
const FRAMES := [Rect2(156, 42, 8, 14), Rect2(167, 42, 8, 14), Rect2(178, 42, 8, 14)]  # closed to open
const FRAME_STARTS := [0.0, 0.45, 0.75]  # part of the charging
const PLACE := Vector2(8, 4)  # of the lock in the slot
const SHACKLE := Rect2(193, 40, 8, 8)
const SHACKLE_PLACE := Vector2(8, 4)
const SHACKLE_SPEED := Vector2(-20, -38)
const BODY := Rect2(193, 49, 8, 7)
const BODY_PLACE := Vector2(8, 11)
const MIDDLE := Vector2(12, 12)
const INSIDE := Rect2(3, 4, 18, 16)
const PRY_START := 0.8  # part of the charging, from here on the shackle is pulled up and to the left
const PRY := Vector2(-3, -2)  # pixels, how far until it breaks
const CHARGE_TIME := 1.3  # seconds
const BOOM_TIME := 0.6
const SHAKE := 2.2  # pixels, at the end of the charging
const BRIGHT := Color(1.5, 1.35, 2.6)  # turns the gold pale without losing its shading
const GOLD := Color(0.94, 0.73, 0.22)
const STEEL := Color(0.76, 0.86, 0.9)
const SPARKS := 7  # pulled in while charging
const BITS := 12  # thrown out by the boom
const GRAVITY := 70.0

var time := 0.0  # since the charging started, less than 0 while waiting for it
var bits: Array[Vector2] = []  # speeds


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)


func is_opening() -> bool:
	return is_processing()


func open(delay: float) -> void:
	time = -delay
	bits.clear()
	for i in BITS:
		bits.append(Vector2.from_angle(TAU * (i + randf()) / BITS) * randf_range(18, 42) - Vector2(0, 12))
	z_index = 2  # the pieces fly over other slots
	show()
	set_process(true)


func _process(delta: float) -> void:
	time += delta
	if time >= CHARGE_TIME + BOOM_TIME:
		hide()
		z_index = 0
		set_process(false)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(SCALE, SCALE))
	if time < CHARGE_TIME:
		_draw_charging(clampf(time / CHARGE_TIME, 0.0, 1.0))
	else:
		_draw_boom(time - CHARGE_TIME)


func _draw_charging(part: float) -> void:
	draw_texture_rect_region(PICTURE, Rect2(Vector2.ZERO, SLOT.size), SLOT)
	var power := part * part  # slow at first, wild at the end
	var beat := 0.75 + 0.25 * sin(time * (10.0 + 30.0 * part))
	draw_rect(INSIDE, Color(GOLD, 0.45 * power * beat))
	for i in SPARKS if part > 0.0 else 0:
		var way := fposmod(float(i) * 0.37 + time * (0.8 + 1.6 * part), 1.0)
		_draw_pixel(MIDDLE + Vector2.from_angle(i * 2.4) * lerpf(11.0, 3.0, way), Color(GOLD.lerp(Color.WHITE, way), power * way))
	var frame := 0
	for i in FRAMES.size():
		if part >= FRAME_STARTS[i]:
			frame = i
	var swing := time * 24.0 + time * time * 28.0  # faster and faster
	var shake := Vector2(sin(swing), 0.5 * sin(swing * 1.7)) * SHAKE * power if part > 0.0 else Vector2.ZERO
	if part > 0.0 and part < 0.6:
		shake.x += 0.6 * sin(swing)  # so that it trembles from the start
	var glow := Color.WHITE.lerp(BRIGHT, power * beat)
	if part < PRY_START:
		draw_texture_rect_region(PICTURE, Rect2(PLACE + shake.round(), FRAMES[frame].size), FRAMES[frame], glow)
		return
	var pry := (part - PRY_START) / (1.0 - PRY_START)
	_draw_shackle(SHACKLE_PLACE + (shake + Vector2(0, PRY.y * pry)).round(), PRY.x * pry, glow)
	draw_texture_rect_region(PICTURE, Rect2(BODY_PLACE + shake.round(), BODY.size), BODY, glow)


func _draw_boom(since: float) -> void:
	var part := clampf(since / BOOM_TIME, 0.0, 1.0)
	var fade := 1.0 - part * part
	draw_rect(INSIDE, Color(1, 0.96, 0.82, maxf(0.0, 1.0 - since / 0.18)))
	var radius := lerpf(4.0, 17.0, ease(part, 0.35))
	for i in 28:
		_draw_pixel(MIDDLE + Vector2.from_angle(TAU * i / 28) * radius, Color(GOLD.lerp(Color.WHITE, fade * 0.5), (1.0 - part) * 0.9))
	for i in bits.size():
		_draw_pixel(MIDDLE + _fly(bits[i], since), Color(GOLD if i % 3 else STEEL, fade))
	_draw_shackle(SHACKLE_PLACE + Vector2(0, PRY.y) + _fly(SHACKLE_SPEED, since), PRY.x * (1.0 + part), Color(1, 1, 1, fade))
	draw_texture_rect_region(PICTURE, Rect2(BODY_PLACE + _fly(Vector2(5, -8), since), BODY.size), BODY, Color(1, 1, 1, fade))


# Leans over by moving each row of pixels, the top one the most. Turning the picture would blur its pixels.
func _draw_shackle(place: Vector2, lean: float, color: Color) -> void:
	var rows := int(SHACKLE.size.y)
	for row in rows:
		var part := Rect2(SHACKLE.position + Vector2(0, row), Vector2(SHACKLE.size.x, 1))
		var shift := Vector2(roundf(lean * (rows - 1 - row) / (rows - 1)), row)
		draw_texture_rect_region(PICTURE, Rect2(place + shift, part.size), part, color)


func _fly(speed: Vector2, since: float) -> Vector2:
	return (speed * since + Vector2(0, GRAVITY * since * since)).round()


func _draw_pixel(place: Vector2, color: Color) -> void:
	draw_rect(Rect2(place.round(), Vector2.ONE), color)
