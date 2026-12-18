extends SceneTree
## UI regression for Drawing swatches and the two different timeline actions.
var passed := 0
var failures: Array[String] = []


func _init() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PALETTE_KEY_PASS ",label)
	else:
		failures.append(label)
		printerr("PALETTE_KEY_FAIL ",label)


func right_click(button: Button) -> void:
	var e := InputEventMouseButton.new()
	e.position = button.size / 2.
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = true
	button.gui_input.emit(e)


func palette_case(ui) -> void:
	ui.blank()
	ui.change_workspace(2)
	await process_frame
	var before: String = ui.m.save_json()
	var dirty: bool = ui.session_modified
	var steps: int = ui.m.history.size()
	ui.open_swatches()
	await process_frame
	var pop := ui.get_node_or_null("DrawingPalettePopup") as PopupPanel
	check(is_instance_valid(pop) and pop.visible,"drawing palette opens")
	if not is_instance_valid(pop):
		return
	var plus := pop.find_child("AddCurrentSwatch",true,false) as Button
	var minus := pop.find_child("RemoveCurrentSwatch",true,false) as Button
	var grid := pop.find_child("SwatchGrid",true,false) as GridContainer
	var status := pop.find_child("PaletteStatus",true,false) as Label
	var count := pop.find_child("PaletteCount",true,false) as Label
	check(grid.get_child_count()==0 and count.text=="0 / 30","local palette can start empty")
	var first := Color8(241,60,111,173)
	var second := Color8(241,60,111,201)
	ui.brush.color = first
	plus.pressed.emit()
	check(ui.drawing_swatches()==[first.to_html(true)] and grid.get_child_count()==1,"+ adds the current toolbar RGBA")
	plus.pressed.emit()
	check(grid.get_child_count()==1 and status.text.contains("ya está"),"duplicate RGBA does not add a second entry")
	ui.brush.color = second
	plus.pressed.emit()
	check(ui.drawing_swatches()==[first.to_html(true),second.to_html(true)],"same RGB with different alpha stays a separate swatch")
	(grid.get_child(0) as Button).pressed.emit()
	check(ui.brush.color.to_rgba32()==first.to_rgba32() and not pop.visible,"swatch restores exact RGBA to the toolbar")
	await process_frame
	ui.open_swatches()
	await process_frame
	pop = ui.get_node_or_null("DrawingPalettePopup") as PopupPanel
	plus = pop.find_child("AddCurrentSwatch",true,false) as Button
	minus = pop.find_child("RemoveCurrentSwatch",true,false) as Button
	grid = pop.find_child("SwatchGrid",true,false) as GridContainer
	status = pop.find_child("PaletteStatus",true,false) as Label
	count = pop.find_child("PaletteCount",true,false) as Label
	for i in 28:
		ui.brush.color = Color8(i,101,141,128)
		plus.pressed.emit()
	check(grid.get_child_count()==30 and count.text=="30 / 30","+ adds through slot 30")
	ui.brush.color = Color8(250,19,122,159)
	plus.pressed.emit()
	check(grid.get_child_count()==30 and status.text.contains("30"),"slot 31 is rejected with an explanation")
	right_click(grid.get_child(0) as Button)
	await process_frame
	check(grid.get_child_count()==29 and not ui.drawing_swatches().has(first.to_html(true)),"right-click removes the specific swatch")
	plus.pressed.emit()
	var configured := ConfigFile.new()
	check(configured.load("user://espacios.cfg")==OK and configured.get_value("app","drawing_swatches",[])==ui.drawing_swatches(),"RGBA swatches persist in the local profile")
	for rgba in ui.drawing_swatches():
		ui.brush.color = Color(rgba)
		minus.pressed.emit()
	check(grid.get_child_count()==0 and count.text=="0 / 30","explicit − removes every swatch, including the last")
	check(ui.m.save_json()==before and ui.m.history.size()==steps and ui.session_modified==dirty,"drawing swatches leave project, export palette and undo unchanged")
	pop.hide()
	await process_frame


