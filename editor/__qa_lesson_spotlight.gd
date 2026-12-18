extends SceneTree

var errors: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, desc: String) -> void:
	checks += 1
	if not ok:
		errors.append(desc)

func key(which: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = which
	event.pressed = true
	root.push_input(event)

func click(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event)

func run() -> void:
	root.size = Vector2i(1120,700)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 5:
		await process_frame
	if ui.tutorial_step >= 0:
		ui.end_lesson()
	ui.set_language("es")
	var original = ui.m
	var original_json: String = original.save_json()
	ui.start_lesson()
	for j in 12:
		if ui.tutorial_step == 5:
			break
		ui.show_step()
		await process_frame
	for j in 3:
		await process_frame
	var tip: Control = ui.lesson_cycle_spotlight
	check(ui.tutorial_step == 5 and is_instance_valid(tip) and tip.visible,"tour completes and opens spotlight")
	if not is_instance_valid(tip):
		print("LESSON_SPOTLIGHT ",JSON.stringify({"checks":checks,"errors":errors}))
		quit(1)
		return
	check(tip.selector == ui.cycles and tip.highlight.encloses(ui.cycles.get_global_rect()),"callout highlights the real Claves selector")
	check(tip.copy.text.contains("Reposo") and tip.copy.text.contains("Caminata"),"Spanish names of added clips")
	check(tip.dim.material is ShaderMaterial and "screen_texture" in tip.dim.material.shader.code,"screen-space grayscale uses shader and selector cutout")
	check(not tip._has_point(ui.cycles.get_global_rect().get_center()),"highlight is click-through")
	var practice: String = ui.m.save_json()
	key(KEY_ESCAPE)
	await process_frame
	check(ui.tutorial_step == 5 and not tip.visible and ui.m.save_json() == practice,"Escape closes just the callout")
	ui.show_lesson_cycle_spotlight()
	await process_frame
	var center: Vector2 = ui.cycles.get_global_rect().get_center()
	click(center,true)
	click(center,false)
	await process_frame
	check(not tip.visible and ui.cycles.get_popup().visible,"real selector opens directly from callout")
	ui.cycles.get_popup().hide()
	ui.set_language("en")
	ui.show_lesson_cycle_spotlight()
	await process_frame
	check(tip.copy.text.contains("Idle") and tip.copy.text.contains("Walk"),"English guidance")
	tip.okay.pressed.emit()
	check(not tip.visible,"close button dismisses spotlight")
	ui.end_lesson()
	check(ui.m == original and original.save_json() == original_json,"return restores the original model without changes")
	print("LESSON_SPOTLIGHT ",JSON.stringify({"checks":checks,"errors":errors}))
	quit(int(not errors.is_empty()))
