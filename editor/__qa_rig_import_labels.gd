extends SceneTree
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)

func latest_window(node: Node, cls: String) -> Window:
	var children := node.get_children()
	children.reverse()
	for child in children:
		if child.is_class(cls):
			return child
	return null

func run() -> void:
	root.size = Vector2i(1120, 700)
	var welcome := FileAccess.open("user://welcome-v1", FileAccess.WRITE)
	welcome.store_string("1")
	welcome.close()
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var one = ui.find_child("ImportSinglePart",true,false)
	var split = ui.find_child("ImportSeparatedParts",true,false)
	var remove = ui.find_child("RemoveSelectedPart",true,false)
	check(one.text == "Agregar" and "una sola pieza" in one.tooltip_text, "single-part control explains result")
	check(split.text == "Plancha" and "transparencia" in split.tooltip_text, "split control explains transparent gaps")
	check(remove.text == "Quitar" and "No borra" in remove.tooltip_text, "remove says exactly what is affected")
	var copy: String = ui.m.save_json()
	one.pressed.emit()
	await process_frame
	var dialog := latest_window(ui,"FileDialog")
	check(is_instance_valid(dialog) and dialog.title == "Agregar una pieza desde un PNG", "add opens correct file picker")
	if is_instance_valid(dialog):
		dialog.queue_free()
	await process_frame
	split.pressed.emit()
	await process_frame
	dialog = latest_window(ui,"FileDialog")
	check(is_instance_valid(dialog) and dialog.title == "Separar piezas de un PNG con fondo transparente", "split opens correct file picker")
	if is_instance_valid(dialog):
		dialog.queue_free()
	await process_frame
	check(ui.m.save_json() == copy, "opening pickers does not edit project")
	var im := Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	im.fill_rect(Rect2i(2,2,4,4),Color.WHITE)
	im.fill_rect(Rect2i(16,16,3,3),Color.RED)
	var target := "user://two-parts.png"
	im.save_png(target)
	ui.show_sheet(target)
	await process_frame
	var popup := latest_window(ui,"ConfirmationDialog")
	check(is_instance_valid(popup) and popup.title == "Elegí qué piezas agregar", "split workflow shows choosing parts")
	if is_instance_valid(popup):
		var instructions: String = popup.get_child(0).get_child(0).text if popup.get_child(0) is VBoxContainer else ""
		for container in popup.get_children():
			if container is VBoxContainer and container.get_child_count() and container.get_child(0) is Label:
				instructions = container.get_child(0).text
		check("2 zonas" in instructions, "split reports both shapes")
		popup.queue_free()
	await process_frame
	ui.set_language("en")
	ui.change_workspace(1)
	await process_frame
	await process_frame
	check(tr_at(ui,"Agregar pieza") == "Add part" and tr_at(ui,"Separar piezas") == "Split parts", "English names are available")
	check(ui.ui_root.get_combined_minimum_size().x <= 1120, "controls fit 1120px")
	print("RIG_IMPORT_LABELS " + JSON.stringify({"checks":checks,"failures":failures}))
	quit(int(not failures.is_empty()))

func tr_at(ui: Node, label: String) -> String:
	return ui.tr(label)
