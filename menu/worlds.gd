extends Control

const GAME := "res://main.tscn"
const Generator := preload("res://world/world_generator.gd")

static var folder := "user://worlds"  # one file per world
static var current := ""  # file of the world being played

@onready var list: ItemList = $Center/Items/List
@onready var name_input: LineEdit = $Center/Items/New/Name
@onready var create_button: Button = $Center/Items/New/Create
@onready var play_button: Button = $Center/Items/Actions/Play
@onready var delete_button: Button = $Center/Items/Actions/Delete
@onready var confirm: ConfirmationDialog = $Confirm


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	_refresh()
	if list.item_count > 0:
		list.grab_focus()
	else:
		name_input.grab_focus()


func _refresh(select := 0) -> void:
	list.clear()
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == "tmp":
			continue  # left by a save that was cut off, the world itself is next to it
		var path := folder.path_join(file)
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		# A damaged file is listed by its file name, so it can still be seen and deleted.
		var world_name: String = str(data.name) if data is Dictionary and data.has("name") else file
		list.set_item_metadata(list.add_item(world_name), path)
	if list.item_count > 0:
		list.select(clampi(select, 0, list.item_count - 1))
		list.ensure_current_is_visible()
	play_button.disabled = list.item_count == 0
	delete_button.disabled = list.item_count == 0


func _selected() -> int:
	return list.get_selected_items()[0]


func _on_name_changed(text: String) -> void:
	create_button.disabled = text.strip_edges().is_empty()


func _on_create(_text := "") -> void:
	var world_name := name_input.text.strip_edges()
	if world_name.is_empty():
		return
	var id := int(Time.get_unix_time_from_system() * 1000)
	while FileAccess.file_exists(folder.path_join("%d.json" % id)):
		id += 1
	var file := FileAccess.open(folder.path_join("%d.json" % id), FileAccess.WRITE)
	if file == null:
		OS.alert("The world could not be saved: " + error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({"name": world_name, "seed": randi(), "shape": Generator.NEWEST_SHAPE}))
	file.close()
	name_input.clear()
	create_button.disabled = true
	_refresh(list.item_count)
	list.grab_focus()


func _on_play(_index := 0) -> void:
	current = list.get_item_metadata(_selected())
	get_tree().change_scene_to_file(GAME)


func _on_delete() -> void:
	confirm.dialog_text = "Delete \"%s\"?\nThis can't be undone." % list.get_item_text(_selected())
	confirm.popup_centered()
	confirm.get_cancel_button().grab_focus()


func _on_delete_confirmed() -> void:
	var index := _selected()
	var error := DirAccess.remove_absolute(list.get_item_metadata(index))
	if error != OK:
		OS.alert("The world could not be deleted: " + error_string(error))
	_refresh(index)


func _on_back() -> void:
	get_tree().change_scene_to_file("res://menu/main_menu.tscn")
