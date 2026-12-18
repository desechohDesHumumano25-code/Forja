extends SceneTree
const Model = preload("res://model.gd")
func _init(): call_deferred("run")
func distinct(m, j: int, i: int) -> bool:
	var row = m.p.frames[j]
	var parent = m.raster(row,3)
	var child = m.raster(row,i)
	return parent.base+m._raster_texel(parent,Vector2i(3,8)) != child.base+m._raster_texel(child,Vector2i(2,2))

func run():
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await create_timer(.25).timeout
	ui.end_lesson()
	var m = ui.m
	var fpath = ProjectSettings.globalize_path("res://../examples/Chispa_Banderin_Sin_Anclaje.json")
	assert(m.install(JSON.parse_string(FileAccess.get_file_as_string(fpath))))
	ui.rebuild_ui()
	ui.change_workspace(1)
	var child = m.images.size()-1
	ui.select_bone(child)
	var diffs = 0
	for j in m.n():
		diffs += int(distinct(m,j,child))
	assert(diffs > 0 and m.get_exact_attachment(child).is_empty())
	ui.open_attachment()
	await process_frame
	var dialog = root.get_last_exclusive_window()
	assert(dialog is ConfirmationDialog and dialog.get_ok_button().disabled)
	var pickers = []
	for c in dialog.find_children("*","Control",true,false):
		if c.has_method("choose") and c.has_signal("pixel_picked"):
			pickers.append(c)
	assert(pickers.size() == 2)
	pickers[0].choose(Vector2i(3,8))
	pickers[1].choose(Vector2i(2,2))
	assert(not dialog.get_ok_button().disabled)
	dialog.confirmed.emit()
	await process_frame
	assert(m.get_exact_attachment(child).socket == Vector2i(3,8))
	assert(ui.baked.button_pressed)
	for j in m.n():
		assert(not distinct(m,j,child))
	var saved = m.save_json()
	var other = Model.new()
	assert(other.install(JSON.parse_string(saved)))
	assert(other.get_exact_attachment(child).grip == Vector2i(2,2))
	for j in m.n():
		var png = Image.new()
		assert(not distinct(other,j,child))
		assert(png.load_png_from_buffer(other.render(j).save_png_to_buffer())==OK)
		assert(png.get_data()==m.render(j,true,true).get_data())
	ui.undo(true)
	assert(m.get_exact_attachment(child).is_empty())
	ui.undo(false)
	assert(not m.get_exact_attachment(child).is_empty())
	var rejected = JSON.parse_string(saved)
	rejected.exact_attachments[str(child)][0]=99
	var history_count = m.history.size()
	assert(not m.install(rejected))
	assert(not m.set_exact_attachment(child,Vector2i(-1,8),Vector2i(2,2)))
	assert(m.history.size()==history_count and m.save_json()==saved)
	var p2 = Model.new()
	assert(p2.install(JSON.parse_string(saved)))
	p2.k = 12
	assert(p2.remove())
	assert(p2.get_exact_attachment(child-1).parent == 3)
	p2.undo()
	p2.k = child
	assert(p2.reparent_bone(-1))
	assert(p2.get_exact_attachment(child).is_empty())
	p2.undo()
	assert(p2.get_exact_attachment(child).grip == Vector2i(2,2))
	p2.k = child
	assert(p2.remove())
	assert(not p2.p.has("exact_attachments"))
	ui.select_bone(child)
	ui.open_attachment()
	await process_frame
	dialog = root.get_last_exclusive_window()
	dialog.custom_action.emit("remove_attachment")
	await process_frame
	assert(m.get_exact_attachment(child).is_empty())
	assert(ui.attachment_button.text == "Marcar agarre…")
	ui.undo(true)
	assert(not m.get_exact_attachment(child).is_empty())
	print("PASS marcar en editor, guardar, PNG 1×, deshacer/rehacer, datos inválidos, índices, reparentar, quitar y deshacer")
	print("CHISPA 8 cuadros: sin anclaje ",diffs," separaciones; con anclaje 0")
	quit()
