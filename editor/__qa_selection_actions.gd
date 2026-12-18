extends SceneTree
# Private drawing QA; use FORJA_DRAW_TEST=1 and clean XDG directories.
const CLEAR := Color(0, 0, 0, 0)
const INK := Color8(98, 28, 31, 201)
const SPARE := Color8(33, 218, 153, 179)
var passed := 0
var failures: Array[String] = []


func _init() -> void:
	call_deferred("run")


func check(ok: bool, description: String) -> void:
	if ok:
		passed += 1
		print("SELECTION_PASS ", description)
	else:
		failures.append(description)
		printerr("SELECTION_FAIL ", description)


func at(ui, cell: Vector2i) -> Vector2:
	return ui.offset + (Vector2(cell) + Vector2(0.5, 0.5)) * ui.zoom


func button(ui, cell: Vector2i, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = ui.board.get_global_transform_with_canvas() * at(ui, cell)
	e.global_position = e.position
	e.pressed = down
	root.push_input(e)


func motion(ui, initial: Vector2i, target: Vector2i) -> void:
	var e := InputEventMouseMotion.new()
	e.position = ui.board.get_global_transform_with_canvas() * at(ui, target)
	e.global_position = e.position
	e.relative = at(ui, target) - at(ui, initial)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e)


func key(code: Key, ctrl := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.ctrl_pressed = ctrl
	e.pressed = true
	root.push_input(e)


func same(a: Image, b: Image) -> bool:
	return a != null and b != null and a.get_format() == b.get_format() and a.get_size() == b.get_size() and a.get_data() == b.get_data()


func fixture(ui, tool: String, selected: Array[Vector2i], decoy: Array[Vector2i]) -> void:
	ui.blank()
	ui.change_workspace(2)
	ui.zoom = 4.0
	ui.offset = Vector2(29, 19)
	for i in selected.size():
		ui.m.paint(selected[i].x, selected[i].y, Color8(98 + i, 28, 31 + i, 201 - i))
	for p in decoy:
		ui.m.paint(p.x, p.y, SPARE)
	ui.update_view()
	ui.set_center_tool(tool)


func shifted_image(initial: Image, cells: Array[Vector2i], delta: Vector2i) -> Image:
	var expected := initial.duplicate() as Image
	for p in cells:
		expected.set_pixelv(p, CLEAR)
	for p in cells:
		expected.set_pixelv(p + delta, initial.get_pixelv(p))
	return expected


func pixel_case(ui) -> void:
	var outline: Array[Vector2i] = [Vector2i(10,10),Vector2i(17,10),Vector2i(17,13),Vector2i(13,13),Vector2i(13,17),Vector2i(10,17)]
	var painted_inside: Array[Vector2i] = [Vector2i(11,11),Vector2i(15,12),Vector2i(12,16)]
	var delta := Vector2i(20, 14)
	var decoys: Array[Vector2i] = [Vector2i(16,16),Vector2i(16,16)+delta]
	fixture(ui, "pixel", painted_inside, decoys)
	await process_frame
	var m = ui.m
	var initial: Image = m.render(0)
	var next: Image = m.render(1)
	var original: PackedByteArray = m.images[0].get_data()
	var keys_before: Array = m.p.keys.duplicate(true)
	var history: int = m.history.size()

	var start := painted_inside[0]
	button(ui,start,true)
	button(ui,start,false)
	check(ui.center_selection == Rect2i(start,Vector2i.ONE) and ui.center_selection_pixels.size() == 1, "Lazo: un clic selecciona un solo píxel")
	button(ui,outline[0],true)
	motion(ui,outline[0],outline[1])
	key(KEY_ESCAPE)
	button(ui,outline[1],false)
	check(ui.workspace == 2 and ui.center_selection == Rect2i(start,Vector2i.ONE) and ui.center_selection_pixels.size() == 1 and m.history.size() == history, "Esc durante el trazo restaura selección sin editar ni salir")
	key(KEY_ESCAPE)
	check(ui.workspace == 2 and ui.center_tool == "pixel" and not ui.center_selection.has_area(), "Esc deselecciona y conserva la herramienta")
	button(ui,outline[0],true)
	for i in range(1,outline.size()):
		motion(ui,outline[i-1],outline[i])
	button(ui,outline[-1],false)
	var marked: bool = ui.center_selection == Rect2i(10,10,8,8) and not ui.center_selection_pixels.has(decoys[0])
	for point in painted_inside:
		marked = marked and ui.center_selection_pixels.has(point)
	var original_mask: Dictionary = ui.center_selection_pixels.duplicate()
	check(marked and ui.center_drag.is_empty() and same(m.render(0), initial) and m.history.size() == history, "El lazo cierra y rellena una figura cóncava sin incluir el hueco")
	check(ui.center_tool == "pixel", "Lazo: no se eligió herramienta Mover")
	button(ui, start, true)
	motion(ui, start, start + Vector2i(5,4))
	var lift: Texture2D = ui.center_drag.get("move_patch")
	var base: Texture2D = ui.center_drag.get("move_base")
	motion(ui, start + Vector2i(5,4), start + delta)
	check(lift != null and base != null and lift == ui.center_drag.get("move_patch") and base == ui.center_drag.get("move_base"), "Mover: dos texturas estables sin duplicar imagen en el movimiento")
	check(lift.get_image().get_pixelv(start-ui.center_selection.position)==initial.get_pixelv(start) and base.get_image().get_pixelv(start).a==0., "La vista previa levanta el píxel real y deja transparente su origen")
	key(KEY_ESCAPE)
	button(ui,start+delta,false)
	check(ui.workspace==2 and ui.center_selection_pixels==original_mask and same(m.render(0),initial) and m.history.size()==history, "Esc cancela el movimiento sin cambiar imagen, historial ni selección")
	button(ui,start,true)
	motion(ui,start,start+delta)
	check(same(m.render(0), initial) and m.history.size() == history, "Arrastrar dentro inicia vista previa sin confirmar")
	key(KEY_ENTER)
	var expected := shifted_image(initial, painted_inside, delta)
	var after: Image = m.render(0)
	var moved_mask: bool = ui.center_selection_pixels.size() == original_mask.size()
	for point in original_mask:
		moved_mask = moved_mask and ui.center_selection_pixels.has(point + delta)
	check(same(after, expected) and moved_mask and ui.center_drag.is_empty() and m.history.size() == history + 1, "Enter confirma traslado y desplaza el lazo")
	button(ui, start + delta, false)
	check(same(m.render(0), after) and m.history.size() == history + 1, "Soltar tras Enter no agrega duplicado")

	key(KEY_DELETE)
	var erased := expected.duplicate() as Image
	for p in painted_inside:
		erased.set_pixelv(p + delta, CLEAR)
	check(same(m.render(0), erased) and m.history.size() == history + 2 and m.p.keys == keys_before, "Píxel: Supr quita solo máscara, no distractores ni claves")
	key(KEY_Z, true)
	check(same(m.render(0), expected) and m.p.keys == keys_before, "Píxel: un Ctrl+Z restaura borrado exacto")
	check(m.f == 0 and same(m.render(1), next) and m.images[0].get_data() == original, "Píxel: vecino y textura fuente intactos")


func rect_case(ui) -> void:
	var origin := Vector2i(20, 14)
	var last := Vector2i(24, 17)
	var cells: Array[Vector2i] = [origin, Vector2i(22, 16), last]
	var delta := Vector2i(11, 15)
	var outsiders: Array[Vector2i] = [Vector2i(25, 16), Vector2i(19,15), Vector2i(25,16)+delta]
	fixture(ui, "rect", cells, outsiders)
	await process_frame
	var m = ui.m
	var initial: Image = m.render(0)
	var next: Image = m.render(1)
	var original: PackedByteArray = m.images[0].get_data()
	var keys_before: Array = m.p.keys.duplicate(true)
	var history: int = m.history.size()
	button(ui, origin, true)
	motion(ui, origin, last)
	key(KEY_ENTER)
	check(ui.center_selection == Rect2i(20,14,5,4) and ui.center_selection_pixels.is_empty() and ui.center_drag.is_empty(), "Rectángulo: Enter marca la selección antes de soltar")
	button(ui, last, false)
	check(ui.center_selection == Rect2i(20,14,5,4) and same(m.render(0), initial) and m.history.size() == history, "Rectángulo: soltar después no pierde selección ni modifica historial")

	check(ui.center_tool == "rect", "Rectángulo: no se eligió herramienta Mover")
	var inside := Vector2i(22, 16)
	button(ui, inside, true)
	motion(ui, inside, inside + delta)
	button(ui, inside + delta, false)
	var expected := shifted_image(initial, cells, delta)
	check(same(m.render(0), expected) and ui.center_selection.position == origin + delta and m.history.size() == history + 1, "Rectángulo: arrastrar desde dentro mueve y deja marcado solo el rectángulo")
	key(KEY_DELETE)
	var erased := expected.duplicate() as Image
	for p in cells:
		erased.set_pixelv(p + delta, CLEAR)
	check(same(m.render(0), erased) and m.history.size() == history + 2 and m.p.keys == keys_before, "Rectángulo: Supr borra solo el interior trasladado, no las claves ni los exteriores")
	key(KEY_Z, true)
	check(same(m.render(0), expected), "Rectángulo: un Ctrl+Z restaura el traslado")
	check(m.f == 0 and same(m.render(1), next) and m.images[0].get_data() == original, "Rectángulo: vecino y textura fuente intactos")


func run() -> void:
	if OS.get_environment("FORJA_DRAW_TEST") != "1":
		printerr("Ejecutar con FORJA_DRAW_TEST=1 y un perfil XDG aislado.")
		quit(2)
		return
	root.size = Vector2i(1320,850)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	await pixel_case(ui)
	await rect_case(ui)
	print("SELECTION_RESULT ", JSON.stringify({"checks_ok":passed,"failures":failures,"status":"PASS" if failures.is_empty() else "FAIL"}))
	quit(0 if failures.is_empty() else 1)
