extends SceneTree
# Self-contained input regression. Run only against a private QA working copy.
const INK := Color8(98, 28, 31, 201)
const FIRST := Vector2i(9, 8)
const KNEE := Vector2i(35, 8)
const LAST := Vector2i(35, 23)
var passed := 0
var failures: Array[String] = []


func _init() -> void:
	call_deferred("run")


func check(ok: bool, description: String) -> void:
	if ok:
		passed += 1
		print("SHIFT_PASS ", description)
	else:
		failures.append(description)
		printerr("SHIFT_FAIL ", description)


func point(ui, cell: Vector2i) -> Vector2:
	return ui.offset + (Vector2(cell) + Vector2(0.5, 0.5)) * ui.zoom


func mouse(ui, cell: Vector2i, down: bool, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.shift_pressed = shift
	event.position = point(ui, cell)
	event.pressed = down
	ui.board.gui_input.emit(event)


func drag_to(ui, start: Vector2i, target: Vector2i, shift := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point(ui, target)
	event.relative = point(ui, target) - point(ui, start)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.shift_pressed = shift
	ui.board.gui_input.emit(event)


func key(code: Key, down := true, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.ctrl_pressed = ctrl
	if code == KEY_SHIFT:
		event.shift_pressed = down
		# Dispatch via Input so implementations using either the event modifier
		# or Input.is_key_pressed() see the synthetic physical key.
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		root.push_input(event)


func image_eq(a: Image, b: Image) -> bool:
	return a != null and b != null and a.get_size() == b.get_size() and a.get_format() == b.get_format() and a.get_data() == b.get_data()


func clean_fixture(ui) -> void:
	ui.blank()
	ui.change_workspace(2)
	ui.select_mode(6)
	ui.zoom = 4.0
	ui.offset = Vector2(29, 19)
	ui.brush.color = INK
	ui.frame_size.value = 1


func straight_expected(im: Image) -> Image:
	var expected := im.duplicate() as Image
	for x in range(FIRST.x, LAST.x + 1):
		var y := FIRST.y + floori(float((x - FIRST.x) * (LAST.y - FIRST.y)) / float(LAST.x - FIRST.x) + 0.5)
		expected.set_pixel(x, y, INK)
	return expected


func brush_case(ui, shift_at_start: bool) -> void:
	clean_fixture(ui)
	var label := "Shift al pulsar" if shift_at_start else "Shift después de iniciar"
	var m = ui.m
	var blank: Image = m.render(0)
	var next: Image = m.render(1)
	var source: PackedByteArray = m.images[0].get_data()
	var history: int = m.history.size()
	check(ui.workspace == 2 and ui.mode.selected == 6 and ui.center_tool.is_empty(), label + ": Pincel activo, sin activar botón Línea")
	if shift_at_start:
		key(KEY_SHIFT, true)
	mouse(ui, FIRST, true, shift_at_start)
	drag_to(ui, FIRST, KNEE, shift_at_start)
	check(image_eq(m.render(0), blank) and m.history.size() == history, label + ": primer tramo es vista previa sin mutación ni entrada Undo")
	if not shift_at_start:
		key(KEY_SHIFT, true)
	drag_to(ui, KNEE, LAST, true)
	var png_path := ProjectSettings.globalize_path("user://shift-brush-preview-%s.png" % str(shift_at_start))
	ui.file_action(png_path, "png")
	check(image_eq(Image.load_from_file(png_path), blank) and image_eq(m.render(0), blank) and m.history.size() == history, label + ": PNG/modelo/caché de Undo limpios antes de soltar")
	mouse(ui, LAST, false, true)
	key(KEY_SHIFT, false)
	var expected := straight_expected(blank)
	var after: Image = m.render(0)
	check(image_eq(after, expected) and after.get_pixelv(FIRST).to_rgba32() == INK.to_rgba32() and after.get_pixelv(LAST).to_rgba32() == INK.to_rgba32() and after.get_pixelv(KNEE).a == 0.0, label + ": L se convierte en recta continua de 27 células RGBA; no pinta el codo")
	check(m.history.size() == history + 1 and m.f == 0 and image_eq(m.render(1), next) and m.images[0].get_data() == source, label + ": un solo Undo, mismo cuadro, vecino y fuente exactos")
	key(KEY_Z, true, true)
	check(image_eq(m.render(0), blank), label + ": Ctrl+Z restaura vacío")
	key(KEY_Y, true, true)
	check(image_eq(m.render(0), expected), label + ": Ctrl+Y restaura recta byte por byte")


func selection_case(ui) -> void:
	clean_fixture(ui)
	var m = ui.m
	var selected: Array[Vector2i] = [Vector2i(10, 12), Vector2i(11, 12), Vector2i(12, 12), Vector2i(13, 12), Vector2i(13, 13), Vector2i(13, 14), Vector2i(13, 15)]
	var decoys: Array[Vector2i] = [Vector2i(11, 14), Vector2i(12, 15), Vector2i(10, 15)]
	for i in range(selected.size()):
		m.paint(selected[i].x, selected[i].y, Color8(98+i, 28, 31, 201))
	for i in range(decoys.size()):
		m.paint(decoys[i].x, decoys[i].y, Color8(21, 230-i, 163, 180))
	ui.update_view()
	var initial: Image = m.render(0)
	var neighbor: Image = m.render(1)
	var source: PackedByteArray = m.images[0].get_data()
	var history: int = m.history.size()
	ui.set_center_tool("pixel")
	mouse(ui, selected.front(), true)
	drag_to(ui, selected.front(), selected[3])
	drag_to(ui, selected[3], selected.back())
	mouse(ui, selected.back(), false)
	var mask: Dictionary = ui.center_selection_pixels
	var correct := true
	for p in selected:
		correct = correct and mask.has(p)
	for p in decoys:
		correct = correct and not mask.has(p)
	check(correct and mask.size() > selected.size(), "lazo: se cierra y rellena el triángulo; excluye los píxeles fuera de la figura")
	check(image_eq(m.render(0), initial) and m.history.size() == history, "seleccionar máscara no altera el cuadro ni Undo")
	ui.set_center_tool("move")
	var delta := Vector2i(17, 7)
	mouse(ui, selected.front(), true)
	drag_to(ui, selected.front(), selected.front() + delta)
	check(image_eq(m.render(0), initial) and m.history.size() == history, "mover máscara muestra previa sin tocar el cuadro")
	mouse(ui, selected.front() + delta, false)
	var expected := initial.duplicate() as Image
	for p in selected:
		expected.set_pixelv(p, Color(0, 0, 0, 0))
		expected.set_pixelv(p + delta, initial.get_pixelv(p))
	var after: Image = m.render(0)
	var preserved := true
	for p in decoys:
		preserved = preserved and after.get_pixelv(p).to_rgba32() == initial.get_pixelv(p).to_rgba32() and after.get_pixelv(p + delta).a == 0.0
	check(image_eq(after, expected) and preserved, "traslado aplica solo máscara libre y conserva los tres distractores y sus destinos vacíos")
	check(m.f == 0 and m.history.size() == history + 1 and image_eq(m.render(1), neighbor) and m.images[0].get_data() == source, "traslado genera un Undo, no cambia vecino ni textura fuente")
	key(KEY_Z, true, true)
	check(image_eq(m.render(0), initial), "Ctrl+Z restaura máscara y distractores")
	key(KEY_Y, true, true)
	check(image_eq(m.render(0), expected), "Ctrl+Y repite traslado de máscara exacto")


func run() -> void:
	if OS.get_environment("FORJA_DRAW_TEST") != "1":
		printerr("Ejecutar con FORJA_DRAW_TEST=1 y un perfil XDG aislado.")
		quit(2)
		return
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	brush_case(ui, true)
	brush_case(ui, false)
	if "center_selection_pixels" in ui:
		selection_case(ui)
	else:
		check(false, "contrato center_selection_pixels no está integrado")
	print("SHIFT_RESULT ", JSON.stringify({"checks_ok":passed,"failures":failures,"status":"PASS" if failures.is_empty() else "FAIL"}))
	quit(0 if failures.is_empty() else 1)
