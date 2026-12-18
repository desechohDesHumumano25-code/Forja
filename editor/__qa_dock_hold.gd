extends SceneTree
# Private panel QA. Hold timings are tested in real elapsed time, not bypassed.
const HEADINGS := ["RIG", "PROPIEDADES", "CLAVES"]
var passed := 0
var failures: Array[String] = []
var emitted: Array[int] = []


func _init() -> void:
	call_deferred("run")


func check(ok: bool, description: String) -> void:
	if ok:
		passed += 1
		print("DOCK_PASS ", description)
	else:
		failures.append(description)
		printerr("DOCK_FAIL ", description)


func widths(ui) -> Vector3i:
	return Vector3i(ui.rig_split.split_offset, ui.prop_split.split_offset, ui.divider.split_offset)


func extents(ui) -> Vector3i:
	return Vector3i(roundi(ui.docks()[0].size.x), roundi(ui.docks()[1].size.x), roundi(ui.docks()[2].size.y))


func layout(ui) -> Array:
	return [widths(ui), extents(ui), ui.docks().map(func(node): return node.visible)]


func caption(ui, index: int) -> Label:
	for item in ui.docks()[index].find_children("*", "Label", true, false):
		if item.text == HEADINGS[index] and item.mouse_filter == Control.MOUSE_FILTER_STOP:
			return item
	return null


func begin(ui, label: Label) -> Vector2:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	press.position = label.size / 2.0
	var viewport_point := label.get_global_transform_with_canvas() * press.position
	label.gui_input.emit(press)
	if is_instance_valid(ui.dock_preview) and not ui.dock_preview.attach_requested.is_connected(on_attach):
		ui.dock_preview.attach_requested.connect(on_attach)
	return viewport_point


func press_at(ui, point: Vector2, expected_dock: bool = true) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	press.position = point
	press.global_position = point
	root.push_input(press)
	if expected_dock and is_instance_valid(ui.dock_preview) and not ui.dock_preview.attach_requested.is_connected(on_attach):
		ui.dock_preview.attach_requested.connect(on_attach)


