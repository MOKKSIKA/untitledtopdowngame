extends CanvasLayer
## What can be built with a blueprint: pictures in a row at the bottom, to scroll through.
## Its groups are tabs on the right, and the row appears once one is chosen. The primitive one starts with the workbenches.

const SLOT := Rect2i(52, 4, 24, 24)  # in hotbar.png
const CARD := Vector2(244, 216)
const PICTURE := 92.0
const TAB := Vector2(280, 84)
const MARGIN := 18
const SMALL := preload("res://menu/small_font.tres")  # the other one has its lines too close for this size
const SCROLL := 126  # pixels per step of the wheel

var item := ""  # the blueprint
var groups := {}  # blueprint -> group that was open last
var normal: StyleBox
var picked: StyleBox

@onready var row: HBoxContainer = %Row
@onready var strip: PanelContainer = %Strip
@onready var tabs: VBoxContainer = %Tabs
@onready var main := get_parent()


func open(blueprint: String) -> void:
	if not normal:
		var screen: CanvasLayer = main.inventory_screen
		strip.add_theme_stylebox_override("panel", screen._enlarged(screen.BACK))
		normal = screen._enlarged(SLOT)
		picked = screen._enlarged(screen.SELECTED)
		for style in [normal, picked]:
			style.set_content_margin_all(MARGIN)
	item = blueprint
	var choices: Array = main.builder.BLUEPRINTS[item]
	if item == main.builder.PRIMITIVE and not groups.has(item):
		groups[item] = choices[0]
	_clear(tabs)
	for group in choices:
		var tab := _new_button(TAB, group == groups.get(item))
		tab.name = group
		tab.text = group
		tab.pressed.connect(_on_tab.bind(group))
		tabs.add_child(tab)
	_fill()
	main.inventory_screen.say("")  # would show behind it
	show()


func _process(_delta: float) -> void:
	if visible and main.inventory_screen.selected_item() != item:
		hide()


# _input, so that E and Esc close this before the inventory and the pause menu get them.
func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("inventory") or event.is_action_pressed("ui_cancel")):
		hide()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event is not InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		hide()
	elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
		%Scroll.scroll_horizontal -= SCROLL
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		%Scroll.scroll_horizontal += SCROLL
	else:
		return
	get_viewport().set_input_as_handled()  # the wheel would change the slot of the hotbar


func _on_tab(group: String) -> void:
	groups[item] = group
	for tab in tabs.get_children():
		_set_style(tab, tab.name == group)
	_fill()


func _fill() -> void:
	strip.visible = groups.has(item)
	_clear(row)
	if not groups.has(item):
		return
	%Scroll.scroll_horizontal = 0
	for what in main.builder.GROUPS[groups[item]]:
		row.add_child(_new_card(what))


func _new_card(what: String) -> Button:
	var card := _new_button(CARD, what == main.builder.chosen.get(item))
	card.name = what
	card.pressed.connect(_on_card.bind(what))
	var parts := VBoxContainer.new()
	parts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	parts.add_theme_constant_override("separation", 0)
	var picture := TextureRect.new()
	picture.texture = main.builder.picture_of(what)
	picture.custom_minimum_size.y = PICTURE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parts.add_child(picture)
	parts.add_child(_new_label(what.capitalize(), true))
	var cost: Dictionary = main.builder.COSTS[what]
	for part in cost:
		parts.add_child(_new_label(main.inventory.describe({part: cost[part]}), main.inventory.can_pay({part: cost[part]})))
	card.add_child(parts)
	return card


func _on_card(what: String) -> void:
	main.builder.choose(what)
	hide()


func _new_label(text: String, enough: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_font_override("font", SMALL)
	label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8) if enough else Color(0.95, 0.5, 0.45))
	return label


func _new_button(big: Vector2, is_picked: bool) -> Button:
	var button := Button.new()
	button.custom_minimum_size = big
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 20)
	_set_style(button, is_picked)
	return button


func _set_style(button: Button, is_picked: bool) -> void:
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, picked if is_picked else normal)


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
