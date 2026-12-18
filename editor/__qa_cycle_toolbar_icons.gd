extends SceneTree

var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)

func run() -> void:
	root.size = Vector2i(1120, 700)
	var welcome := FileAccess.open("user://welcome-v1", FileAccess.WRITE)
	welcome.store_string("1")
	welcome.close()
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	await process_frame
	var rename := ui.find_child("RenameNamedCycleButton", true, false) as Button
	var load_button := ui.find_child("LoadNamedCycleButton", true, false) as Button
	var save_button := ui.find_child("SaveNamedCycleButton", true, false) as Button
	var remove := ui.find_child("RemoveKeyButton", true, false) as Button
	check(is_instance_valid(rename) and rename.icon == ui.pencil_button.icon and rename.text.is_empty(), "timeline rename shares the Drawing pencil glyph")
	check(is_instance_valid(load_button) and is_instance_valid(save_button) and load_button.icon != save_button.icon, "load and save each have their directional folder icon")
	check(load_button.icon.get_size() == save_button.icon.get_size() and load_button.get_theme_constant("icon_max_width") == save_button.get_theme_constant("icon_max_width"), "load/save icon sizes match")
	check(load_button.theme_type_variation == save_button.theme_type_variation and load_button.size == save_button.size, "load/save button palette, shape and size match")
	check(is_instance_valid(remove) and remove.icon == ui.icons.trash and not remove.accessibility_name.is_empty(), "trash icon remains an accessible remove-key button")
	for workspace_tab in ui.workspace_tabs:
		check(workspace_tab.icon == null and workspace_tab.theme_type_variation == &"Workspace", "workspace tabs stay text-only and keep their distinct styling")
	for lang in ["es", "en"]:
		ui.set_language(lang)
		await process_frame
		await process_frame
		check(ui.ui_root.get_combined_minimum_size().x <= 1120, lang + " timeline fits at 1120")
	print("CYCLE_ICONS " + JSON.stringify({"checks":checks,"failures":failures}))
	quit(int(not failures.is_empty()))
