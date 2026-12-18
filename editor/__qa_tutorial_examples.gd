extends SceneTree
## Run in disposable XDG directories. Drives the real five-step flow, never writes source files.

var passed := 0
var failures: Array[String] = []

func _init() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
		print("LESSON_PASS ", message)
	else:
		failures.append(message)
		printerr("LESSON_FAIL ", message)

func key(code: Key) -> void:
	var evt := InputEventKey.new()
	evt.keycode = code
	evt.physical_keycode = code
	evt.pressed = true
	root.push_input(evt)

func unique_frames(images: Array) -> int:
	var content := {}
	for im: Image in images:
		content[hash(im.get_data())] = true
	return content.size()

func run() -> void:
	if OS.get_environment("FORJA_DRAW_TEST") != "1":
		printerr("Use FORJA_DRAW_TEST=1 and isolated XDG folders.")
		quit(2)
		return
	root.size = Vector2i(1120,700)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	ui.blank()
	ui.set_language("es")
	var original = ui.m
	original.record()
	original.paint(22,19,Color8(98,28,31,201))
	var old_json: String = original.save_json()
	var old_history: Array = original.history.duplicate(true)
	var old_future: Array = original.future.duplicate(true)

	ui.start_lesson()
	check(ui.m != original and ui.tutorial_step == 0 and ui.cycles.item_count == 0, "práctica independiente; sin ciclos de revisión")
	ui.tree_items[1].collapsed = false
	if ui.tutorial_step == 0:
		ui.bones.item_collapsed.emit(ui.tree_items[1])
	check(ui.tutorial_step == 1, "1/5 abrir Torso")
	ui.select_bone(0)
	check(ui.tutorial_step == 2, "2/5 elegir Cabeza")
	ui.select_column(4)
	check(ui.tutorial_step == 3 and ui.m.f == 4, "3/5 elegir cuadro 5")
	ui.board.grab_focus()
	for i in 12:
		key(KEY_W)
	check(ui.tutorial_step == 4 and ui.m.p.keys[4][0], "4/5 giro de 12° con teclado registra la clave")
	check(ui.m.p.clips.is_empty(), "no se agregan ciclos antes del último paso")
	key(KEY_SPACE)
	for i in 3:
		await process_frame
	check(ui.tutorial_step == 5 and ui.lesson_save.visible, "5/5 conserva Guardar copia")
	check(ui.cycles.item_count == 3 and ui.m.p.clips.size() == 3 and ui.cycles.get_item_text(1).ends_with("Reposo") and ui.cycles.get_item_text(2).ends_with("Caminata"), "Reposo y Caminata aparecen como ciclos genuinos en Claves")
	check(ui.m.p.name == "Mi primer gesto" and ui.m.p.keys[4][0] and ui.m.p.frames[4][0][2] == 12.0, "el ejercicio original conserva la pose y la clave")
	check(ui.lesson_label.text.contains("dos animaciones"), "el mensaje explica el resultado")
	var playback := []
	for index in [1,2]:
		ui.cycles.select(index)
		ui.cycles.item_selected.emit(index)
		await process_frame
		check(ui.m.active_index() == index and ui.m.n() == 8, "Cargar abre ciclo de ocho cuadros en el editor")
		var images := []
		for j in 8:
			images.append(ui.m.render(j))
		playback.append(images)
	check(unique_frames(playback[0]) > 2 and unique_frames(playback[1]) >= 7 and playback[0][0].get_data() != playback[1][0].get_data(), "ambos ciclos son animaciones distintas y no thumbnails")
	ui.hide_lesson_cycle_spotlight()
	ui.select_bone(0)
	ui.board.grab_focus()
	var prior_angle: float = ui.m.p.frames[0][0][2]
	key(KEY_W)
	check(is_equal_approx(float(ui.m.p.frames[0][0][2]), prior_angle+1.0), "la Caminata responde a la edición real del teclado")
	var loaded = load("res://model.gd").new()
	check(loaded.install(JSON.parse_string(ui.m.save_json())) and loaded.p.clips.size() == 3, "Guardar copia conserva los tres ciclos editables")
	check(is_equal_approx(float(loaded.p.frames[0][0][2]), prior_angle+1.0), "una edición de la Caminata sobrevive guardar y abrir")
	ui.finish_lesson_animations(ui.m)
	check(ui.m.p.clips.size() == 3, "no duplica ejemplos al completar de nuevo")
	var complete_min: Vector2 = ui.ui_root.get_combined_minimum_size()
	check(complete_min.x <= 1120 and complete_min.y <= 700, "la práctica cabe en 1120×700 (%s)" % [complete_min])
	# Esc may first dismiss the contextual callout without discarding the exercise.
	for i in 2:
		if ui.tutorial_step < 0:
			break
		key(KEY_ESCAPE)
		await process_frame
	check(ui.tutorial_step == -1, "Esc vuelve a sesión previa")
	check(is_same(ui.m, original) and original.save_json() == old_json and original.history == old_history and original.future == old_future, "proyecto y su historial intactos al volver")
	ui.start_lesson()
	check(ui.tutorial_step == 0 and ui.m.p.clips.is_empty(), "reiniciar no arrastra los ciclos del ejercicio previo")
	ui.end_lesson()
	check(is_same(ui.m, original) and original.save_json() == old_json, "cancelar antes del final también conserva el proyecto")
	print("LESSON_RESULT ", JSON.stringify({"checks_ok":passed,"failures":failures,"status":"PASS" if failures.is_empty() else "FAIL"}))
	quit(0 if failures.is_empty() else 1)
