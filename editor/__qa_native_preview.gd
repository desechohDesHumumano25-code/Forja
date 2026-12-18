extends SceneTree
const Preview = preload("res://native_preview.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)

func run() -> void:
	var flag := FileAccess.open("user://welcome-v1", FileAccess.WRITE)
	flag.store_string("1")
	flag.close()
	root.size = Vector2i(1320,850)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var before: String = ui.m.save_json()
	ui.board.grab_focus()
	ui.toggle_native()
	await process_frame
	var preview: Window = ui.native_win
	var extent := Vector2i(int(ui.m.w()),int(ui.m.h()))
	check(preview.visible and preview.borderless and preview.transient and not preview.always_on_top, "preview opens without OS caption and stays with Forja")
	check(preview.unfocusable and not preview.exclusive and root.get_last_exclusive_window() == root and root.gui_get_focus_owner() == ui.board, "preview does not take editor focus or block input")
	check(preview.size == extent and preview.content_scale_mode == Window.CONTENT_SCALE_MODE_DISABLED, "native client exactly matches canvas resolution")
	check(Vector2i(preview.picture.size) == extent and preview.picture.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and preview.picture.stretch_mode == TextureRect.STRETCH_KEEP, "no extra border, padding or texture resampling")
	var expected: PackedByteArray = ui.m.render(ui.m.f,true,ui.checks.effects.button_pressed).get_data()
	check(preview.picture.texture.get_image().get_data() == expected, "preview uses unchanged exact pixel data")
	ui.step_frame(1)
	check(preview.picture.texture == ui.texture_for(ui.m.f), "frame change updates preview")
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	root.push_input(esc)
	check(not preview.visible, "Esc closes only the preview")
	ui.toggle_native()
	await process_frame
	var right := InputEventMouseButton.new()
	right.pressed = true
	right.button_index = MOUSE_BUTTON_RIGHT
	right.position = Vector2(8,8)
	preview.push_input(right)
	check(not preview.visible, "right click closes borderless preview")
	ui.toggle_native()
	ui.toggle_native()
	check(not preview.visible and ui.m.save_json() == before, "preview toggle does not change project bytes")
	var area := Rect2i(-1920,40,1920,1000)
	check(Preview.clamp_preview_position(Vector2i(4,0),Vector2i(80,80),area) == Vector2i(-80,40), "clamps correctly to a left-side monitor with a top taskbar")
	check(Preview.clamp_preview_position(Vector2i(999,999),Vector2i(80,80),Rect2i(0,0,70,70)) == Vector2i.ZERO, "oversize preview keeps real size and aligns to usable origin")
	print("NATIVE_PREVIEW " + JSON.stringify({"checks":checks,"failures":failures}))
	quit(int(not failures.is_empty()))