func key_case(ui) -> void:
	var example := ProjectSettings.globalize_path("res://../examples/Chispa_Banderin_Con_Anclaje.json")
	ui.file_action(example,"open")
	ui.change_workspace(1)
	await process_frame
	var key_button: Button = ui.hotkeys["+ Clave"]
	var selection := Vector2i(-1,-1)
	for part in range(1,ui.m.images.size()):
		for frame in range(1,ui.m.n()):
			if not ui.m.p.keys[frame][part]:
				selection = Vector2i(part,frame)
				break
		if selection.x>=0:
			break
	check(selection.x>=0 and key_button.is_visible_in_tree(),"valid visible timeline button and unkeyed real part")
	if selection.x<0:
		return
	ui.m.f=selection.y
	ui.select_bone(selection.x)
	var steps: int = ui.m.history.size()
	key_button.pressed.emit()
	check(not ui.root_mode and bool(ui.m.p.keys[selection.y][selection.x]) and ui.m.history.size()==steps+1 and ui.note.text.contains("Clave añadida"),"+ Clave adds the selected part key, reports it, and records one undo")
	var changed: String = ui.m.save_json()
	key_button.pressed.emit()
	check(ui.m.save_json()==changed and ui.m.history.size()==steps+1 and ui.note.text.contains("Ya tiene clave"),"existing key is an honest no-op without an extra undo")
	ui.select_bone(-1)
	key_button.pressed.emit()
	check(ui.m.save_json()==changed and ui.m.history.size()==steps+1 and ui.note.text.contains("Seleccioná una pieza"),"Raíz cannot silently add a piece key")
	var labels: Array = [ui.languages.selected, ui.root_label(), ui.parent_menu.get_item_text(0), ui.tree_items[-1].get_meta("source_name"), ui.hotkeys["Reemplazar"].text]
	check(labels==["es","Raíz","Raíz","Raíz","Reemplazar"],"Spanish UI uses Raíz and Reemplazar: %s" % str(labels))
	ui.set_language("en")
	check(ui.root_label()=="Root" and ui.parent_menu.get_item_text(0)=="Root" and ui.tree_items[-1].get_meta("source_name")=="Root" and ui.tr(ui.hotkeys["Reemplazar"].text)=="Replace" and ui.m.save_json()==changed,"English Root/Replace and no change to the serialized project")
	ui.set_language("es")


func cycle_case(ui) -> void:
	ui.blank()
	ui.change_workspace(1)
	await process_frame
	var button := ui.find_child("SaveNamedCycleButton",true,false) as Button
	check(is_instance_valid(button) and button.is_visible_in_tree() and button.text=="Guardar" and button.tooltip_text.contains("Guardar ciclo") and ui.hotkeys["Guardar"]!=button,"Guardar ciclo is visible and separate from saving the file")
	if not is_instance_valid(button):
		return
	ui.set_language("en")
	check(ui.tr(button.text)=="Save","named cycle button displays Save in English")
	ui.set_language("es")
	var count: int = ui.m.p.clips.size()
	var previous: String = ui.m.p.name
	button.pressed.emit()
	await process_frame
	check(ui.library_panel.visible and ui.clip_kind=="new" and ui.clip_name.text.is_empty(),"Guardar opens the new named cycle form")
	ui.clip_name.text="Ciclo de prueba QA"
	ui.clip_count.value=4
	ui.clip_submit.pressed.emit()
	await process_frame
	var names: Array = ui.m.p.clips.map(func(clip): return clip.name)
	check(not ui.library_panel.visible and ui.m.p.name=="Ciclo de prueba QA" and ui.m.n()==4 and ui.m.p.clips.size()==count+1 and names.has(previous),"submitting saves and activates a new named cycle without replacing the old one")


func run() -> void:
	root.size = Vector2i(1120,700)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	if not ui.has_method("end_lesson"):
		printerr("DRAWING_PALETTE_KEY_CYCLE: editor script failed to load")
		quit(1)
		return
	ui.end_lesson()
	ui.set_language("es")
	await palette_case(ui)
	await key_case(ui)
	await cycle_case(ui)
	print("DRAWING_PALETTE_KEY_CYCLE ",JSON.stringify({"passed":passed,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