func release_at(point: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = point
	e.global_position = point
	root.push_input(e)


func on_attach(which: int) -> void:
	emitted.append(which)


func motion(ui, viewport_point: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = viewport_point
	e.global_position = viewport_point
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	ui.handle_dock_input(e)


func release(ui, viewport_point: Vector2) -> bool:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = viewport_point
	e.global_position = viewport_point
	return ui.handle_dock_input(e)


func escape() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e)


func wait_ms(duration: int) -> void:
	var deadline := Time.get_ticks_msec() + duration
	while Time.get_ticks_msec() < deadline:
		await process_frame


func active(ui) -> bool:
	return is_instance_valid(ui.dock_preview) and ui.dock_preview.busy() and ui.dock_preview.active


func inactive(ui) -> bool:
	return is_instance_valid(ui.dock_preview) and not ui.dock_preview.busy() and not ui.dock_preview.active


func floating(ui, index: int) -> bool:
	if not ui.dock_windows.has(index):
		return false
	var window: Window = ui.dock_windows[index].window
	return is_instance_valid(window) and window.visible and ui.docks()[index].get_window() == window and not window.exclusive


func run() -> void:
	if OS.get_environment("FORJA_DRAW_TEST") != "1":
		printerr("Ejecutar con FORJA_DRAW_TEST=1 y un perfil XDG aislado.")
		quit(2)
		return
	Engine.max_fps = 90
	root.size = Vector2i(1320, 820)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	ui.blank()
	ui.set_language("es")
	ui.change_workspace(1)
	await process_frame
	await process_frame
	var left := caption(ui, 0)
	var right := caption(ui, 1)
	var bottom := caption(ui, 2)
	if left == null or right == null or bottom == null:
		check(false, "cabeceras reales RIG/Propiedades/Claves visibles y registradas")
		quit(1)
		return
	check(left.is_visible_in_tree() and right.is_visible_in_tree() and bottom.is_visible_in_tree(), "usa las tres cabeceras del editor en Animación")
	var doc: String = ui.m.save_json()
	var history: Array = ui.m.history.duplicate(true)
	var future: Array = ui.m.future.duplicate(true)
	var baseline := layout(ui)
	var parents: Array = ui.docks().map(func(node): return node.get_parent())
	var slots: Array = ui.docks().map(func(node): return node.get_index())

	var tree_box: Rect2 = ui.bones.get_global_rect()
	var empty_tree := tree_box.get_center() + Vector2(11,49)
	check(ui.bones.get_item_at_position(empty_tree-tree_box.position) == null, "hay espacio libre dentro del árbol, no solo en títulos")
	press_at(ui,empty_tree)
	await wait_ms(230)
	check(ui.dock_preview.busy() and not floating(ui,0), "espacio vacío activa la espera corta de desacople")
	motion(ui,empty_tree + Vector2(18,0))
	check(floating(ui,0) and active(ui), "arrastrar desde un hueco separa sin esperar")
	release(ui, empty_tree + Vector2(18,0))
	check(floating(ui,0) and inactive(ui), "el arrastre inicial no se reacopla dentro del panel")
	ui.attach_dock_window(0)
	await process_frame
	await process_frame
	var text_point: Vector2 = ui.tree_filter.get_global_rect().get_center()
	press_at(ui,text_point,false)
	await wait_ms(720)
	check(not floating(ui,0) and inactive(ui) and ui.tree_filter.has_focus(), "mantener un campo de texto no separa y recibe foco")
	release_at(text_point)

	var anchor := begin(ui, left)
	await wait_ms(160)
	check(is_instance_valid(ui.dock_preview) and ui.dock_preview.busy() and not ui.dock_preview.active and layout(ui) == baseline, "160 ms: pulsación corta no saca el panel")
	var stopped := release(ui, anchor)
	await process_frame
	check(not stopped and inactive(ui) and emitted.is_empty() and ui.dock_windows.is_empty() and layout(ui) == baseline, "soltar antes del plazo no crea una Window")

	anchor = empty_tree
	press_at(ui,anchor)
	await wait_ms(430)
	check(ui.dock_preview.busy() and not ui.dock_preview.active and not floating(ui,0), "0,43 s: RIG sigue en su lugar")
	await wait_ms(325)
	check(active(ui) and floating(ui,0), "0,75 s: el RIG real vive dentro de una Window no modal")
	if not floating(ui,0):
		quit(1)
		return
	var rig_window: Window = ui.dock_windows[0].window
	var first_pos := rig_window.position
	check(ui.dock_preview.visible and ui.dock_preview._outline.has_area() and not ui.dock_preview.over_target, "el marco completo aparece en cuanto se separa, antes de mover")
	var free_point := anchor + Vector2(350,91)
	motion(ui, free_point)
	check(rig_window.position != first_pos and not ui.dock_preview.over_target, "arrastre en zona libre mueve la ventana, no redimensiona el dock")
	stopped = release(ui, free_point)
	await process_frame
	check(stopped and inactive(ui) and floating(ui,0) and emitted.is_empty(), "soltar fuera de la franja deja el RIG flotante")
	anchor = begin(ui, left)
	check(active(ui), "volver a agarrar una cabecera flotante no exige otro hold")
	var x_target: Vector2 = ui.dock_snap_rects(0)[0].get_center()
	motion(ui, x_target)
	check(ui.dock_preview.over_target and ui.dock_windows[0].grab_handle.text == "Suelta para acoplar", "la franja y la cabecera flotante indican dónde acoplar")
	check(ui.dock_windows[0].dock_action.focus_mode == Control.FOCUS_ALL, "Acoplar se puede enfocar con teclado")
	var embedded_release := InputEventMouseButton.new()
	embedded_release.button_index = MOUSE_BUTTON_LEFT
	embedded_release.pressed = false
	var target_screen := root.get_screen_transform() * x_target
	embedded_release.position = rig_window.get_screen_transform().affine_inverse() * target_screen
	ui.floating_dock_input(embedded_release,0)
	stopped = not floating(ui,0)
	await process_frame
	await process_frame
	check(stopped and inactive(ui) and not floating(ui,0) and emitted == [0], "soltar en la franja acopla una sola vez")
	check(ui.docks()[0].get_parent() == parents[0] and ui.docks()[0].get_index() == slots[0] and layout(ui) == baseline, "RIG recupera padre, posición y tamaño original")

	anchor = begin(ui, right)
	await wait_ms(755)
	check(active(ui) and floating(ui,1), "Propiedades puede separarse también; el mismo inspector cambia de Window")
	stopped = release(ui,anchor)
	await process_frame
	check(stopped and floating(ui,1) and inactive(ui), "soltar sin mover no vuelve a acoplar automáticamente")
	if floating(ui,1):
		ui.dock_windows[1].window.close_requested.emit()
	await process_frame
	check(not floating(ui,1) and ui.docks()[1].get_parent() == parents[1] and ui.docks()[1].get_index() == slots[1], "cerrar Window devuelve Propiedades, no destruye el inspector")
	
	anchor = begin(ui, left)
	await wait_ms(180)
	escape()
	await wait_ms(675)
	release(ui, anchor)
	check(inactive(ui) and not floating(ui,0) and ui.workspace == 1, "Escape cancela la espera; un temporizador anterior no separa nada")

	anchor = begin(ui, bottom)
	await wait_ms(755)
	check(active(ui) and floating(ui,2), "Claves y su timeline se separan juntos en la misma ventana")
	var y_target: Vector2 = ui.dock_snap_rects(2)[0].get_center()
	motion(ui, y_target - Vector2(0, 240))
	motion(ui, y_target)
	stopped = release(ui, y_target)
	await process_frame
	await process_frame
	check(stopped and inactive(ui) and emitted == [0,2] and ui.dock_windows.is_empty(), "franja inferior acopla el timeline")
	check(ui.docks()[2].get_parent() == parents[2] and ui.docks()[2].get_index() == slots[2] and layout(ui) == baseline, "los tres paneles regresan a la distribución exacta anterior")

	anchor = begin(ui, right)
	await wait_ms(755)
	check(floating(ui,1), "Propiedades flotando antes de cambiar de espacio")
	ui.change_workspace(2)
	await process_frame
	check(ui.dock_windows.is_empty() and inactive(ui) and ui.docks()[1].get_parent() == parents[1], "cambiar de espacio devuelve el panel y elimina el arrastre")
	check(ui.m.save_json() == doc and ui.m.history == history and ui.m.future == future, "flotar, mover, acoplar y cancelar no cambian JSON, Deshacer ni Rehacer")
	print("DOCK_RESULT ", JSON.stringify({"checks_ok":passed,"failures":failures,"signals":emitted,"status":"PASS" if failures.is_empty() else "FAIL"}))
	quit(0 if failures.is_empty() else 1)
