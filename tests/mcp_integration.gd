extends SceneTree
func _init(): call_deferred("run")
func run():
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await create_timer(.35).timeout
	ui.end_lesson()
	ui.reset_demo()
	var history = ui.m.history.size()
	var payload = ui.m.save_json()
	var dirty = ui.dirty
	var e = ui.tool_call("apply_palette_and_clean", {"frame":0})
	assert(e.has("error") and ui.m.save_json() == payload and ui.m.history.size() == history and ui.dirty == dirty)
	assert(not ui.m.p.clean)
	var ok = ui.tool_call("apply_palette_and_clean", {"frame":1})
	assert(ok.has("png") and ui.m.p.clean and ui.m.history.size() == history+1)
	ui.m.undo()
	assert(ui.m.save_json() == payload and not ui.m.p.clean)
	var data = FileAccess.open(ProjectSettings.globalize_path("user://ready"), FileAccess.WRITE)
	data.store_string("ok")
	print("PASS cleanup invalid/no mutation; valid/undo")

