extends SceneTree
# Run only on a disposable source copy: exercises and restores actual source files.
const APP := "res://main.tscn"
const SOURCE := "res://main.gd"
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

func edit(panel: Window, text: String) -> void:
	panel._edit.button_pressed = true
	panel._code.text = text
	panel._sync_controls()
	panel._request_save()

func wait_for_result(panel: Window) -> void:
	var deadline := Time.get_ticks_msec() + 14500
	while panel._run_pid > 0 and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout

func run() -> void:
	if OS.get_environment("FORJA_DEV_TEST_COPY") != "1":
		failures.append("refusing to edit source outside test copy")
		print(JSON.stringify(failures))
		quit(2)
		return
	root.size = Vector2i(1320, 850)
	var marker := FileAccess.open("user://welcome-v1", FileAccess.WRITE)
	marker.store_string("1")
	marker.close()
	var ui = load(APP).instantiate()
	root.add_child(ui)
	await process_frame
	var panel: Window = load("res://developer_panel.gd").open(ui)
	await process_frame
	var original := FileAccess.get_file_as_bytes(SOURCE)
	var text := panel._code.text as String
	var initial_state: String = ui.m.save_json()
	var old := 'path_join("ready"), "1")'
	check(text.count(old) == 1, "marker present")
	edit(panel, text.replace(old, 'path_join("ready"), "qa-fresh-code")'))
	check(FileAccess.get_file_as_bytes(SOURCE) == original and panel._run_pid == 0, "typing never writes or launches")
	panel._confirmed()
	await wait_for_result(panel)
	var ready_path := ProjectSettings.globalize_path("user://developer_runs/" + str(panel._run_token) + "/ready")
	check(FileAccess.file_exists(ready_path) and FileAccess.get_file_as_string(ready_path) == "qa-fresh-code", "fresh window executes exact saved code")
	check(ui.m.save_json() == initial_state, "original session unchanged")
	var saved := FileAccess.get_file_as_bytes(SOURCE)
	var valid := panel._code.text as String
	edit(panel, valid + '\nfunc ### invalid\n')
	panel._confirmed()
	check(FileAccess.get_file_as_bytes(SOURCE) == saved and panel._run_pid == 0 and "Guardado rechazado" in panel._status.text, "syntax failure prevents write")
	await process_frame
	check("main.gd:" in panel._status.text and panel._code.get_caret_line() >= valid.count("\n") - 1, "syntax error highlights the exact source line")
	edit(panel, valid.replace('write_text(DeveloperPanel.preview_dir(developer_preview_token).path_join("ready"), "qa-fresh-code")', 'assert(false, "QA startup error")'))
	panel._confirmed()
	await wait_for_result(panel)
	check(FileAccess.get_file_as_bytes(SOURCE) == saved and "se restauró" in panel._status.text and "QA startup error" in panel._status.text and "main.gd:" in panel._status.text, "preview failure restores known source")
	print("DEV_PREVIEW " + JSON.stringify({"checks": 7, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
