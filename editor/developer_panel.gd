extends RefCounted
## Local, opt-in source viewer; use DeveloperPanel.open(owner).
## Explicit save validates source and launches a fresh preview; typing never executes.

const NODE_NAME := "ForjaDeveloperPanel"

static func preview_token() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--forja-code-preview="):
			var token: String = arg.get_slice("=", 1)
			if token.length() == 24 and token.is_valid_hex_number():
				return token
	return ""


static func preview_dir(token: String) -> String:
	return ProjectSettings.globalize_path("user://developer_runs/" + token)


static func open(host: Node) -> Window:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return null
	var existing := host.get_node_or_null(NODE_NAME)
	if existing is SourceWindow:
		existing.present()
		return existing
	if existing != null:
		return null
	var panel := SourceWindow.new()
	panel.visible = false
	panel.name = NODE_NAME
	panel.host_ui = host
	host.add_child(panel)
	panel.present()
	return panel


class SourceWindow extends Window:
	const FILES := ["main.gd", "model.gd", "skin.gd"]
	const MAX_BYTES := 2 * 1024 * 1024

	var host_ui: Node
	var _files: OptionButton
	var _reload_button: Button
	var _edit: CheckButton
	var _save: Button
	var _close: Button
	var _code: CodeEdit
	var _info: Label
	var _status: Label
	var _confirm: ConfirmationDialog
	var _intent := ""
	var _selected := 0
	var _root := ""
	var _base := PackedByteArray()
	var _display_original := ""
	var _loaded := false
	var _editable_path := false
	var _crlf := false
	var _bom := false
	var _pending_path := ""
	var _pending_bytes := PackedByteArray()
	var _run_pid := 0
	var _run_token := ""
	var _run_until := 0
	var _run_timer: Timer
	var _run_source := ""
	var _run_backup := ""
	var _run_original := PackedByteArray()
	var _run_saved := PackedByteArray()

	func _ready() -> void:
		transient = true
		exclusive = true
		min_size = Vector2i(420, 300)
		close_requested.connect(_request_close)
		_run_timer = Timer.new()
		_run_timer.wait_time = 0.2
		add_child(_run_timer)
		_run_timer.timeout.connect(_poll_preview)
		var margin := MarginContainer.new()
		add_child(margin)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 14)
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", 8)
		margin.add_child(body)
		_info = Label.new()
		_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(_info)
		var bar := HFlowContainer.new()
		body.add_child(bar)
		_files = OptionButton.new()
		for fname in FILES:
			_files.add_item(fname)
		bar.add_child(_files)
		_files.item_selected.connect(_select_file)
		_reload_button = Button.new()
		bar.add_child(_reload_button)
		_reload_button.pressed.connect(_request_reload)
		_edit = CheckButton.new()
		bar.add_child(_edit)
		_edit.toggled.connect(_edit_toggled)
		_save = Button.new()
		bar.add_child(_save)
		_save.pressed.connect(_request_save)
		_close = Button.new()
		bar.add_child(_close)
		_close.pressed.connect(_request_close)
		_code = CodeEdit.new()
		_code.gutters_draw_line_numbers = true
		_code.editable = false
		_code.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_code.text_changed.connect(_sync_controls)
		body.add_child(_code)
		_status = Label.new()
		_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(_status)
		_confirm = ConfirmationDialog.new()
		_confirm.dialog_autowrap = true
		add_child(_confirm)
		_confirm.confirmed.connect(_confirmed)
		_confirm.canceled.connect(func(): _intent = ""; _pending_bytes = PackedByteArray())

	func _t(es: String, en: String) -> String:
		if is_instance_valid(host_ui) and "languages" in host_ui:
			var languages = host_ui.get("languages")
			if languages is Object and "selected" in languages:
				if str(languages.get("selected")).to_lower().begins_with("en"):
					return en
				return es
		return en if TranslationServer.get_locale().to_lower().begins_with("en") else es

	func present() -> void:
		if visible:
			grab_focus()
			return
		title = _t("Forja · Fuentes locales", "Forja · Local sources")
		_info.text = _t(
			"Guardá y probá el código en una ventana nueva con una copia del lienzo actual. La ventana original queda abierta. Escribir no ejecuta nada.",
			"Save and try your code in a new window with a copy of the current canvas. The original window stays open. Typing does not run anything."
		)
		_reload_button.text = _t("Volver a leer", "Read again")
		_edit.text = _t("Habilitar edición local", "Enable local editing")
		_save.text = _t("Guardar y probar…", "Save and preview…")
		_close.text = _t("Cerrar", "Close")
		_load_selected()
		popup_centered_clamped(Vector2i(940, 650), .91)
		_files.grab_focus()

	func _input(event: InputEvent) -> void:
		if not visible or get_last_exclusive_window() != self:
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			set_input_as_handled()
			_request_close()

	func _local_path(index: int) -> String:
		if index < 0 or index >= FILES.size():
			return ""
		# Export templates cannot write, even if shipped alongside a source copy.
		if not OS.has_feature("editor") or OS.has_feature("template"):
			return ""
		_root = ProjectSettings.globalize_path("res://").simplify_path()
		var dir := DirAccess.open(_root)
		if dir == null or not dir.file_exists("project.godot") or dir.is_link("project.godot"):
			return ""
		var filename: String = FILES[index]
		if not dir.file_exists(filename) or dir.is_link(filename):
			return ""
		return _root.path_join(filename)

	func _read_bytes(path: String, max_size: int = MAX_BYTES) -> PackedByteArray:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return PackedByteArray()
		var size := file.get_length()
		if size <= 0 or size > max_size:
			return PackedByteArray()
		return file.get_buffer(size)

	func _load_selected() -> void:
		_loaded = false
		_editable_path = false
		_edit.set_pressed_no_signal(false)
		_code.text = ""
		_display_original = ""
		_base = PackedByteArray()
		_bom = false
		_crlf = false
		var path := _local_path(_selected)
		if path.is_empty():
			_status.text = _t(
				"No hay fuentes GDScript sueltas de este proyecto. En un ejecutable exportado no se muestran los scripts compilados ni se puede guardar. Abrí la copia de código fuente con Godot.",
				"No standalone GDScript sources are available for this project. Exported builds do not expose compiled scripts or support saving here. Open the source copy in Godot."
			)
			_sync_controls()
			return
		var raw := _read_bytes(path)
		if raw.is_empty():
			_status.text = _t("Fuente vacía, inaccesible o mayor de 2 MiB.", "Source is empty, inaccessible or larger than 2 MiB.")
			_sync_controls()
			return
		var data := raw
		if raw.size() >= 3 and raw[0] == 239 and raw[1] == 187 and raw[2] == 191:
			_bom = true
			data = raw.slice(3)
		var text := data.get_string_from_utf8()
		if text.to_utf8_buffer() != data:
			_status.text = _t("Solo se admite texto UTF-8 válido.", "Only valid UTF-8 text is supported.")
			_sync_controls()
			return
		_base = raw
		_crlf = text.contains("\r\n")
		var norm := text.replace("\r\n", "\n")
		# Mixed/newline formats that cannot round-trip exactly can be inspected.
		_editable_path = not norm.contains("\r") and (not _crlf or norm.count("\n") == text.count("\r\n"))
		_loaded = true
		_code.text = norm
		_display_original = _code.text
		_status.text = _t("Lectura local · ", "Local source · ") + str(FILES[_selected])
		if not _editable_path:
			_status.text += _t(" · finales de línea mixtos, solo lectura.", " · mixed line endings, read-only.")
		_sync_controls()

	func _dirty() -> bool:
		return _loaded and _code.text != _display_original

	func _sync_controls() -> void:
		_edit.disabled = not _loaded or not _editable_path
		_code.editable = _run_pid == 0 and _loaded and _editable_path and _edit.button_pressed
		_files.disabled = _run_pid != 0
		_reload_button.disabled = _run_pid != 0
		_save.disabled = not _code.editable or not _dirty()

	func _select_file(which: int) -> void:
		if which == _selected:
			return
		if _dirty():
			_files.select(_selected)
			_status.text = _t("Guardá o volvé a leer para descartar el borrador antes de cambiar de archivo.", "Save or read again to discard the draft before changing files.")
			return
		_selected = which
		_load_selected()

	func _edit_toggled(on: bool) -> void:
		_sync_controls()
		if on and _code.editable:
			_status.text = _t("Edición habilitada. No se guarda hasta confirmarlo.", "Editing enabled. Nothing is saved until you confirm.")
			_code.grab_focus()

	func _ask(kind: String, message: String, action: String) -> void:
		_intent = kind
		_confirm.title = title
		_confirm.dialog_text = message
		_confirm.ok_button_text = action
		_confirm.cancel_button_text = _t("Cancelar", "Cancel")
		_confirm.popup_centered_clamped(Vector2i(500, 145), .88)

	func _request_reload() -> void:
		if _dirty():
			_ask("reload", _t("¿Descartar el borrador y volver a leer del disco?", "Discard the draft and read the file from disk again?"), _t("Descartar borrador", "Discard draft"))
		else:
			_load_selected()

	func _request_close() -> void:
		if _run_pid != 0:
			return
		if _dirty():
			_ask("close", _t("¿Cerrar el panel y descartar el borrador sin guardarlo?", "Close the panel and discard the unsaved draft?"), _t("Descartar y cerrar", "Discard and close"))
		else:
			hide()

	func _request_save() -> void:
		if not _code.editable or not _dirty():
			return
		var path := _local_path(_selected)
		if path.is_empty():
			_status.text = _t("El archivo ya no está disponible como fuente local.", "The file is no longer available as local source.")
			return
		var text := _code.text
		if _crlf:
			text = text.replace("\r\n", "\n").replace("\n", "\r\n")
		var bytes := text.to_utf8_buffer()
		if bytes.is_empty() or bytes.size() + (3 if _bom else 0) > MAX_BYTES:
			_status.text = _t("No se guardan archivos vacíos ni de más de 2 MiB.", "Empty files and files larger than 2 MiB cannot be saved.")
			return
		if _bom:
			var prefixed := PackedByteArray([239, 187, 191])
			prefixed.append_array(bytes)
			bytes = prefixed
		_pending_path = path
		_pending_bytes = bytes
		_ask("save", _t(
			"¿Guardar %s y ejecutar la versión nueva en otra ventana? Solo hacelo con código de confianza. La ventana original sigue abierta y queda un respaldo.",
			"Save %s and run the new version in another window? Only do this with code you trust. Your original window stays open and a backup is kept."
		) % FILES[_selected], _t("Guardar y probar", "Save and preview"))

	func _confirmed() -> void:
		_confirm.hide()
		var intent := _intent
		_intent = ""
		match intent:
			"reload":
				_load_selected()
			"close":
				_load_selected()
				hide()
			"save":
				_save_confirmed()
		_pending_path = ""
		_pending_bytes = PackedByteArray()

	func _write_bytes(path: String, bytes: PackedByteArray, limit: int = MAX_BYTES) -> bool:
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			return false
		var dir := DirAccess.open(path.get_base_dir())
		if dir == null or dir.is_link(path.get_file()):
			return false
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return false
		file.store_buffer(bytes)
		file.flush()
		var ok := file.get_error() == OK
		file.close()
		if ok and _read_bytes(path, limit) == bytes:
			return true
		DirAccess.remove_absolute(path)
		return false

	func _save_confirmed() -> void:
		var path := _local_path(_selected)
		if not _code.editable or path.is_empty() or path != _pending_path or _pending_bytes.is_empty():
			return
		if _read_bytes(path) != _base:
			_status.text = _t("El archivo cambió fuera del panel. No se sobrescribió: copiá tu borrador y volvé a leer.", "The file changed outside this panel. Nothing was overwritten; copy your draft and read again.")
			return
		var token := Crypto.new().generate_random_bytes(12).hex_encode()
		var staged := _root.path_join("forja_validate_" + token + ".gd")
		if not _write_bytes(staged, _pending_bytes):
			_status.text = _t("No se pudo preparar la validación. No se guardó.", "Could not stage validation. Nothing was saved.")
			return
		var logs: Array = []
		var exit_code := OS.execute(OS.get_executable_path(), [
			"--headless", "--path", _root, "--check-only", "--script", staged
		], logs, true)
		DirAccess.remove_absolute(staged)
		DirAccess.remove_absolute(staged + ".uid")
		if exit_code != 0:
			var issue := _read_issue(logs, staged.get_file())
			_status.text = _t("Guardado rechazado: la versión anterior sigue intacta.", "Save rejected: the previous version is unchanged.")
			_show_issue(issue)
			return
		var run_dir := _preview_dir(token)
		if DirAccess.make_dir_recursive_absolute(run_dir) != OK or not _write_snapshot(run_dir):
			_status.text = _t("No se pudo preparar una copia del proyecto para probar. No se guardó.", "Could not prepare a project copy for preview. Nothing was saved.")
			return
		var stamp := str(int(Time.get_unix_time_from_system())) + "-" + str(Time.get_ticks_usec())
		var folder := ProjectSettings.globalize_path("user://developer_backups/" + _root.sha256_text().substr(0, 12))
		if DirAccess.make_dir_recursive_absolute(folder) != OK:
			_status.text = _t("No se pudo crear la carpeta de respaldo. No se guardó.", "Could not create the backup folder. Nothing was saved.")
			return
		var backup := folder.path_join(str(FILES[_selected]) + "." + stamp + ".bak")
		if not _write_bytes(backup, _base):
			_status.text = _t("No se pudo verificar el respaldo. No se guardó.", "Could not verify the backup. Nothing was saved.")
			return
		var tmp := _root.path_join(".forja-source-" + stamp + ".tmp")
		if not _write_bytes(tmp, _pending_bytes):
			_status.text = _t("No se pudo preparar el archivo temporal. El original sigue intacto.", "Could not prepare the temporary file. The original is unchanged.")
			return
		# Recheck right before the replacement. Never delete the destination as a fallback.
		if _local_path(_selected) != path or _read_bytes(path) != _base:
			DirAccess.remove_absolute(tmp)
			_status.text = _t("La fuente cambió durante el guardado. No se sobrescribió.", "The source changed during saving and was not overwritten.")
			return
		if DirAccess.rename_absolute(tmp, path) != OK:
			DirAccess.remove_absolute(tmp)
			_status.text = _t("No se pudo reemplazar el archivo. Se conservó el respaldo: ", "Could not replace the file. The backup was kept: ") + backup
			return
		if _read_bytes(path) != _pending_bytes:
			_status.text = _t("No se pudo verificar la copia guardada. Conservá el respaldo: ", "Could not verify the saved copy. Keep the backup: ") + backup
			return
		_run_token = token
		_run_source = path
		_run_backup = backup
		_run_original = _base
		_run_saved = _pending_bytes
		_run_until = Time.get_ticks_msec() + 12000
		var args := PackedStringArray(["--path", _root, "--log-file", run_dir.path_join("startup.log")])
		if DisplayServer.get_name() == "headless":
			args.append_array(PackedStringArray(["--headless", "--quit-after", "15"]))
		args.append_array(PackedStringArray(["--", "--forja-code-preview=" + token]))
		_run_pid = OS.create_process(OS.get_executable_path(), args)
		if _run_pid <= 0:
			_finish_preview(false)
			return
		_status.text = _t("Comprobando el arranque de la versión nueva…", "Checking that the new version opens…")
		_sync_controls()
		_run_timer.start()

	func _preview_dir(token: String) -> String:
		return ProjectSettings.globalize_path("user://developer_runs/" + token)

	func _write_snapshot(directory: String) -> bool:
		if not is_instance_valid(host_ui) or not "m" in host_ui:
			return false
		var model = host_ui.get("m")
		if model == null or not model.has_method("save_json"):
			return false
		var data: String = model.save_json()
		return not data.is_empty() and _write_bytes(directory.path_join("project.json"), data.to_utf8_buffer(), data.to_utf8_buffer().size())

	func _read_issue(logs: Array, staged: String = "") -> Dictionary:
		var issue := {"detail": "", "file": "", "line": 0}
		if logs.is_empty():
			return issue
		var location := RegEx.new()
		location.compile("(?:res://)?([A-Za-z0-9_./-]+[.]gd):([0-9]+)")
		var seen := false
		var inspected := 0
		for line in str(logs[0]).split("\n", false):
			if not seen and ("SCRIPT ERROR" in line or "Parse Error:" in line or "Compile Error:" in line):
				issue.detail = line.strip_edges().replace("SCRIPT ERROR: ", "").left(420)
				seen = true
			if not seen:
				continue
			var match_line := location.search(line)
			if match_line != null:
				issue.file = match_line.get_string(1).get_file()
				if issue.file == staged:
					issue.file = FILES[_selected]
				issue.line = int(match_line.get_string(2))
				break
			inspected += 1
			if inspected >= 8:
				break
		return issue

	func _show_issue(issue: Dictionary) -> void:
		if not str(issue.detail).is_empty():
			_status.text += "\n" + str(issue.detail)
		if int(issue.line) > 0:
			_status.text += "\n%s:%d" % [issue.file, issue.line]
		else:
			_status.text += "\n" + _t("Godot no informó una línea de código.", "Godot reported no source line.")
		_focus_issue.call_deferred(str(issue.file), int(issue.line))

	func _focus_issue(file: String, source_line: int) -> void:
		if not visible:
			popup_centered_clamped(Vector2i(940, 650), .91)
		grab_focus()
		_code.grab_focus()
		if file == FILES[_selected] and source_line > 0 and source_line <= _code.get_line_count():
			_code.set_caret_line(source_line - 1)
			_code.set_caret_column(0)
			_code.select(source_line - 1, 0, source_line - 1, _code.get_line(source_line - 1).length())
			_code.center_viewport_to_caret()

	func _poll_preview() -> void:
		if FileAccess.file_exists(_preview_dir(_run_token).path_join("ready")):
			_finish_preview(true)
		elif not OS.is_process_running(_run_pid) or Time.get_ticks_msec() > _run_until:
			if OS.is_process_running(_run_pid):
				OS.kill(_run_pid)
			_finish_preview(false)

	func _finish_preview(ok: bool) -> void:
		_run_timer.stop()
		if ok:
			_base = _run_saved
			_display_original = _code.text
			_edit.set_pressed_no_signal(false)
			_status.text = _t("Guardado. Vista actualizada abierta en otra ventana; tu sesión original sigue intacta.", "Saved. The updated preview opened in another window; your original session is intact.")
		else:
			var rollback := _root.path_join(".forja-restore-" + _run_token + ".tmp")
			var restored := _local_path(_selected) == _run_source and _read_bytes(_run_source) == _run_saved and _write_bytes(rollback, _run_original) and DirAccess.rename_absolute(rollback, _run_source) == OK and _read_bytes(_run_source) == _run_original
			var run_log := FileAccess.get_file_as_string(_preview_dir(_run_token).path_join("startup.log")) if FileAccess.file_exists(_preview_dir(_run_token).path_join("startup.log")) else ""
			_status.text = _t("Guardado fallido: se restauró la versión anterior.", "Save failed: the previous version was restored.") if restored else _t("Guardado fallido: no se confirmó la restauración. Respaldo: ", "Save failed: restore not confirmed. Backup: ") + _run_backup
			_show_issue(_read_issue([run_log]))
			if FileAccess.file_exists(rollback):
				DirAccess.remove_absolute(rollback)
		_run_pid = 0
		_sync_controls()

