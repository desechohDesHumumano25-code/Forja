extends Control
var languages = preload("res://languages.gd").new()
var translated_tips = []
var numeric_labels = []
var m = preload("res://model.gd").new()
var rotation_choice = OptionButton.new()
var board = Control.new()
var live_view = preload("res://continuous.gd").new()
var baked = Button.new()

func continuous():
	# A paused pose equal to F1 must not shift just because a different tab or
	# frame number changes the preview renderer. Keep smooth playback intact.
	if workspace != 1 or baked.button_pressed or checks.effects.button_pressed or m.a_has_experimental_light():
		return false
	return playing or (m.f != 0 and m.p.frames[m.f] != m.p.frames[0])

var board_texture: Texture2D
var bones = Tree.new()
var tracks = Control.new()
var track_scroll = ScrollContainer.new()
var note = Label.new()
var frame_label = Label.new()
var play_button: Button

var piece = LineEdit.new()
var pivot_provenance_label = Label.new()
var parent_menu = OptionButton.new()
var attachment_button: Button
var cycles = OptionButton.new()
var mode = OptionButton.new()
var ease = OptionButton.new()

var scale_png = OptionButton.new()
var support = OptionButton.new()
var checks = {}
var nums = {}
var refreshing = false
var playing = false

var zoom = 3.
var offset = Vector2.ZERO
var drag = {}
var start_key = Vector2i(-1, -1)
var clip_copy = []
var channel = []
var ghost
var cache = {}
var dirty = false
var autosave = 0.
var polling = 0.
const AUTHOR = "Sax"
var receipt = Label.new()
var receipt_timer = Timer.new()
var skin = preload("res://skin.gd").new()
var theme_menu = OptionButton.new()
var skins = ["Medianoche", "Claro"]
var gold
var mint
var muted
var sections = []
var current_path = ""
var ui_root
var tools_group = []
var tool_row = HBoxContainer.new()
var bg = ColorRect.new()
var hotkeys = {}
var divider
var rig_split = HSplitContainer.new()
var extra_ui = []


func list_skins():
	var folder = OS.get_executable_path().get_base_dir().path_join("Temas")

	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if file.get_extension().to_lower() == "json" and file.get_basename() not in skins:
				skins.append(file.get_basename())
	return folder


func apply_skin(i):
	var src = "res://" + skins[i] + ".txt" if i < 2 else list_skins().path_join(skins[i] + ".json")
	var data = JSON.parse_string(FileAccess.get_file_as_string(src))
	var defaults = JSON.parse_string(FileAccess.get_file_as_string("res://Medianoche.txt"))
	if not data is Dictionary:
		data = {}
	var ok = true
	for key in defaults:
		if key == "radius":
			if not (data.get(key) is float or data.get(key) is int) or data[key] < 0 or data[key] > 14:
				ok = false
		elif not data.get(key) is String or not data[key].is_valid_html_color():
			ok = false
	if not ok:
		data = defaults
		theme_menu.select(0)
		note.text = "Tema inválido · se usó Medianoche"
	theme = skin.build(data)
	gold = skin.colors.accent
	mint = skin.colors.mint
	muted = skin.colors.muted
	bg.color = skin.colors.base
	for pair in extra_ui:
		pair[0].add_theme_color_override("font_color", skin.colors[pair[1]])
	note.add_theme_color_override("font_color", mint)
	board.queue_redraw()
	tracks.queue_redraw()


func fold(parent, caption, expanded = false):
	var title_button = Button.new()
	title_button.set_meta("title",caption)
	title_button.toggle_mode = true
	title_button.button_pressed = expanded
	title_button.focus_mode = Control.FOCUS_NONE
	title_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_button.theme_type_variation = "Fold"
	var index = sections.size() + 1
	title_button.tooltip_text = tr(caption) + "    ·    Alt+" + str(index)
	put(parent, title_button)
	var body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	put(parent, body)
	body.visible = expanded
	title_button.text = ("−   " if expanded else "+   ") + tr(caption)
	title_button.toggled.connect(
		func(on):
			body.visible = on
			title_button.text = ("−   " if on else "+   ") + tr(caption)
	)
	sections.append(title_button)
	return body


func action_tip(b, caption, shortcut):
	translated_tips.append([b,caption,shortcut])
	b.tooltip_text = tr(caption)


func register(b, caption):
	var labels = {
		"Ejemplo": "Ctrl+Alt+L",
		"Nuevo": "Ctrl+N",
		"Abrir": "Ctrl+O",
		"Guardar": "Ctrl+S  /  Ctrl+Shift+S",
		"Deshacer": "Ctrl+Z",
		"Rehacer": "Ctrl+Y  /  Ctrl+Shift+Z",
		"Carpeta MCP": "Ctrl+M",
		"Exportar": "Ctrl+E",
		"Exportar a Godot": "Ctrl+E",
		"Reproducir": "Espacio",
		"<": "J  /  ,",
		">": "L  /  .",
		"−": "−",
		"+": "+",
		"Encuadrar": "Inicio",
		"+ PNG": "Ctrl+I",
		"Reemplazar": "Ctrl+Shift+I",
		"Quitar pieza": "Ctrl+Supr",
		"Copiar pose": "Ctrl+C",
		"Pegar pose": "Ctrl+V",
		"Copiar canal": "Ctrl+Shift+C",
		"Pegar canal": "Ctrl+Shift+V",
		"Fijar IK hasta": "Shift+I",
		"Aplicar tamaño": "Ctrl+Alt+T",
		"Cargar paleta GPL": "Ctrl+Alt+G",
		"+ Clave": "K",
		"Quitar": "Supr",
		"8 ↔ 40": "Shift+D",
		"Guardar ciclo": "Ctrl+Alt+S",
		"Cargar ciclo": "Ctrl+Alt+O",
		"PNG": "Ctrl+Shift+E",
		"Bucle": "B",
		"Oeste": "Shift+F",
		"Anterior": "A",
		"Reflejar pieza": "F",
		"Paleta y limpieza": "Shift+P",
		"Atajos": "F1"
	}
	var explain = {
		"<": "Cuadro anterior",
		">": "Cuadro siguiente",
		"Anterior": "Mostrar el cuadro anterior",
		"Reproducir": "Reproducir / Pausar",
		"Quitar": "Quitar clave",
		"−": "Alejar",
		"+": "Acercar",
		"PNG": "Exportar cuadro PNG",
		"Guardar": "Guardar / Guardar como",
		"Oeste": "Espejar el personaje",
		"Reemplazar": "Reemplazar la pieza por un PNG",
		"8 ↔ 40": "Cambiar duración y remuestrear"
	}
	if not labels.has(caption):
		return
	action_tip(b, explain.get(caption, caption), labels[caption])
	hotkeys[caption] = b


func trigger(id):
	var button = hotkeys[id]
	if button.disabled:
		return
	if button is CheckButton:
		button.button_pressed = not button.button_pressed
	else:
		button.pressed.emit()


func help_keys():
	if has_method("open_shortcut_settings"):
		call("open_shortcut_settings")


func save_project():
	center_discard()
	parts_canvas.finish_stroke()
	finish_dab()
	if tutorial_step >= 0:
		choose("save")
		return
	if current_path.is_empty():
		choose("save")
	else:
		file_action(current_path, "save")


func stop_for_edit():
	if playing:
		playing = false
		play_button.text = "Reproducir"
		play_button.icon = icons.play
		board.queue_redraw()


func select_mode(i):
	set_center_tool("")
	cancel_frame_retouch()
	if assembly and i in [6, 7]:
		parts_canvas.choose(0)
		parts_canvas.erase = i == 7
		parts_canvas.get_meta("rubber" if i == 7 else "pen").button_pressed = true
		note.text = "Retoque sobre la pieza aislada"
		mode.select(0)
		for tool in tools_group:
			tool.button_pressed = tool.get_meta("mode") == 0
		return
	if layout_ready and tutorial_step < 0:
		if assembly and i == 3:
			change_workspace(1, false)
		if i in [6, 7] and workspace != 2:
			change_workspace(2, false)
		elif (workspace == 2 and i not in [4,6,7]) or (workspace == 3 and i != 4):
			change_workspace(1, false)
	sampling = false
	if is_instance_valid(dropper):
		dropper.set_pressed_no_signal(false)
	mode.select(i)
	drawing_sync_cursor()
	if i in [1, 2, 3, 5] and not (skip_helper and m.images.size() == 1):
		root_mode = false
		selected_piece = -2
		update_view(false)
	if i in [6, 7] or workspace == 2:
		frame_tools.show()
	else:
		frame_tools.hide()
	board.queue_redraw()
	for j in tools_group.size():
		tools_group[j].button_pressed = i == tools_group[j].get_meta("mode")
	if workspace == 2 and i in [4,6,7]:
		var tool_names := {4:retouch_text("Mano", "Hand"), 6:retouch_text("Pincel", "Pencil"), 7:retouch_text("Goma", "Eraser")}
		note.text = tr("Herramienta   ·   ") + tool_names[i]
	else:
		note.text = tr("Herramienta   ·   ") + tr(mode.get_item_text(i))


func sync_transform_toolbar() -> void:
	sync_reference_toolbar()
	var en: bool = languages.selected.get_slice("_", 0) == "en"
	var captions := ["Move", "Rotate", "Axis", "IK", "View", "Depth order"] if en else ["Mover", "Rotar", "Eje", "IK", "Vista", "Orden por profundidad"]
	var defaults := ["M", "R", "E", "I", "V", "P"]
	var actions := ["move", "rotate", "pivot", "ik", "pan", "depth"]
	for item in tool_row.get_children():
		if not item.has_meta("mode"):
			continue
		var i: int = item.get_meta("mode")
		if i >= 0 and i < captions.size():
			item.text = captions[i]
			item.accessibility_name = captions[i]
			var chord: String = str(call("shortcut_label", actions[i])) if has_method("shortcut_label") else defaults[i]
			item.tooltip_text = "%s · %s" % [captions[i], chord]
			mode.set_item_text(i, item.text)
			mode.get_popup().set_item_tooltip(i, item.text)


func compact_tools():
	mode.hide()
	tool_row.show()
	if not workspace_tabs.is_empty():
		if layout_ready:
			project_info()
		for b in workspace_tabs:
			b.custom_minimum_size.x = 90 if size.x >= 1310 else 0


func next_theme():
	var i = (theme_menu.selected + 1) % skins.size()
	choose_theme(i)


const WORKSPACES = ["Retoque", "Animación", "Dibujo", "Revisión"]
const LAYOUT_FILE = "user://espacios.cfg"
var workspace = 1
var workspace_tabs = []
var edges = []
var prop_split = HSplitContainer.new()
var layouts = []
var layout_ready = false
var dirty_star
var review_tools
var tool_space
var dropper
var sampling = false
var pre_lesson_space = 1
var pre_lesson_mode = 0
var preferences = ConfigFile.new()
var recent_paths = []
var layout_presets = {}
var menu_buttons = {}


func menu_display_caption(text: String) -> String:
	var edge := text.rfind("    ")
	if edge < 0:
		return text.trim_suffix(" (T)") if text == "Tema (T)" else text
	var suffix := text.substr(edge + 4).strip_edges()
	if suffix.begins_with("Ctrl+") or suffix.begins_with("Shift+") or suffix in ["F1","F2","F3","F4","F5","F6","F7","F8","Tab","H","C","T","+","−","Inicio"]:
		return text.left(edge)
	return text


func build_dropdown(host, caption, entries):
	var button = MenuButton.new()
	button.text = caption
	button.focus_mode = FOCUS_NONE
	button.flat = true
	put(host, button)
	menu_buttons[caption] = button
	button.set_meta("tour_entries", entries)
	var popup = button.get_popup()
	var commands = []
	popup.about_to_popup.connect(func():
		popup.clear(true)
		commands.clear()
		var items = entries.call() if entries is Callable else entries
		for pair in items:
			if pair.is_empty():
				popup.add_separator()
			elif pair[1] is Array:
				var child = PopupMenu.new()
				popup.add_child(child)
				popup.add_submenu_node_item(menu_display_caption(pair[0]), child)
				var options = pair[1]
				for option in options:
					child.add_item(menu_display_caption(option[0]))
				child.index_pressed.connect(func(idx): options[idx][1].call_deferred())
			else:
				popup.add_item(menu_display_caption(pair[0]))
			commands.append(pair[1] if pair.size() > 1 else null)
	)
	popup.index_pressed.connect(func(idx):
		if commands[idx] is Callable:
			commands[idx].call_deferred()
	)
	return button


func file_entries():
	var items = [["Nuevo    Ctrl+N", trigger.bind("Nuevo")], ["Abrir JSON    Ctrl+O", trigger.bind("Abrir")]]
	var recent = []
	for path in recent_paths:
		recent.append([path.get_file(), open_recent.bind(path)])
	if not recent.is_empty():
		items.append(["Recientes", recent])
	return items + [["Recargar    F5", reload_project], ["Ejemplo", trigger.bind("Ejemplo")], [],
		["Guardar    Ctrl+S", save_project], ["Guardar como    Ctrl+Shift+S", choose.bind("save")], [],
		["Agregar pieza", choose.bind("add")], ["Importar plancha", choose.bind("sheet")],
		["Exportar cuadro PNG    Ctrl+Shift+E", choose.bind("png")], ["Exportar    Ctrl+E", begin_review.bind("export")],
		[], ["Carpeta MCP    Ctrl+M", trigger.bind("Carpeta MCP")]]


func open_recent(path):
	if not drawing_can_switch_document():
		return
	if lesson_guard():
		return
	if not FileAccess.file_exists(path):
		note.text = tr("No se encontró ") + path
		return
	if session_modified:
		confirm(tr("¿Abrir ") + path.get_file() + tr(" y descartar los cambios sin guardar?"), file_action.bind(path, "open"))
	else:
		file_action(path, "open")


func window_entries():
	var themes = []
	for i in skins.size():
		themes.append([("✓  " if theme_menu.selected == i else "") + tr(skins[i]), choose_theme.bind(i)])
	var available = language_entries()
	var items = [["Idioma", available], ["Tema (T)", themes], []]
	for i in 3:
		items.append([(tr("Ocultar ") if docks()[i].visible else tr("Mostrar ")) + ["RIG    F6",tr("propiedades    F7"),tr("claves    F8")][i], toggle_panel.bind(i)])
	items.append_array([["Alternar paneles    Tab", toggle_panels], ["Laterales    Shift+Tab", toggle_panels.bind(true)], [],
		["Guardar distribución personalizada…", name_layout], ["Restaurar distribución", reset_layout]])
	var saved = []
	for key in layout_presets:
		saved.append([key, restore_named.bind(key)])
	if not saved.is_empty():
		items.append(["Mis distribuciones", saved])
	return items


func open_languages():
	if not DirAccess.dir_exists_absolute(languages.folder):
		DirAccess.make_dir_recursive_absolute(languages.folder)
	if OS.shell_open(languages.folder) != OK:
		note.text = languages.folder


func reload_languages():
	languages.scan()
	set_language(languages.selected)


func set_language(locale):
	languages.activate(locale)
	if not layout_ready:
		return
	language_button.text = languages.selected.to_upper()
	sync_transform_toolbar()
	for entry in translated_tips:
		entry[0].tooltip_text = tr(entry[1])
	for pair in numeric_labels:
		pair[0].text = tr(pair[1]) + "  ↔"
	for i in sections.size():
		var b = sections[i]
		var cap = tr(b.get_meta("title"))
		b.text = ("−   " if b.button_pressed else "+   ") + cap
		b.tooltip_text = cap + "    ·    Alt+" + str(i+1)
	for i in gizmo_buttons.size():
		gizmo_buttons[i].tooltip_text = tr("Mostrar u ocultar ") + tr(gizmo_buttons[i].text).to_lower()
	sync_root_label()
	for i in tree_items:
		var item = tree_items[i]
		var info = tr("Trasladar el rig completo en todos los ciclos") if i == -1 else tr("Escala %d× · Bloque detectado %d×") % [m.p.sizes[i],m.block_size(m.images[i])]
		var total = item.get_meta("descendants",0)
		set_rig_count(item,total,info,false)
		if i >= 0:
			sync_links(item)
			sync_eye(item,i)
	bones.queue_redraw()
	project_info()
	board.queue_redraw()
	tracks.queue_redraw()
	note.text = tr("Idioma aplicado") + " · " + languages.names[languages.selected]
	if not languages.warnings.is_empty():
		note.text += " · " + tr("Traducciones omitidas") + " · " + ", ".join(languages.warnings.slice(0,3))
	sync_frame_retouch_ui()
	sync_pencil_label()
	if tutorial_step >= 0:
		lesson_prompt()
	preferences.set_value("app","language",languages.selected)
	if tutorial_step >= 0:
		preferences.save(LAYOUT_FILE)
	else:
		save_layout()


func _exit_tree():
	languages.clear()


func choose_theme(i):
	theme_menu.select(i)
	apply_skin(i)
	save_layout()


func about_forja():
	var dialog = AcceptDialog.new()
	add_child(dialog)
	dialog.title = "Acerca de Forja"
	dialog.dialog_text = tr("Forja v0.9.8 Beta · por ") + AUTHOR + tr("\nAnimación 2D por piezas · GNU GPL v3.0") + "\n\n" + retouch_text("La IA no es tu enemiga", "AI is not your enemy")
	dialog.visibility_changed.connect(func():
		if not dialog.visible: dialog.queue_free()
	)
	dialog.popup_centered()


var language_button: MenuButton

func build_menus(header):
	build_dropdown(header, "Archivo", file_entries)
	build_dropdown(header, "Editar", [["Deshacer    Ctrl+Z",undo.bind(true)], ["Rehacer    Ctrl+Y",undo.bind(false)], [],
		["Descontaminar pieza",show_decontam], ["Duplicar pieza", rig_action.bind(1)], ["Copiar pose", trigger.bind("Copiar pose")], ["Pegar pose", trigger.bind("Pegar pose")],
		["Ciclos    F4",show_library], ["Cargar paleta GPL",choose.bind("gpl")], ["Preferencias de interfaz", func(): menu_buttons["Ventana"].show_popup()]])
	build_dropdown(header, "Ver", view_entries)
	build_dropdown(header, "Ventana", window_entries)
	var settings_menu = build_dropdown(header, "Ajustes", func():
		return [[retouch_text("Atajos de teclado…","Keyboard shortcuts…"), open_shortcut_settings]]
	)
	settings_menu.tooltip_text = retouch_text("Ajustes de Forja","Forja settings")
	settings_menu.set_meta("settings_menu", true)
	build_dropdown(header, "Ayuda", help_menu_entries)
	language_button = build_dropdown(header, languages.selected.to_upper(), language_entries)
	language_button.tooltip_text = "Idioma / Language"


func help_menu_entries() -> Array:
	var tutorials := [
		[retouch_text("Navegación", "Navigation"), open_menu_tour],
		[retouch_text("Capacidades", "Capabilities"), start_lesson],
	]
	return [[retouch_text("Tutoriales", "Tutorials"), tutorials], ["Atajos    F1",help_keys], ["Documentación",show_docs], ["Acerca de Forja",about_forja]]


var menu_tour: Window


func open_menu_tour() -> void:
	if not is_instance_valid(menu_tour):
		menu_tour = preload("res://menu_tour.gd").new()
		menu_tour.visible = false
		menu_tour.host = self
		menu_tour.theme = theme
		add_child(menu_tour)
	menu_tour.start()


func view_entries():
	var items = [["Alternar guías",toggle_gizmos],["Cuadrícula de píxeles    H", toggle_grid],["Centro    C",func(): center_toggle.button_pressed = not center_toggle.button_pressed],
		["Círculo",func(): gizmo_buttons[0].button_pressed = not circle],["Ejes",func(): gizmo_buttons[1].button_pressed = not axes],
		["Vista 1:1",toggle_native],["Acercar    +",magnify.bind(1.25)],["Alejar    −",magnify.bind(0.8)],["Encuadrar    Inicio",fit]]
	if workspace != 3:
		items.append([retouch_text("Imagen de referencia…", "Reference image…"), open_reference_controls])
		items.append([retouch_text("Iluminación experimental…", "Experimental lighting…"), open_experimental_light])
		if experimental_light_visible() or m.a_has_experimental_light():
			var light_label: String = retouch_text("Mostrar sol y brillo", "Show sun and highlights") if experimental_light_hidden() else retouch_text("Ocultar sol y brillo", "Hide sun and highlights")
			items.append([light_label, experimental_light_toggle_visibility])
	if workspace == 2:
		var options := []
		for i in CENTER_BACKGROUNDS.size():
			options.append([("✓  " if i == center_background else "") + tr(["Tema","Claro","Oscuro","Gris","Magenta"][i]),set_center_background.bind(i)])
		items.append([tr("Fondo de vista"),options])
	return items


# The reference is editor-view state only, never project or render-model data.
var reference_texture: ImageTexture
var reference_opacity := 0.45
var reference_scale := 1.0
var reference_position := Vector2i.ZERO
var reference_visible := false
var reference_name := ""
var reference_dialog: AcceptDialog
var reference_buttons: HBoxContainer
var reference_photo: Button
var reference_eye: Button


func build_reference_toolbar(parent: Control) -> void:
	reference_buttons = HBoxContainer.new()
	parent.add_child(reference_buttons)
	for key in ["photo", "eye"]:
		var item := Button.new()
		item.theme_type_variation = "Tool"
		item.icon = icons[key]
		item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.add_theme_constant_override("icon_max_width", 16)
		item.custom_minimum_size = Vector2(30, 28)
		reference_buttons.add_child(item)
		if key == "photo":
			reference_photo = item
			item.pressed.connect(open_reference_controls)
		else:
			reference_eye = item
			item.toggle_mode = true
			item.toggled.connect(set_reference_visibility)
	sync_reference_toolbar()


func sync_reference_toolbar() -> void:
	if not is_instance_valid(reference_buttons):
		return
	reference_buttons.visible = workspace != 3
	reference_photo.tooltip_text = retouch_text("Imagen de referencia…", "Reference image…")
	reference_photo.accessibility_name = reference_photo.tooltip_text
	reference_eye.disabled = reference_texture == null
	reference_eye.set_pressed_no_signal(reference_visible)
	reference_eye.icon = icons["eye"] if reference_visible or not reference_texture else icons["off"]
	reference_eye.add_theme_color_override("icon_disabled_color", Color(0.58, 0.58, 0.58, 0.75))
	reference_eye.tooltip_text = retouch_text("No hay referencia cargada", "No reference loaded") if not reference_texture else retouch_text("Ocultar referencia", "Hide reference") if reference_visible else retouch_text("Mostrar referencia", "Show reference")
	reference_eye.accessibility_name = reference_eye.tooltip_text


func set_reference_visibility(enabled: bool) -> void:
	reference_visible = enabled and reference_texture != null
	sync_reference_toolbar()
	board.queue_redraw()



func load_canvas_reference(path: String) -> bool:
	var image := Image.new()
	if image.load(path) != OK or image.is_empty() or image.get_width() > 4096 or image.get_height() > 4096:
		note.text = retouch_text("No se pudo cargar la referencia PNG (máx. 4096 × 4096).", "Could not load PNG reference (max. 4096 × 4096).")
		return false
	reference_texture = ImageTexture.create_from_image(image)
	reference_name = path.get_file()
	reference_scale = 1.0
	reference_position = ((Vector2(m.w(), m.h()) - Vector2(image.get_size())) / 2).floor()
	set_reference_visibility(true)
	return true


func clear_canvas_reference():
	reference_texture = null
	reference_name = ""
	reference_scale = 1.0
	set_reference_visibility(false)


func choose_canvas_reference():
	var picker := FileDialog.new()
	add_child(picker)
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.use_native_dialog = true
	picker.title = retouch_text("Cargar PNG como referencia", "Load PNG as reference")
	picker.add_filter("*.png", "PNG")
	picker.file_selected.connect(func(path):
		if load_canvas_reference(path):
			open_reference_controls.call_deferred()
		picker.queue_free()
	)
	picker.canceled.connect(picker.queue_free)
	picker.popup_centered_ratio(0.65)


func open_reference_controls():
	if is_instance_valid(reference_dialog):
		reference_dialog.hide()
		reference_dialog.queue_free()
	var dialog := AcceptDialog.new()
	reference_dialog = dialog
	add_child(dialog)
	dialog.title = retouch_text("Imagen de referencia", "Reference image")
	dialog.ok_button_text = retouch_text("Listo", "Done")
	var host := VBoxContainer.new()
	dialog.add_child(host)
	txt(host, reference_name if reference_texture else retouch_text("No hay referencia cargada.", "No reference loaded."))
	var actions = row(host)
	btn(actions, retouch_text("Cargar PNG…", "Load PNG…"), func():
		dialog.hide()
		choose_canvas_reference.call_deferred()
	)
	var remove = btn(actions, retouch_text("Quitar referencia", "Remove reference"), func():
		clear_canvas_reference()
		open_reference_controls.call_deferred()
	)
	remove.disabled = reference_texture == null
	var visibility := CheckBox.new()
	visibility.text = retouch_text("Mostrar referencia (no recibe clics)", "Show reference (click-through)")
	visibility.button_pressed = reference_visible
	visibility.disabled = reference_texture == null
	host.add_child(visibility)
	visibility.toggled.connect(set_reference_visibility)
	var alpha_row = row(host)
	txt(alpha_row, retouch_text("Opacidad", "Opacity"))
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = reference_opacity * 100
	slider.editable = reference_texture != null
	put(alpha_row, slider, true)
	var value_label = txt(alpha_row, "%d%%" % int(slider.value))
	slider.value_changed.connect(func(v):
		reference_opacity = v / 100.0
		value_label.text = "%d%%" % int(v)
		board.queue_redraw()
	)
	var scale_row = row(host)
	txt(scale_row, retouch_text("Escala", "Scale"))
	var scale_slider := HSlider.new()
	scale_slider.name = "ReferenceScale"
	scale_slider.min_value = 10
	scale_slider.max_value = 400
	scale_slider.step = 1
	scale_slider.value = reference_scale * 100.0
	scale_slider.editable = reference_texture != null
	scale_slider.tooltip_text = retouch_text("Escala de la referencia, sin cambiar el lienzo", "Reference scale, without changing the canvas")
	scale_slider.accessibility_name = scale_slider.tooltip_text
	put(scale_row, scale_slider, true)
	var scale_label = txt(scale_row, "%d%%" % int(scale_slider.value))
	scale_slider.value_changed.connect(func(v):
		reference_scale = v / 100.0
		scale_label.text = "%d%%" % int(v)
		board.queue_redraw()
	)
	var location = row(host)
	for axis in 2:
		txt(location, ["X", "Y"][axis])
		var coordinate := SpinBox.new()
		coordinate.min_value = -4096
		coordinate.max_value = 4096
		coordinate.value = reference_position[axis]
		coordinate.editable = reference_texture != null
		location.add_child(coordinate)
		coordinate.value_changed.connect(func(v):
			reference_position[axis] = int(v)
			board.queue_redraw()
		)
	txt(host, retouch_text("Solo se ve en el editor. No sale al exportar.", "Editor view only. Not included in exports."))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(410, 280))


func draw_canvas_reference(area: Rect2):
	if workspace == 3 or not reference_visible or not reference_texture or reference_opacity <= 0.0:
		return
	var factor: float = zoom * reference_scale
	var full := Rect2(offset + Vector2(reference_position) * zoom, reference_texture.get_size() * factor)
	var clipped := full.intersection(area)
	if not clipped.has_area():
		return
	var source := Rect2((clipped.position - full.position) / factor, clipped.size / factor)
	board.draw_texture_rect_region(reference_texture, clipped, source, Color(1, 1, 1, reference_opacity))


func show_docs():
	var path = OS.get_executable_path().get_base_dir().path_join("README.md")
	if not FileAccess.file_exists(path):
		path = ProjectSettings.globalize_path("res://").get_base_dir().path_join("../README.md").simplify_path()
	if FileAccess.file_exists(path):
		OS.shell_open(path)
	else:
		help_keys()


func docks():
	return [left_panel,side_panel,timeline_panel]


func defaults_for(id):
	var shown = [[true,true,false],[true,true,true],[false,false,false],[false,false,true]][id]
	return {"shown":shown,"sizes":[269,-260, -195 if id == 3 else -235], "scroll":[0,0,0,0]}


func init_layout():
	recent_paths = preferences.get_value("app","recent",[])
	layout_presets = preferences.get_value("app","layout_presets",{})
	for i in WORKSPACES.size():
		layouts.append(preferences.get_value("spaces",str(i),defaults_for(i)))
	for i in 3:
		var split = [rig_split,prop_split,divider][i]
		split.get_drag_area_control().gui_input.connect(reset_handle.bind(i))
		split.get_drag_area_control().tooltip_text = "Arrastrá para cambiar el tamaño · Doble clic para restaurar"
	layout_ready = true
	var theme_id = skins.find(preferences.get_value("app","theme",skins[0]))
	if theme_id > 0:
		theme_menu.select(theme_id)
		apply_skin(theme_id)
	change_workspace(1,false,false)
	compact_tools()


func reset_handle(e,i):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.double_click:
		[rig_split,prop_split,divider][i].split_offset = defaults_for(workspace).sizes[i]


func remember_layout():
	if not layout_ready or tutorial_step >= 0:
		return
	var state = layouts[workspace]
	state.shown = docks().map(func(d): return d.visible)
	for i in 3:
		if state.shown[i] and not dock_windows.has(i):
			state.sizes[i] = [rig_split,prop_split,divider][i].split_offset
	var current_scroll = [bones.get_scroll().y,inspector_scroll.scroll_vertical,track_scroll.scroll_vertical,time_scroll.value]
	for i in 4:
		if state.shown[mini(i,2)]:
			state.scroll[i] = current_scroll[i]


func save_layout():
	if not layout_ready or tutorial_step >= 0 or not developer_preview_token.is_empty():
		return
	remember_layout()
	for i in WORKSPACES.size():
		preferences.set_value("spaces",str(i),layouts[i])
	preferences.set_value("app","layout_presets",layout_presets)
	preferences.set_value("app","recent",recent_paths)
	preferences.set_value("app","theme",skins[theme_menu.selected])
	if preferences.save(LAYOUT_FILE) != OK:
		note.text = "No se pudo guardar la distribución"


func set_visibility(shown):
	if is_instance_valid(dock_preview) and dock_preview.busy():
		cancel_dock_drag()
	for i in 3:
		if not shown[i] and dock_windows.has(i):
			attach_dock_window(i, false)
		var dock = docks()[i]
		var owner = get_viewport().gui_get_focus_owner()
		if not shown[i] and owner and (owner == dock or dock.is_ancestor_of(owner)):
			board.grab_focus()
		dock.visible = shown[i]
		edges[i].visible = dock_windows.has(i) or (not shown[i] and not (i == 2 and workspace == 2))
	if is_instance_valid(drawing_transport):
		drawing_transport.visible = workspace == 2 and not shown[2]
	if not shown[2]:
		scrub_frames = false
		stop_time_pan()
		start_key = Vector2i(-1,-1)


const DockPreview = preload("res://dock_preview.gd")
var dock_preview: Control
var dock_windows: Dictionary = {}
var dock_press_workspace := -1
var dock_drag_index := -1
var dock_grab := Vector2.ZERO
var dock_system_poll := false
var dock_initial_grab := Vector2.ZERO
var dock_drag_start := Vector2.ZERO
var dock_align_on_move := false
var dock_screen_offset := Vector2.ZERO


func dock_controls(panel_index: int) -> Control:
	return [rig_split, prop_split, divider][panel_index]


func dock_title(panel_index: int) -> String:
	return ["RIG", retouch_text("Propiedades","Properties"), retouch_text("Claves","Keys")][panel_index]


func dock_feedback(panel_index: int, detached: bool) -> void:
	var title := dock_title(panel_index)
	if detached:
		note.text = retouch_text("%s flotante · Arrastrá desde un hueco al marco azul o pulsá Acoplar.","%s floating · Drag any empty space to the blue frame or use Dock.") % title
	else:
		note.text = retouch_text("%s acoplado.","%s docked.") % title


func ensure_dock_preview() -> void:
	if is_instance_valid(dock_preview):
		return
	dock_preview = DockPreview.new()
	add_child(dock_preview)
	dock_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dock_preview.z_index = 200
	dock_preview.detach_requested.connect(float_dock_window)
	dock_preview.attach_requested.connect(attach_dock_window)


# Native screen transforms stop at the client origin. Embedded windows
# already include their offset within the main viewport.
func dock_screen_transform(window: Window) -> Transform2D:
	var transform := window.get_screen_transform()
	if not window.is_embedded() and DisplayServer.get_name() != "headless":
		transform.origin += Vector2(window.position)
		if window == get_window():
			transform.origin += dock_screen_offset
	return transform


func dock_point_from_screen(point: Vector2) -> Vector2:
	return dock_screen_transform(get_window()).affine_inverse() * point


func dock_caption_point(caption: Control, point: Vector2) -> Vector2:
	var source := caption.get_window()
	var local := caption.get_global_transform_with_canvas() * point
	return local if source == get_window() else dock_point_from_screen(dock_screen_transform(source) * local)


func bind_dock_header(caption: Label, panel_index: int):
	caption.mouse_filter = Control.MOUSE_FILTER_STOP
	caption.mouse_default_cursor_shape = Control.CURSOR_DRAG
	caption.tooltip_text = retouch_text("Mantén pulsado un espacio libre para separar el panel. Arrástralo al marco azul para acoplarlo.",
		"Hold an empty space to undock. Drag the panel to the blue outline to dock it.")
	caption.gui_input.connect(dock_header_input.bind(caption,panel_index))


func dock_header_input(e, caption: Label, panel_index: int):
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	if tutorial_step >= 0 or not docks()[panel_index].is_visible_in_tree():
		return
	ensure_dock_preview()
	var pointer := dock_caption_point(caption,e.position)
	if dock_windows.has(panel_index):
		begin_dock_drag(panel_index,pointer)
	elif not dock_preview.busy():
		dock_press_workspace = workspace
		dock_preview.arm(panel_index,pointer)
	caption.accept_event()


# Only take presses in gaps. Controls keep their input,
# and empty space in containers or below the RIG tree can start a short hold.
func dock_clear_space(control: Control, point: Vector2) -> bool:
	if not control.is_visible_in_tree():
		return true
	var local := control.get_global_transform_with_canvas().affine_inverse() * point
	var inside := Rect2(Vector2.ZERO, control.size).has_point(local)
	if not inside and control.clip_contents:
		return true
	if inside:
		if control == tracks and (local.y < track_scroll.scroll_vertical + 25 or local.y < 25 * (timeline_ids.size() + 1)):
			return false
		if control is Label and control.mouse_default_cursor_shape == Control.CURSOR_HSIZE:
			return false
		if control is BaseButton or control is Range or control is SpinBox or control is LineEdit or control is TextEdit:
			return false
		if control is Tree:
			var item = control.get_item_at_position(local)
			if control.get_button_id_at_position(local) != -1:
				return false
			if item and (control != bones or local.x <= rig_label_end(item)):
				return false
	for child in control.get_children(true):
		if child is Control and not dock_clear_space(child,point):
			return false
	return true


func watch_dock_press(e) -> void:
	if not (e is InputEventMouseButton and e.pressed and not e.double_click and e.button_index == MOUSE_BUTTON_LEFT):
		return
	if not layout_ready or tutorial_step >= 0 or get_window().get_last_exclusive_window() != get_window():
		return
	for i in 3:
		if dock_windows.has(i):
			continue
		var dock: Control = docks()[i]
		if not dock.is_visible_in_tree() or not dock.get_global_rect().has_point(e.position) or not dock_clear_space(dock,e.position):
			continue
		ensure_dock_preview()
		# The editor can host the game inside another native window.
		if DisplayServer.get_name() != "headless" and not get_window().is_embedded():
			dock_screen_offset = Vector2(DisplayServer.mouse_get_position()) - Vector2(get_window().position) - get_window().get_screen_transform() * e.position
		dock_press_workspace = workspace
		dock_preview.arm(i,e.position)
		get_viewport().set_input_as_handled()
		break


func float_dock_window(panel_index: int, pointer: Vector2) -> void:
	if dock_press_workspace != workspace or panel_index not in [0,1,2] or dock_windows.has(panel_index):
		return
	var dock: Control = docks()[panel_index]
	if not dock.is_visible_in_tree():
		return
	var rect := dock.get_global_rect()
	var window := Window.new()
	window.visible = false
	window.force_native = DisplayServer.get_name() != "headless"
	window.transient = true
	window.title = "Forja · " + dock_title(panel_index)
	window.theme = theme
	window.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	window.min_size = Vector2i(dock.get_combined_minimum_size().ceil()) + Vector2i(0,34)
	window.size = Vector2i(rect.size.round()) + Vector2i(0,34)
	window.close_requested.connect(attach_dock_window.bind(panel_index))
	window.window_input.connect(floating_dock_input.bind(panel_index))
	dock_windows[panel_index] = {"window":window, "parent":dock.get_parent(), "slot":dock.get_index(),
		"flags":dock.size_flags_vertical, "offset":dock_controls(panel_index).get("split_offset"), "rect":rect}
	add_child(window)
	var host := VBoxContainer.new()
	window.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tools := HBoxContainer.new()
	host.add_child(tools)
	var handle := Label.new()
	handle.text = "⠿  " + dock_title(panel_index)
	handle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	handle.custom_minimum_size.y = 30
	tools.add_child(handle)
	bind_dock_header(handle,panel_index)
	handle.tooltip_text = retouch_text("Arrastra a la franja azul para acoplar el panel.","Drag to the blue edge to dock this panel.")
	var dock_action: Button = btn(tools,"Acoplar",attach_dock_window.bind(panel_index))
	dock_action.focus_mode = Control.FOCUS_ALL
	dock_windows[panel_index]["host"] = host
	dock_windows[panel_index]["grab_handle"] = handle
	dock_windows[panel_index]["dock_action"] = dock_action
	dock.reparent(host,false)
	dock.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	dock.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Open toward the canvas so the blue return frame stays visible.
	var corner := Vector2(rect.end.x+10.0,rect.position.y) if panel_index == 0 else (
		Vector2(rect.position.x-rect.size.x-10.0,rect.position.y) if panel_index == 1 else
		Vector2(rect.position.x,rect.position.y-rect.size.y-44.0))
	corner = corner.max(Vector2(4,36))
	window.position = Vector2i(dock_position_pointer(window,corner).round())
	begin_dock_drag(panel_index,pointer)
	window.show()
	# The window manager may place a transient window at a slightly different origin.
	dock_grab = dock_position_pointer(window,pointer) - Vector2(window.position)
	# Keep the return frame visible on a stationary hold. Once the user moves,
	# keep the original point of the panel under the cursor, including the new bar.
	dock_initial_grab = pointer - rect.position + Vector2(0, 34)
	dock_drag_start = pointer
	dock_align_on_move = true
	edges[panel_index].show()
	if panel_index == 2 and is_instance_valid(drawing_transport):
		drawing_transport.hide()
	dock_feedback(panel_index,true)


func dock_position_pointer(window: Window, pointer: Vector2) -> Vector2:
	return pointer if window.is_embedded() or DisplayServer.get_name() == "headless" else dock_screen_transform(get_window()) * pointer


func dock_snap_rects(panel_index: int) -> Array[Rect2]:
	var bounds := dock_controls(panel_index).get_global_rect()
	var previous: Rect2 = dock_windows[panel_index].rect
	# The full original panel area is now the highlighted drop zone.
	var target := previous.intersection(bounds)
	return [target,target]

func begin_dock_drag(panel_index: int, pointer: Vector2) -> void:
	var window: Window = dock_windows[panel_index].window
	dock_drag_index = panel_index
	dock_align_on_move = false
	dock_system_poll = DisplayServer.get_name() != "headless" and DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT != 0
	dock_grab = dock_position_pointer(window,pointer) - Vector2(window.position)
	var rects := dock_snap_rects(panel_index)
	dock_preview.begin_drag(panel_index,pointer,rects[0],rects[1])
	dock_feedback(panel_index,true)


func cancel_dock_drag() -> void:
	if is_instance_valid(dock_preview):
		dock_preview.cancel()
	sync_dock_affordance(dock_drag_index,false)
	dock_system_poll = false
	dock_drag_index = -1


func attach_dock_window(panel_index: int, report := true) -> void:
	if not dock_windows.has(panel_index):
		return
	if panel_index == dock_drag_index:
		cancel_dock_drag()
	var state: Dictionary = dock_windows[panel_index]
	var dock: Control = docks()[panel_index]
	var parent: Control = state.parent
	var window: Window = state.window
	dock_windows.erase(panel_index)
	dock.reparent(parent,false)
	dock.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	dock.size_flags_vertical = state.flags
	parent.move_child(dock,state.slot)
	dock_controls(panel_index).set("split_offset",state.offset)
	window.hide()
	window.queue_free()
	edges[panel_index].hide()
	if report:
		dock_feedback(panel_index,false)


func dock_all_panels() -> void:
	cancel_dock_drag()
	for panel_index in dock_windows.keys():
		attach_dock_window(panel_index,false)


func floating_dock_input(e, panel_index: int) -> void:
	if not dock_windows.has(panel_index):
		return
	var window: Window = dock_windows[panel_index].window
	# Window.window_input sees all client-area presses before individual controls.
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if tutorial_step < 0 and not dock_preview.busy() and dock_clear_space(dock_windows[panel_index].host, e.position):
			var screen: Vector2 = dock_screen_transform(window) * e.position
			begin_dock_drag(panel_index, dock_point_from_screen(screen))
			window.set_input_as_handled()
			return
	if dock_drag_index == panel_index and e is InputEventMouse:
		var pointer: Vector2 = dock_point_from_screen(window.get_screen_transform() * e.position) if window.is_embedded() else dock_point_from_screen(Vector2(DisplayServer.mouse_get_position()))
		if handle_dock_input(e,pointer):
			window.set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			window.set_input_as_handled()
			if dock_drag_index == panel_index:
				cancel_dock_drag()
			else:
				attach_dock_window.call_deferred(panel_index)
		elif not (window.gui_get_focus_owner() is LineEdit or window.gui_get_focus_owner() is TextEdit):
			var mapped = key_bindings.remap(e)
			if is_history_shortcut(mapped):
				window.set_input_as_handled()
				undo(mapped.keycode == KEY_Z and not mapped.shift_pressed)


func sync_dock_affordance(panel_index: int, snapping: bool) -> void:
	if not dock_windows.has(panel_index):
		return
	var state: Dictionary = dock_windows[panel_index]
	var handle: Label = state.grab_handle
	var button: Button = state.dock_action
	var caption := retouch_text("Suelta para acoplar","Release to dock") if snapping else "⠿  " + dock_title(panel_index)
	if handle.text != caption:
		handle.text = caption
		button.theme_type_variation = "Primary" if snapping else ""


func handle_dock_input(e, point_override = null) -> bool:
	if not is_instance_valid(dock_preview) or not dock_preview.busy():
		return false
	# The original window can receive the release in the other window's
	# client coordinates after the floating panel has moved under the mouse.
	if dock_system_poll and e is InputEventMouse:
		point_override = dock_point_from_screen(Vector2(DisplayServer.mouse_get_position()))
	if e is InputEventMouseMotion:
		var dragging: bool = dock_preview.active
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			update_dock_drag(e.position if point_override == null else point_override)
		elif not dock_system_poll:
			cancel_dock_drag()
		return dragging or dock_preview.active
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		var was_active: bool = dock_preview.active
		finish_dock_drag(e.position if point_override == null else point_override)
		return was_active
	if e is InputEventKey and e.pressed:
		var eat: bool = e.keycode == KEY_ESCAPE
		cancel_dock_drag()
		return eat
	return false


func update_dock_drag(pointer: Vector2) -> void:
	if not dock_preview.active:
		dock_preview.motion(pointer)
		if not dock_preview.active:
			return
	if dock_windows.has(dock_drag_index):
		var window: Window = dock_windows[dock_drag_index].window
		var rects := dock_snap_rects(dock_drag_index)
		dock_preview.set_snap_rects(rects[0],rects[1])
		if dock_align_on_move and pointer.distance_squared_to(dock_drag_start) >= 16:
			dock_grab = dock_initial_grab
			dock_align_on_move = false
		var new_position := Vector2i((dock_position_pointer(window,pointer)-dock_grab).round())
		if window.position != new_position:
			window.position = new_position
	dock_preview.motion(pointer)
	sync_dock_affordance(dock_drag_index,dock_preview.over_target)


func finish_dock_drag(pointer: Vector2) -> void:
	dock_system_poll = false
	dock_preview.release(pointer)
	sync_dock_affordance(dock_drag_index,false)
	dock_drag_index = -1


func poll_dock_mouse() -> void:
	if not dock_system_poll or not dock_windows.has(dock_drag_index):
		return
	var pointer := dock_point_from_screen(Vector2(DisplayServer.mouse_get_position()))
	if DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT != 0:
		update_dock_drag(pointer)
	else:
		finish_dock_drag(pointer)


func emphasize_panel_handle(button: Button, width := 34) -> Button:
	button.theme_type_variation = "PanelHandle"
	button.custom_minimum_size.x = width
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button


func toggle_panel(index):
	if dock_windows.has(index):
		attach_dock_window(index)
		return
	remember_layout()
	var shown = docks().map(func(d): return d.visible)
	shown[index] = not shown[index]
	set_visibility(shown)
	if shown[index]:
		[rig_split,prop_split,divider][index].split_offset = layouts[workspace].sizes[index]
	elif not get_viewport().gui_get_focus_owner():
		board.grab_focus()


func toggle_panels(sides_only = false):
	if sides_only:
		attach_dock_window(0,false)
		attach_dock_window(1,false)
	else:
		dock_all_panels()
	remember_layout()
	var state = layouts[workspace]
	var shown = docks().map(func(d): return d.visible)
	var n = 2 if sides_only else 3
	var key = "sides" if sides_only else "all"
	if true in shown.slice(0,n):
		state[key] = shown.slice(0,n)
		for i in n:
			shown[i] = false
	else:
		var old = state.get(key,[true,true,true])
		for i in n:
			shown[i] = old[i]
	set_visibility(shown)
	for i in n:
		[rig_split,prop_split,divider][i].split_offset = state.sizes[i]
	board.grab_focus()


func reset_layout():
	if lesson_guard(): return
	layouts[workspace] = defaults_for(workspace)
	change_workspace(workspace,false,false)


func name_layout():
	if lesson_guard():
		return
	var dialog = ConfirmationDialog.new()
	dialog.title = tr("Guardar distribución de ") + WORKSPACES[workspace]
	var field = LineEdit.new()
	field.placeholder_text = "Nombre de la distribución"
	field.max_length = 40
	field.custom_minimum_size.x = 320
	dialog.add_child(field)
	add_child(dialog)
	dialog.register_text_enter(field)
	dialog.get_ok_button().disabled = true
	field.text_changed.connect(func(value):
		dialog.get_ok_button().disabled = value.strip_edges().is_empty()
		dialog.ok_button_text = "Reemplazar" if layout_presets.has(value.strip_edges()) else "Guardar"
	)
	dialog.confirmed.connect(func(): store_named(field.text.strip_edges()))
	dialog.visibility_changed.connect(func():
		if not dialog.visible: dialog.queue_free()
	)
	dialog.popup_centered()
	field.grab_focus()


func store_named(label):
	if label.is_empty():
		return
	remember_layout()
	layout_presets[label] = [workspace,layouts[workspace].duplicate(true)]
	save_layout()


func restore_named(label):
	if lesson_guard():
		return
	remember_layout()
	var item = layout_presets[label]
	layouts[item[0]] = item[1].duplicate(true)
	change_workspace(item[0],true,false)


func workspace_click(id):
	change_workspace(1 if id == 0 and assembly else id)


func change_workspace(id, choose_tool = true, remember = true):
	if lesson_guard():
		for i in workspace_tabs.size():
			workspace_tabs[i].set_pressed_no_signal(i == workspace)
		return
	if workspace == 2 and id != 2 and not finish_drawing_piece():
		for i in workspace_tabs.size():
			workspace_tabs[i].set_pressed_no_signal(i == workspace)
		return
	cancel_frame_retouch()
	set_center_tool("")
	if remember:
		remember_layout()
	dock_all_panels()
	parts_canvas.finish_stroke()
	finish_dab()
	dock_parts()
	stop_for_edit()
	drag.clear()
	parts_canvas.choose(parts_canvas.tool)
	workspace = id
	sync_reference_toolbar()
	set_assembly(id == 0)
	for i in workspace_tabs.size():
		workspace_tabs[i].set_pressed_no_signal(id == i)
	tool_row.size_flags_horizontal = SIZE_EXPAND_FILL if id < 2 else SIZE_SHRINK_BEGIN
	for b in tool_row.get_children():
		b.custom_minimum_size.x = 80 if id >= 2 else 0
		b.visible = (id == 1 or (id == 0 and b.get_meta("mode") != 3) or (id == 3 and b.get_meta("mode") == 4))
	tool_row.visible = id != 2
	for control in legacy_zoom_buttons:
		control.visible = id != 2
	drawing_zoom_menu.visible = id == 2
	frame_entry.visible = id == 2
	frame_tools.visible = id == 2
	retouch_bar.visible = id == 2
	review_tools.visible = id == 3
	baked.visible = id == 1
	tool_space.visible = id >= 2
	checks.ghost.visible = id != 3
	var state = layouts[id]
	set_visibility(state.shown)
	for i in 3:
		[rig_split,prop_split,divider][i].split_offset = state.sizes[i]
	if choose_tool:
		select_mode([0,0,6,4][id])
	drawing_sync_cursor()
	board.grab_focus()
	update_view(false)
	note.text = ["Retoque · La pieza original afecta a todos los ciclos","Animación · Las poses crean claves","Edición por cuadro · Solo se modifica el cuadro actual","Revisión · Espacio para reproducir · Revisar para ver la hoja"][id]
	restore_scroll.call_deferred(id,state.scroll.duplicate())


func restore_scroll(id,values):
	await get_tree().process_frame
	if workspace == id:
		for bar in bones.get_children(true):
			if bar is VScrollBar:
				bar.value = values[0]
		inspector_scroll.scroll_vertical = values[1]
		track_scroll.scroll_vertical = values[2]
		time_scroll.value = values[3]


const MANUAL_PALETTE_LIMIT := 30


func drawing_swatches() -> Array[String]:
	var swatches: Array[String] = []
	var stored = preferences.get_value("app","drawing_swatches",[])
	if not stored is Array:
		return swatches
	for value in stored:
		if value is String and value.length() == 8 and Color.html_is_valid(value):
			var rgba: String = value.to_lower()
			if not swatches.has(rgba):
				swatches.append(rgba)
				if swatches.size() >= MANUAL_PALETTE_LIMIT:
					break
	return swatches


func edit_palette_color(color: Color, add_color: bool) -> String:
	if m.p.is_empty() or lesson_guard():
		return "unavailable"
	var swatches := drawing_swatches()
	var rgba := color.to_html(true)
	var index := swatches.find(rgba)
	if add_color:
		if index >= 0:
			return "duplicate"
		if swatches.size() >= MANUAL_PALETTE_LIMIT:
			return "full"
		swatches.append(rgba)
	else:
		if index < 0:
			return "missing"
		swatches.remove_at(index)
	preferences.set_value("app","drawing_swatches",swatches)
	if preferences.save(LAYOUT_FILE) != OK:
		return "session"
	return "ok"


func palette_feedback(result: String, add_color: bool) -> String:
	match result:
		"ok":
			return retouch_text("Color añadido.","Color added.") if add_color else retouch_text("Color quitado.","Color removed.")
		"duplicate": return retouch_text("Ese color ya está en la paleta.","That color is already in the palette.")
		"full": return retouch_text("Límite de 30 colores. Quitá uno para añadir otro.","30-color limit. Remove one to add another.")
		"missing": return retouch_text("El color actual no está en la paleta.","The current color isn't in the palette.")
		"session": return retouch_text("Cambió en esta sesión, pero no se pudo guardar.","Changed for this session, but could not be saved.")
	return retouch_text("La paleta no está disponible en este momento.","The palette is unavailable right now.")


func open_swatches():
	if m.p.is_empty():
		return
	var pop = PopupPanel.new()
	pop.name = "DrawingPalettePopup"
	add_child(pop)
	var body = VBoxContainer.new()
	pop.add_child(body)
	var actions = row(body)
	var add_color = Button.new()
	add_color.name = "AddCurrentSwatch"
	add_color.text = "+"
	add_color.tooltip_text = retouch_text("Añadir el color actual del pincel", "Add the current pencil color")
	put(actions,add_color)
	var remove_color = Button.new()
	remove_color.name = "RemoveCurrentSwatch"
	remove_color.text = "−"
	remove_color.tooltip_text = retouch_text("Quitar el color actual de la paleta", "Remove the current color from the palette")
	put(actions,remove_color)
	var count = txt(actions,"",muted,12)
	count.name = "PaletteCount"
	var status = txt(body,retouch_text("Usá + para guardar el color actual.","Use + to save the current color."),muted,12)
	status.name = "PaletteStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(274,34)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(278,110)
	put(body,scroll)
	var grid = GridContainer.new()
	grid.name = "SwatchGrid"
	grid.columns = 8
	put(scroll,grid,true)
	var refresh := func(): refresh_swatches(pop,grid,count,status)
	add_color.pressed.connect(func():
		status.text = palette_feedback(edit_palette_color(brush.color,true),true)
		refresh.call()
	)
	remove_color.pressed.connect(func():
		status.text = palette_feedback(edit_palette_color(brush.color,false),false)
		refresh.call()
	)
	refresh.call()
	pop.popup_hide.connect(pop.queue_free)
	pop.popup_centered()


func refresh_swatches(pop,grid,count,status):
	if not is_instance_valid(pop) or not is_instance_valid(grid):
		return
	var swatches := drawing_swatches()
	count.text = "%d / %d" % [swatches.size(),MANUAL_PALETTE_LIMIT]
	count.tooltip_text = retouch_text("Paleta local de Dibujo. No cambia la paleta de limpieza ni la exportación.","Local Drawing palette. Does not change the cleanup palette or export.")
	for old in grid.get_children():
		grid.remove_child(old)
		old.queue_free()
	for rgba in swatches:
		var color := Color(rgba)
		var swatch = Button.new()
		swatch.custom_minimum_size = Vector2(26,25)
		var fill = StyleBoxFlat.new()
		fill.bg_color = color
		swatch.add_theme_stylebox_override("normal",fill)
		swatch.add_theme_stylebox_override("hover",fill)
		swatch.tooltip_text = "#" + rgba + " · " + retouch_text("Clic derecho para quitar","Right-click to remove")
		swatch.pressed.connect(func():
			brush.color = color
			if center_tool != "line":
				select_mode(6)
			pop.hide()
		)
		swatch.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
				swatch.accept_event()
				status.text = palette_feedback(edit_palette_color(color,false),false)
				refresh_swatches.call_deferred(pop,grid,count,status)
		)
		grid.add_child(swatch)


var skip_helper = false
var left_panel
var side_panel
var inspector_scroll = ScrollContainer.new()
var curves = ["linear", "smooth", "in", "out", "hold"]
var autosave_path = "user://sesion.json"
var link_path = ""


func put(parent, child, expand = false):
	parent.add_child(child)
	if expand:
		child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return child


func panel(parent, vertical, width = 0):
	var box = PanelContainer.new()

	put(parent, box, width == 0)
	box.custom_minimum_size.x = width
	var cont = VBoxContainer.new() if vertical else HBoxContainer.new()
	cont.add_theme_constant_override("separation", 5 if vertical else 4)
	put(box, cont)
	return cont


func row(parent):
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	return put(parent, h)


func txt(parent, text, col = Color.WHITE, sz = 14):
	var a = Label.new()
	a.text = text
	var role = "accent" if col == gold else ("muted" if col == muted else "text")
	extra_ui.append([a, role])
	a.add_theme_color_override("font_color", skin.colors[role])
	a.add_theme_font_size_override("font_size", sz)
	return put(parent, a)


func heading(parent, text):
	return txt(parent, text, gold, 13)


func btn(parent, text, callback, accent = false):
	var a = Button.new()
	a.text = text
	a.focus_mode = Control.FOCUS_NONE
	a.pressed.connect(callback)
	register(a, text)
	var glyph = {
		"Guardar":"save", "Exportar":"export", "Revisar":"review", "+ Ciclo":"cycle", "Reproducir":"play",
		"Cargar ciclo":"folder", "Copiar pose":"copy", "Pegar pose":"paste",
		"Copiar canal":"copy", "Pegar canal":"paste", "Cargar paleta GPL":"folder"
	}.get(text)
	if glyph:
		a.icon = icons[glyph]
		a.add_theme_constant_override("icon_max_width", 15)
	if accent:
		a.theme_type_variation = "Primary"
	return put(parent, a)


func menu(parent, a, items):
	for s in items:
		a.add_item(s)
	a.focus_mode = Control.FOCUS_NONE
	a.fit_to_longest_item = false
	a.custom_minimum_size.x = 90
	return put(parent, a, true)


func number(parent, id, cap, lo = -4096, hi = 4096, step = 1):
	var box = VBoxContainer.new()
	put(parent, box, true)

	var b = SpinBox.new()
	b.min_value = lo
	b.max_value = hi
	b.step = step
	b.custom_minimum_size.x = 76
	put(box, b, true)
	if cap != "":
		var caption = txt(box, tr(cap) + "  ↔", muted, 12)
		numeric_labels.append([caption,cap])
		caption.mouse_filter = MOUSE_FILTER_STOP
		caption.mouse_default_cursor_shape = Control.CURSOR_HSIZE
		caption.tooltip_text = "Arrastrá horizontalmente · Shift para precisión"
		caption.gui_input.connect(drag_numeric.bind(b, id))
		box.move_child(caption, 0)
	b.get_line_edit().gui_input.connect(drag_numeric.bind(b, id))
	nums[id] = b
	b.get_line_edit().focus_entered.connect(stop_for_edit)
	b.get_line_edit().add_theme_font_override("font", skin.MONO)
	b.value_changed.connect(change.bind(id))
	b.get_line_edit().text_submitted.connect(func(_s): b.get_line_edit().release_focus())
	return b


func check(parent, id, caption):
	var a = CheckButton.new()
	a.text = caption
	a.focus_mode = Control.FOCUS_NONE
	checks[id] = a
	register(a, caption)
	a.toggled.connect(change.bind(id))
	return put(parent, a)


var tree_items = {}
var timeline_ids = []
var selected_piece = -2
var building_tree = false
var speed = OptionButton.new()
var speed_scale = 1.0
var duration = Label.new()
var tree_filter = LineEdit.new()
var frame_tick = 0
var base_frame = 0
var tick_count = 0
var cache_warm = 0


func build_bones():
	finish_row_edit(false)
	building_tree = true
	selected_piece = -2
	count_rows.clear()
	bones.clear()
	tree_items.clear()
	if not m.p.get("branches") is Dictionary:
		m.p.branches = {}
	var root = bones.create_item()
	root.set_text(0, root_label())
	root.set_metadata(0, -1)
	root.set_tooltip_text(0, tr("Trasladar el rig completo en todos los ciclos"))
	root.set_selectable(0, true)
	root.set_custom_font(0, skin.BOLD)
	tree_items[-1] = root
	var ids = {}
	skip_helper = m.has_blank_helper()
	if skip_helper and m.k == 0:
		if m.images.size() == 1:
			root_mode = true
		else:
			m.k = 1
	for i in m.tree_order():
		if skip_helper and i == 0:
			continue
		var parent = int(m.p.rig[i][0])
		if not ids.has(parent):
			ids[parent] = []
		ids[parent].append(i)
	var total = add_children(root, -1, ids)
	set_rig_count(root, total, tr("Trasladar el rig completo en todos los ciclos"))
	root.collapsed = m.p.branches.get("-1", false)
	sync_all_links()
	building_tree = false
	filter_bones(tree_filter.text)


func add_children(parent, index, ids):
	var total = 0
	for i in ids.get(index, []):
		var node = bones.create_item(parent)
		tree_items[i] = node
		node.set_text(0, m.p.names[i])
		node.set_metadata(0, i)
		var descendants = add_children(node, i, ids)
		total += 1 + descendants
		var info = tr("Escala %d× · Bloque detectado %d×") % [m.p.sizes[i], m.block_size(m.images[i])]
		set_rig_count(node, descendants, info)
		decorate(node, i)
		node.collapsed = bool(m.p.branches.get(str(i), index >= 0))
	return total


func set_rig_count(node, total, info, initialize = true):
	node.set_meta("descendants",total)
	var direct = node.get_child_count()
	var name_text = node.get_text(0) if initialize else node.get_meta("source_name")
	node.set_meta("source_name",name_text)
	var tip = name_text + "\n"
	if direct > 0:
		node.set_custom_font(0, skin.BOLD)
		node.set_cell_mode(0, TreeItem.CELL_MODE_CUSTOM)
		var line = TextLine.new()
		line.add_string(name_text, skin.BOLD, bones.get_theme_font_size("font"))
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		node.set_meta("name_line", line)
		node.set_custom_draw_callback(0, collect_count)
		tip += (tr("1 hijo directo") if direct == 1 else tr("%d hijos directos") % direct)
		tip += tr(" · %d en total · ") % total
	tip += info
	if direct > 0:
		tip += tr("\nAbrí o cerrá la rama con Enter o la flecha")
	node.set_tooltip_text(0, tip)


# Godot paints the selection after custom cells. Draw the visible labels last.
var count_rows = {}
var rig_labels = Control.new()
var visible_rows = {}


func collect_count(node, rect):
	count_rows[node] = rect


func draw_rig_labels():
	for node in visible_rows:
		if is_instance_valid(node): draw_count(node, visible_rows[node])


func draw_count(node, rect):
	var count = str(node.get_child_count())
	var w = 16 if count.length() == 1 else 26
	if rect.size.x < w:
		return
	var line = node.get_meta("name_line")
	var available = maxf(0, rect.size.x - w - 6)
	line.width = available
	var label_width = minf(available, line.get_line_width())
	if available > 0:
		var color = gold if multi.has(node.get_metadata(0)) else skin.colors.text
		line.draw(rig_labels.get_canvas_item(), Vector2(rect.position.x, round(rect.get_center().y - line.get_size().y / 2)), color)
	var x = minf(rect.position.x + ceil(label_width) + 6, rect.end.x - w)
	var center = Vector2(x + w * 0.5, floor(rect.get_center().y))
	var side = Vector2(w * 0.5, 0)
	var tip = Vector2(0, 8 if count.length() == 1 else 10)
	rig_labels.draw_colored_polygon(PackedVector2Array([
		center - tip, center + side, center + tip, center - side
	]), gold)
	rig_labels.draw_string(skin.BOLD, Vector2(x, center.y + 3), count,
		HORIZONTAL_ALIGNMENT_CENTER, w, 9, skin.colors.panel)


func filter_bones(value):
	if tree_items.is_empty():
		return
	var term = value.strip_edges().to_lower()
	var shown = {-1: true}
	building_tree = true
	for i in m.images.size():
		if term == "" or term in m.p.names[i].to_lower():
			var j = i
			while j != -1 and not shown.has(j):
				shown[j] = true
				j = int(m.p.rig[j][0])
	for i in tree_items:
		var node = tree_items[i]
		node.visible = shown.has(i)
		node.collapsed = term == "" and m.p.branches.get(str(i), i >= 0 and int(m.p.rig[i][0]) >= 0)
	building_tree = false
	sync_tracks()


func sync_tracks():
	timeline_ids.clear()
	collect_rows(tree_items[-1])
	tracks.custom_minimum_size = Vector2(180, 25 * (1 + timeline_ids.size()))
	tracks.queue_redraw()


func collect_rows(node):
	if node.collapsed:
		return
	for child in node.get_children():
		if child.visible:
			timeline_ids.append(child.get_metadata(0))
			collect_rows(child)


func on_fold(node):
	if building_tree:
		return
	if tree_filter.text.strip_edges() == "":
		m.p.branches[str(node.get_metadata(0))] = node.collapsed
		dirty = true
		autosave = 0.0
	sync_tracks()
	progress_lesson()


func all_branches(folded):
	if not tree_filter.text.is_empty():
		tree_filter.clear()
	building_tree = true
	for i in tree_items:
		var node = tree_items[i]
		node.visible = true
		if node.get_child_count() > 0:
			node.collapsed = folded
			m.p.branches[str(i)] = folded
	building_tree = false
	dirty = true
	autosave = 0.0
	sync_tracks()
	progress_lesson()


# Consume all four arrows, including repeats and the ends of the visible tree.
func navigate_rig(code):
	var node = bones.get_selected()
	if not node:
		node = tree_items[-1]
	var id = node.get_metadata(0)
	var index = timeline_ids.find(id)
	if id != -1 and index < 0:
		node = tree_items[-1]
	var target = node
	match code:
		KEY_ENTER, KEY_KP_ENTER:
			if node.get_children().any(func(child): return child.visible):
				node.collapsed = not node.collapsed
		KEY_UP:
			if index > 0:
				target = tree_items[timeline_ids[index - 1]]
			elif index == 0:
				target = tree_items[-1]
		KEY_DOWN:
			if index + 1 < timeline_ids.size():
				target = tree_items[timeline_ids[index + 1]]
		KEY_LEFT:
			if not node.collapsed and node.get_children().any(func(child): return child.visible):
				node.collapsed = true
			elif node.get_parent():
				target = node.get_parent()
		KEY_RIGHT:
			for child in node.get_children():
				if child.visible:
					if node.collapsed:
						node.collapsed = false
					else:
						target = child
					break
	if target != bones.get_selected():
		target.select(0)
	bones.scroll_to_item(target)


func on_tree_select():
	if refreshing or building_tree:
		return
	var node = bones.get_selected()
	if not node:
		return
	var i = node.get_metadata(0)
	select_bone(i)
	if i == -1:
		center_root_view()
	show_track(i)


func show_track(i):
	var row_id = timeline_ids.find(i)
	if row_id < 0:
		return
	var y = (row_id + 1) * 25
	if y < track_scroll.scroll_vertical:
		track_scroll.scroll_vertical = maxi(0, y - 25)
	elif y + 38 > track_scroll.scroll_vertical + track_scroll.size.y:
		track_scroll.scroll_vertical = maxi(0, int(y + 38 - track_scroll.size.y))


func sync_selection():
	var active = -1 if root_mode else m.k
	if selected_piece == active:
		return
	var previous = selected_piece
	selected_piece = active
	update_highlight()
	var node = tree_items.get(active)
	if not node:
		return
	if active >= 0 and previous != -2 and not timeline_ids.has(active):
		tree_filter.clear()
		filter_bones("")
		var parent = node.get_parent()
		while parent:
			parent.collapsed = false
			parent = parent.get_parent()
	node.select(0)
	if previous != -2:
		bones.scroll_to_item(node)
		show_track(m.k)


func playback_speed(i):
	speed_scale = [0.25, 0.5, 0.75, 1.0][i]
	reset_clock()
	describe_time()


func describe_time():
	time_info.text = "%d FPS   ·   %.2f s" % [m.p.fps, float(m.n()) / m.p.fps]
	if last_frame != m.f:
		last_frame = m.f
		sync_time(true)
	var secs = float(m.n()) / m.p.fps
	duration.text = "%.2f s" % (secs / speed_scale)
	duration.tooltip_text = (
		tr("Duración del ciclo en la vista. Original %.2f s · %d cuadros · %d FPS") % [secs, m.n(), m.p.fps]
	)


func reset_clock():
	frame_tick = Time.get_ticks_usec()
	base_frame = m.f
	tick_count = 0


func advance_clock(now):
	var count = floori((now - frame_tick) * 0.000001 * m.p.fps * speed_scale + 0.0000001)
	if count <= tick_count:
		return
	tick_count = count
	var pos = base_frame + count
	if not m.p.loop and pos >= m.n():
		m.f = m.n() - 1
		playing = false
	else:
		m.f = pos % m.n()
	update_view(false)


func prepare_cache():
	if continuous(): return
	if playing or not drag.is_empty() or not center_drag.is_empty() or cache_warm >= m.n() or m.w() * m.h() * m.n() > 2000000:
		return
	if Time.get_ticks_msec() < warm_after:
		return
	texture_for(cache_warm)
	cache_warm += 1


var warm_after = 0
var lesson_panel
var lesson_label = Label.new()
var lesson_count = Label.new()
var lesson_button
var lesson_save
const LessonMotionExamples = preload("res://lesson_motion_examples.gd")
var tutorial_step = -1
var saved_session = {}
var lesson_cycles_added := false
var lesson_messages = [
	"Abrí Torso con la flecha del árbol. Ahí están la cabeza y las extremidades.",
	"Seleccioná Cabeza. La fila correspondiente se ilumina en la línea de tiempo.",
	"En la fila Cabeza, elegí el cuadro 5. El cuadro 1 ya tiene la pose inicial.",
	"Incliná la cabeza. Mantené {giro} hasta llegar a 12° o escribí 12 en Giro y pulsá Enter.",
	"Pulsá {reproducir}. Las poses intermedias hacen que la cabeza baje y vuelva a subir.",
	"Agregamos dos animaciones completas en Claves para que las revises."
]
var lesson_messages_en = [
	"Expand Torso in the rig to reveal the head and limbs.",
	"Select Head. Its track is highlighted in the timeline.",
	"Choose frame 5 in the Head track. Frame 1 already has the starting pose.",
	"Tilt the head. Hold {giro} until 12°, or enter 12 in Rotation and press Enter.",
	"Press {reproducir}. The in-between poses lower and lift the head.",
	"Two completed animations have been added to Keys for you to review."
]


const LessonCycleSpotlight = preload("res://lesson_cycle_spotlight.gd")
var lesson_cycle_spotlight: Control


func show_lesson_cycle_spotlight() -> void:
	if tutorial_step != 5:
		return
	if not is_instance_valid(lesson_cycle_spotlight):
		lesson_cycle_spotlight = LessonCycleSpotlight.new()
		add_child(lesson_cycle_spotlight)
		lesson_cycle_spotlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lesson_cycle_spotlight.present(cycles, languages.selected.get_slice("_", 0) == "en")


func hide_lesson_cycle_spotlight() -> void:
	if is_instance_valid(lesson_cycle_spotlight):
		lesson_cycle_spotlight.dismiss()


func tutorial_bar(root):
	var h = panel(root, false)
	lesson_panel = h.get_parent()
	lesson_panel.visible = false
	lesson_count.add_theme_font_override("font", skin.BOLD)
	put(h, lesson_count)
	lesson_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lesson_label.custom_minimum_size = Vector2(260, 38)
	lesson_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	put(h, lesson_label, true)
	lesson_button = btn(h, "Mostrarme", show_step, true)
	lesson_button.tooltip_text = "Forja ejecuta el paso actual"
	lesson_save = btn(h, "Guardar copia", choose.bind("save"), true)
	lesson_save.tooltip_text = "Guardá el ejercicio en otro JSON"
	btn(h, "Reiniciar", start_lesson).tooltip_text = "Empezar el ejercicio desde el principio"
	btn(h, "Volver", end_lesson).tooltip_text = "Volver al proyecto anterior    ·    Esc"
	lesson_label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED


func start_lesson():
	hide_lesson_cycle_spotlight()
	if tutorial_step < 0 and layout_ready:
		pre_lesson_space = workspace
		pre_lesson_mode = mode.selected
		change_workspace(1)
	if tutorial_step < 0:
		if dirty:
			save_local()
		saved_session = {
			"modified": session_modified,
			"root": root_mode,
			"multi": multi.duplicate(),
			"model": m,
			"path": current_path,
			"speed": speed.selected,
			"mode": mode.selected,
			"open": left_panel.visible,
			"filter": tree_filter.text,
			"zoom": zoom,
			"offset": offset,
			"ghost": checks.ghost.button_pressed,
			"copy": clip_copy,
			"channel": channel,
			"folds": sections.map(func(b): return b.button_pressed),
			"cycle": cycles.selected,
			"dirty": dirty
		}
	tutorial_step = -2
	lesson_cycles_added = false
	playing = false
	drag.clear()
	clip_copy = []
	channel = []
	tree_filter.clear()
	reset_selection()
	m = preload("res://model.gd").new()
	m.demo()
	m.p.name = "Mi primer gesto"
	m.p.clips = []
	m.p.branches = {"-1": false, "1": true}
	m.p.loop = true
	m.p.fps = 10
	for j in m.n():
		m.p.frames[j] = m.p.frames[0].duplicate(true)
		m.p.frames[j][0][2] = 0
		m.p.keys[j].fill(j == 0)
		m.p.curves[j].fill("smooth")
	current_path = ""
	speed.select(1)
	playback_speed(1)
	select_mode(0)
	checks.ghost.set_pressed_no_signal(false)
	set_visibility([true,true,true])
	sections[0].button_pressed = true
	lesson_panel.visible = true
	dirty = false
	rebuild_ui()
	track_scroll.scroll_horizontal = 0
	track_scroll.scroll_vertical = 0
	tutorial_step = 0
	session_modified = false
	project_info()
	lesson_prompt()
	fit.call_deferred()


func lesson_prompt():
	var english: bool = languages.selected.get_slice("_", 0) == "en"
	lesson_count.text = "1 MIN   ·   %d / 5    " % mini(5, tutorial_step + 1)
	var step_text: String = lesson_messages_en[tutorial_step] if english else tr(lesson_messages[tutorial_step])
	lesson_label.text = step_text.replace("{giro}", shortcut_label("rotate_right")).replace("{reproducir}", shortcut_label("play"))
	lesson_label.custom_minimum_size.x = 110 if tutorial_step == 5 else 260
	lesson_save.visible = tutorial_step == 5
	lesson_button.visible = tutorial_step < 5
	lesson_button.text = "Mostrarme"
	note.text = "Práctica independiente   ·   Tu proyecto queda en pausa"


func progress_lesson():
	if tutorial_step < 0 or tutorial_step >= 5:
		return
	var prev = tutorial_step
	if tutorial_step == 0 and timeline_ids.has(0):
		tutorial_step = 1
	if tutorial_step == 1 and m.k == 0:
		tutorial_step = 2
	if tutorial_step == 2 and m.f == 4 and m.k == 0 and not playing:
		tutorial_step = 3
	if tutorial_step == 3 and absf(m.p.frames[4][0][2]) >= 11.99 and m.p.keys[4][0]:
		tutorial_step = 4
	if tutorial_step == 4 and playing and absf(m.p.frames[4][0][2]) >= 11.99:
		tutorial_step = 5
	if prev != tutorial_step:
		if tutorial_step == 5:
			call_deferred("finish_lesson_animations", m)
		lesson_prompt()


func finish_lesson_animations(practice) -> void:
	if tutorial_step != 5 or not is_same(practice, m) or lesson_cycles_added:
		return
	var en: bool = languages.selected.get_slice("_", 0) == "en"
	if LessonMotionExamples.add_to(practice, en):
		lesson_cycles_added = true
		rebuild_ui()
		lesson_prompt()
		if has_method("show_lesson_cycle_spotlight"):
			call("show_lesson_cycle_spotlight")


func show_step():
	match tutorial_step:
		0:
			tree_items[-1].collapsed = false
			tree_items[1].collapsed = false
		1:
			select_bone(0)
		2:
			m.f = 4
			select_bone(0)
		3:
			m.f = 4
			m.k = 0
			m.record()
			m.pose()[2] = 12
			m.mark(0)
			changed()
		4:
			if not m.p.keys[4][0] or absf(m.p.frames[4][0][2]) < 11.99:
				tutorial_step = 3
				lesson_prompt()
				return
			m.f = 0
			playing = false
			toggle()
	progress_lesson()


func end_lesson():
	hide_lesson_cycle_spotlight()
	if tutorial_step < 0:
		return
	tutorial_step = -2
	playing = false
	drag.clear()
	var old = saved_session
	lesson_panel.visible = false
	m = old.model
	reset_selection()
	root_mode = old.root
	multi = old.multi
	session_modified = old.modified
	current_path = old.path
	clip_copy = old.copy
	channel = old.channel
	set_visibility(layouts[1].shown)
	for i in sections.size():
		sections[i].button_pressed = old.folds[i]
	speed.select(old.speed)
	playback_speed(old.speed)
	select_mode(old.mode)
	checks.ghost.set_pressed_no_signal(old.ghost)
	tree_filter.text = old.filter
	rebuild_ui()
	if old.cycle >= 0 and old.cycle < cycles.item_count:
		cycles.select(old.cycle)
	restore_view.call_deferred(old.zoom, old.offset)
	dirty = old.dirty
	tutorial_step = -1
	saved_session = {}
	if pre_lesson_space != 1:
		change_workspace(pre_lesson_space)
	select_mode(pre_lesson_mode)
	project_info()
	note.text = "Proyecto restaurado"


func restore_view(z, off):
	await get_tree().process_frame
	if tutorial_step < 0 and not assembly:
		zoom = z
		offset = off
		board.queue_redraw()


func lesson_guard():
	if tutorial_step < 0:
		return false
	note.text = "Volvé al proyecto para usar esta acción"
	return true


func _ready():
	get_window().min_size = Vector2i(1120, 700)
	if DisplayServer.get_name() != "headless":
		var safe = DisplayServer.screen_get_usable_rect(get_window().current_screen)
		get_window().size = get_window().size.min(safe.size - Vector2i(20, 54))
		get_window().position = safe.position + (safe.size - get_window().size) / 2
	get_window().title = tr("FORJA   /   Taller de animación   •   v0.9.8 Beta   ·   por ") + AUTHOR
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preferences.load(LAYOUT_FILE)
	center_background = clampi(int(preferences.get_value("app","drawing_background",0)),0,CENTER_BACKGROUNDS.size()-1)
	languages.scan()
	languages.activate(preferences.get_value("app","language","es"))
	make_icons()
	list_skins()
	apply_skin(0)
	var root = VBoxContainer.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root = root
	var header = panel(root, false)
	var emblem = TextureRect.new()
	emblem.texture = preload("res://forja.png")
	emblem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2(32, 32)
	put(header, emblem)
	txt(header, "FORJA", gold, 16).add_theme_font_override("font", skin.BOLD)
	project_label.clip_text = true
	project_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	project_label.custom_minimum_size.x = 72
	put(header, project_label)
	dirty_star = txt(header, "*", gold, 16)
	put(header, Control.new(), true)
	var actions = put(root, HBoxContainer.new())
	actions.hide()
	btn(actions, "Ejemplo", func(): confirm("¿Cargar la plantilla del ejemplo?", reset_demo))
	btn(actions, "Nuevo", func(): confirm("¿Empezar un rig vacío?", blank))
	btn(actions, "Abrir", choose.bind("open"))
	btn(actions, "Deshacer", undo.bind(true))
	btn(actions, "Rehacer", undo.bind(false))
	btn(actions, "Atajos", help_keys)
	menu(actions, theme_menu, skins)
	btn(actions, "Carpeta MCP", func(): OS.shell_open(ProjectSettings.globalize_path("user://")))
	build_menus(header)
	put(header, VSeparator.new())
	for i in WORKSPACES.size():
		var tab = btn(header, WORKSPACES[i], workspace_click.bind(i))
		tab.theme_type_variation = "Workspace"
		tab.toggle_mode = true
		tab.tooltip_text = ["Editar articulaciones y PNG original", "Animar con claves", "Pintar solo el cuadro actual", "Previsualizar el ciclo y revisar la hoja"][i]
		workspace_tabs.append(tab)
	put(header, Control.new(), true)
	btn(header, "Guardar", save_project).text = ""
	btn(header, "Exportar", begin_review.bind("export"), true)
	tutorial_bar(root)
	var tools = panel(root, false)
	var transport = HBoxContainer.new()
	play_button = btn(transport, "Reproducir", toggle)
	play_button.custom_minimum_size.x = 96
	btn(transport, "<", step_frame.bind(-1))
	btn(transport, ">", step_frame.bind(1))
	frame_label.add_theme_font_override("font", skin.MONO)
	put(transport, frame_label)
	frame_label.custom_minimum_size.x = 60
	frame_label.clip_text = true
	txt(transport, "FPS", muted)
	number(transport, "fps", "", 1, 60).get_parent().size_flags_horizontal = SIZE_SHRINK_BEGIN
	menu(transport, speed, ["¼× FPS", "½× FPS", "¾× FPS", "1× FPS"])
	speed.custom_minimum_size.x = 78
	speed.size_flags_horizontal = SIZE_SHRINK_BEGIN
	speed.tooltip_text = "Velocidad de vista previa. No cambia el archivo ni la exportación."
	speed.select(3)
	speed.item_selected.connect(playback_speed)
	duration.add_theme_font_override("font", skin.MONO)
	duration.custom_minimum_size.x = 64
	put(actions, duration)
	check(transport, "loop", "Bucle")
	tool_space = put(tools, Control.new(), true)
	tool_space.hide()
	check(tools, "west", "Oeste")
	check(tools, "ghost", "Anterior")
	menu(
		tools,
		mode,
		[
			"Mover",
			"Rotar",
			"Eje",
			"IK",
			"Vista",
			"Orden por profundidad",
			"Pincel   N",
			"Goma   U"
		]
	)
	mode.theme_type_variation = "ActiveMode"
	mode.tooltip_text = "Herramientas de animación"
	mode.item_selected.connect(select_mode)
	put(tools, tool_row, true)
	tools.move_child(tool_row, 0)
	for i in [0, 1, 5, 2, 3, 4]:
		var item = Button.new()
		item.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
		item.tooltip_text = [
			"Mover    ·    M",
			"Girar    ·    G",
			"Mover el pivote    ·    P",
			"Cinemática inversa    ·    I",
			"Desplazar la vista    ·    V",
			"Desplazar Z · D · arrastrá verticalmente o usá ↑ ↓"
		][i]
		item.focus_mode = FOCUS_NONE
		item.toggle_mode = true
		item.button_pressed = i == 0
		item.pressed.connect(select_mode.bind(i))
		put(tool_row, item, true)
		item.theme_type_variation = "Tool"
		tools_group.append(item)
		item.set_meta("mode", i)
	build_reference_toolbar(tools)
	tools.move_child(reference_buttons, tool_row.get_index() + 1)
	sync_transform_toolbar()
	resized.connect(compact_tools)
	compact_tools()
	for i in 8:
		mode.get_popup().set_item_tooltip(i, mode.get_item_text(i))
	cycles.tooltip_text = "Cargar el ciclo seleccionado    ·    Ctrl+Alt+O"
	scale_png.tooltip_text = "Escala del PNG de entrada    ·    Agregar con Ctrl+I"
	baked.text = "1×"
	baked.toggle_mode = true
	baked.button_pressed = true
	baked.focus_mode = FOCUS_NONE
	baked.tooltip_text = "Píxeles finales 1× · Activo por defecto. Desactivar solo para ver movimiento continuo subpíxel."
	baked.toggled.connect(func(on):
		if not on: checks.effects.button_pressed = false
		update_view()
	)
	put(tools,baked)
	legacy_zoom_buttons.assign([btn(tools,"−",magnify.bind(.8)),btn(tools,"+",magnify.bind(1.25)),btn(tools,"Encuadrar",fit)])
	drawing_zoom_menu = build_dropdown(tools,"Zoom",drawing_zoom_entries)
	drawing_zoom_menu.text = ""
	configure_drawing_icon(drawing_zoom_menu, "draw_zoom_big", "Lupa", "Magnifier")
	drawing_zoom_menu.flat = false
	# Primary click selects the magnifier. Secondary click exposes the camera commands.
	drawing_zoom_menu.button_mask = MOUSE_BUTTON_MASK_RIGHT
	drawing_zoom_menu.gui_input.connect(drawing_zoom_button_input)
	drawing_zoom_menu.tooltip_text = drawing_zoom_hint()
	drawing_zoom_menu.hide()
	build_frame_retouch(root)
	divider = VSplitContainer.new()
	put(root, divider)
	divider.size_flags_vertical = SIZE_EXPAND_FILL
	divider.split_offset = -48
	var body = row(divider)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.size_flags_stretch_ratio = 2.9
	var rig_edge = emphasize_panel_handle(btn(body, "»", toggle_panel.bind(0)))
	rig_edge.tooltip_text = "Mostrar RIG · F6"
	rig_edge.size_flags_vertical = SIZE_EXPAND_FILL
	put(body, rig_split, true)
	var prop_edge = emphasize_panel_handle(btn(body, "«", toggle_panel.bind(1)))
	prop_edge.tooltip_text = "Mostrar propiedades · F7"
	prop_edge.size_flags_vertical = SIZE_EXPAND_FILL
	divider.dragger_visibility = SplitContainer.DRAGGER_VISIBLE
	rig_split.size_flags_vertical = SIZE_EXPAND_FILL
	rig_split.custom_minimum_size.y = 265
	rig_split.tooltip_text = ""
	rig_split.dragger_visibility = SplitContainer.DRAGGER_VISIBLE

	var bottom = VBoxContainer.new()
	put(divider, bottom)
	bottom.size_flags_vertical = SIZE_FILL
	divider.split_offset = -235
	var key_edge = emphasize_panel_handle(btn(root, "⌃   Claves   F8", toggle_panel.bind(2)))
	key_edge.tooltip_text = "Mostrar claves · F8"
	build_drawing_transport(root)
	edges = [rig_edge, prop_edge, key_edge]
	for edge in edges:
		edge.hide()
	var left = panel(rig_split, true, 210)
	put(rig_split, prop_split, true)
	prop_split.dragger_visibility = SplitContainer.DRAGGER_VISIBLE
	prop_split.split_offset = -260
	var mid = row(prop_split)
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	left_panel = left.get_parent()
	timeline_panel = bottom
	frame_entry = row(tools)
	tools.move_child(frame_entry, 0)
	var entry = frame_entry
	for i in [6, 7]:
		var paint_tool = btn(entry, "", select_mode.bind(i))
		if i == 6:
			configure_drawing_icon(paint_tool, "draw_pen_big", "Pincel", "Pencil")
		else:
			configure_drawing_icon(paint_tool, "draw_erase_big", "Goma", "Eraser")
		paint_tool.theme_type_variation = "Tool"
		paint_tool.toggle_mode = true
		paint_tool.set_meta("mode", i)
		tools_group.append(paint_tool)
		if i == 6:
			pencil_button = paint_tool
			pencil_menu = PopupMenu.new()
			pencil_button.add_child(pencil_menu)
			for tip in TIP_GLYPHS.size():
				pencil_menu.add_item(brush_tip_menu_label(tip), tip)
			pencil_menu.id_pressed.connect(set_brush_tip)
			pencil_button.gui_input.connect(pencil_button_input)
			sync_pencil_label()
	frame_tools = put(tools, HBoxContainer.new())
	tools.move_child(frame_tools, 1)
	frame_tools.hide()
	var edit_row = row(frame_tools)
	brush.color = Color("09090b")
	brush.custom_minimum_size.x = 40
	put(edit_row, brush, true)
	frame_size = size_input(edit_row)
	dropper = btn(frame_tools, "Cuentagotas", func():
		set_center_tool("")
		cancel_frame_retouch()
		sampling = dropper.button_pressed
		drawing_sync_cursor()
	)
	dropper.toggle_mode = true
	dropper.tooltip_text = "Tomar un color del lienzo sin modificar el cuadro"
	dropper.hide()
	build_frame_center(frame_entry)
	var drawing_more = build_dropdown(frame_tools, "Opciones", drawing_entries)
	drawing_more.text = "⋯"
	drawing_more.tooltip_text = retouch_text("Opciones de Dibujo","Drawing options")
	drawing_more.flat = false
	var tree_top = row(left)
	tree_top.add_theme_constant_override("separation", 3)
	bind_dock_header(heading(tree_top, "RIG"),0)
	put(tree_top, Control.new(), true)
	var expand_tree = btn(tree_top, "", all_branches.bind(false))
	expand_tree.text = "Abrir"
	expand_tree.tooltip_text = "Desplegar todas las ramas"
	btn(tree_top, "Plegar", all_branches.bind(true)).tooltip_text = "Plegar todas las ramas"
	tree_filter.placeholder_text = "Buscar pieza…"
	tree_filter.clear_button_enabled = true
	tree_filter.tooltip_text = "Filtrar piezas por nombre    ·    Ctrl+F"
	tree_filter.text_changed.connect(filter_bones)
	put(left, tree_filter)
	put(left, bones)
	bones.size_flags_vertical = SIZE_EXPAND_FILL
	bones.hide_root = false
	bones.hide_folding = false
	bones.allow_reselect = true
	bones.set_column_clip_content(0, true)
	bones.add_child(rig_labels)
	rig_labels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rig_labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rig_labels.clip_contents = true
	rig_labels.draw.connect(draw_rig_labels)
	bones.draw.connect(func():
		visible_rows = count_rows
		count_rows = {}
		rig_labels.queue_redraw()
	)
	bones.focus_mode = FOCUS_CLICK
	bones.focus_entered.connect(board.queue_redraw)
	bones.focus_exited.connect(board.queue_redraw)
	bones.add_theme_constant_override("v_separation", 4)
	bones.add_theme_constant_override("item_margin", 13)
	bones.add_theme_constant_override("draw_guides", 1)
	all_links = btn(tree_top, "", func(): toggle_branch(tree_items[-1]))
	master_eye = btn(tree_top, "", toggle_all)
	master_eye.icon = icons.eye
	emphasize_panel_handle(btn(tree_top, "«", toggle_panel.bind(0))).tooltip_text = "Ocultar RIG · F6"
	bones.button_clicked.connect(toggle_bone_button)
	bones.item_selected.connect(on_tree_select)
	bones.item_collapsed.connect(on_fold)
	init_rig_menu()
	var r = row(left)
	var add_part = btn(r, "+ PNG", choose.bind("add"))
	add_part.name = "ImportSinglePart"
	add_part.text = "Agregar"
	add_part.tooltip_text = "Importa un PNG como una sola pieza del RIG."
	add_part.size_flags_horizontal = SIZE_EXPAND_FILL
	var split_parts = btn(r, "Plancha", choose.bind("sheet"))
	split_parts.name = "ImportSeparatedParts"
	split_parts.tooltip_text = "Detecta las zonas separadas por transparencia en un PNG y te deja elegir cuáles importar."
	split_parts.size_flags_horizontal = SIZE_EXPAND_FILL
	r = row(left)
	btn(r, "Reemplazar", choose.bind("replace"))
	var remove_part = btn(r, "Quitar pieza", remove_piece)
	remove_part.name = "RemoveSelectedPart"
	remove_part.text = "Quitar"
	remove_part.size_flags_horizontal = SIZE_EXPAND_FILL
	action_tip(remove_part, "Quita del proyecto la pieza seleccionada. No borra el PNG original.", "")
	r = row(left)
	txt(r, "Escala PNG", muted)
	menu(r, scale_png, ["1×", "2×", "3×", "4×"])
	scale_png.select(0)
	btn(r,"1:1",toggle_native).tooltip_text="Vista 1× sin escalado. Arrastrá para moverla; clic derecho o Esc para cerrarla."
	
	var guide_panel = PopupPanel.new()
	add_child(guide_panel)
	var view_row = VBoxContainer.new()
	guide_panel.add_child(view_row)
	var guides = btn(tools, "Guías", func():
		var pos = gizmo_eye.get_screen_position()
		guide_panel.popup(Rect2i(Vector2i(pos.x, pos.y + gizmo_eye.size.y + 3), Vector2i(132, 1)))
	)
	tools.move_child(guides, tools.get_child_count()-4)
	guides.tooltip_text = "Elegir guías del lienzo"
	view_row.add_theme_constant_override("separation", 3)
	gizmo_eye.focus_mode = FOCUS_NONE
	gizmo_eye.pressed.connect(toggle_gizmos)
	put(tools, gizmo_eye)
	tools.move_child(gizmo_eye, guides.get_index())
	sync_gizmo_eye()
	gizmo_toggle(view_row, "Círculo", 0)
	gizmo_toggle(view_row, "Ejes", 1)
	center_toggle.text = "Centro"
	center_toggle.toggle_mode = true
	center_toggle.button_pressed = true
	center_toggle.focus_mode = FOCUS_NONE
	center_toggle.tooltip_text = "Guías centrales del lienzo · C · Solo en el editor"
	center_toggle.toggled.connect(func(_on): guide_changed())
	put(view_row, center_toggle)
	grid_toggle.text = "Cuadrícula · H"
	grid_toggle.toggle_mode = true
	grid_toggle.focus_mode = FOCUS_NONE
	grid_toggle.tooltip_text = "Una celda por píxel del lienzo · Visible desde 300 % · H"
	grid_toggle.toggled.connect(func(_on): guide_changed())
	put(view_row, grid_toggle)
	review_tools = row(tools)
	tools.move_child(review_tools, 0)
	btn(review_tools, "Revisar", begin_review.bind("export")).tooltip_text = "Abrir la hoja completa y verificar la paleta"
	btn(review_tools, "1:1", toggle_native)
	var filter_toggle = btn(review_tools, "Filtros", func(): checks.effects.button_pressed = not checks.effects.button_pressed)
	filter_toggle.tooltip_text = "Alternar la vista de filtros de exportación"
	filter_toggle.toggle_mode = true
	filter_toggle.theme_type_variation = "ViewButton"
	board.custom_minimum_size.x = 220
	for control in view_row.get_children():
		control.theme_type_variation = "ViewButton"
	put(mid, board, true)
	board.focus_mode = FOCUS_CLICK
	board.clip_contents = true
	board.mouse_filter = MOUSE_FILTER_STOP
	board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	board.draw.connect(draw_board)
	board.gui_input.connect(canvas_input)
	board.mouse_entered.connect(drawing_board_hover.bind(true))
	board.mouse_exited.connect(drawing_board_hover.bind(false))
	board.resized.connect(fit)

	rig_split.split_offset = 269
	build_parts(mid)
	build_review()
	side_panel = VBoxContainer.new()
	side_panel.custom_minimum_size.x = 235
	put(prop_split, side_panel)
	var prop_title = panel(side_panel, false)
	bind_dock_header(heading(prop_title, "PROPIEDADES"),1)
	put(prop_title, Control.new(), true)
	emphasize_panel_handle(btn(prop_title, "»", toggle_panel.bind(1))).tooltip_text = "Ocultar propiedades · F7"
	put(side_panel, inspector_scroll)
	inspector_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	inspector_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var inspector = panel(inspector_scroll, true)
	inspector.add_theme_constant_override("separation", 6)
	piece.focus_entered.connect(stop_for_edit)
	put(inspector, piece)
	piece.text_submitted.connect(rename_piece)
	piece.focus_exited.connect(
		func():
			if (
				not root_mode
				and not refreshing
				and not piece.text.strip_edges().is_empty()
				and piece.text != m.p.names[m.k]
			):
				rename_piece(piece.text)
	)
	var right = fold(inspector, "Transformación", true)
	r = row(right)
	number(r, "x", "X local", -4096, 4096, 0.01)
	number(r, "y", "Y local", -4096, 4096, 0.01)
	r = row(right)
	number(r, "angle", "Giro °", -360, 360, 0.1)
	number(r, "z", "Orden Z", -999, 999)
	r = row(right)
	number(r, "scale", "Escala %", 1, 800, 1)
	check(r, "flip", "Espejo")
	checks.flip.tooltip_text = "Espejo de la pieza · F"
	hotkeys["Reflejar pieza"] = checks.flip
	r = row(right)
	txt(r, "Rotación", muted)
	menu(r, rotation_choice, ["Auto", "Exacta", "Directa", "Nítida", "A · Fina", "B · Estable", "C · Curva"])
	rotation_choice.tooltip_text = "Auto detecta bloques ampliados. Exacta conserva píxeles. Directa toma el vecino más cercano. Nítida reconstruye esquinas. A refina diagonales. B distribuye los cambios cerca de los 90°. C redondea menos las puntas."
	rotation_choice.item_selected.connect(
		func(index):
			if refreshing or root_mode:
				return
			m.record()
			m.p.rotation_modes[m.k] = index
			changed()
	)
	right = fold(inspector, "Pivote y jerarquía")
	r = row(right)
	txt(r, "Padre", muted)
	menu(r, parent_menu, [])
	parent_menu.item_selected.connect(func(i): reparent_part(parent_menu.get_item_id(i)))
	parent_menu.tooltip_text = "Hueso padre · conserva las poses"
	r = row(right)
	number(r, "px", "Pivote X")
	number(r, "py", "Pivote Y")
	put(right,pivot_provenance_label)
	pivot_provenance_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	attachment_button = btn(right, "Marcar agarre…", open_attachment)
	attachment_button.tooltip_text = tr("Elegí el punto de contacto en la pieza padre y el accesorio")
	right = fold(inspector, "Poses y curvas")
	r = row(right)
	txt(r, "Curva", muted)
	menu(r, ease, ["Lineal", "Suave", "Acelerar", "Frenar", "Fija"])
	ease.item_selected.connect(set_curve)
	ease.tooltip_text = "Interpolación hasta la próxima clave"
	r = row(right)
	btn(r, "Copiar pose", func(): clip_copy = m.p.frames[m.f].duplicate(true))
	btn(r, "Pegar pose", paste_pose)
	r = row(right)
	btn(r, "Copiar canal", copy_channel)
	btn(r, "Pegar canal", paste_channel)
	right = fold(inspector, "IK y apoyo")
	r = row(right)
	txt(r, "Apoyo", muted)
	menu(r, support, ["Plano", "Talón", "Punta"])
	support.tooltip_text = "Tipo de apoyo    ·    Fijar con Shift+I"
	r = row(right)
	btn(r, "Fijar IK hasta", pin)
	number(r, "end", "", 1, 600).value = 8
	btn(right,"Fijar pieza en todo el ciclo",freeze_piece).tooltip_text = "Usar la posición y el giro del cuadro actual en todos los cuadros. Ctrl+Z deshace."
	right = fold(inspector, "Lienzo")
	r = row(right)
	number(r, "w", "Ancho", 8, 1024)
	number(r, "h", "Alto", 8, 1024)
	btn(right, "Aplicar tamaño", set_size_art)
	right = fold(inspector, "Paleta y exportación")
	check(right, "effects", "Ver filtros en lienzo")
	checks.effects.toggled.connect(filter_toggle.set_pressed_no_signal)
	filter_toggle.set_pressed_no_signal(checks.effects.button_pressed)
	checks.effects.tooltip_text = "Vista previa de limpieza y uniones. La exportación usa siempre los ajustes marcados abajo."
	check(right, "seams", "Limpiar uniones")
	checks.seams.tooltip_text = "Suaviza los bordes #09090B que cubren otra pieza"

	check(right, "clean", "Paleta y limpieza")
	btn(right, "Cargar paleta GPL", choose.bind("gpl"))
	txt(right, "Se exporta el ciclo activo", muted, 12)
	btn(right, "Exportar a Godot", begin_review.bind("export"), true)
	var bar = panel(bottom, false)
	bind_dock_header(heading(bar, "CLAVES"),2)
	menu(bar, cycles, [])
	cycles.item_selected.connect(func(index):
		if tutorial_step == 5 and index >= 0 and index < m.p.clips.size():
			load_lesson_choice.call_deferred(m, m.p.clips[index].number)
	)
	cycles.custom_minimum_size.x = 70
	cycles.clip_text = true
	cycles.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var rename_named_cycle := btn(bar, "", rename_cycle) as Button
	rename_named_cycle.name = "RenameNamedCycleButton"
	rename_named_cycle.icon = icons.draw_pen_big
	rename_named_cycle.add_theme_constant_override("icon_max_width", 15)
	rename_named_cycle.accessibility_name = tr("Editar nombre y número del ciclo seleccionado")
	rename_named_cycle.tooltip_text = "Editar nombre y número del ciclo seleccionado"
	var load_named_cycle := btn(bar, "Cargar ciclo", load_clip) as Button
	load_named_cycle.name = "LoadNamedCycleButton"
	load_named_cycle.text = "Cargar"
	# Keep its callback separate from the file Save button/shortcut.
	var save_named_cycle := btn(bar, "+ Ciclo", show_library.bind(true)) as Button
	save_named_cycle.name = "SaveNamedCycleButton"
	save_named_cycle.text = "Guardar"
	save_named_cycle.tooltip_text = "Guardar ciclo"
	for action in [load_named_cycle, save_named_cycle]:
		action.custom_minimum_size.x = 82
		action.add_theme_constant_override("icon_max_width", 15)
	load_named_cycle.icon = icons.cycle_load
	save_named_cycle.icon = icons.cycle_save
	btn(bar, "+ Clave", set_key.bind(true))
	var remove_key_button := btn(bar, "Quitar", set_key.bind(false)) as Button
	remove_key_button.name = "RemoveKeyButton"
	remove_key_button.icon = icons.trash
	remove_key_button.text = ""
	remove_key_button.add_theme_constant_override("icon_max_width", 15)
	remove_key_button.accessibility_name = tr("Quitar clave")
	put(bar, VSeparator.new())
	put(bar, transport)
	btn(actions, "8 ↔ 40", resize_cycle)
	btn(actions, "Guardar ciclo", begin_review.bind("store"))
	btn(actions, "PNG", choose.bind("png"))
	build_pose_dialog()
	build_library()
	var cycle_menu = build_dropdown(bar, "Ciclos", [["Organizar ciclos    F4", show_library], ["Guardar ciclo    Ctrl+Alt+S", trigger.bind("Guardar ciclo")], ["Pegar texto    Ctrl+B", show_poses], ["Remuestrear 8 ↔ 40    Shift+D", resize_cycle], ["Exportar cuadro PNG", trigger.bind("PNG")]])
	cycle_menu.flat = false
	cycle_menu.text = "Ciclos ▾"
	put(bar,VSeparator.new())
	emphasize_panel_handle(btn(bar, "⌄", toggle_panel.bind(2)),38).tooltip_text = "Ocultar claves · F8"
	put(bottom, track_scroll)
	track_scroll.custom_minimum_size.y = 98
	track_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	track_scroll.get_v_scroll_bar().value_changed.connect(func(_v): tracks.queue_redraw())
	tracks.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	put(track_scroll, tracks, true)
	tracks.draw.connect(draw_tracks)
	tracks.gui_input.connect(track_input)
	build_time(bottom)
	var foot = panel(root, false)
	receipt.theme_type_variation = "Receipt"
	receipt.hide()
	put(foot, receipt)
	add_child(receipt_timer)
	receipt_timer.one_shot = true
	receipt_timer.timeout.connect(receipt.hide)
	put(foot, note, true)
	note.clip_text = true
	note.add_theme_color_override("font_color", mint)
	txt(foot, "Forja", muted, 12)
	m.demo()
	var show_light_demo := false
	var recovered := false
	developer_preview_token = DeveloperPanel.preview_token()
	if not developer_preview_token.is_empty():
		var preview_path := DeveloperPanel.preview_dir(developer_preview_token)
		var snapshot = JSON.parse_string(FileAccess.get_file_as_string(preview_path.path_join("project.json")))
		if not m.install(snapshot):
			get_tree().quit(2)
			return
		autosave_path = preview_path.path_join("session.json")
	elif FileAccess.file_exists(autosave_path):
		var a = JSON.parse_string(FileAccess.get_file_as_string(autosave_path))
		if m.install(a):
			recovered = true
			note.text = "Sesión recuperada"
	if developer_preview_token.is_empty() and not recovered:
		var light_demo := experimental_light_demo_data()
		show_light_demo = not light_demo.is_empty() and m.install(light_demo)
	link_path = ProjectSettings.globalize_path("user://")
	if developer_preview_token.is_empty():
		configure_bridge()
	rebuild_ui()
	init_layout()
	for field in [project_label,bones,piece,cycles,parent_menu,clip_name,clip_list,row_edit,parts_caption]:
		field.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	rig_popup.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	board.grab_focus()
	fit.call_deferred()
	if not developer_preview_token.is_empty():
		developer_preview_ready.call_deferred()
	elif show_light_demo:
		note.text = retouch_text("Muestra de luz: arrastrá el sol para ver cómo cambia el brillo.", "Lighting demo: drag the sun to see the highlights change.")
	elif not FileAccess.file_exists("user://welcome-v1"):
		write_text("user://welcome-v1", "1")
		start_lesson.call_deferred()


var developer_preview_token := ""


func developer_preview_ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		write_text(DeveloperPanel.preview_dir(developer_preview_token).path_join("ready"), "1")


func rebuild_ui():
	cancel_frame_retouch()
	selected_column = -1
	compact_tools()
	refreshing = true
	playing = false
	start_key = Vector2i(-1, -1)
	build_bones()
	parent_menu.clear()
	parent_menu.add_item(root_label(), 0)
	cycles.clear()
	for i in m.images.size():
		var s = m.p.names[i]
		if not skip_helper or i != 0:
			parent_menu.add_item(s, i + 1)
	for a in m.p.clips:
		cycles.add_item("%03d   ·   %s" % [a.number, a.name])
	cycles.select(m.active_index())
	sync_tracks()
	nums.w.value = m.w()
	nums.h.value = m.h()
	length_field.value = m.n()
	sync_time(true)
	nums.end.max_value = m.n()
	nums.end.value = m.n()
	refreshing = false
	update_view()


func update_view(reset = true):
	if center_model != null and not center_same_context():
		center_discard(true)
	if selected_column != m.f or playing or assembly:
		selected_column = -1
	if retouch_active and (not same_frame_retouch_context() or (reset and retouch_source.x >= 0)):
		cancel_frame_retouch()
	drawing_sync_cursor()
	sync_frame_retouch_ui()
	hotkeys["Quitar"].tooltip_text = (
		tr("Eliminar todas las claves de F%d · Supr") % (m.f + 1)
		if selected_column >= 0
		else "Quitar clave de esta pieza · Supr"
	)
	if selected_column >= 0 and column_anchor != m.f:
		hotkeys["Quitar"].tooltip_text = range_label() + tr(" · Todas las piezas · Supr quita claves · Esc cancela")
	master_eye.icon = icons.eye if m.hidden.is_empty() else icons.off
	master_eye.tooltip_text = (
		"Ocultar todas las piezas" if m.hidden.is_empty() else "Mostrar todas las piezas"
	)
	if assembly:
		show_piece()
	if reset:
		cache.clear()
		cache_warm = 0
		warm_after = Time.get_ticks_msec() + 160
	refreshing = true
	sync_selection()
	describe_time()
	parent_menu.select(parent_menu.get_item_index(int(m.p.rig[m.k][0]) + 1))
	project_info()
	piece.editable = not root_mode
	piece.text = root_label() if root_mode else m.p.names[m.k]
	parent_menu.disabled = root_mode
	sync_attachment_button()
	for key in ["z", "px", "py", "angle", "scale"]:
		nums[key].editable = not root_mode
	checks.flip.disabled = root_mode
	rotation_choice.disabled = root_mode
	rotation_choice.select(int(m.p.rotation_modes[m.k]))
	nums.scale.value = m.p.scales[m.k]
	checks.seams.button_pressed = m.p.seams
	frame_label.text = (" F%d / %d" if m.n() < 100 else "%d/%d") % [m.f + 1, m.n()]
	if is_instance_valid(drawing_frame_label):
		drawing_frame_label.text = tr("Cuadro %d/%d · Solo este cuadro") % [m.f + 1, m.n()]
	play_button.text = "Pausar" if playing else "Reproducir"
	play_button.icon = icons.pause if playing else icons.play
	var a = m.pose()
	for key in ["x", "y", "angle", "z"]:
		nums[key].value = a[["x", "y", "angle", "z"].find(key)]
	if root_mode:
		nums.x.value = m.p.origin[0]
		nums.y.value = m.p.origin[1]
	elif assembly:
		nums.x.value = m.p.rig[m.k][1]
		nums.y.value = m.p.rig[m.k][2]
	nums.px.value = m.p.rig[m.k][3]
	nums.py.value = m.p.rig[m.k][4]
	var pivot_hint = {"unknown":"Pivote de origen DESCONOCIDO · coordenadas técnicas, no verificadas", "source":"Pivote de origen suministrado", "authored":"Pivote editado por el usuario", "legacy":"Pivote existente · procedencia no registrada"}.get(m.p.pivot_status[m.k], "")
	pivot_hint = tr(pivot_hint)
	pivot_provenance_label.text = pivot_hint
	pivot_provenance_label.visible = not root_mode
	piece.tooltip_text = pivot_hint
	nums.px.tooltip_text = pivot_hint
	nums.py.tooltip_text = pivot_hint
	nums.fps.value = m.p.fps
	for key in ["west", "loop", "clean"]:
		checks[key].button_pressed = m.p[key]
	checks.flip.button_pressed = bool(a[4])
	ease.select(maxi(0, curves.find(m.p.curves[m.f][m.k])))
	if continuous():
		live_view.sync(m)
	else:
		live_view.textures.clear()
		board_texture = texture_for(m.f)
	sync_native()
	if not continuous() and checks.ghost.button_pressed:
		ghost = texture_for(posmod(m.f - 1, m.n()))
	tracks.queue_redraw()
	board.queue_redraw()
	refreshing = false
	if experimental_light_preview_active() and (experimental_light_frame != m.f or experimental_light_render_cycle != int(m.p.number)):
		experimental_light_queue()
	progress_lesson()


func texture_for(j):
	if not cache.has(j):
		if cache.size() >= maxi(2, int(12000000 / (m.w() * m.h()))):
			cache.clear()
		cache[j] = ImageTexture.create_from_image(m.render(j, true, checks.effects.button_pressed, -1, not experimental_light_hidden()))
	return cache[j]


func fit():
	if m.p.is_empty():
		return
	zoom = maxf(0.12, minf((board.size.x - 32) / m.w(), (board.size.y - 48) / m.h()))
	if zoom >= 1:
		zoom = floor(zoom)
	offset = ((board.size - Vector2(m.w(), m.h()) * zoom) / 2).floor()
	board.queue_redraw()


func center_root_view():
	if m.p.is_empty() or not is_instance_valid(board) or board.size == Vector2.ZERO:
		return
	var image: Image = m.render(m.f, true, false)
	var used := image.get_used_rect()
	var center := Vector2(m.w(), m.h()) * 0.5
	if used.has_area():
		center = Vector2(used.position) + Vector2(used.size) * 0.5
	offset = (board.size * 0.5 - center * zoom).round()
	board.queue_redraw()


func magnify(scale_factor, anchor = null):
	if anchor == null:
		anchor = board.size / 2
	var next = clampf(zoom * scale_factor, 0.1, 50)
	if next >= 1:
		next = (
			clampf(zoom + (1 if scale_factor > 1 else -1) * maxi(1, roundi(zoom * .2)), 1, 50)
			if zoom >= 1
			else 1.
		)
	offset = (anchor - (anchor - offset) * next / zoom).round()
	zoom = next
	board.queue_redraw()


func current():
	if root_mode:
		return m.world(m.p.frames[m.f], -1).translated_local(Vector2(m.w() / 2., m.h() - 2))
	return m.world(m.p.frames[m.f], m.k)


var rig_box = Rect2()


func draw_rig_box():
	rig_box = Rect2()
	if not bones.has_focus() or playing or root_mode or not drag.is_empty() or m.hidden_in_preview(m.k):
		return
	var pixels = m.render(m.f, true, false, m.k).get_used_rect()
	if not pixels.has_area():
		return
	rig_box = Rect2(offset + Vector2(pixels.position) * zoom, Vector2(pixels.size) * zoom).grow(3)
	var edge = minf(8.0, minf(rig_box.size.x, rig_box.size.y) * .35)
	board.draw_rect(rig_box, Color(gold, .32), false, 1)
	for direction in [Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]:
		var corner = rig_box.get_center() - direction * rig_box.size * .5
		board.draw_line(corner, corner + Vector2(direction.x * edge, 0), Color(gold, .88), 1)
		board.draw_line(corner, corner + Vector2(0, direction.y * edge), Color(gold, .88), 1)


func canvas_center():
	return offset + Vector2(m.w(), m.h()) * (zoom * .5)


func toggle_grid():
	grid_toggle.button_pressed = not grid_toggle.button_pressed
	if grid_toggle.button_pressed:
		note.text = "Cuadrícula · 1 celda por píxel" if zoom >= 3 else "Cuadrícula activa · Acercá el lienzo hasta 300 %"
	else:
		note.text = "Cuadrícula oculta"


func grid_visible():
	return grid_toggle.button_pressed and zoom >= 3 and not playing and workspace != 3


func draw_pixel_grid(area: Rect2):
	var cut = area.intersection(Rect2(Vector2.ZERO, board.size))
	if not cut.has_area():
		return
	var ink = Color(skin.colors.text, clampf(zoom * .017, .065, .16))
	var lines = PackedVector2Array()
	for axis in 2:
		var first = maxi(1, ceili((cut.position[axis] - area.position[axis]) / zoom))
		var last = mini(roundi(area.size[axis] / zoom) - 1, floori((cut.end[axis] - area.position[axis]) / zoom))
		for index in range(first, last + 1):
			var a = cut.position
			var b = cut.end
			a[axis] = floorf(area.position[axis] + index * zoom) + .5
			b[axis] = a[axis]
			lines.append(a)
			lines.append(b)
	if not lines.is_empty():
		board.draw_multiline(lines, ink, 1)


func draw_center_guides(area):
	var center = canvas_center()
	var tint = Color(mint, .53)
	board.draw_dashed_line(Vector2(center.x, area.position.y), Vector2(center.x, area.end.y), tint, 1, 5)
	board.draw_dashed_line(Vector2(area.position.x, center.y), Vector2(area.end.x, center.y), tint, 1, 5)
	for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		var edge = center + direction * area.size * .5
		board.draw_line(edge, edge + direction * 6, mint, 2)


func draw_board():
	if m.p.is_empty():
		return
	var area = Rect2(offset, Vector2(m.w(), m.h()) * zoom)
	board.draw_rect(Rect2(Vector2.ZERO, board.size), skin.colors.board)
	for i in range(8, int(board.size.x), 24):
		for j in range(8, int(board.size.y), 24):
			board.draw_rect(Rect2(i, j, 2, 2), skin.colors.dot)
	board.draw_rect(area, center_paper())
	board.draw_rect(area, skin.colors.edge, false, 1)
	if continuous():
		if checks.ghost.button_pressed and not playing:
			live_view.draw(board,m,posmod(m.f-1,m.n()),area,zoom,.22,skin.colors.paper)
		live_view.draw(board,m,m.f,area,zoom,1.,skin.colors.paper)
	else:
		if workspace != 3 and checks.ghost.button_pressed and ghost and not playing:
			board.draw_texture_rect(ghost, area, false, Color(1, 1, 1, 0.22))
		var move_base: Texture2D = center_drag.get("move_base")
		if move_base != null and center_drag.get("kind") == "move" and center_drag.end != center_drag.start:
			board.draw_texture_rect(move_base,area,false)
			var origin: Vector2i = center_selection.position+center_drag.end-center_drag.start
			var region := Rect2(offset+Vector2(origin)*zoom,Vector2(center_selection.size)*zoom)
			board.draw_texture_rect(center_drag.move_patch,region,false)
		else:
			board.draw_texture_rect(part_preview if assembly and part_preview else board_texture, area, false)
	if experimental_light_preview_active() and experimental_light_preview != null and experimental_light_frame == m.f and experimental_light_render_cycle == int(m.p.number):
		board.draw_rect(area, center_paper())
		board.draw_texture_rect(experimental_light_preview,area,false)
	if workspace == 2 and drawing_draft_texture != null and drawing_draft_model == m and (not center_drag.has("move_base") or center_drag.end == center_drag.start):
		board.draw_texture_rect(drawing_draft_texture, area, false)
	draw_canvas_reference(area)
	if grid_visible():
		draw_pixel_grid(area)
	if center_toggle.button_pressed and workspace != 3 and not playing:
		draw_center_guides(area)
	draw_center_tools()
	if retouch_active and retouch_source.x >= 0:
		var selected = Rect2(offset + Vector2(retouch_source) * zoom, Vector2.ONE * zoom)
		board.draw_rect(selected, Color(gold, .30))
		board.draw_rect(selected.grow(1), gold, false, 1.5)
	draw_rig_box()
	var applied_sun = experimental_light_canvas_sun()
	if applied_sun is Vector2:
		draw_experimental_light_sun(applied_sun)
	if workspace != 3 and not rig_box.has_area() and not playing and mode.selected < 6 and (root_mode or not m.hidden_in_preview(m.k)):
		var center = offset + current().origin * zoom
		for i in multi:
			if not (axes or circle) or m.hidden_in_preview(i):
				continue
			var joint = offset + m.world(m.p.frames[m.f], i).origin * zoom
			board.draw_circle(joint, 5, mint)
		if circle and not root_mode:
			board.draw_arc(center, 34, 0, TAU, 48, gold, 1.5, true)
		if axes:
			board.draw_line(center, center + Vector2(50, 0), skin.colors.red, 2)
			board.draw_line(center, center + Vector2(0, 50), mint, 2)
		if axes or circle:
			board.draw_circle(center, 4, gold)
	var label = root_label() if root_mode else m.p.names[m.k]
	if multi.size() > 1:
		label = tr("%d piezas") % multi.size()
	if m.p.clean or m.p.seams:
		label = (tr("Filtros · ") if checks.effects.button_pressed else tr("Original · ")) + label
	board.draw_string(
		skin.MONO,
		Vector2(13, 22),
		(
			("%d%%  ·  %s  ·  %s" % [int(zoom * 100), tr(mode.get_item_text(mode.selected)), label.left(12)])
			if assembly
			else (
				"%d × %d   /   %d%%   /   %s   /   %s"
				% [m.w(), m.h(), int(zoom * 100), label, tr(mode.get_item_text(mode.selected))]
			)
		),
		0,
		-1,
		13,
		muted
	)


var length_field = SpinBox.new()
var time_zoom = HSlider.new()
var time_scroll = HScrollBar.new()
var time_info = Label.new()
var last_frame = -1
var sheet_scroll = ScrollContainer.new()


func build_time(parent):
	var line = row(parent)
	heading(line, "FIN")
	length_field.min_value = 1
	length_field.max_value = 600
	length_field.custom_minimum_size.x = 82
	length_field.tooltip_text = "Último cuadro · alargar conserva las claves y los FPS"
	put(line, length_field)
	length_field.get_line_edit().text_submitted.connect(func(_s): request_length.call_deferred())
	btn(line, "Aplicar", request_length).tooltip_text = "Cambiar la duración sin desplazar las claves existentes"
	put(line, time_info)
	time_info.custom_minimum_size.x = 154
	time_scroll.step = 1
	time_scroll.custom_minimum_size.x = 140
	time_scroll.tooltip_text = "Desplazar la regla · botón central o Shift + rueda"
	put(line, time_scroll, true)
	time_scroll.value_changed.connect(func(_v): tracks.queue_redraw())
	txt(line, "Zoom", muted)
	time_zoom.min_value = 1
	time_zoom.max_value = 96
	time_zoom.value = 24
	time_zoom.custom_minimum_size.x = 125
	time_zoom.tooltip_text = "Ancho de cada cuadro · Ctrl + rueda"
	put(line, time_zoom)
	time_zoom.value_changed.connect(func(_v): sync_time(true))
	btn(line, "Ver ciclo", fit_time).tooltip_text = "Mostrar el ciclo completo"
	tracks.resized.connect(sync_time)
	tracks.tooltip_text = "Clic en un número y Shift+clic en otro para seleccionar un rango · Supr quita claves · Esc cancela · Arrastrá los números para recorrer · Rueda pulsada para desplazar · Ctrl+rueda para zoom · Doble clic después del fin para alargar"


func request_length():
	if length_field.get_line_edit().has_focus():
		length_field.apply()
	length_field.get_line_edit().release_focus()
	var count = int(length_field.value)
	length_field.value = m.n()
	if count == m.n() or lesson_guard():
		return
	if count > m.n():
		set_length(count)
		return
	var d = ConfirmationDialog.new()
	add_child(d)
	d.dialog_text = (
		tr("Recortar a %d cuadros quitará claves y retoques posteriores. Podés deshacer con Ctrl+Z.") % count
	)
	d.confirmed.connect(set_length.bind(count))
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	d.popup_centered()


func set_length(count):
	m.record()
	m.set_length(count)
	changed(true)
	sync_time(true)


func fit_time():
	time_zoom.value = clampi(floori((tracks.size.x - 181) / m.n()), 1, 96)
	time_scroll.value = 0


func sync_time(follow = false):
	if m.p.is_empty():
		return
	var page = maxi(1, floori((tracks.size.x - 180) / col_width()))
	time_scroll.max_value = maxi(page, mini(600, maxi(300, m.n() + page)))
	time_scroll.page = page
	if follow and not panning_time:
		if m.f < time_scroll.value:
			time_scroll.value = m.f
		elif m.f >= time_scroll.value + page:
			time_scroll.value = m.f - page + 1
	tracks.queue_redraw()


func col_width():
	return float(time_zoom.value)


func draw_tracks():
	if m.p.is_empty():
		return
	var lo = mini(column_anchor,selected_column)
	var hi = maxi(column_anchor,selected_column) if selected_column >= 0 else -1
	var font = skin.MONO
	var top = track_scroll.scroll_vertical
	var stride = col_width()
	var first = int(time_scroll.value)
	var end = mini(600, first + ceili((tracks.size.x - 180) / stride))
	var boundary = 180 + (m.n() - first) * stride
	var cursor = 180 + (m.f - first + 0.5) * stride
	var step = 1 if stride >= 24 else (5 if stride >= 9 else (10 if stride >= 4 else 50))
	for idx in range(
		maxi(0, int(top / 25.) - 1), mini(timeline_ids.size(), ceili((top + track_scroll.size.y) / 25.))
	):
		var i = timeline_ids[idx]
		var y = (idx + 1) * 25
		tracks.draw_rect(
			Rect2(0, y, tracks.size.x, 24), skin.colors.select if i == m.k else skin.colors.track
		)
		var indent = 10
		var parent = int(m.p.rig[i][0])
		while parent >= 0:
			indent += 8
			parent = int(m.p.rig[parent][0])
		indent = mini(52, indent)
		tracks.draw_string(
			font, Vector2(indent, y + 17), m.p.names[i], 0, 175 - indent, 12, gold if i == m.k else muted
		)
		if boundary > 180:
			tracks.draw_rect(Rect2(180, y, minf(boundary, tracks.size.x) - 180, 24), Color(mint, 0.08))
		var left = Vector2(180, y + 12)
		var started = false
		for j in m.n():
			if not m.p.keys[j][i]:
				continue
			var center = Vector2(180 + (j - first + .5) * stride, y + 12)
			if j >= end:
				if started:
					tracks.draw_line(left, Vector2(tracks.size.x, y + 12), Color(mint, .75), 2)
				break
			if j >= first and started:
				tracks.draw_line(left, center, Color(mint, .75), 2)
				if center.x - left.x > 30:
					var tip = center - Vector2(9, 0)
					tracks.draw_colored_polygon(
						PackedVector2Array([tip, tip - Vector2(6, 4), tip - Vector2(6, -4)]), mint
					)
			started = true
			if j >= first:
				left = center
		for j in range(first, end):
			var x = 180 + (j - first) * stride
			if j >= lo and j <= hi and j != m.f:
				tracks.draw_rect(Rect2(x,y,stride,24),Color(gold,.18))
			if j == m.f:
				tracks.draw_rect(
					Rect2(x, y, stride, 24),
					Color(gold, 0.34) if selected_column == j else skin.colors.current
				)
			if stride >= 12 or (j + 1) % 5 == 0:
				tracks.draw_line(Vector2(x, y), Vector2(x, y + 24), skin.colors.panel)
			if j < m.n() and m.p.keys[j][i]:
				var a = Vector2(x + stride * .5, y + 12)
				var r = minf(5, stride * .45)
				tracks.draw_colored_polygon(
					PackedVector2Array(
						[a + Vector2(0, -5), a + Vector2(r, 0), a + Vector2(0, 5), a + Vector2(-r, 0)]
					),
					gold
				)
	tracks.draw_rect(Rect2(0, top, tracks.size.x, 25), skin.colors.control)
	tracks.draw_string(font, Vector2(12, top + 17), tr("PIEZA   /   CUADRO"), 0, 162, 12, muted)
	var has_cursor = m.f >= first and m.f < end and cursor < tracks.size.x
	var width = maxf(32 if m.f < 99 else 42, stride)
	var start = clampf(cursor - width / 2, 180, maxf(180, tracks.size.x - width))
	for j in range(first, end):
		var x = 180 + (j - first + .5) * stride
		if j >= lo and j <= hi:
			tracks.draw_rect(Rect2(x-stride*.5,top,stride,24),Color(gold,.24))
		if has_cursor and x >= start - (7 if j < 9 else 12) and x <= start + width + (7 if j < 9 else 12):
			continue
		var major = (j + 1) % step == 0 or j == 0 or (j < 5 and stride >= 12)
		if major:
			tracks.draw_string(
				font,
				Vector2(x - 15, top + 16),
				str(j + 1),
				HORIZONTAL_ALIGNMENT_CENTER,
				30,
				12,
				gold if j < m.n() else muted
			)
		tracks.draw_line(Vector2(x, top + (18 if major else 22)), Vector2(x, top + 25), muted)
	if has_cursor:
		tracks.draw_rect(Rect2(start, top, width, 24), skin.colors.primary)
		if selected_column == m.f:
			tracks.draw_rect(Rect2(start, top + 21, width, 3), skin.colors.ink)
		tracks.draw_string(
			font,
			Vector2(start, top + 17),
			str(m.f + 1),
			HORIZONTAL_ALIGNMENT_CENTER,
			width,
			13,
			skin.colors.ink
		)
	if boundary >= 180:
		tracks.draw_line(Vector2(boundary, top + 25), Vector2(boundary, tracks.size.y), mint, 2)
	if cursor >= 180:
		tracks.draw_line(Vector2(cursor, top + 22), Vector2(cursor, tracks.size.y), gold, 2)
		tracks.draw_rect(Rect2(cursor - 4, top + 18, 8, 5), gold)


func changed(full = false):
	experimental_light_preview_cache.clear()
	experimental_light_frame = -1
	selected_column = -1
	playing = false
	dirty = true
	session_modified = true
	autosave = 0.
	if full:
		rebuild_ui()
	else:
		update_view()


func select_column(index, extend = false):
	if index < 0 or index >= m.n():
		return
	playing = false
	if not extend or selected_column < 0 or column_anchor < 0 or column_anchor >= m.n():
		column_anchor = index
	m.f = index
	selected_column = index
	start_key = Vector2i(-1, -1)
	update_view(false)
	if column_anchor == index:
		note.text = tr("F%d · Shift+clic extiende la selección · Supr quita las claves · Esc cancela") % (index+1)
	else:
		note.text = range_label() + tr(" · Todas las piezas · Supr quita claves · Esc cancela")


func range_label():
	return "F%d–F%d" % [mini(column_anchor,m.f)+1,maxi(column_anchor,m.f)+1]


func clear_column():
	var lo = mini(column_anchor,m.f)
	var hi = maxi(column_anchor,m.f)
	if lo < 0 or hi >= m.n() or selected_column != m.f: return
	var label = range_label() if lo != hi else "F%d" % (lo+1)
	var affected = {}
	var count = 0
	for j in range(lo,hi+1):
		for i in m.images.size():
			if m.p.keys[j][i]:
				affected[i] = true
				count += 1
	if not count:
		note.text = label + tr(" · Sin claves para quitar")
		return
	m.record()
	# Clear all requested tracks first. Rebuild once per track so a parent
	# cannot regenerate keys on a child that was explicitly cleared.
	var pins = m.capture_links(affected.keys())
	# A fixed part has varying local compensation, even when its world
	# pose never changes. Preserve this constraint without recreating keys.
	for i in affected:
		if not m.unlocked.has(i): continue
		var anchor = m.world(m.p.frames[0],i)
		var fixed = true
		for row in m.p.frames:
			var pose = m.world(row,i)
			if pose.origin.distance_to(anchor.origin) > .0001 or pose.x.distance_to(anchor.x) > .00001:
				fixed = false
				break
		if fixed:
			pins[i] = []
			pins[i].resize(m.n())
			pins[i].fill(anchor)
	for j in range(lo,hi+1):
		for i in affected:
			if m.p.keys[j][i]:
				m.p.keys[j][i] = false
				m.p.curves[j][i] = "linear"
	for i in affected:
		m._interpolate(i)
	m.restore_links(pins,false)
	changed()
	note.text = label + tr(" · Claves eliminadas %d · Ctrl+Z restaura las claves") % count


func track_input(e):
	if (
		e is InputEventMouseButton
		and e.pressed
		and e.button_index in [4, 5]
		and (e.ctrl_pressed or e.shift_pressed or e.position.y < track_scroll.scroll_vertical + 25)
	):
		var dir = 1 if e.button_index == 4 else -1
		if e.shift_pressed:
			time_scroll.value -= dir * 5
		else:
			var x = maxf(0, e.position.x - 180)
			var anchor = time_scroll.value + x / col_width()
			time_zoom.value = col_width() + dir * maxi(1, roundi(col_width() * .2))
			time_scroll.value = round(anchor - x / col_width())
		tracks.accept_event()
		return
	if e is InputEventMouseMotion and scrub_frames:
		if not e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			scrub_frames = false
			return
		var frame = clampi(
			(
				int(time_scroll.value) + floori((e.position.x - 180) / col_width())
				if e.position.x >= 180
				else -1
			),
			0,
			m.n() - 1
		)
		if m.f != frame:
			select_column(frame,e.shift_pressed)
		return
	if not e is InputEventMouseButton or e.button_index != 1:
		return
	if not e.pressed:
		scrub_frames = false
	var idx = -1 if e.position.y < track_scroll.scroll_vertical + 25 else floori(e.position.y / 25) - 1
	if idx >= timeline_ids.size():
		return
	var i = -1 if idx < 0 else timeline_ids[idx]
	var j = int(time_scroll.value) + floori((e.position.x - 180) / col_width()) if e.position.x >= 180 else -1
	if e.pressed and (idx >= 0 or j < 0 or j >= m.n()):
		selected_column = -1
		tracks.queue_redraw()
	if j >= m.n() and j < 600 and e.pressed:
		if e.double_click and not lesson_guard():
			set_length(j + 1)
			m.f = j
			update_view(false)
		else:
			note.text = tr("Doble clic para extender el ciclo hasta F%d sin mover las claves") % (j + 1)
	if i >= m.images.size() or j >= m.n():
		start_key = Vector2i(-1, -1)
		return
	if e.pressed:
		playing = false
		if i < 0 and j >= 0:
			scrub_frames = true
			select_column(j,e.shift_pressed)
			return
		if i >= 0:
			choose_piece(i)
		if j >= 0:
			m.f = j
		scrub_frames = idx < 0 and j >= 0
		start_key = Vector2i(i, j) if i >= 0 and j >= 0 and m.p.keys[j][i] else Vector2i(-1, -1)
		update_view(false)
	elif i >= 0 and i == start_key.x and j >= 0 and j != start_key.y:
		m.record()
		m.f = j
		var prior = m.p.frames[j].duplicate(true)
		m.p.frames[j][i] = m.p.frames[start_key.y][i].duplicate()
		m.p.curves[j][i] = m.p.curves[start_key.y][i]
		if not e.shift_pressed:
			m.p.keys[start_key.y][i] = false
		m.mark(i,prior)
		changed()


var project_label = Label.new()
var circle = false
var axes = false
var center_toggle = Button.new()
var grid_toggle = Button.new()
var gizmo_eye = Button.new()
var gizmo_buttons = []
var saved_gizmos = [true, true, true, false]
var root_mode = false
var canvas_delete_target := -1
var sprite_clip = []
var multi = []
var scrub_frames = false
var column_anchor = -1
var selected_column = -1
var scrub_data = {}
var brush = ColorPickerButton.new()
var pose_window = ConfirmationDialog.new()
var pose_box = TextEdit.new()
var pose_feedback = Label.new()
var pose_plan = {}
var pending_recovery = false
var session_modified = false
var icons = {}


func make_icons():
	var paths = {
		"folder": '<path d="M2 5h5l2 2h7v8H2Z"/>',
		"cycle_load": '<path d="M1.5 8.5v7h15v-7h-5M1.5 8.5V5.8h3l1.4 2.7h5.6M5.2 5.8V1.5h3.3l2 2v3m-2-5v2h2M14 6V1.5m-1.7 1.7L14 1.5l1.7 1.7"/>',
		"cycle_save": '<path d="M1.5 8.5v7h15v-7h-5M1.5 8.5V5.8h3l1.4 2.7h5.6M5.2 5.8V1.5h3.3l2 2v3m-2-5v2h2M14 1.5V6m-1.7-1.7L14 6l1.7-1.7"/>',
		"trash": '<path d="M3.5 5.1h11M6.7 5.1V3h4.6v2.1M5 6.4l.8 9.1h6.4l.8-9.1M7.6 8.2v4.6m2.8-4.6v4.6"/>',
		"copy": '<rect x="6" y="6" width="9" height="9" rx="1"/><path d="M11 3H3v8"/>',
		"paste": '<path d="M6 4H3v12h12V4h-3"/><rect x="6" y="2" width="6" height="4" rx="1"/>',
		"move": '<path d="M2 9H16M9 2V16M6 5L9 2L12 5M6 13L9 16L12 13M5 6L2 9L5 12M13 6L16 9L13 12"/>',
		"rotate": '<path d="M15 9a6 6 0 1 1-2-4M9 5H14V1"/>',
		"draw_pen": '<path d="M3 15l1-4L12.5 2.5l3 3L7 14ZM11 4l3 3M3 15h5"/>',
		"draw_erase": '<path d="M2 11l8-8 5 5-7 7H6ZM6 8l5 5M9 15h7"/>',
		"draw_fill": '<path d="m2.7 9 5.6-5.6 5.5 5.5-5.6 5.6a1 1 0 0 1-1.4 0l-4.1-4.1a1 1 0 0 1 0-1.4ZM6 1.8l3 3M3.2 8.4h9.4M15.8 10.8c1 1.2 1.7 2.2 1.7 3.2a1.7 1.7 0 0 1-3.4 0c0-1 .7-2 1.7-3.2Z"/>',
		"draw_select": '<rect x="3" y="3" width="12" height="12" rx="1" stroke-dasharray="2 2"/>',
		"draw_timeline": '<rect x="2" y="4" width="14" height="10" rx="1"/><path d="M2 8h14M6 8v6m4-6v6m3-6v6"/>',
		"pivot": '<circle cx="9" cy="9" r="5"/><circle cx="9" cy="9" r="1"/><path d="M9 1V4M9 14V17M1 9H4M14 9H17"/>',
		"ik": '<circle cx="4" cy="14" r="2"/><circle cx="14" cy="4" r="2"/><path d="M5 12L7 6L12 5"/>',
		"layers": '<path d="M2 6L9 2L16 6L9 10ZM2 10L9 14L16 10M2 13L9 17L16 13"/>',
		"play": '<path d="M5 3L15 9L5 15Z"/>',
		"pause": '<path d="M6 3V15M12 3V15" stroke-width="3"/>',
		"save": '<path d="M2 2H12L16 6V16H2ZM5 2V7H12V2M5 16V10H13V16"/>',
		"export": '<path d="M9 12V2M4 7L9 2L14 7M2 11V16H16V11"/>',
		"review": '<circle cx="7" cy="7" r="5"/><path d="M11 11L16 16"/>',
		"cycle": '<path d="M15 7A6 6 0 1 0 14 13M15 2V7H10"/>',
		"photo": '<rect x="2" y="3" width="14" height="12" rx="1.5"/><circle cx="6" cy="7" r="1"/><path d="m3 13 4-4 3 2 2-3 3 4"/>',
		"eye": '<path d="M1 9Q9 -2 17 9Q9 20 1 9Z"/><circle cx="9" cy="9" r="2.4"/>',
		"branches": '<path d="M9 2V8M3 13V8H15V13"/><circle cx="3" cy="15" r="1.5"/><circle cx="15" cy="15" r="1.5"/>',
		"link": '<path d="M7 6L10 3A3.5 3.5 0 0 1 15 8L12 11M6 7L3 10A3.5 3.5 0 0 0 8 15L11 12M6 12L12 6"/>',
		"off": '<path d="M2 2L16 16"/>',
		"free": '<path d="M10 4L12 2Q16 1 16 6L14 8M8 14L6 16Q2 17 2 12L4 10M6 3L7 6M11 12L12 15"/>'
	}
	paths["off"] += paths.eye
	paths["draw_pen_big"] = paths.draw_pen
	paths["draw_erase_big"] = paths.draw_erase
	paths["draw_move_big"] = paths.move
	paths["draw_zoom_big"] = '<circle cx="7" cy="7" r="5"/><path d="m11 11 5 5M5 7h4M7 5v4"/>'
	paths["draw_lasso_big"] = '<path d="M4 11C0 8 3 3 9 3c4 0 7 2 7 5s-4 5-8 5c-2 0-4-1-4-2s1-2 2-1 1 3-1 4l-3 1"/>'
	paths["draw_hand_big"] = '<path d="M5 10V6c0-1 2-1 2 0v3-5c0-1 2-1 2 0v5-6c0-1 2-1 2 0v6-4c0-1 2-1 2 0v5l1-2c1-1 2 0 2 1-1 4-2 7-5 7H8c-2 0-4-2-5-5l-1-2c-.4-1 .7-1.6 1.4-1Z"/>'
	paths["draw_timeline_big"] = paths.draw_timeline
	for key in paths:
		var px := 24 if key.ends_with("_big") else 18
		var pic = Image.new()
		(
			pic
			. load_svg_from_string(
				(
					('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 18 18"><g stroke="white" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" fill="none">' % [px, px])
					+ paths[key]
					+ "</g></svg>"
				)
			)
		)
		icons[key] = ImageTexture.create_from_image(pic)


func sync_eyes():
	for i in tree_items:
		if i >= 0:
			sync_eye(tree_items[i], i)


func sync_eye(node, i):
	var inherited = m.inherits_hidden(i)
	var hidden = inherited or m.hidden.has(i)
	var tip = tr("Mostrar") if hidden else tr("Ocultar")
	if m.unlocked.has(i) or node.get_child_count() == 0:
		tip += tr(" solo esta pieza en el editor")
	else:
		tip += tr(" esta pieza y sus descendientes anclados en el editor")
	if inherited:
		tip = retouch_text("Mostrar esta pieza sin mostrar a su padre.","Show this piece without showing its parent.")
	node.set_button(0, 0, icons.off if hidden else icons.eye)
	node.set_button_color(0, 0, gold if hidden and not inherited else muted)
	node.set_button_disabled(0, 0, false)
	node.set_button_tooltip_text(0, 0, tip)


const EYE_BUTTON = 0
const BRANCH_BUTTON = 1
const LINK_BUTTON = 2


func sync_links(node):
	var i = node.get_metadata(0)
	var parent = int(m.p.rig[i][0])
	if parent >= 0:
		var free = m.unlocked.has(i)
		var slot = node.get_button_by_id(0, LINK_BUTTON)
		var hint = tr("Vincular de nuevo a ") if free else tr("Mover por separado de ")
		node.set_button(0, slot, icons.free if free else icons.link)
		node.set_button_color(0, slot, gold if free else muted)
		node.set_button_tooltip_text(0, slot, hint + m.p.names[parent] + tr(" · Conserva la jerarquía"))
	if node.get_child_count() > 0:
		var slot = node.get_button_by_id(0, BRANCH_BUTTON)
		var ids = branch_links(node)
		var count = ids.filter(func(id): return m.unlocked.has(id)).size()
		var hint = tr("Anclar toda la rama") if count else tr("Desanclar toda la rama")
		node.set_button_color(0, slot, gold if count else muted)
		node.set_button_tooltip_text(0, slot, hint + tr(" · %d de %d separados") % [count, ids.size()])


var all_links: Button


func branch_links(node):
	var ids = []
	for child in node.get_children():
		var i = child.get_metadata(0)
		if m.p.rig[i][0] >= 0:
			ids.append(i)
		ids.append_array(branch_links(child))
	return ids


func sync_all_links():
	var ids = branch_links(tree_items[-1])
	var free = ids.any(func(i): return m.unlocked.has(i))
	all_links.disabled = ids.is_empty()
	all_links.icon = icons.free if free else icons.link
	all_links.tooltip_text = "Anclar todo el RIG" if free else "Desanclar todo el RIG"


func toggle_branch(node):
	session_modified = true
	project_info()
	var ids = branch_links(node)
	var reconnect = ids.any(func(i): return m.unlocked.has(i))
	for i in ids:
		if reconnect:
			m.unlocked.erase(i)
		else:
			m.unlocked[i] = true
	for i in tree_items:
		if i >= 0:
			sync_links(tree_items[i])
	sync_all_links()
	sync_eyes()
	var label = "RIG" if node == tree_items[-1] else m.p.names[node.get_metadata(0)]
	note.text = label + (tr(" · Rama anclada") if reconnect else tr(" · Rama desanclada"))
	update_view()


func decorate(node, i):
	node.add_button(0, icons.eye, EYE_BUTTON)
	sync_eye(node, i)
	if node.get_child_count() > 0:
		node.add_button(0, icons.branches, BRANCH_BUTTON)
	if m.p.rig[i][0] >= 0:
		node.add_button(0, icons.link, LINK_BUTTON)
	sync_links(node)


func toggle_bone_button(node, _column, id, _mouse):
	var i = node.get_metadata(0)
	var parent = int(m.p.rig[i][0])
	if id == EYE_BUTTON:
		m.toggle_eye_preview(i)
		sync_eyes()
		note.text = m.p.names[i] + (tr(" · Oculta en el editor") if m.hidden_in_preview(i) else tr(" · Visible en el editor"))
	elif id == LINK_BUTTON and parent >= 0:
		session_modified = true
		project_info()
		if not m.unlocked.erase(i):
			m.unlocked[i] = true
		sync_links(node)
		var ancestor = node.get_parent()
		while ancestor and ancestor != tree_items[-1]:
			sync_links(ancestor)
			ancestor = ancestor.get_parent()
		sync_all_links()
		sync_eyes()
		note.text = m.p.names[i] + (tr(" · Movimiento y visibilidad independientes de ") if m.unlocked.has(i) else tr(" · Vinculado a ")) + m.p.names[parent]
	elif id == BRANCH_BUTTON:
		toggle_branch(node)
		return
	update_view()


func reset_selection():
	canvas_delete_target = -1
	multi.clear()
	root_mode = false
	drag = {}
	selected_piece = -2


func project_info():
	var label = (
		current_path.get_file()
		if not current_path.is_empty()
		else (tr("Práctica") if tutorial_step >= 0 else str(m.p.name) + tr(" · sin archivo"))
	)
	project_label.text = label
	project_label.custom_minimum_size.x = mini(180 if size.x >= 1310 else 130, ceili(skin.UI.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,project_label.get_theme_font_size("font")).x)+3)
	dirty_star.visible = session_modified
	project_label.tooltip_text = current_path if not current_path.is_empty() else label
	get_window().title = tr("Forja  v0.9.8 Beta   ·   por ") + AUTHOR + "   /   " + label + (" *" if session_modified else "")
	if not developer_preview_token.is_empty():
		get_window().title += " · " + retouch_text("Vista de prueba del código", "Code preview")


func reload_project():
	if not drawing_can_switch_document():
		return
	if lesson_guard():
		return
	if current_path == "":
		note.text = "Guardá o abrí un JSON primero"
		return
	if not FileAccess.file_exists(current_path):
		note.text = "El archivo ya no está en esa ruta"
		return
	if session_modified:
		var d = ConfirmationDialog.new()
		add_child(d)
		d.dialog_text = tr("Recargar ") + current_path.get_file() + tr(" descartará las ediciones sin guardar.")
		d.ok_button_text = "Recargar"
		d.confirmed.connect(file_action.bind(current_path, "open"))
		d.visibility_changed.connect(
			func():
				if not d.visible:
					d.queue_free()
		)
		d.popup_centered()
	else:
		file_action(current_path, "open")


func guide_changed():
	if not circle and not axes and not center_toggle.button_pressed and not grid_toggle.button_pressed:
		saved_gizmos = [true, true, true, false]
	sync_gizmo_eye()
	board.queue_redraw()


func sync_gizmo_eye():
	var showing = circle or axes or center_toggle.button_pressed or grid_toggle.button_pressed
	gizmo_eye.icon = icons.eye if showing else icons.off
	gizmo_eye.tooltip_text = "Ocultar círculo, ejes, centro y cuadrícula" if showing else "Restaurar guías anteriores"


func toggle_gizmos():
	if circle or axes or center_toggle.button_pressed or grid_toggle.button_pressed:
		saved_gizmos = [circle, axes, center_toggle.button_pressed, grid_toggle.button_pressed]
		circle = false
		axes = false
		center_toggle.set_pressed_no_signal(false)
		grid_toggle.set_pressed_no_signal(false)
	else:
		circle = saved_gizmos[0]
		axes = saved_gizmos[1]
		center_toggle.set_pressed_no_signal(saved_gizmos[2])
		grid_toggle.set_pressed_no_signal(saved_gizmos[3])
	gizmo_buttons[0].set_pressed_no_signal(circle)
	gizmo_buttons[1].set_pressed_no_signal(axes)
	sync_gizmo_eye()
	board.queue_redraw()


func gizmo_toggle(host, caption, kind):
	var b = Button.new()
	b.text = caption
	b.toggle_mode = true
	b.button_pressed = circle if kind == 0 else axes
	b.focus_mode = FOCUS_NONE
	b.tooltip_text = tr("Mostrar u ocultar ") + tr(caption).to_lower()
	b.toggled.connect(
		func(on):
			if kind == 0:
				circle = on
			else:
				axes = on
			guide_changed()
	)
	gizmo_buttons.append(b)
	put(host, b)


func build_pose_dialog():
	add_child(pose_window)
	pose_window.title = "Aplicar poses por texto"
	pose_window.ok_button_text = "Aplicar bloque"
	pose_window.dialog_hide_on_ok = false
	var v = put(pose_window, VBoxContainer.new())
	txt(v, "Una pieza por línea. F indica cuadro, con numeración desde 1.", muted)
	pose_box.placeholder_text = "F1: Cabeza | X:0.5 | Y:-1 | Giro:-3\nF5: Cabeza | dGiro:2\nTorso | dY:1 | solo:1"
	pose_box.custom_minimum_size = Vector2(500, 230)
	pose_box.add_theme_font_override("font", skin.MONO)
	put(v, pose_box)
	put(v, pose_feedback)
	pose_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pose_feedback.custom_minimum_size = Vector2(490, 45)
	pose_box.text_changed.connect(validate_poses)
	pose_window.confirmed.connect(apply_poses)


func validate_poses():
	pose_plan = m.parse_poses(pose_box.text)
	pose_window.get_ok_button().disabled = pose_plan.has("error")
	if pose_plan.has("error"):
		pose_feedback.text = pose_plan.error
	else:
		var expands = pose_plan["keys"].any(func(v): return v.frame > m.n())
		pose_feedback.text = (
			tr("%d claves. Se interpolan los intervalos de cada pieza. ") % pose_plan["keys"].size()
			+ (tr("Se extenderá hasta la última clave sin cambiar los FPS.") if expands else "")
		)


func show_poses():
	if lesson_guard():
		return
	stop_for_edit()
	validate_poses()
	pose_window.popup_centered(Vector2i(585, 390))
	pose_box.grab_focus()


func apply_poses():
	validate_poses()
	if pose_plan.has("error"):
		return
	if not m.apply_keys(pose_plan["keys"]):
		pose_feedback.text = "El bloque no es válido."
		return
	pose_window.hide()
	changed(true)
	note.text = "Bloque aplicado · Ctrl+Z revierte todo el bloque"


func drag_numeric(e, b, id):
	if not b.editable:
		return
	if e is InputEventMouseButton and e.button_index == 1:
		if e.pressed:
			scrub_data = {"start": e.global_position, "value": b.value, "id": id, "active": false}
		else:
			scrub_data = {}
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and scrub_data.get("id") == id:
		var dx = e.global_position.x - scrub_data.start.x
		if abs(dx) < 4 and not scrub_data.active:
			return
		if not scrub_data.active:
			scrub_data.active = true
			if not id in ["end", "w", "h"]:
				m.record()
		var rate = 0.1 if id in ["x", "y"] else 1.
		b.value = scrub_data.value + round(dx / (12. if e.shift_pressed else 3.)) * rate
		get_viewport().set_input_as_handled()


func edit_number(v, id):
	if id == "scale":
		m.p.scales[m.k] = v
	elif root_mode and id in ["x", "y"]:
		m.p.origin[0 if id == "x" else 1] = v
	elif assembly and id in ["x", "y"]:
		var axis = 0 if id == "x" else 1
		m.p.rig[m.k][axis + 1] = v
	elif id == "z":
		m.set_linked_depth(m.p.frames[m.f].duplicate(true), m.k, v)
	elif id in ["px", "py"]:
		m.pivot(Vector2(v - m.p.rig[m.k][3], 0) if id == "px" else Vector2(0, v - m.p.rig[m.k][4]))
	else:
		var before = m.p.frames[m.f].duplicate(true)
		m.pose()[["x", "y", "angle", "z", "flip"].find(id)] = int(v) if id == "flip" else v
		m.mark(m.k,before)


func change(v, id):
	if refreshing or m.p.is_empty() or id in ["w", "h", "end"]:
		return
	if id == "effects":
		if v: baked.set_pressed_no_signal(true)
		update_view()
		return
	if id == "ghost":
		update_view(false)
		return
	if not scrub_data.get("active", false) or scrub_data.get("id") != id:
		m.record()
	if id in ["fps", "clean", "west", "loop", "seams"]:
		m.p[id] = v
		if id == "fps":
			m.p.manual_fps = true
		if id == "loop":
			for i in m.images.size():
				m.rebuild(i)
	else:
		edit_number(v, id)
	changed()


func movement(dx, dy, turn):
	var before = m.p.frames[m.f].duplicate(true)
	if root_mode:
		m.p.origin[0] += dx * (-1 if m.p.west else 1)
		m.p.origin[1] += dy
	elif mode.selected == 5 and dy != 0:
		m.set_linked_depth(before, m.k, int(before[m.k][3]) - dy, true)
	elif turn:
		m.pose()[2] = wrapf(m.pose()[2] + turn, -180, 180)
		m.mark(m.k,before)
	else:
		move_selection(before, Vector2(dx, dy))
	changed()


var pending_piece_dialog: ConfirmationDialog


func warn_pending_piece_switch(i: int, add := false) -> bool:
	if not assembly or not parts_canvas.draft or (not root_mode and i == m.k):
		return false
	# Restore the old highlight if the tree already selected the requested piece.
	if tree_items.has(m.k):
		var was_refreshing: bool = refreshing
		refreshing = true
		tree_items[m.k].select(0)
		refreshing = was_refreshing
	if is_instance_valid(pending_piece_dialog):
		return true
	var dialog := ConfirmationDialog.new()
	pending_piece_dialog = dialog
	var current_name := str(m.p.names[m.k])
	dialog.title = retouch_text("Retoque sin confirmar", "Unconfirmed retouch")
	dialog.dialog_text = retouch_text("Hay cambios sin confirmar en «%s»." , "There are unconfirmed edits in “%s”.") % current_name
	dialog.ok_button_text = retouch_text("Aplicar y cambiar", "Apply and switch")
	dialog.cancel_button_text = retouch_text("Seguir editando", "Keep editing")
	dialog.add_button(retouch_text("Descartar y cambiar", "Discard and switch"), true, "discard")
	add_child(dialog)
	dialog.confirmed.connect(func():
		parts_canvas.accept_transform()
		dialog.queue_free()
		choose_piece(i, add)
		update_view(false)
	)
	dialog.custom_action.connect(func(action):
		if action == "discard":
			parts_canvas.choose(parts_canvas.tool)
			dialog.hide()
			dialog.queue_free()
			choose_piece(i, add)
			update_view(false)
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	note.text = retouch_text("Retoque sin confirmar.", "Unconfirmed retouch.")
	return true


func choose_piece(i, add = false):
	if warn_pending_piece_switch(int(i), add):
		return
	canvas_delete_target = -1
	parts_canvas.finish_stroke()
	selected_column = -1
	if i < 0:
		root_mode = true
		multi = []
		select_mode(0)
	else:
		if add and not root_mode:
			if multi.is_empty():
				multi = [m.k]
			if multi.has(i) and multi.size() > 1:
				multi.erase(i)
			elif not multi.has(i):
				multi.append(i)
			m.k = multi[-1]
		else:
			multi = []
			m.k = i
		root_mode = false
	update_highlight()
	show_track(i)


func update_highlight():
	for i in tree_items:
		if multi.has(i):
			tree_items[i].set_custom_color(0, gold)
		else:
			tree_items[i].clear_custom_color(0)


func zoom_smooth(factor, anchor):
	magnify(factor, anchor)


func dab(pos):
	var at = Vector2i(((pos - offset) / zoom).floor())
	if not Rect2i(0, 0, m.w(), m.h()).has_point(at):
		if not drag.has("last_pixel"):
			return
		at = at.clamp(Vector2i.ZERO, Vector2i(m.w() - 1, m.h() - 1))
	var last = drag.get("last_pixel", at)
	var length = mini(2048, maxi(abs(at.x - last.x), abs(at.y - last.y)))
	for j in range(length + 1):
		var px = Vector2(last).lerp(Vector2(at), float(j) / maxi(1, length)).round()
		var width = int(frame_size.value)
		var rect = Rect2i(Vector2i(px) - Vector2i.ONE * int(width / 2), Vector2i.ONE * width).intersection(
			Rect2i(0, 0, m.w(), m.h())
		)
		var ink = brush.color if drag.op == 6 else Color.TRANSPARENT
		drag.preview.fill_rect(rect, ink)
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				m.paint(x, y, ink)
	drag.last_pixel = at
	drag.texture.update(drag.preview)
	board_texture = drag.texture
	sync_native()
	board.queue_redraw()


func clear_paint():
	if workspace == 2 and drawing_draft_model == m and drawing_draft != null:
		var edits := {}
		var area := drawing_draft.get_used_rect()
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var point := Vector2i(x,y)
				if drawing_draft.get_pixelv(point).a > 0.0:
					edits[point] = Color.TRANSPARENT
		apply_drawing_ink(edits)
		return
	if not m.p.paint.has(str(m.f)):
		return
	m.record()
	m.p.paint.erase(str(m.f))
	changed()


var retouch_bar: Control
var retouch_button: Button
var clear_retouch_button: Button
var retouch_label: Label
var retouch_active := false
var retouch_source := Vector2i(-1, -1)
var retouch_piece := -1
var retouch_frame := -1
var retouch_frames: Array = []
var retouch_status := ""


const FRAME_RETOUCH_PROMPTS := {
	"": ["Vista final 1× · Mover un píxel sin pintar.", "Final 1× view · Move a pixel without painting."],
	"source": ["1/2 · Hacé clic en un píxel de la pieza seleccionada. Esc cancela.", "1/2 · Click a pixel of the selected piece. Esc cancels."],
	"target": ["2/2 · Hacé clic en una celda vacía vecina. Esc cancela.", "2/2 · Click an empty neighboring cell. Esc cancels."],
	"piece": ["Elegí una sola pieza visible en el RIG.", "Select one visible piece in the rig."],
	"mode": ["En Propiedades → Rotación elegí Exacta 1×, con PNG 1× y escala al 100%.", "In Properties → Rotation choose Exact 1×, with a 1× PNG and 100% scale."],
	"filters": ["Desactivá la limpieza de color y de costuras para retocar.", "Disable palette cleanup and seam correction to retouch."],
	"bounds": ["Elegí una celda dentro del lienzo.", "Choose a cell inside the canvas."],
	"empty": ["Ese píxel no pertenece a la pieza visible seleccionada.", "That pixel does not belong to the selected visible piece."],
	"occupied": ["Esa celda no está vacía. Elegí otra celda vecina.", "That cell is occupied. Pick another neighboring cell."],
	"grip": ["Ese píxel está protegido por un anclaje. Elegí otro.", "That pixel is protected by an attachment. Pick another."],
	"distance": ["El destino debe estar a una celda de distancia.", "The target must be one cell away."],
	"limit": ["El cuadro alcanzó el límite de retoques.", "This frame has reached the retouch limit."],
	"done": ["Píxel movido. Elegí otro, o deshacé con Ctrl+Z.", "Pixel moved. Pick another, or undo with Ctrl+Z."],
	"cleared": ["Movimientos del cuadro quitados. Podés deshacer con Ctrl+Z.", "Pixel moves removed from this frame. Ctrl+Z undoes it."],
	"none": ["Este cuadro no tiene movimientos para quitar.", "This frame has no pixel moves to clear."],
	"cancel": ["Retoque cancelado. No se movió ningún píxel.", "Retouch canceled. No pixels were moved."],
}


func retouch_text(es: String, en: String) -> String:
	var translated := tr(es)
	return en if translated == es and languages.selected.get_slice("_", 0) == "en" else translated


func build_frame_retouch(host):
	var line = panel(host, false)
	retouch_bar = line.get_parent()
	retouch_bar.hide()
	retouch_button = btn(line, "", toggle_frame_retouch)
	retouch_button.theme_type_variation = "Tool"
	retouch_button.toggle_mode = true
	clear_retouch_button = btn(line, "", clear_frame_retouch)
	retouch_label = txt(line, "", muted, 13)
	retouch_label.size_flags_horizontal = SIZE_EXPAND_FILL
	retouch_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for control in [retouch_button, clear_retouch_button, retouch_label]:
		control.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	sync_frame_retouch_ui()


func sync_frame_retouch_ui():
	if not is_instance_valid(retouch_label):
		return
	retouch_button.text = retouch_text("Retocar solo este cuadro", "Retouch this frame")
	retouch_button.tooltip_text = retouch_text(
		"Mover un píxel una celda, sin cambiar su color ni el sprite original.",
		"Move a pixel by one cell without changing its color or the original sprite."
	)
	retouch_button.disabled = not retouch_active and not can_retouch_selected()
	retouch_button.set_pressed_no_signal(retouch_active)
	clear_retouch_button.text = retouch_text("Quitar movimientos", "Clear pixel moves")
	clear_retouch_button.tooltip_text = retouch_text(
		"Quitar solo los movimientos de píxeles de este cuadro. No borra pinceladas.",
		"Remove only pixel moves from this frame. Brush strokes are kept."
	)
	clear_retouch_button.disabled = m.p.is_empty() or not m.has_frame_retouch()
	var pair: Array = FRAME_RETOUCH_PROMPTS.get(retouch_status, FRAME_RETOUCH_PROMPTS[""])
	retouch_label.text = retouch_text(
		"Seleccioná una parte del dibujo para retocar.","Select part of the drawing to retouch."
	) if retouch_status.is_empty() and retouch_button.disabled else retouch_text(pair[0], pair[1])
	retouch_label.tooltip_text = retouch_label.text


func set_frame_retouch_status(status: String):
	retouch_status = status
	sync_frame_retouch_ui()
	board.queue_redraw()


func same_frame_retouch_context() -> bool:
	return (
		workspace == 2 and not playing and not root_mode and multi.size() <= 1
		and m.k == retouch_piece and m.f == retouch_frame
		and not m.p.is_empty() and is_same(m.p.frames, retouch_frames)
		and not m.hidden_in_preview(m.k)
	)


func cancel_frame_retouch(show_message = false):
	if not retouch_active and not show_message:
		if not retouch_status.is_empty():
			set_frame_retouch_status("")
		return
	if retouch_active and drag.get("op", -1) == 4:
		drag.clear()
	retouch_active = false
	retouch_source = Vector2i(-1, -1)
	retouch_frames = []
	drawing_sync_cursor()
	set_frame_retouch_status("cancel" if show_message else "")


func toggle_frame_retouch():
	if retouch_active:
		cancel_frame_retouch(true)
		return
	if lesson_guard() or workspace != 2 or m.p.is_empty():
		sync_frame_retouch_ui()
		return
	if not can_retouch_selected():
		sync_frame_retouch_ui()
		return
	var selected := center_retouch_piece
	set_center_tool("")
	choose_piece(selected)
	if int(m.p.rotation_modes[m.k]) != 1 or m.scale_of(m.k) != 1.0 or float(m.p.sizes[m.k]) != 1.0:
		set_frame_retouch_status("mode")
		return
	if m.p.get("clean", false) or m.p.get("seams", false):
		set_frame_retouch_status("filters")
		return
	stop_for_edit()
	finish_dab()
	drag.clear()
	sampling = false
	dropper.set_pressed_no_signal(false)
	retouch_active = true
	retouch_piece = m.k
	retouch_frame = m.f
	retouch_frames = m.p.frames
	if zoom < 1.0:
		magnify(1.0 / zoom)
	drawing_sync_cursor()
	board.grab_focus()
	set_frame_retouch_status("source")


func frame_retouch_click(point: Vector2):
	if not same_frame_retouch_context():
		cancel_frame_retouch(true)
		return
	var cell := Vector2i(((point - offset) / zoom).floor())
	if not Rect2i(0, 0, m.w(), m.h()).has_point(cell):
		set_frame_retouch_status("bounds")
		return
	if retouch_source.x < 0:
		if m.hit(Vector2(cell) + Vector2(0.5, 0.5)) != retouch_piece:
			set_frame_retouch_status("empty")
			return
		retouch_source = cell
		set_frame_retouch_status("target")
		return
	if cell == retouch_source:
		retouch_source = Vector2i(-1, -1)
		set_frame_retouch_status("source")
		return
	var result: String = m.retouch_frame_pixel(retouch_piece, retouch_source, cell)
	if not result.is_empty():
		if result in ["empty", "grip", "mode", "limit", "filters"]:
			retouch_source = Vector2i(-1, -1)
		set_frame_retouch_status(result)
		return
	retouch_source = Vector2i(-1, -1)
	changed()
	set_frame_retouch_status("done")


func clear_frame_retouch():
	if lesson_guard() or workspace != 2 or m.p.is_empty():
		return
	cancel_frame_retouch()
	if m.clear_frame_retouch():
		changed()
		set_frame_retouch_status("cleared")
	else:
		set_frame_retouch_status("none")


const FrameCenterOps = preload("res://frame_center_ops.gd")
const CENTER_BACKGROUNDS = [Color.TRANSPARENT, Color("#f1eee9"), Color("#161719"), Color("#808080"), Color("#9d4876")]
var center_buttons: Dictionary = {}
const TIP_GLYPHS = ["■","●","▨"]
var brush_tip := 0
var pencil_button: Button
var pencil_menu: PopupMenu
var drawing_zoom_menu: MenuButton
var drawing_select_button: MenuButton
var drawing_tools_labels: Dictionary = {}
var legacy_zoom_buttons: Array[Control] = []
var drawing_transport: Control
var drawing_frame_label: Label
var center_background := 0
var center_tool := ""
var center_model
var center_frames
var center_frame := -1
var center_selection := Rect2i()
var center_selection_pixels: Dictionary = {}
var center_retouch_piece := -1
var center_drag := {}
var center_path: Array[Vector2i] = []
var center_pen_anchor := Vector2i(-1,-1)
var drawing_hovered := false
var drawing_custom_cursor := ""
var drawing_cursor_images := {}
# Hotspot (7,8); outlines stay legible on both bright and dark pixels.
const DRAWING_CURSOR_ART := {
	"pen": '<path d="M7 8l1-4 9-3 3 3L10 8Zm8-6 3 3"/>',
	"erase": '<path d="M7 8l7-6 5 5-7 6H10Zm4-3 5 5"/>',
	"dropper": '<path d="M7 8l3-1 5-5 4 4-5 5-3 1-3-2Zm5-3 4 4"/>',
	"zoom": '<circle cx="7" cy="8" r="5"/><path d="M11 12l7 7M5 8h4m-2-2v4"/>'
}


func configure_drawing_icon(button: Button, texture_key: String, es: String, en: String) -> void:
	button.text = ""
	button.icon = icons[texture_key]
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 24)
	button.custom_minimum_size = Vector2(36, 34)
	drawing_tools_labels[button] = [es, en]
	button.tooltip_text = retouch_text(es, en)
	button.accessibility_name = button.tooltip_text


func sync_drawing_accessibility() -> void:
	for button in drawing_tools_labels:
		var name_pair: Array = drawing_tools_labels[button]
		button.accessibility_name = retouch_text(name_pair[0], name_pair[1])
		button.tooltip_text = button.accessibility_name
	if is_instance_valid(drawing_select_button):
		drawing_select_button.tooltip_text = retouch_text(
			"Selección: lazo o rectángulo. Arrastrá desde dentro para mover. Supr borra.",
			"Selection: lasso or rectangle. Drag from inside to move. Delete clears.")
	if center_buttons.has("move"):
		center_buttons.move.tooltip_text = retouch_text(
			"Mover los píxeles visibles de este cuadro, sin cambiar la pieza ni sus claves.",
			"Move visible pixels in this frame without changing the part or its keys.")


func build_drawing_transport(host):
	var row = panel(host, false)
	drawing_transport = row.get_parent()
	drawing_transport.hide()
	btn(row,"‹",step_frame.bind(-1)).tooltip_text = tr("Cuadro anterior")
	drawing_frame_label = txt(row,"",muted,12)
	drawing_frame_label.custom_minimum_size.x = 184
	btn(row,"›",step_frame.bind(1)).tooltip_text = tr("Cuadro siguiente")
	put(row,Control.new(),true)
	var timeline = emphasize_panel_handle(btn(row,"",toggle_panel.bind(2)))
	configure_drawing_icon(timeline, "draw_timeline_big", "Línea de tiempo", "Timeline")


func build_frame_center(host):
	var fill_button = btn(host, "", set_center_tool.bind("fill"))
	fill_button.icon = icons.draw_fill
	fill_button.add_theme_constant_override("icon_max_width", 17)
	fill_button.theme_type_variation = "Tool"
	fill_button.toggle_mode = true
	fill_button.tooltip_text = retouch_text("Rellenar una zona contigua", "Fill a connected area")
	fill_button.accessibility_name = retouch_text("Rellenar", "Fill")
	center_buttons.fill = fill_button
	drawing_select_button = build_dropdown(host,"Selección",drawing_selection_entries)
	drawing_select_button.flat = false
	configure_drawing_icon(drawing_select_button, "draw_lasso_big", "Selección", "Selection")
	drawing_select_button.theme_type_variation = "Tool"
	drawing_select_button.get_popup().popup_hide.connect(func(): drawing_select_button.set_pressed_no_signal(false))
	var move_button = btn(host,"",set_center_tool.bind("move"))
	move_button.theme_type_variation = "Tool"
	configure_drawing_icon(move_button, "draw_move_big", "Mover selección", "Move selection")
	move_button.toggle_mode = true
	move_button.disabled = true
	center_buttons.move = move_button
	var pan_button = btn(host,"",set_center_tool.bind("pan"))
	pan_button.theme_type_variation = "Tool"
	configure_drawing_icon(pan_button, "draw_hand_big", "Mano: desplazar la vista", "Hand: pan the canvas")
	pan_button.toggle_mode = true
	center_buttons.pan = pan_button
	sync_drawing_accessibility()


func drawing_zoom_hint() -> String:
	return retouch_text("Lupa · Clic para activar. En el lienzo: clic acerca, Shift+clic aleja y arrastrar ajusta el zoom desde el punto inicial. Clic derecho en la lupa: opciones.",
		"Magnifier · Click to activate. On the canvas: click to zoom in, Shift+click to zoom out, or drag to zoom around the starting point. Right-click magnifier for options.")


func drawing_zoom_button_input(e):
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	drawing_zoom_menu.accept_event()
	if not e.pressed and workspace == 2:
		if center_tool == "zoom":
			select_mode(7 if mode.selected == 7 else 6)
		else:
			set_center_tool("zoom")


func drawing_zoom_entries():
	return [[retouch_text("Lupa en el lienzo","Canvas magnifier"),set_center_tool.bind("zoom")],
		[retouch_text("Acercar","Zoom in"),magnify.bind(1.25)],
		[retouch_text("Alejar","Zoom out"),magnify.bind(.8)],
		[retouch_text("Encuadrar","Fit"),fit]]


func drawing_cursor_kind() -> String:
	if workspace != 2:
		return ""
	if retouch_active:
		return "retouch"
	if sampling:
		return "dropper"
	if not center_tool.is_empty():
		return center_tool
	match mode.selected:
		6: return "pen"
		7: return "erase"
		4: return "pan"
	return ""


func drawing_board_hover(entered: bool):
	drawing_hovered = entered
	drawing_sync_cursor()


func drawing_sync_cursor():
	var indication := drawing_cursor_kind()
	match indication:
		"": board.mouse_default_cursor_shape = Control.CURSOR_ARROW
		"pan": board.mouse_default_cursor_shape = Control.CURSOR_DRAG
		"move": board.mouse_default_cursor_shape = Control.CURSOR_MOVE
		_: board.mouse_default_cursor_shape = Control.CURSOR_CROSS
	var custom := indication if drawing_hovered and DRAWING_CURSOR_ART.has(indication) else ""
	if custom == drawing_custom_cursor:
		return
	drawing_custom_cursor = custom
	if DisplayServer.get_name() == "headless":
		return
	if custom.is_empty():
		Input.set_custom_mouse_cursor(null,Input.CURSOR_CROSS)
		return
	if not drawing_cursor_images.has(custom):
		var image := Image.new()
		var art: String = DRAWING_CURSOR_ART[custom]
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">'
		svg += '<g fill="none" stroke="#14161b" stroke-width="4" stroke-linecap="round" stroke-linejoin="round">' + art + '</g>'
		svg += '<g fill="none" stroke="#f6f3ec" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round">' + art + '</g></svg>'
		if image.load_svg_from_string(svg) != OK:
			return
		drawing_cursor_images[custom] = image
	Input.set_custom_mouse_cursor(drawing_cursor_images[custom],Input.CURSOR_CROSS,Vector2(7,8))


func sync_pencil_label():
	sync_drawing_accessibility()
	if is_instance_valid(drawing_zoom_menu):
		drawing_zoom_menu.tooltip_text = drawing_zoom_hint()
	if is_instance_valid(pencil_button):
		pencil_button.tooltip_text = retouch_text("Pincel","Pencil") + "\n" + drawing_pen_hint()


func brush_tip_menu_label(tip: int) -> String:
	var names := [retouch_text("Brocha cuadrada", "Square brush"), retouch_text("Brocha redonda", "Round brush"), retouch_text("Brocha tramada", "Dither brush")]
	return names[tip]


func set_brush_tip(tip: int):
	if tip < 0 or tip >= TIP_GLYPHS.size() or workspace != 2:
		return
	brush_tip = tip
	select_mode(6)
	sync_pencil_label()


func pencil_button_input(e):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		pencil_button.accept_event()
		if e.pressed:
			for tip in TIP_GLYPHS.size():
				pencil_menu.set_item_text(tip, brush_tip_menu_label(tip))
			var rect := pencil_button.get_global_rect()
			pencil_menu.popup(Rect2i(Vector2i(rect.position+Vector2(0,rect.size.y)),Vector2i(212,1)))


func drawing_selection_entries():
	return [
		[("✓  " if center_tool == "pixel" else "") + retouch_text("Lazo", "Lasso"),set_center_tool.bind("pixel")],
		[("✓  " if center_tool == "rect" else "") + tr("Seleccionar rectángulo"),set_center_tool.bind("rect")],
		[tr("Deseleccionar"),func(): center_discard(true)]
	]


func drawing_entries():
	return [[tr("Paleta"),open_swatches], [retouch_text("Mano","Pan"),set_center_tool.bind("pan")], [],
	[tr("Limpiar pinceladas de este cuadro…"),func():
		confirm(tr("¿Borrar las pinceladas de este cuadro?"),clear_paint)
	]]


func set_center_background(index: int):
	if index < 0 or index >= CENTER_BACKGROUNDS.size():
		return
	center_background = index
	preferences.set_value("app","drawing_background",index)
	save_layout()
	board.queue_redraw()
	sync_native()


func center_paper() -> Color:
	return CENTER_BACKGROUNDS[center_background] if workspace == 2 and center_background != 0 else skin.colors.paper


func center_same_context() -> bool:
	return workspace == 2 and not playing and center_model == m and center_frame == m.f and is_same(center_frames,m.p.frames)


func can_retouch_selected() -> bool:
	return center_selection.has_area() and center_retouch_piece >= 0 and center_same_context()


func center_selection_target():
	center_retouch_piece = -1
	if not center_same_context() or not center_selection.has_area():
		sync_frame_retouch_ui()
		return
	var img: Image = m.render(m.f,true,checks.effects.button_pressed)
	var search := center_selection.intersection(img.get_used_rect())
	var current_piece := -1
	var checked := 0
	for y in range(search.position.y,search.end.y):
		for x in range(search.position.x,search.end.x):
			var point := Vector2i(x,y)
			if (not center_selection_pixels.is_empty() and not center_selection_pixels.has(point)) or img.get_pixelv(point).a <= 0.0:
				continue
			current_piece = m.hit(Vector2(point)+Vector2(.5,.5))
			if current_piece >= 0:
				break
			checked += 1
			if checked >= 8192:
				break
		if current_piece >= 0 or checked >= 8192:
			break
	center_retouch_piece = current_piece
	sync_frame_retouch_ui()


func center_discard(clear_selection := false, restore_zoom := true):
	var repaint := not center_drag.is_empty() or (clear_selection and center_selection.has_area())
	if restore_zoom and center_drag.get("kind","") == "zoom":
		zoom = center_drag.zoom
		offset = center_drag.offset
	center_drag.clear()
	center_path.clear()
	if clear_selection:
		center_pen_anchor = Vector2i(-1,-1)
		center_selection = Rect2i()
		center_selection_pixels.clear()
		center_retouch_piece = -1
		center_model = null
		center_frames = null
		center_frame = -1
	if center_buttons.has("move"):
		center_buttons.move.disabled = not center_selection.has_area()
	if clear_selection:
		sync_frame_retouch_ui()
	if repaint and is_instance_valid(board):
		board.queue_redraw()


func center_set_zoom_scale(next: float):
	var initial: float = center_drag.zoom
	var anchor: Vector2 = center_drag.mouse
	var starting_offset: Vector2 = center_drag.offset
	next = clampf(next,.1,50.0)
	if next >= 1.:
		next = roundf(next)
	offset = (anchor + (starting_offset-anchor) * (next/initial)).round()
	zoom = next
	board.queue_redraw()


func center_zoom_update(pos: Vector2):
	var travel: Vector2 = pos - center_drag.mouse
	if not center_drag.zoom_moved and travel.length() < 3.:
		return
	center_drag.zoom_moved = true
	center_set_zoom_scale(float(center_drag.zoom) * pow(2.0,(travel.x-travel.y)/140.))


func set_center_tool(tool: String):
	if not tool.is_empty() and (workspace != 2 or lesson_guard()):
		if center_buttons.has(tool):
			center_buttons[tool].set_pressed_no_signal(false)
		return
	center_discard(tool.is_empty())
	center_pen_anchor = Vector2i(-1,-1)
	center_tool = tool
	if is_instance_valid(drawing_zoom_menu):
		drawing_zoom_menu.set_pressed_no_signal(tool == "zoom")
	if is_instance_valid(drawing_select_button):
		drawing_select_button.theme_type_variation = "Primary" if tool in ["pixel","rect"] else "Tool"
	for id in center_buttons:
		center_buttons[id].set_pressed_no_signal(id == tool)
	if is_instance_valid(frame_size):
		frame_size.editable = tool.is_empty()
	if not tool.is_empty():
		for button in tools_group:
			if button.get_meta("mode",-1) in [6,7]:
				button.set_pressed_no_signal(false)
	if tool.is_empty():
		drawing_sync_cursor()
		return
	cancel_frame_retouch()
	finish_dab()
	stop_for_edit()
	sampling = false
	dropper.set_pressed_no_signal(false)
	if tool == "move" and not center_selection.has_area():
		note.text = tr("Primero seleccioná un píxel o un rectángulo.")
	drawing_sync_cursor()
	board.queue_redraw()


func canvas_cell(pos: Vector2, canvas_offset: Vector2, canvas_zoom: float) -> Vector2i:
	return Vector2i(((pos - canvas_offset) / canvas_zoom).floor())


func center_point(pos: Vector2) -> Vector2i:
	return canvas_cell(pos, offset, zoom)


func canvas_drag_step(pos: Vector2, state: Dictionary) -> Vector2:
	var d := canvas_cell(pos, state.off, state.zoom) - canvas_cell(state.start, state.off, state.zoom)
	if state.op == 8:
		d.y = 0
	elif state.op == 9:
		d.x = 0
	return Vector2(d)


func drawing_pen_hint() -> String:
	return (retouch_text("Clic y después Shift+clic: recta entre ambos puntos. Shift+arrastrar: recta desde el inicio del arrastre. Clic derecho: toma color.",
		"Click, then Shift+click: draw a line between the two points. Shift+drag: draw a line from the start of the drag. Right-click: sample color.") +
		"\n" + retouch_text("Clic derecho en el botón: puntas.", "Right-click this button: tips."))


func center_straighten():
	if center_drag.get("kind") != "pen" or center_drag.get("straight",false):
		return
	center_drag.straight = true
	center_path = FrameCenterOps.line_cells(center_drag.start,center_drag.end,Rect2i(0,0,m.w(),m.h()))
	board.queue_redraw()


func center_update_end(point: Vector2i):
	var previous: Vector2i = center_drag.end
	if previous == point:
		return
	if center_drag.get("shift_click",false):
		# Moving to a different pixel makes this a drag, not an anchored Shift-click.
		center_drag.start = center_drag.down
		center_drag.shift_click = false
	center_drag.end = point
	var bounds := Rect2i(0,0,m.w(),m.h())
	var kind: String = center_drag.kind
	if kind == "line" or (kind == "pen" and center_drag.straight):
		center_path = FrameCenterOps.line_cells(center_drag.start,point,bounds)
	elif kind == "pixel":
		var vertices: Array[Vector2i] = center_drag.vertices
		if vertices.size() >= 2:
			var a := vertices[-2]
			var first := previous - a
			var second := point - previous
			if first.x*second.y == first.y*second.x and (first.x*second.x + first.y*second.y) > 0:
				vertices[-1] = point
			elif vertices.size() < FrameCenterOps.MAX_VERTICES:
				vertices.append(point)
			else:
				center_drag.limit = true
		else:
			vertices.append(point)
	elif kind in ["pen","erase"]:
		for cell in FrameCenterOps.line_cells(previous,point,bounds):
			if center_drag.cells.size() >= FrameCenterOps.MAX_CHANGES and not center_drag.cells.has(cell):
				center_drag.limit = true
				break
			center_drag.cells[cell] = true
	board.queue_redraw()


func center_finish():
	var gesture := center_drag.duplicate()
	var path := center_path.duplicate()
	center_discard(false,false)
	if gesture.is_empty() or not center_same_context() or gesture.kind in ["pan","zoom"]:
		return
	if gesture.get("limit",false) and not gesture.get("straight",false):
		note.text = retouch_text("El gesto es demasiado grande; dividilo en partes.","This gesture is too large; split it into smaller parts.")
		return
	if gesture.kind == "rect" or gesture.kind == "pixel":
		var result: Dictionary = {}
		if gesture.kind == "pixel":
			result = FrameCenterOps.lasso_cells(gesture.vertices,Rect2i(0,0,m.w(),m.h()))
			if result.is_empty():
				note.text = retouch_text("El lazo es demasiado grande.","The lasso is too large.")
				return
		center_selection_pixels = result
		if gesture.kind == "pixel":
			var low: Vector2i = gesture.start
			var high: Vector2i = gesture.start
			for pixel in center_selection_pixels:
				low = low.min(pixel)
				high = high.max(pixel)
			center_selection = FrameCenterOps.selection_rect(low,high)
		else:
			center_selection = FrameCenterOps.selection_rect(gesture.start,gesture.end)
		center_buttons.move.disabled = false
		center_selection_target()
		board.queue_redraw()
		return
	var edits := {}
	var exported: Image = gesture.get("move_source")
	if exported == null:
		exported = drawing_ink_image()
	if gesture.kind == "line" or (gesture.kind == "pen" and gesture.straight):
		for p in path:
			edits[p] = gesture.ink
	elif gesture.kind in ["pen","erase"]:
		var bounds := Rect2i(0,0,m.w(),m.h())
		var width: int = gesture.width
		for p in gesture.cells:
			for block in FrameCenterOps.tip_rects(p,width,gesture.tip,bounds):
				for y in range(block.position.y,block.end.y):
					for x in range(block.position.x,block.end.x):
						edits[Vector2i(x,y)] = gesture.ink
			if edits.size() > 262144:
				note.text = retouch_text("Dividí el trazo en partes más cortas.","Split this stroke into shorter parts.")
				return
	elif gesture.kind == "move":
		if gesture.get("move_blocked",false):
			note.text = tr("Para mover, mostrá todas las piezas y activá los filtros del proyecto.")
			return
		var shift: Vector2i = gesture.end-gesture.start
		if not Rect2i(0,0,m.w(),m.h()).encloses(Rect2i(center_selection.position+shift,center_selection.size)):
			note.text = tr("La selección está vacía, el destino está ocupado o sale del lienzo.")
			return
		edits = FrameCenterOps.shifted_ink(exported,gesture.get("move_ink",{}),shift)
	var problem := apply_drawing_ink(edits)
	if gesture.kind == "pen" and (problem.is_empty() or problem == "empty"):
		center_pen_anchor = gesture.end
	if problem.is_empty():
		if gesture.kind == "move":
			var shift: Vector2i = gesture.end-gesture.start
			center_selection.position += shift
			var next := {}
			for p in center_selection_pixels:
				next[p+shift] = true
			center_selection_pixels = next
			center_selection_target()
		board.queue_redraw()
	elif gesture.kind == "move" and gesture.start != gesture.end:
		note.text = tr("La selección está vacía, el destino está ocupado o sale del lienzo.")


func center_prepare_move() -> void:
	var source := drawing_ink_image()
	center_drag.move_source = source
	var ink := FrameCenterOps.selected_ink(source,center_selection,center_selection_pixels)
	center_drag.move_ink = ink
	if ink.is_empty():
		return
	var base: Image = m.render(m.f,true,checks.effects.button_pressed)
	var rest := source.duplicate() as Image
	var lifted := Image.create(center_selection.size.x,center_selection.size.y,false,Image.FORMAT_RGBA8)
	for cell in ink:
		rest.set_pixelv(cell,Color.TRANSPARENT)
		lifted.set_pixelv(cell-center_selection.position,ink[cell])
	base.blend_rect(rest,Rect2i(Vector2i.ZERO,rest.get_size()),Vector2i.ZERO)
	center_drag.move_base = ImageTexture.create_from_image(base)
	center_drag.move_patch = ImageTexture.create_from_image(lifted)


func center_selection_contains(point: Vector2i) -> bool:
	return center_selection.has_point(point) and (center_selection_pixels.is_empty() or center_selection_pixels.has(point))


func center_delete_selection():
	if not center_same_context() or not center_selection.has_area():
		return
	var image := drawing_ink_image()
	var bounds := Rect2i(Vector2i.ZERO,image.get_size())
	var edits := {}
	if not center_selection_pixels.is_empty():
		for point in center_selection_pixels:
			if bounds.has_point(point) and image.get_pixelv(point).a > 0:
				edits[point] = Color(0,0,0,0)
	else:
		var rect := center_selection.intersection(bounds)
		if rect.get_area() > 262144:
			note.text = retouch_text("Seleccioná una región más pequeña.","Select a smaller region.")
			return
		for y in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				var point := Vector2i(x,y)
				if image.get_pixelv(point).a > 0:
					edits[point] = Color(0,0,0,0)
	if apply_drawing_ink(edits).is_empty():
		center_discard(true)


func center_input(e) -> bool:
	if workspace != 2 or m.p.is_empty():
		return false
	var kind := center_tool
	if kind.is_empty() and mode.selected in [6,7] and not sampling and not retouch_active:
		kind = "pen" if mode.selected == 6 else "erase"
	if kind.is_empty():
		return false
	var bounds := Rect2i(0,0,m.w(),m.h())
	if kind == "pen" and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		if e.pressed and center_drag.is_empty():
			var sample := center_point(e.position)
			if bounds.has_point(sample):
				var pixels: Image = m.render(m.f,true,checks.effects.button_pressed)
				var ink := pixels.get_pixelv(sample)
				if drawing_draft_model == m and drawing_draft != null and Rect2i(Vector2i.ZERO,drawing_draft.get_size()).has_point(sample):
					ink = ink.blend(drawing_draft.get_pixelv(sample))
				if ink.a > 0.0:
					brush.color = ink
					note.text = retouch_text("Color tomado","Color sampled") + " · #" + ink.to_html(true)
		return true
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var point := center_point(e.position)
		if e.pressed:
			board.grab_focus()
			stop_for_edit()
			if not center_same_context():
				center_discard(true)
			if kind == "pen" and e.ctrl_pressed:
				return false
			if kind not in ["pan","zoom"] and not bounds.has_point(point):
				return true
			if kind == "fill":
				if not e.shift_pressed:
					center_fill(point)
				return true
			if kind in ["pixel","rect"] and center_selection_contains(point) and not e.shift_pressed:
				kind = "move"
			if kind == "move" and not center_selection_contains(point):
				note.text = tr("Arrastrá desde dentro de la selección.")
				return true
			selected_column = -1
			center_model = m
			center_frames = m.p.frames
			center_frame = m.f
			var shift_click: bool = kind == "pen" and e.shift_pressed and bounds.has_point(center_pen_anchor)
			var start := center_pen_anchor if shift_click else point
			center_drag = {"start":start,"end":point,"down":point,"mouse":e.position,"offset":offset,"ink":Color.TRANSPARENT if kind == "erase" else brush.color,
				"kind":kind,"width":int(frame_size.value),"tip":brush_tip,"cells":{point:true},
				"straight":kind=="pen" and e.shift_pressed,"shift_click":shift_click,
				"zoom":zoom,"zoom_moved":false,"zoom_out":e.shift_pressed}
			center_path.clear()
			if kind == "pixel":
				var vertices: Array[Vector2i] = [point]
				center_drag.vertices = vertices
			elif kind == "move":
				center_prepare_move()
			if kind == "line" or center_drag.straight:
				center_path = FrameCenterOps.line_cells(start,point,bounds)
			board.queue_redraw()
		elif not center_drag.is_empty():
			if center_drag.kind == "zoom":
				if center_same_context():
					center_zoom_update(e.position)
					if not center_drag.zoom_moved:
						magnify(.8 if center_drag.zoom_out else 1.25,center_drag.mouse)
				center_finish()
				return true
			if e.shift_pressed:
				center_straighten()
			if center_drag.kind != "pan":
				center_update_end(point.clamp(Vector2i.ZERO,bounds.end-Vector2i.ONE))
			center_finish()
		elif kind == "pen":
			return false
		return true
	if e is InputEventMouseMotion and not center_drag.is_empty():
		if not center_same_context() or not (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			center_discard()
		elif center_drag.kind == "pan":
			offset = (center_drag.offset + e.position-center_drag.mouse).round()
			board.queue_redraw()
		elif center_drag.kind == "zoom":
			center_zoom_update(e.position)
		else:
			if e.shift_pressed:
				center_straighten()
			center_update_end(center_point(e.position).clamp(Vector2i.ZERO,bounds.end-Vector2i.ONE))
		return true
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_MIDDLE and center_drag.is_empty():
		drag = {"op":4,"start":e.position,"off":offset}
		return true
	return false


var center_outline_mask: Dictionary = {}
var center_outline_segments: PackedVector2Array
var center_outline_count := -1
var center_outline_tick_pending := false


func selection_add_edge(lines: Dictionary, axis: int, start: int) -> void:
	if not lines.has(axis):
		lines[axis] = []
	lines[axis].append(start)


func selection_merge_edges(dest: PackedVector2Array, lines: Dictionary, horizontal: bool) -> void:
	for axis in lines:
		var edges: Array = lines[axis]
		edges.sort()
		var start: int = edges[0]
		var last := start
		for i in range(1, edges.size() + 1):
			if i < edges.size() and edges[i] == last + 1:
				last = edges[i]
				continue
			var a := Vector2(start, axis) if horizontal else Vector2(axis, start)
			var b := Vector2(last + 1, axis) if horizontal else Vector2(axis, last + 1)
			dest.append(a)
			dest.append(b)
			if i < edges.size():
				start = edges[i]
				last = start


func selection_outline(mask: Dictionary) -> PackedVector2Array:
	if is_same(mask, center_outline_mask) and center_outline_count == mask.size():
		return center_outline_segments
	var horizontal := {}
	var vertical := {}
	for pixel: Vector2i in mask:
		if not mask.has(pixel + Vector2i.UP):
			selection_add_edge(horizontal, pixel.y, pixel.x)
		if not mask.has(pixel + Vector2i.DOWN):
			selection_add_edge(horizontal, pixel.y + 1, pixel.x)
		if not mask.has(pixel + Vector2i.LEFT):
			selection_add_edge(vertical, pixel.x, pixel.y)
		if not mask.has(pixel + Vector2i.RIGHT):
			selection_add_edge(vertical, pixel.x + 1, pixel.y)
	var edges := PackedVector2Array()
	selection_merge_edges(edges, horizontal, true)
	selection_merge_edges(edges, vertical, false)
	center_outline_mask = mask
	center_outline_segments = edges
	center_outline_count = mask.size()
	return edges


func draw_selection_ants(edges: PackedVector2Array, shift := Vector2.ZERO) -> void:
	if edges.is_empty():
		return
	var dark := PackedVector2Array()
	var light := PackedVector2Array()
	var phase := float((Time.get_ticks_msec() / 125) % 8)
	var padding := Rect2(Vector2(-2,-2), board.size + Vector2(4,4))
	for i in range(0, edges.size(), 2):
		var a: Vector2 = offset + (edges[i] + shift) * zoom
		var b: Vector2 = offset + (edges[i+1] + shift) * zoom
		var vector := b - a
		var length := vector.length()
		if length <= .01:
			continue
		var dir := vector / length
		var begin := 0.0
		var end := length
		for axis in 2:
			if absf(dir[axis]) < .001:
				if a[axis] < padding.position[axis] or a[axis] > padding.end[axis]:
					end = -1.0
				continue
			var u := (padding.position[axis] - a[axis]) / dir[axis]
			var v := (padding.end[axis] - a[axis]) / dir[axis]
			begin = maxf(begin, minf(u, v))
			end = minf(end, maxf(u, v))
		if end <= begin:
			continue
		# Use screen-sized dashes, phased by edge position, so zoom and drag don't
		# make offscreen geometry contribute thousands of dashed segments.
		var placement := phase + (a.x + a.y) * .5
		var t := begin
		while t < end:
			var stripe := floori((t + placement) / 4.0)
			var next := minf(end, (stripe + 1) * 4.0 - placement)
			if next <= t:
				next = minf(end, t + 4.0)
			if (stripe & 1) == 0:
				light.append(a + t * dir)
				light.append(a + next * dir)
			else:
				dark.append(a + t * dir)
				dark.append(a + next * dir)
			t = next
	if not dark.is_empty():
		board.draw_multiline(dark, Color.BLACK, 1.0)
	if not light.is_empty():
		board.draw_multiline(light, Color.WHITE, 1.0)
	if not center_outline_tick_pending:
		center_outline_tick_pending = true
		get_tree().create_timer(.125, false).timeout.connect(func():
			center_outline_tick_pending = false
			if is_instance_valid(board) and workspace == 2 and (center_selection.has_area() or center_drag.get("kind", "") in ["pixel", "rect"]):
				board.queue_redraw()
		)


func draw_selection_rectangle(rect: Rect2i) -> void:
	if not rect.has_area():
		return
	var a := Vector2(rect.position)
	var c := Vector2(rect.end)
	var b := Vector2(c.x, a.y)
	var d := Vector2(a.x, c.y)
	draw_selection_ants(PackedVector2Array([a,b,b,c,c,d,d,a]))


func draw_selection_lasso(vertices: Array) -> void:
	if vertices.is_empty():
		return
	if vertices.size() == 1:
		draw_selection_rectangle(Rect2i(vertices[0], Vector2i.ONE))
		return
	var edges := PackedVector2Array()
	for i in range(1, vertices.size()):
		edges.append(Vector2(vertices[i-1]) + Vector2(.5,.5))
		edges.append(Vector2(vertices[i]) + Vector2(.5,.5))
	draw_selection_ants(edges)


func draw_center_tools():
	if workspace != 2 or not center_same_context():
		return
	var kind: String = center_drag.get("kind","")
	if kind in ["line","pen"]:
		var ink: Color = center_drag.ink
		var tint := center_paper().lerp(Color(ink,1),ink.a)
		var straight: bool = kind == "line" or center_drag.straight
		var points: Array = center_path if straight else center_drag.cells.keys()
		var width: int = 1 if straight else center_drag.width
		var bounds := Rect2i(0,0,m.w(),m.h())
		var visible := Rect2i(Vector2i(((-offset)/zoom).floor()),Vector2i((board.size/zoom).ceil())+Vector2i.ONE*2).intersection(bounds)
		var near_view := visible.grow(width)
		var tip: int = 0 if straight else center_drag.tip
		for point in points:
			if near_view.has_point(point):
				for r in FrameCenterOps.tip_rects(point,width,tip,visible):
					board.draw_rect(Rect2(offset+Vector2(r.position)*zoom,Vector2(r.size)*zoom),tint)
	if kind == "pixel":
		draw_selection_lasso(center_drag.get("vertices", []))
		return
	if kind == "rect":
		draw_selection_rectangle(FrameCenterOps.selection_rect(center_drag.start,center_drag.end))
		return
	var shift: Vector2i = center_drag.end-center_drag.start if kind == "move" else Vector2i.ZERO
	if not center_selection_pixels.is_empty():
		draw_selection_ants(selection_outline(center_selection_pixels), Vector2(shift))
	elif center_selection.has_area():
		draw_selection_rectangle(Rect2i(center_selection.position + shift, center_selection.size))


func canvas_input(e):
	if experimental_light_input(e):
		return
	# In Retoque, secondary click samples the composite, not the reference
	# overlay. Never let this gesture change the active tool or pan the view.
	if workspace == 0 and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		if e.pressed and not m.p.is_empty() and drag.is_empty():
			var point := center_point(e.position)
			if Rect2i(0, 0, m.w(), m.h()).has_point(point):
				var image: Image = m.render(m.f, true, checks.effects.button_pressed)
				var color := image.get_pixelv(point)
				if color.a > 0.0:
					parts_canvas.sampled.emit(color)
					note.text = retouch_text("Color tomado", "Color sampled") + " · #" + color.to_html(true)
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		canvas_delete_target = -1
	if center_input(e):
		return
	if retouch_active and e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed and drag.is_empty():
				board.grab_focus()
				frame_retouch_click(e.position)
			return
		if e.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			# Keep the existing pan gesture and drag implementation; don't rotate.
			if e.pressed:
				drag = {"op": 4, "start": e.position, "off": offset}
			elif not drag.is_empty() and drag.op == 4:
				drag.clear()
			return
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_smooth(1.2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1. / 1.2, e.position)
			return
	if sampling and e is InputEventMouseButton and e.pressed and e.button_index == 1:
		var pixel = Vector2i(((e.position - offset) / zoom).floor())
		if Rect2i(0,0,m.w(),m.h()).has_point(pixel):
			var color = m.render(m.f, true, checks.effects.button_pressed).get_pixelv(pixel)
			if color.a > 0:
				brush.color = color
				select_mode(6)
		drawing_sync_cursor()
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == 1:
		selected_column = -1
		tracks.queue_redraw()
	if e is InputEventMouseButton:
		if not e.pressed:
			if e.button_index in [1, 2, 3]:
				finish_dab()
				drag = {}
			return
		if mode.selected in [6, 7] and e.ctrl_pressed and e.button_index in [1, 4, 5]:
			frame_size.value += -1 if e.shift_pressed or e.button_index == 5 else 1
			return
		if e.button_index in [4, 5]:
			zoom_smooth(1.2 if e.button_index == 4 else 1. / 1.2, e.position)
			return
		board.grab_focus()
		playing = false
		var relative = e.position - offset - current().origin * zoom
		var op = 4 if e.button_index == 3 or workspace == 3 else (1 if e.button_index == 2 else mode.selected)
		var id = live_view.hit(m,(e.position-offset)/zoom) if continuous() else m.hit((e.position - offset) / zoom)
		if e.button_index == MOUSE_BUTTON_LEFT and id >= 0 and op in [0, 5] and warn_pending_piece_switch(id, e.shift_pressed):
			return
		if e.shift_pressed and e.button_index == 1 and id >= 0 and op < 6:
			choose_piece(id, true)
			update_view(false)
			return
		# Retouch uses the visible piece under the mouse, even near the old pivot.
		# Select before calculating gizmo proximity so the other piece is not masked.
		if workspace == 0 and e.button_index == MOUSE_BUTTON_LEFT and op == 0 and id >= 0 and (root_mode or id != m.k) and id not in multi:
			choose_piece(id)
			relative = e.position - offset - current().origin * zoom
		if root_mode and op not in [4, 6, 7]:
			op = 0
		if op == 0 and not root_mode and relative.length() > 6:
			if axes and abs(relative.y) < 4 and relative.x > 0 and relative.x < 52:
				op = 8
			elif axes and abs(relative.x) < 4 and relative.y > 0 and relative.y < 52:
				op = 9
			elif circle and abs(relative.length() - 34) < 4:
				op = 1
			elif id < 0:
				op = 4
			elif not multi.has(id):
				choose_piece(id)
		if op == 5 and id >= 0 and relative.length() > 6:
			choose_piece(id)
		if e.button_index == MOUSE_BUTTON_LEFT and op == 0 and id >= 0 and not root_mode and multi.size() <= 1:
			if m.k != id:
				choose_piece(id)
			canvas_delete_target = id
		drag = {
			"op": op,
			"start": e.position,
			"off": offset,
			"before": m.p.frames[m.f].duplicate(true),
			"zoom": zoom,
			"pose": m.pose().duplicate(),
			"angle": relative.angle(),
			"tr": current(),
			"prev": Vector2.ZERO,
			"root": m.p.origin.duplicate(),
			"recorded": false
		}
		if op in [6, 7]:
			drag.preview = m.render(m.f, true, checks.effects.button_pressed)
			drag.texture = ImageTexture.create_from_image(drag.preview)
			m.record()
			drag.recorded = true
			dab(e.position)
		else:
			update_view(false)
	elif e is InputEventMouseMotion and not drag.is_empty():
		var delta = e.position - drag.start
		if drag.op == 4:
			offset = (drag.off + delta).round()
			board.queue_redraw()
			return
		var translation := int(drag.op) in [0, 8, 9]
		var snapped := canvas_drag_step(e.position, drag) if translation else Vector2.ZERO
		if translation and snapped == drag.prev:
			return
		if not drag.recorded:
			if not translation and delta.length() < 1:
				return
			m.record()
			drag.recorded = true
		if drag.op in [6, 7]:
			dab(e.position)
			return
		if drag.op == 1:
			var a = (e.position - offset - drag.tr.origin * zoom).angle() - drag.angle
			m.pose()[2] = wrapf(drag.pose[2] + rad_to_deg(a) * (-1 if m.p.west else 1), -180, 180)
			m.mark(m.k,drag.before)
		elif drag.op == 2:
			var d = (drag.tr.basis_xform_inv(delta) / (zoom * m.scale_of(m.k))).round()
			if m.pose()[4]:
				d.x = -d.x
			m.pivot(d - drag.prev)
			drag.prev = d
		elif drag.op == 3:
			if not m.solve((e.position - offset) / zoom):
				note.text = "IK requiere un segundo segmento con padre"
		elif drag.op == 5:
			var z = int(drag.pose[3] - round(delta.y / 6.))
			m.set_linked_depth(drag.before, m.k, z, true)
		else:
			if root_mode:
				m.p.origin = [drag.root[0] + snapped.x * (-1 if m.p.west else 1), drag.root[1] + snapped.y]
			else:
				move_selection(drag.before, snapped - drag.prev if assembly else snapped)
			drag.prev = snapped
		changed()


# Viewport coordinates stay stable while scrolling the tracks underneath the cursor.
var panning_time = false
var pan_anchor = Vector2.ZERO
var pan_scroll = Vector2.ZERO


func stop_time_pan():
	panning_time = false
	tracks.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	time_scroll.mouse_default_cursor_shape = Control.CURSOR_ARROW


func handle_time_pan(e):
	if panning_time:
		if e is InputEventMouseMotion:
			if not e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
				stop_time_pan()
				return false
			var travel = pan_anchor - e.position
			var target = pan_scroll + Vector2(travel.x / col_width(), travel.y)
			time_scroll.value = round(target.x)
			track_scroll.scroll_vertical = roundi(target.y)
			# Reversing direction at an edge should respond immediately.
			if absf(target.x - time_scroll.value) > 0.51:
				pan_anchor.x = e.position.x
				pan_scroll.x = time_scroll.value
			if absf(target.y - track_scroll.scroll_vertical) > 0.51:
				pan_anchor.y = e.position.y
				pan_scroll.y = track_scroll.scroll_vertical
			return true
		if e is InputEventMouseButton:
			if e.button_index == MOUSE_BUTTON_MIDDLE and not e.pressed:
				stop_time_pan()
			return true
		if e is InputEventKey and e.pressed:
			stop_time_pan()
	if not e is InputEventMouseButton or not e.pressed or e.button_index != MOUSE_BUTTON_MIDDLE:
		return false
	if not track_scroll.is_visible_in_tree() or get_window().get_last_exclusive_window() != get_window():
		return false
	if (
		not track_scroll.get_global_rect().has_point(e.position)
		and not time_scroll.get_global_rect().has_point(e.position)
	):
		return false
	if not drag.is_empty():
		return false
	panning_time = true
	pan_anchor = e.position
	pan_scroll = Vector2(time_scroll.value, track_scroll.scroll_vertical)
	scrub_frames = false
	start_key = Vector2i(-1, -1)
	tracks.mouse_default_cursor_shape = Control.CURSOR_DRAG
	time_scroll.mouse_default_cursor_shape = Control.CURSOR_DRAG
	return true


const DeveloperPanel = preload("res://developer_panel.gd")
const ShortcutBook = preload("res://shortcut_book.gd")
const ShortcutSettings = preload("res://shortcut_settings.gd")
var key_bindings = ShortcutBook.new()
var shortcut_settings: Window

func shortcut_label(id: String) -> String:
	return key_bindings.label(id)

func refresh_shortcuts() -> void:
	sync_transform_toolbar()

func open_shortcut_settings() -> void:
	if is_instance_valid(shortcut_settings):
		shortcut_settings.grab_focus()
		return
	shortcut_settings = ShortcutSettings.new()
	shortcut_settings.visible = false
	shortcut_settings.owner_ui = self
	shortcut_settings.key_bindings = key_bindings
	shortcut_settings.english = languages.selected.get_slice("_",0) == "en"
	shortcut_settings.theme = theme
	add_child(shortcut_settings)
	shortcut_settings.present()


func is_developer_shortcut(e) -> bool:
	return e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F12 and e.get_modifiers_mask() == (KEY_MASK_CTRL | KEY_MASK_ALT | KEY_MASK_SHIFT)


func is_history_shortcut(e) -> bool:
	return e is InputEventKey and e.pressed and e.ctrl_pressed and not e.alt_pressed and not e.meta_pressed and e.keycode in [KEY_Z,KEY_Y]


func brush_width_wheel(e) -> bool:
	if workspace != 2 or not is_instance_valid(frame_size) or not frame_size.is_visible_in_tree() or not frame_size.editable:
		return false
	if not (e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]):
		return false
	if get_window().get_last_exclusive_window() != get_window() or not frame_size.get_global_rect().has_point(e.position):
		return false
	frame_size.value += 1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1
	get_viewport().set_input_as_handled()
	return true


func painting_key(e: InputEventKey) -> bool:
	if e.echo or e.get_modifiers_mask() or workspace not in [0, 2]:
		return false
	var key: int = e.keycode if e.keycode else e.physical_keycode
	if key not in [KEY_E, KEY_P]:
		return false
	if workspace == 2:
		select_mode(7 if key == KEY_E else 6)
	else:
		parts_canvas.finish_stroke()
		parts_canvas.choose(0)
		parts_canvas.erase = key == KEY_E
		var button: Button = parts_canvas.get_meta("rubber" if parts_canvas.erase else "pen")
		button.button_pressed = true
	return true


func _input(e):
	if experimental_light_preview_active() and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		experimental_light_cancel()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(lesson_cycle_spotlight) and lesson_cycle_spotlight.filter_event(e):
		return
	watch_dock_press(e)
	if handle_dock_input(e):
		get_viewport().set_input_as_handled()
		return
	if brush_width_wheel(e):
		return
	if e is InputEventKey and e.pressed and e.keycode == KEY_SHIFT:
		center_straighten()
	if is_developer_shortcut(e) and get_window().get_last_exclusive_window() == get_window() and tutorial_step < 0:
		center_discard()
		DeveloperPanel.open(self)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed:
		if get_window().get_last_exclusive_window() != get_window():
			return
		var editing_focus = get_viewport().gui_get_focus_owner()
		var editing_text := editing_focus is LineEdit or editing_focus is TextEdit
		if editing_text and e.keycode != KEY_ESCAPE:
			var chord := ShortcutBook.chord(e)
			if key_bindings.ids_for(chord) not in ["save","save_as"] or chord & (KEY_MASK_CTRL | KEY_MASK_META) == 0:
				return
		if not editing_text and not library_panel.visible and review_model == null and tutorial_step < 0 and painting_key(e):
			get_viewport().set_input_as_handled()
			return
		e = key_bindings.remap(e,editing_text)
		if e == null:
			return
	if not center_drag.is_empty() and e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not board.get_global_rect().has_point(e.position):
		center_discard()
	if (
		e is InputEventKey
		and e.pressed
		and not e.keycode in [KEY_CTRL, KEY_SHIFT, KEY_ALT]
		and is_instance_valid(parts_canvas)
	):
		parts_canvas.finish_stroke()
		finish_dab()
	if e is InputEventMouseButton and e.pressed and e.button_index in [1, 2, 3]:
		var owner = get_viewport().gui_get_focus_owner()
		if owner in [board, bones] and not owner.get_global_rect().has_point(e.position):
			owner.release_focus()
	if handle_time_pan(e):
		get_viewport().set_input_as_handled()
		return
	if library_panel.visible:
		if (
			e is InputEventKey
			and e.pressed
			and e.keycode == KEY_ESCAPE
			and get_window().get_last_exclusive_window() == get_window()
		):
			close_library()
			get_viewport().set_input_as_handled()
		return
	if review_model != null:
		if e is InputEventKey and e.pressed and get_window().get_last_exclusive_window() == get_window():
			if e.keycode == KEY_ESCAPE:
				cancel_review()
			elif e.ctrl_pressed and e.keycode in [KEY_Z, KEY_Y]:
				review_undo(e.keycode == KEY_Z and not e.shift_pressed)
			elif e.keycode in [KEY_LEFT, KEY_RIGHT]:
				pick_frame(posmod(review_model.f + (1 if e.keycode == KEY_RIGHT else -1), m.n()))
			else:
				return
			get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.get_modifiers_mask() and e.keycode in [KEY_F6, KEY_F7, KEY_F8] and get_window().get_last_exclusive_window() == get_window():
		get_viewport().set_input_as_handled()
		if not e.echo:
			toggle_panel(e.keycode - KEY_F6)
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == 1:
		var field = get_viewport().gui_get_focus_owner()
		if field is LineEdit and not field.get_global_rect().has_point(e.position):
			field.release_focus()
	if not e is InputEventKey or not e.pressed or m.p.is_empty():
		return
	var focus = get_viewport().gui_get_focus_owner()
	if focus == null and workspace == 1 and e.keycode in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT] and get_viewport().gui_get_hovered_control() == board:
		focus = board
	if focus is LineEdit or focus is TextEdit:
		if e.keycode == KEY_ESCAPE:
			if focus == row_edit:
				finish_row_edit(false)
			else:
				focus.release_focus()
			get_viewport().set_input_as_handled()
		elif e.ctrl_pressed and e.keycode == KEY_S and not e.alt_pressed:
			focus.release_focus()
			if e.shift_pressed:
				choose.call_deferred("save")
			else:
				save_project.call_deferred()
			get_viewport().set_input_as_handled()
		return
	if get_window().get_last_exclusive_window() != get_window():
		return
	if is_history_shortcut(e):
		if not center_drag.is_empty():
			center_discard()
		else:
			undo(e.keycode == KEY_Z and not e.shift_pressed)
		get_viewport().set_input_as_handled()
		return
	if workspace == 2 and not e.echo and e.get_modifiers_mask() == (KEY_MASK_CTRL | KEY_MASK_ALT) and e.keycode in [KEY_1,KEY_2,KEY_3]:
		set_brush_tip(e.keycode-KEY_1)
		get_viewport().set_input_as_handled()
		return
	if assembly and (parts_canvas.has_focus() or parts_canvas.draft) and parts_canvas.transform_key(e):
		get_viewport().set_input_as_handled()
		return
	if focus == bones and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		if not e.echo:
			navigate_rig(e.keycode)
		return
	if (
		e.echo
		and not (
			e.keycode
			in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_Q, KEY_E, KEY_J, KEY_L, KEY_COMMA, KEY_PERIOD]
		)
	):
		return
	# Let the focused widget handle navigation before creating any undo entry.
	if e.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN] and focus != board:
		if focus == bones:
			get_viewport().set_input_as_handled()
			if e.get_modifiers_mask() == KEY_MASK_ALT:
				if not e.echo: organize_rig(e.keycode)
			else:
				navigate_rig(e.keycode)
		return
	if (focus == bones or assembly) and e.ctrl_pressed and not e.shift_pressed and not e.alt_pressed and e.keycode in [KEY_C, KEY_V]:
		get_viewport().set_input_as_handled()
		if lesson_guard():
			return
		if e.keycode == KEY_C:
			if root_mode:
				note.text = "Elegí una pieza del RIG"
				return
			sprite_clip = m.copy_parts(multi if not multi.is_empty() else [m.k])
			note.text = tr("Piezas copiadas · %d") % sprite_clip.size()
		elif sprite_clip.is_empty():
			note.text = "Copiá una pieza del RIG con Ctrl+C"
		elif m.paste_parts(sprite_clip):
			reset_selection()
			tree_filter.clear()
			changed(true)
			var parent = tree_items[m.k].get_parent()
			while parent:
				parent.collapsed = false
				parent = parent.get_parent()
			bones.scroll_to_item(tree_items[m.k])
			if focus == bones:
				bones.grab_focus()
			note.text = tr("Piezas pegadas · %d") % sprite_clip.size()
		else:
			note.text = "El RIG admite hasta 64 piezas"
		return
	if focus == bones and e.keycode == KEY_DELETE and not e.get_modifiers_mask() and not e.echo:
		var selected: TreeItem = bones.get_selected()
		if selected:
			var id := int(selected.get_metadata(0))
			if id >= 0 and id < m.images.size() and not warn_pending_piece_switch(id):
				choose_piece(id)
				if not parts_canvas.draft:
					remove_piece()
				else:
					note.text = retouch_text("Confirmá o cancelá el retoque pendiente antes de quitar la pieza.", "Apply or cancel the pending retouch before removing the part.")
		get_viewport().set_input_as_handled()
		return
	if focus == bones and e.keycode in [KEY_SPACE, KEY_J, KEY_L, KEY_COMMA, KEY_PERIOD, KEY_Q, KEY_E, KEY_K, KEY_DELETE, KEY_G, KEY_M, KEY_W, KEY_P, KEY_R, KEY_N, KEY_U, KEY_I, KEY_V, KEY_D, KEY_F]:
		bones.release_focus()
	var id = ""
	if not e.echo and not e.get_modifiers_mask() and center_same_context() and board.has_focus() and e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_DELETE]:
		if e.keycode == KEY_DELETE and center_selection.has_area():
			if center_drag.is_empty():
				center_delete_selection()
			else:
				center_discard()
			get_viewport().set_input_as_handled()
			return
		if e.keycode != KEY_DELETE:
			if not center_drag.is_empty():
				if center_drag.kind == "zoom":
					center_discard()
				else:
					center_finish()
				get_viewport().set_input_as_handled()
				return
			if center_selection.has_area() and center_tool in ["rect","pixel","move"]:
				set_center_tool("move")
				get_viewport().set_input_as_handled()
				return
	if e.keycode == KEY_DELETE and not e.echo and not e.get_modifiers_mask() and board.has_focus() and workspace in [0, 1, 2] and not root_mode and not retouch_active and drag.is_empty() and selected_column < 0 and canvas_delete_target >= 0 and canvas_delete_target == m.k:
		canvas_delete_target = -1
		remove_piece()
		get_viewport().set_input_as_handled()
		return
	if e.keycode == KEY_ESCAPE and not center_drag.is_empty():
		center_discard()
		get_viewport().set_input_as_handled()
		return
	elif e.ctrl_pressed and e.keycode in [KEY_Z,KEY_Y] and not center_drag.is_empty():
		center_discard()
		get_viewport().set_input_as_handled()
		return
	elif e.keycode == KEY_ESCAPE and retouch_active:
		cancel_frame_retouch(true)
	elif e.keycode == KEY_ESCAPE and sampling:
		sampling = false
		dropper.set_pressed_no_signal(false)
		drawing_sync_cursor()
	elif e.keycode == KEY_ESCAPE and center_tool == "zoom":
		select_mode(7 if mode.selected == 7 else 6)
	elif e.keycode == KEY_ESCAPE and workspace == 2 and center_selection.has_area():
		center_discard(true)
		if center_tool == "move":
			set_center_tool("pixel")
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_ESCAPE and not e.echo and is_instance_valid(native_win) and native_win.visible:
		native_win.hide()
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_ESCAPE and workspace == 2:
		change_workspace(1)
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_ESCAPE and assembly:
		switch_parts()
	elif e.keycode == KEY_ESCAPE and mode.selected in [6, 7]:
		select_mode(0)
	elif e.keycode == KEY_ESCAPE and selected_column >= 0:
		selected_column = -1
		note.text = "Selección por pieza"
		update_view(false)
	elif (
		not assembly
		and not e.ctrl_pressed
		and not e.alt_pressed
		and not e.shift_pressed
		and (KEY_1 <= e.keycode and e.keycode <= KEY_9 or KEY_KP_1 <= e.keycode and e.keycode <= KEY_KP_9)
	):
		var index = e.keycode - KEY_KP_1 if e.keycode >= KEY_KP_1 else e.keycode - KEY_1
		if index < m.n():
			select_column(index)
			sync_time(true)
		else:
			selected_column = -1
			update_view(false)
			note.text = "Ese cuadro está fuera del ciclo"
	elif e.keycode == KEY_F4:
		show_library()
	elif e.keycode == KEY_F3:
		switch_parts()
	elif e.keycode == KEY_F5:
		reload_project()
	elif e.ctrl_pressed and e.keycode == KEY_B:
		show_poses()
	elif not e.ctrl_pressed and e.keycode in [KEY_D, KEY_N, KEY_U] and not e.shift_pressed:
		select_mode({KEY_D: 5, KEY_N: 6, KEY_U: 7}[e.keycode])
	elif e.keycode == KEY_F2 and not e.get_modifiers_mask():
		begin_rig_rename(-1 if root_mode else m.k)
	elif e.keycode == KEY_ESCAPE and tutorial_step >= 0:
		end_lesson()
	elif e.ctrl_pressed and e.keycode == KEY_F:
		if not left_panel.visible:
			toggle_panel(0)
		tree_filter.grab_focus()
		tree_filter.select_all()
	elif e.ctrl_pressed and e.alt_pressed:
		id = (
			{
				KEY_L: "Ejemplo",
				KEY_T: "Aplicar tamaño",
				KEY_G: "Cargar paleta GPL",
				KEY_S: "Guardar ciclo",
				KEY_O: "Cargar ciclo"
			}
			. get(e.keycode, "")
		)
	elif e.alt_pressed:
		var index = e.keycode - KEY_1
		if index < 0 or index >= sections.size():
			return
		sections[index].button_pressed = not sections[index].button_pressed
	elif e.ctrl_pressed and e.shift_pressed:
		if e.keycode == KEY_S:
			choose("save")
		else:
			id = (
				{
					KEY_Z: "Rehacer",
					KEY_I: "Reemplazar",
					KEY_C: "Copiar canal",
					KEY_V: "Pegar canal",
					KEY_E: "PNG"
				}
				. get(e.keycode, "")
			)
	elif e.ctrl_pressed:
		id = (
			{
				KEY_Z: "Deshacer",
				KEY_Y: "Rehacer",
				KEY_S: "Guardar",
				KEY_O: "Abrir",
				KEY_N: "Nuevo",
				KEY_M: "Carpeta MCP",
				KEY_E: "Exportar",
				KEY_C: "Copiar pose",
				KEY_V: "Pegar pose",
				KEY_I: "+ PNG",
				KEY_DELETE: "Quitar pieza"
			}
			. get(e.keycode, "")
		)
	elif e.shift_pressed and e.keycode in [KEY_F, KEY_D, KEY_P, KEY_I]:
		id = {KEY_F: "Oeste", KEY_D: "8 ↔ 40", KEY_P: "Paleta y limpieza", KEY_I: "Fijar IK hasta"}[e.keycode]
	elif e.keycode in [KEY_M, KEY_W, KEY_G, KEY_R, KEY_P, KEY_I, KEY_V]:
		select_mode({KEY_M: 0, KEY_W: 0, KEY_G: 1, KEY_R: 1, KEY_P: 2, KEY_I: 3, KEY_V: 4}[e.keycode])
	elif e.keycode == KEY_T:
		next_theme()
	elif e.keycode == KEY_H and not e.get_modifiers_mask():
		toggle_grid()
	elif e.keycode == KEY_C and not e.get_modifiers_mask():
		center_toggle.button_pressed = not center_toggle.button_pressed
	elif e.keycode == KEY_TAB:
		toggle_panels(e.shift_pressed)
	elif e.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_Q, KEY_E]:
		m.record()
		var dx = int(e.keycode == KEY_RIGHT) - int(e.keycode == KEY_LEFT)
		var dy = int(e.keycode == KEY_DOWN) - int(e.keycode == KEY_UP)
		movement(dx, dy, int(e.keycode == KEY_E) - int(e.keycode == KEY_Q))
	else:
		id = (
			{
				KEY_F: "Reflejar pieza",
				KEY_SPACE: "Reproducir",
				KEY_J: "<",
				KEY_COMMA: "<",
				KEY_L: ">",
				KEY_PERIOD: ">",
				KEY_B: "Bucle",
				KEY_A: "Anterior",
				KEY_K: "+ Clave",
				KEY_DELETE: "Quitar",
				KEY_HOME: "Encuadrar",
				KEY_MINUS: "−",
				KEY_KP_SUBTRACT: "−",
				KEY_PLUS: "+",
				KEY_EQUAL: "+",
				KEY_KP_ADD: "+",
				KEY_F1: "Atajos"
			}
			. get(e.keycode, "")
		)
		if id == "":
			return
	if id != "":
		trigger(id)
	get_viewport().set_input_as_handled()


func sync_attachment_button():
	var child = m.k
	var parent = int(m.p.rig[child][0])
	attachment_button.disabled = root_mode or parent < 0
	var current: Dictionary = m.get_exact_attachment(child)
	attachment_button.text = tr("Editar agarre…") if not current.is_empty() else tr("Marcar agarre…")


func open_attachment():
	if m.p.is_empty() or root_mode:
		return
	var child: int = m.k
	var parent := int(m.p.rig[child][0])
	if parent < 0:
		return
	playing = false
	var dialog = ConfirmationDialog.new()
	dialog.title = tr("Anclaje de agarre · Exacta 1×")
	dialog.ok_button_text = tr("Guardar unión")
	dialog.cancel_button_text = tr("Cancelar")
	dialog.min_size = Vector2i(590,335)
	var body = VBoxContainer.new()
	body.add_theme_constant_override("separation",7)
	dialog.add_child(body)
	var intro = Label.new()
	intro.text = tr("Marcá el mismo punto de contacto en las dos piezas. El anclaje se aplica solo en poses donde coinciden y no cambia tus claves.")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(intro)
	var panels = HBoxContainer.new()
	panels.add_theme_constant_override("separation",14)
	body.add_child(panels)
	var saved: Dictionary = m.get_exact_attachment(child)
	var picked = [saved.get("socket", Vector2i(-1,-1)), saved.get("grip", Vector2i(-1,-1))]
	var tip = Label.new()
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var enabled = func():
		var complete: bool = picked[0].x >= 0 and picked[1].x >= 0
		var valid = complete and m.can_set_exact_attachment(child,picked[0],picked[1])
		dialog.get_ok_button().disabled = not valid
		if not complete:
			tip.text = tr("Elegí un píxel en cada pieza.")
		elif not valid:
			tip.text = tr("El agarre requiere dos piezas en Exacta a escala nativa; el accesorio no puede tener piezas hijas.")
		else:
			tip.text = tr("Padre %s · accesorio %s. Podés deshacer con Ctrl+Z.") % [str(picked[0]),str(picked[1])]
	for j in 2:
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panels.add_child(col)
		var title = Label.new()
		title.text = ("%s · " % (tr("Padre") if j==0 else tr("Accesorio"))) + str(m.p.names[parent if j==0 else child])
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(title)
		var picker = preload("res://attachment_picker.gd").new()
		picker.setup(m.images[parent if j==0 else child],picked[j])
		col.add_child(picker)
		picker.pixel_picked.connect(func(v): picked[j] = v; enabled.call())
	body.add_child(tip)
	if not saved.is_empty():
		dialog.add_button(tr("Quitar anclaje"),true,"remove_attachment")
		dialog.custom_action.connect(func(action):
			if action == "remove_attachment" and not m.get_exact_attachment(child).is_empty():
				m.record()
				m.remove_exact_attachment(child)
				changed()
				note.text = tr("Anclaje quitado.")
				dialog.queue_free()
		)
	dialog.confirmed.connect(func():
		var old = m.get_exact_attachment(child)
		var differs = old.is_empty() or old.socket != picked[0] or old.grip != picked[1]
		if differs and m.can_set_exact_attachment(child,picked[0],picked[1]):
			m.record()
			m.set_exact_attachment(child,picked[0],picked[1])
			baked.set_pressed_no_signal(true)
			changed()
			note.text = tr("Anclaje guardado. Probá el giro en la vista 1×.")
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	enabled.call()
	dialog.popup_centered()


func select_bone(i):
	choose_piece(i)
	playing = false
	update_view(false)


func step_frame(d):
	selected_column = -1
	playing = false
	m.f = posmod(m.f + d, m.n())
	update_view(false)


func toggle():
	selected_column = -1
	playing = not playing
	if playing and m.f == m.n() - 1:
		m.f = 0
	reset_clock()
	update_view(false)


func undo(back):
	center_discard(true)
	if workspace == 2 and drawing_draft_model == m and undo_drawing_ink(back):
		return
	parts_canvas.finish_stroke()
	finish_dab()
	if (m.history if back else m.future).is_empty():
		return
	var saved_zoom = zoom
	var saved_offset = offset
	var saved_part_zoom = parts_canvas.factor
	var saved_part_origin = parts_canvas.origin
	if not m.undo(back):
		note.text = retouch_text("No se pudo leer este paso del historial.", "This history step could not be read.")
		return
	reset_selection()
	changed(true)
	zoom = saved_zoom
	offset = saved_offset
	board.queue_redraw()
	if parts_canvas.source:
		parts_canvas.factor = saved_part_zoom
		parts_canvas.origin = saved_part_origin
		parts_canvas.queue_redraw()


func set_key(flag):
	if m.p.is_empty():
		return
	if not flag and selected_column == m.f:
		clear_column()
		return
	if root_mode or m.k < 0 or m.k >= m.images.size():
		note.text = retouch_text("Seleccioná una pieza del RIG para editar su clave.","Select a part in the rig to edit its keyframe.")
		return
	var label := "%s · F%d" % [m.p.names[m.k], m.f + 1]
	if bool(m.p.keys[m.f][m.k]) == flag:
		note.text = label + (retouch_text(" · Ya tiene clave."," · Already has a keyframe.") if flag else retouch_text(" · No hay clave para quitar."," · No keyframe to remove."))
		return
	m.record()
	m.p.keys[m.f][m.k] = flag
	m.rebuild(m.k)
	changed()
	note.text = label + (retouch_text(" · Clave añadida."," · Keyframe added.") if flag else retouch_text(" · Clave quitada."," · Keyframe removed."))


func set_curve(i):
	if root_mode:
		return
	m.record()
	m.p.curves[m.f][m.k] = curves[i]
	m.mark(m.k)
	changed()


func resize_cycle():
	if m.n() not in [8, 40]:
		note.text = "Usá FIN para modificar la duración de este ciclo"
		return
	if lesson_guard():
		return
	m.record()
	m.resize()
	changed(true)


func rename_piece(s):
	if root_mode:
		return
	if s.strip_edges() != "":
		m.record()
		m.p.names[m.k] = s.strip_edges()
		changed(true)
	piece.release_focus()


func store_clip():
	m.store()
	changed(true)
	note.text = "Ciclo guardado en el proyecto"


func load_lesson_choice(practice, number: int) -> void:
	if tutorial_step != 5 or not is_same(m, practice):
		return
	var index: int = practice.index_of_number(number)
	if index >= 0 and index != practice.active_index():
		cycles.select(index)
		load_clip()


func load_clip():
	if tutorial_step != 5 and lesson_guard():
		return
	m.switch_cycle(cycles.selected)
	changed(true)


func reparent_part(i):
	if root_mode:
		return
	if lesson_guard():
		return
	if i-1 == m.p.rig[m.k][0]:
		return
	if not m.reparent_bone(i - 1):
		parent_menu.select(parent_menu.get_item_index(int(m.p.rig[m.k][0])+1))
		note.text = "La jerarquía no admite ciclos"
		return
	var ancestor = i-1
	while ancestor >= 0:
		m.p.branches[str(ancestor)] = false
		ancestor = int(m.p.rig[ancestor][0])
	m.p.branches["-1"] = false
	changed(true)
	bones.scroll_to_item(tree_items[m.k])
	note.text = m.p.names[m.k] + " → " + (root_label() if i == 0 else m.p.names[i-1])


func paste_pose():
	if clip_copy.size() != m.images.size():
		return
	m.record()
	m.p.frames[m.f] = clip_copy.duplicate(true)
	for i in m.images.size():
		m.mark(i)
	changed()


func copy_channel():
	if root_mode:
		return
	channel = []
	for j in m.n():
		channel.append([m.p.frames[j][m.k].slice(0, 3), m.p.keys[j][m.k], m.p.curves[j][m.k]])
	note.text = "Canal copiado"


func paste_channel():
	if root_mode:
		return
	if channel.size() != m.n():
		note.text = "Copiá un canal de la misma duración"
		return
	m.record()
	for j in m.n():
		for a in 3:
			m.p.frames[j][m.k][a] = channel[j][0][a]
		m.p.keys[j][m.k] = channel[j][1]
		m.p.curves[j][m.k] = channel[j][2]
	changed()


func freeze_piece():
	if root_mode or m.k < 0 or m.p.is_empty(): return
	var i = m.k
	var target = m.world(m.p.frames[m.f],i)
	m.record()
	var pins = m.capture_links([i])
	for j in m.n():
		m.set_world_sample(j,i,target)
	m.restore_links(pins)
	if m.p.rig[i][0] >= 0: m.unlocked[i] = true
	changed(true)
	note.text = m.p.names[i] + tr(" · Pieza fija en el ciclo · Ctrl+Z")


func pin():
	if root_mode:
		return
	if m.p.rig[m.k][0] < 0:
		note.text = "Seleccioná una pierna o antebrazo"
		return
	m.record()
	var start = m.f
	var foot = m.k if m.p.names[m.k].begins_with("Pie ") and m.p.rig[int(m.p.rig[m.k][0])][0] >= 0 else -1
	var angle = 0.
	var anchor = Vector2.ZERO
	var goal = Vector2.ZERO
	if foot >= 0:
		angle = current().get_rotation()
		var used = m.images[foot].get_used_rect()
		var corner = (
			Vector2(used.position.x if support.selected == 1 else used.end.x, used.end.y) / m.p.sizes[foot]
		)
		anchor = corner - Vector2(m.p.rig[foot][3], m.p.rig[foot][4])
		goal = current() * anchor
		m.k = int(m.p.rig[foot][0])
	var dest = current() * m.endpoint()
	var before = m.p.frames.duplicate(true)
	var error = 0.
	for j in range(start, maxi(int(nums.end.value), start + 1)):
		m.f = j
		var desired = dest
		var fixed = foot >= 0 and support.selected != 0
		if fixed:
			var prior = m.world(before[j], foot)
			angle = prior.get_rotation()
			desired = goal - prior.basis_xform(anchor)
		if m.solve(desired):
			error = maxf(error, (current() * m.endpoint()).distance_to(desired))
			if foot >= 0:
				var a = m.p.frames[m.f][foot]
				a[2] = wrapf(
					rad_to_deg(angle - current().get_rotation()) * (-1 if m.p.west else 1), -180, 180
				)
				m.mark(foot)
				if fixed:
					error = maxf(error, (m.world(m.p.frames[j], foot) * anchor).distance_to(goal))
	if foot >= 0:
		m.k = foot
	m.f = start
	changed()
	note.text = tr("Desvío máximo %.2f px") % error


func set_size_art():
	if lesson_guard():
		return
	m.record()
	m.set_size(int(nums.w.value), int(nums.h.value))
	changed(true)
	fit()


func remove_piece():
	if root_mode:
		return
	if lesson_guard():
		return
	if m.remove():
		reset_selection()
		changed(true)
	else:
		note.text = root_ui_text("Arrastrá los hijos a Root u otro padre antes de eliminar")


func confirm(s, callback):
	var d = ConfirmationDialog.new()
	add_child(d)
	d.dialog_text = tr(s) + tr(" Se reemplazará la sesión actual.")
	d.confirmed.connect(callback)
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	d.popup_centered()


func reset_demo():
	if not drawing_can_switch_document():
		return
	if lesson_guard():
		return
	reset_selection()
	current_path = ""
	experimental_light_cancel()
	experimental_light_hidden_owner = null
	m.demo()
	changed(true)
	fit()


func blank():
	if not drawing_can_switch_document():
		return
	if lesson_guard():
		return
	experimental_light_cancel()
	experimental_light_hidden_owner = null
	reset_selection()
	var a = m.cycle()
	a.fps = 10
	a.manual_fps = false
	a.name = "Ciclo"
	a.frames = []
	a.keys = []
	a.curves = []
	a.clips = []
	for j in 8:
		a.frames.append([[0, 0, 0, 0, 0]])
		a.keys.append([j == 0])
		a.curves.append(["linear"])
	a.paint = {}
	a.erase("frame_retouch")
	a.merge(
		{
			"W": 80,
			"H": 80,
			"rig": [[-1, 40, 78, 0, 0]],
			"png":
			[
				(
					"data:image/png;base64,"
					+ Marshalls.raw_to_base64(
						Image.create(1, 1, false, Image.FORMAT_RGBA8).save_png_to_buffer()
					)
				)
			],
			"names": ["Raíz"],
			"order": [0],
			"palette": m.p.palette,
			"clean": false,
			"sizes": [1],
			"version": 3
		}
	)
	current_path = ""
	m = preload("res://model.gd").new()
	m.install(a)
	changed(true)
	fit()


func choose(kind):
	if kind == "open" and not drawing_can_switch_document():
		return
	center_discard()
	if root_mode and kind == "replace":
		return
	if kind in ["add", "replace", "open", "gpl","sheet"] and lesson_guard():
		return
	playing = false
	update_view(false)
	var d = FileDialog.new()
	add_child(d)
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.use_native_dialog = true
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	match kind:
		"export":
			d.file_mode = FileDialog.FILE_MODE_OPEN_DIR
			d.title = "Elegí dónde crear la carpeta de exportación"
		"save":
			d.file_mode = FileDialog.FILE_MODE_SAVE_FILE
			d.add_filter("*.json", "Proyecto Forja")
			d.current_file = "Mi_primer_gesto.json" if tutorial_step >= 0 else "Forja.json"
		"open":
			d.add_filter("*.json", "Proyecto Forja")
		"png":
			d.file_mode = FileDialog.FILE_MODE_SAVE_FILE
			d.add_filter("*.png", "Cuadro PNG")
			d.current_file = "Cuadro.png"
		"gpl":
			d.add_filter("*.gpl", "Paleta GIMP")
		"add":
			d.title = tr("Agregar una pieza desde un PNG")
			d.add_filter("*.png", tr("Imagen PNG"))
		"sheet":
			d.title = tr("Separar piezas de un PNG con fondo transparente")
			d.add_filter("*.png", tr("Imagen PNG"))
		_:
			d.add_filter("*.png", "Pieza PNG")
	d.file_selected.connect(file_action.bind(kind))
	d.dir_selected.connect(file_action.bind(kind))
	d.canceled.connect(d.queue_free)
	d.popup_centered_ratio(0.72)


func write_text(path, text):
	var file = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(text)
	file.flush()
	var ok = file.get_error() == OK
	file.close()
	return ok


func file_action(path, kind):
	if kind == "open" and not drawing_can_switch_document():
		return
	if kind in ["save","export","png"] and not finish_drawing_piece():
		return
	var success = false
	match kind:
		"sheet":
			show_sheet(path)
			return
		"open":
			var a = JSON.parse_string(FileAccess.get_file_as_string(path))
			var incoming = preload("res://model.gd").new()
			success = incoming.install(a)
			if success:
				m = incoming
				reset_selection()
				current_path = path
				changed(true)
				fit()
				session_modified = false
				project_info()
		"save":
			if path.get_extension().to_lower() != "json":
				path += ".json"
			if tutorial_step >= 0 and path == saved_session.path:
				note.text = "Guardá la práctica con otro nombre"
				return
			success = (
				write_text(path + ".tmp", m.save_json())
				and DirAccess.rename_absolute(path + ".tmp", path) == OK
			)
			if success:
				current_path = path
				session_modified = false
				project_info()
		"png":
			success = m.render(m.f).save_png(path) == OK
		"export":
			var action = ""
			var folder = path.path_join("Forja_" + str(Time.get_ticks_usec()))
			success = m.pack(folder, action)
			if success:
				OS.shell_open(folder)
		"gpl":
			var palette = []
			for line in FileAccess.get_file_as_string(path).split("\n"):
				var words = line.replace("\t", " ").strip_edges().split(" ", false)
				if (
					words.size() >= 3
					and words[0].is_valid_int()
					and words[1].is_valid_int()
					and words[2].is_valid_int()
				):
					var rgb=[int(words[0]),int(words[1]),int(words[2])]
					if rgb.min()>=0 and rgb.max()<=255:palette.append(rgb)
			if palette.size() > 0 and palette.size() <= 256:
				m.record()
				m.p.palette = palette
				m.p.clean = false
				success = true
				changed()
		_:
			var image = Image.load_from_file(path)
			if (
				image
				and image.get_width() <= 4096
				and image.get_height() <= 4096
				and (kind == "replace" or m.images.size() < 64)
			):
				reset_selection()
				m.add_png(image, path.get_file().get_basename(), scale_png.selected + 1, kind == "replace")
				changed(true)
				success = true
	if success and kind in ["open","save"] and tutorial_step < 0:
		recent_paths.erase(path)
		recent_paths.push_front(path)
		recent_paths.resize(mini(8,recent_paths.size()))
		save_layout()
	receipt.hide()
	if success and kind in ["save", "png", "export"]:
		receipt.text = "Guardado" if kind == "save" else "Exportado"
		receipt.show()
		receipt_timer.start(1.6)
	note.text = (
		tr("Listo · ") + path.get_file() if success else "No se pudo completar · revisá el formato y la ruta"
	)


func save_local():
	if tutorial_step >= 0:
		return
	if write_text(autosave_path + ".tmp", m.save_json()):
		var err = DirAccess.rename_absolute(
			ProjectSettings.globalize_path(autosave_path + ".tmp"),
			ProjectSettings.globalize_path(autosave_path)
		)
		if err == OK:
			dirty = false
			return
	note.text = "Falló el autoguardado · guardá una copia"


func _notification(what):
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		center_discard()
		if is_instance_valid(dock_preview) and not dock_preview.active:
			cancel_dock_drag()
	if (
		what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_WINDOW_FOCUS_OUT]
		and is_instance_valid(parts_canvas)
	):
		parts_canvas.finish_stroke()
		finish_dab()
	if what == NOTIFICATION_DRAG_END:
		if rig_source >= 0: note.text = before_drag_note
		rig_source = -1
		bones.drop_mode_flags = Tree.DROP_MODE_DISABLED
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and panning_time:
		stop_time_pan()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and layout_ready and tutorial_step < 0:
		save_layout()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and dirty:
		save_local()


var remind_clock = 0.
var reminder

func save_reminder():
	remind_clock = 0.
	reminder = ConfirmationDialog.new()
	add_child(reminder)
	reminder.title = "Guardar proyecto"
	reminder.dialog_text = "Hay cambios sin guardar en el JSON. ¿Querés guardarlos ahora?"
	reminder.ok_button_text = "Guardar"
	reminder.cancel_button_text = "Más tarde"
	reminder.confirmed.connect(func(): save_project.call_deferred())
	reminder.visibility_changed.connect(func():
		if not reminder.visible: reminder.queue_free()
	)
	reminder.popup_centered()


func _process(dt):
	poll_dock_mouse()
	if m.p.is_empty():
		return
	if parts_canvas.drawing or drag.get("op", -1) in [6, 7]:
		return
	if playing:
		advance_clock(Time.get_ticks_usec())
	else:
		prepare_cache()
	if not session_modified:
		remind_clock = 0.
	elif tutorial_step < 0 and ui_root.visible:
		remind_clock += dt
		if remind_clock >= 600 and not playing and drag.is_empty() and not parts_canvas.draft and not is_instance_valid(reminder) and get_window().has_focus() and get_window().get_last_exclusive_window() == get_window() and not Input.is_mouse_button_pressed(1) and not (get_viewport().gui_get_focus_owner() is LineEdit):
			save_reminder()
	if dirty and tutorial_step < 0:
		autosave += dt
		if autosave > 0.7:
			save_local()
			autosave = 0
	polling += dt
	if polling > 0.2:
		polling = 0
		poll_bridge()


var session = ""
var inbox = ""


func configure_bridge():
	session = Crypto.new().generate_random_bytes(16).hex_encode()
	inbox = link_path.path_join("puente")
	DirAccess.make_dir_recursive_absolute(inbox)
	var bridge_name = "ForjaMCP.exe" if OS.get_name() == "Windows" else "ForjaMCP"
	var path = OS.get_executable_path().get_base_dir().path_join(bridge_name)

	write_text(inbox.path_join("sesion.txt"), session)
	var config = {"mcpServers": {"forja": {"command": path, "args": ["--mcp", inbox]}}}
	write_text(link_path.path_join("mcp_forja.json"), JSON.stringify(config, "  "))
	note.text = "Forja v0.9.8 Beta   ·   Conector local preparado"


func poll_bridge():
	if inbox == "":
		return
	for file in DirAccess.get_files_at(inbox):
		if not file.ends_with(".req") or file.length() != 36:
			continue
		var path = inbox.path_join(file)
		var raw = FileAccess.get_file_as_string(path)
		if DirAccess.remove_absolute(path) != OK:
			continue
		var q = JSON.parse_string(raw)
		var result = {"error": "Solicitud inválida o de otra sesión"}
		if q is Dictionary and q.get("session", "") == session and q.get("arguments", {}) is Dictionary:
			var tool = q.get("name", "")
			result = tool_call(tool, q.get("arguments", {}))
			note.text = "MCP   ·   " + str(tool)
		var dest = inbox.path_join(file.get_basename() + ".res")
		if write_text(dest + ".tmp", JSON.stringify(result)):
			DirAccess.rename_absolute(dest + ".tmp", dest)
		break


func tool_call(tool, args):
	if library_panel.visible:
		return {"error": "Cerrá el gestor de ciclos primero"}
	if review_model != null:
		return {"error": "Terminá la revisión de hoja primero"}
	if tutorial_step >= 0:
		return {"error": "Cerrá el tutorial para usar el conector"}
	match tool:
		"get_rig_info":
			var a = m.metadata()
			a.ciclos = m.p.clips.map(func(c): return {"numero": c.number, "nombre": c.name})
			a.scales = m.p.scales
			a.rotation_modes=m.p.rotation_modes
			a.origin = m.p.origin
			for key in ["rig", "names", "sizes", "frames", "keys", "curves", "order"]:
				a[key] = m.p[key]
			a.format = "rig: parent, jointX, jointY, pivotX, pivotY. poses: x, y, rotation, depth, flip"
			a.selected = m.k
			a.frame = m.f + 1
			return a
		"set_rotation_mode":
			var id=args.get("bone",-1)
			var value=args.get("rotation_mode",-1)
			if not m.good(id) or id!=int(id) or id<0 or id>=m.images.size() or not m.good(value) or value!=int(value) or value<0 or value>6:
				return {"error":"Pieza o modo inválido"}
			m.record()
			m.p.rotation_modes[int(id)]=int(value)
			changed()
			return {"bone":id,"rotation_mode":value}
		"set_keyframes":
			if not m.apply_keys(args.get("keys", [])):
				return {"error": "Claves inválidas"}
			changed(true)
			return {"updated": args["keys"].size(), "count": m.n()}
		"render_frame", "apply_palette_and_clean":
			var j = args.get("frame", m.f + 1)
			if not m.good(j) or j < 1 or j > m.n() or int(j) != j:
				return {"error": "Cuadro fuera del ciclo"}
			var enable_clean = tool == "apply_palette_and_clean" and not m.p.clean
			if enable_clean:
				m.p.clean = true
			var png = m.render(int(j) - 1).save_png_to_buffer()
			if enable_clean:
				m.p.clean = false
			if png.is_empty():
				return {"error": "No se pudo generar la previsualización"}
			if enable_clean:
				m.record()
				m.p.clean = true
				changed()
			return {"png": Marshalls.raw_to_base64(png)}
		"render_preview_gif":
			var frames = []
			for j in m.n():
				frames.append(Marshalls.raw_to_base64(m.render(j).save_png_to_buffer()))
			return {"gif": frames, "loop": m.p.loop, "delay": maxf(2.0, 100. / m.p.fps)}
		"export_godot_pack":
			var action = args.get("action", "")
			if not action is String or action.length() > 128:
				return {"error": "Perfil inválido"}
			var folder = link_path.path_join("Exportaciones").path_join(
				"Pack-" + Crypto.new().generate_random_bytes(6).hex_encode()
			)
			if not m.pack(folder, action):
				return {"error": "No se pudo exportar el ciclo"}
			return {"folder": folder, "files": DirAccess.get_files_at(folder)}
	return {"error": "Herramienta desconocida"}


var master_eye
var assembly = false
var timeline_panel
var parts_panel
var parts_canvas
var parts_caption
var review_panel
var review_canvas
var review_label
var review_title
var review_grid
var strip
var review_model
var review_action = ""
var review_confirm
var review_cleanup
var review_palette = CheckButton.new()
var tiles = []
var previous_folds = []


func toggle_all():
	m.preview_revealed.clear()
	if m.hidden.is_empty():
		for i in m.images.size():
			m.hidden[i] = m.HIDE_BRANCH
	else:
		m.hidden.clear()
	rebuild_ui()


var retouch_recent: Array[String] = []
var retouch_swatch_buttons: Array[Button] = []


func refresh_retouch_swatches():
	for i in retouch_swatch_buttons.size():
		var button := retouch_swatch_buttons[i]
		var filled := i < retouch_recent.size()
		button.disabled = not filled
		button.modulate = Color.html(retouch_recent[i]) if filled else Color("#6c7481")
		button.tooltip_text = "#" + retouch_recent[i].substr(0, 6) if filled else retouch_text("Color reciente vacío", "Empty recent color")


func remember_retouch_color(color: Color):
	var rgba := color.to_html(true)
	retouch_recent.erase(rgba)
	retouch_recent.push_front(rgba)
	retouch_recent.resize(mini(3, retouch_recent.size()))
	refresh_retouch_swatches()


func paint_tools(host, canvas):
	var bar = row(host)
	var pen = btn(bar, "Pincel", func(): pass)
	var rubber = btn(bar, "Goma", func(): pass)
	for tool in [[pen, icons.draw_pen], [rubber, icons.draw_erase]]:
		tool[0].icon = tool[1]
		tool[0].text = ""
		tool[0].add_theme_constant_override("icon_max_width", 16)
	canvas.set_meta("pen", pen)
	canvas.set_meta("rubber", rubber)
	var group = ButtonGroup.new()
	for b in [pen, rubber]:
		b.toggle_mode = true
		b.button_group = group
	pen.button_pressed = true
	pen.accessibility_name = tr("Pincel")
	rubber.accessibility_name = tr("Goma")
	pen.tooltip_text = "Pincel · P · Mayús + clic: línea desde el último punto"
	rubber.tooltip_text = "Volver transparentes los píxeles del trazo · E"
	pen.pressed.connect(func(): canvas.erase = false)
	rubber.pressed.connect(func(): canvas.erase = true)
	var picker = ColorPickerButton.new()
	picker.color = canvas.ink
	picker.edit_alpha = false
	picker.custom_minimum_size.x = 38
	picker.tooltip_text = "Elegir color · clic derecho en la imagen para tomar una muestra"
	put(bar, picker, true)
	picker.color_changed.connect(func(c):
		canvas.ink = c
		if canvas == parts_canvas:
			remember_retouch_color(c)
	)
	canvas.sampled.connect(
		func(c):
			if c.a > 0:
				picker.color = c
				canvas.ink = c
				if canvas == parts_canvas:
					remember_retouch_color(c)
				else:
					pen.button_pressed = true
					canvas.erase = false
	)
	var fit_piece = btn(bar, "Ajustar", canvas.fit)
	fit_piece.icon = icons.review
	fit_piece.text = ""
	fit_piece.tooltip_text = "Centrar la imagen y ajustar zoom"
	fit_piece.accessibility_name = tr("Encuadrar")
	if canvas == parts_canvas:
		var actions = row(host)
		var select = btn(actions,"Selección",func(): canvas.choose(1); canvas.grab_focus())
		var frame = btn(actions,"Lienzo",func(): canvas.choose(2); canvas.grab_focus())
		select.icon = icons.draw_select
		frame.icon = icons.pivot
		for button in [select,frame]:
			button.add_theme_constant_override("icon_max_width", 15)
			button.toggle_mode = true
			button.button_group = group
		var fill = btn(actions, "", func(): canvas.choose(0); canvas.fill_mode = true; canvas.grab_focus())
		fill.icon = icons.draw_fill
		fill.add_theme_constant_override("icon_max_width", 16)
		fill.toggle_mode = true
		fill.button_group = group
		fill.tooltip_text = retouch_text("Rellenar una zona contigua", "Fill a connected area")
		fill.accessibility_name = retouch_text("Rellenar", "Fill")
		select.tooltip_text = "Arrastrá para seleccionar, mover o estirar. Ctrl+D duplica. Ctrl+S confirma y Esc cancela."
		frame.tooltip_text = "Arrastrá un borde para ajustar el lienzo. Shift permite recortar píxeles pintados."
		pen.pressed.connect(canvas.choose.bind(0))
		rubber.pressed.connect(canvas.choose.bind(0))
		btn(actions,"✓",canvas.accept_transform).tooltip_text = "Confirmar · Ctrl+S"
		btn(actions,"×",func(): canvas.choose(canvas.tool)).tooltip_text = "Cancelar · Esc"
	var sizes = row(host)
	txt(sizes, "Brocha", muted, 12)
	var width = size_input(sizes)
	width.value_changed.connect(canvas.set_width)
	canvas.width_changed.connect(width.set_value_no_signal)
	if canvas == parts_canvas:
		var swatches = row(host)
		txt(swatches, retouch_text("Recientes", "Recent"), muted, 12)
		for i in 3:
			var slot = btn(swatches, "■", func():
				if i < retouch_recent.size():
					var c := Color.html(retouch_recent[i])
					picker.color = c
					canvas.ink = c
					canvas.erase = false
					pen.button_pressed = true
					canvas.choose(0)
					remember_retouch_color(c)
			)
			slot.custom_minimum_size.x = 28
			slot.accessibility_name = retouch_text("Color reciente", "Recent color") + " " + str(i + 1)
			retouch_swatch_buttons.append(slot)
		refresh_retouch_swatches()
		detached_button = btn(sizes, "Desacoplar", toggle_detached)
	put(host, canvas, true)
	canvas.size_flags_vertical = SIZE_EXPAND_FILL
	var hint = txt(host, "Rueda · zoom     Central · desplazar     Derecho · color", muted, 12)
	hint.clip_text = true
	hint.tooltip_text = "Rueda para ampliar, botón central para desplazar, clic derecho para tomar color"


# Edit one logical pixel at a time for enlarged pixel art. Write through
# only touched blocks, retaining all untouched high-resolution detail.
var original_piece: Image
var piece_scale = 1
var logical_piece: Image
var edit_original = CheckButton.new()


func show_piece():
	if root_mode:
		parts_canvas.display(null)
		parts_caption.text = "Elegí una pieza en RIG"
		return
	var src = m.images[m.k]
	var step = int(m.p.sizes[m.k])
	if step < 2 or step != m.p.sizes[m.k] or src.get_width() % step or src.get_height() % step:
		step = 1
	edit_original.visible = step > 1
	if edit_original.button_pressed:
		step = 1
	if original_piece != src or step != piece_scale:
		parts_canvas.finish_stroke()
		original_piece = src
		piece_scale = step
		logical_piece = src
		if step > 1:
			logical_piece = src.duplicate()
			logical_piece.resize(src.get_width() / step, src.get_height() / step, Image.INTERPOLATE_NEAREST)
	parts_caption.text = (
		"%s  ·  %d × %d  ·  %d×"
		% [m.p.names[m.k], logical_piece.get_width(), logical_piece.get_height(), step]
	)
	parts_canvas.raw = src
	parts_canvas.unit = step
	parts_canvas.display(logical_piece)


func write_block(area, color):
	if piece_scale > 1:
		original_piece.fill_rect(Rect2i(area.position * piece_scale, area.size * piece_scale), color)


func build_parts(mid):
	var box = panel(mid, true)
	parts_panel = box.get_parent()
	dock_parent = mid
	dock_slot = parts_panel.get_index()
	parts_panel.visible = false
	parts_caption = heading(box, "PIEZA")
	parts_caption.clip_text = true
	parts_canvas = preload("res://part_transform.gd").new()
	parts_canvas.key_remapper = key_bindings.remap
	parts_canvas.palette = skin
	parts_canvas.focus_mode = FOCUS_CLICK
	parts_canvas.preview.connect(preview_part)
	parts_canvas.applied.connect(apply_part)
	paint_tools(box, parts_canvas)
	edit_original.text = "Editar PNG original"
	edit_original.tooltip_text = "Desactivado pinta bloques completos a la escala de importación. Activado pinta subpíxeles del archivo."
	edit_original.focus_mode = Control.FOCUS_NONE
	put(box, edit_original)
	edit_original.toggled.connect(func(_on): show_piece())
	parts_canvas.area_changed.connect(write_block)
	parts_canvas.report_pixels = false
	parts_canvas.detached_key.connect(floating_input)
	parts_canvas.stroke_started.connect(begin_piece)
	parts_canvas.painted.connect(queue_live_retouch)
	parts_canvas.stroke_ended.connect(commit_piece)
	var hint = txt(box, "El retoque de la pieza se aplica a todos los ciclos.", mint, 13)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


var live_retouch_queued := false


func queue_live_retouch():
	if live_retouch_queued:
		return
	live_retouch_queued = true
	redraw_live_retouch.call_deferred()


func redraw_live_retouch():
	live_retouch_queued = false
	if painted_model == m and painted_index == m.k and assembly and not root_mode:
		m.invalidate_art()
		board_texture = ImageTexture.create_from_image(m.render(m.f, true, checks.effects.button_pressed, -1, not experimental_light_hidden()))
		board.queue_redraw()


func commit_piece():
	if painted_model != m or painted_index < 0 or painted_index >= m.images.size():
		return
	m.invalidate_art()
	m.p.png[painted_index] = (
		"data:image/png;base64," + Marshalls.raw_to_base64(m.images[painted_index].save_png_to_buffer())
	)
	m.prune_frame_retouch_sources(painted_index)
	painted_index = -1
	painted_model = null
	changed()


func switch_parts():
	change_workspace(1 if assembly else 0)


func set_assembly(enabled):
	if assembly == enabled:
		return
	assembly = enabled
	parts_panel.visible = assembly
	if assembly:
		previous_folds = sections.map(func(b): return b.button_pressed)
		for i in sections.size():
			sections[i].button_pressed = i in [0, 1]
	else:
		for i in sections.size():
			sections[i].button_pressed = previous_folds[i]


func move_selection(before, d):
	var ids = multi if not multi.is_empty() else [m.k]
	if not assembly:
		m.move_linked(before, ids, d)
		return
	# Both the setup view and Animation move the whole linked group.
	# Disconnected descendants stay put unless selected in their own group.
	ids = m.linked_move_roots(ids).keys()
	var shifts = {}
	for i in m.images.size():
		var parent = int(m.p.rig[i][0])
		var ancestor = parent
		while ancestor >= 0 and not ids.has(ancestor) and not m.unlocked.has(ancestor):
			ancestor = int(m.p.rig[ancestor][0])
		var inherited = ids.has(ancestor)
		var moving = ids.has(i) or (inherited and not m.unlocked.has(i))
		if moving != inherited:
			var local = m.world(before, parent).basis_xform_inv(d)
			shifts[i] = local if moving else -local
	for i in shifts:
		m.p.rig[i][1] += shifts[i].x
		m.p.rig[i][2] += shifts[i].y


func build_review():
	review_panel = VBoxContainer.new()
	add_child(review_panel)
	review_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	review_panel.hide()
	var bar = panel(review_panel, false)
	heading(bar, "FORJA    /    REVISIÓN      ·      ")
	review_title = txt(bar, "")
	review_title.clip_text = true
	review_title.size_flags_horizontal = SIZE_EXPAND_FILL
	btn(bar, "Cancelar", cancel_review).tooltip_text = "Descartar los retoques de esta revisión · Esc"
	review_confirm = btn(bar, "Confirmar", accept_review, true)
	var body = row(review_panel)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	var gallery = panel(body, true)
	gallery.get_parent().size_flags_stretch_ratio = 1.35
	heading(gallery, "HOJA COMPLETA    /    Elegí un cuadro")
	review_grid = GridContainer.new()
	put(gallery, sheet_scroll, true)
	sheet_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	put(sheet_scroll, review_grid, true)
	review_grid.size_flags_vertical = SIZE_EXPAND_FILL
	txt(gallery, "Distribución del PNG final", muted, 12)
	strip = put(gallery, Control.new(), true)
	strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	strip.custom_minimum_size.y = 76
	strip.draw.connect(draw_strip)
	review_cleanup = CheckButton.new()
	review_cleanup.text = "Limpiar uniones oscuras en todo el ciclo"
	review_cleanup.tooltip_text = "Reemplaza el contorno #09090B sobre otra pieza opaca. Afecta el proyecto al confirmar."
	btn(gallery,"Validar paleta del ciclo",validate_cycle).tooltip_text="Contar píxeles RGB fuera de paleta antes de aplicar filtros"
	put(gallery, review_cleanup)
	review_cleanup.toggled.connect(clean_review)
	review_palette.text = "Aplicar paleta y rellenar huecos"
	review_palette.tooltip_text = "Desactivá ambos filtros para conservar los píxeles originales. Se guarda al confirmar."
	put(gallery, review_palette)
	review_palette.toggled.connect(
		func(value):
			review_model.record()
			review_model.p.clean = value
			refresh_sheet()
	)
	var edit = panel(body, true)
	review_label = heading(edit, "CUADRO")
	review_canvas = preload("res://pixels.gd").new()
	paint_tools(edit, review_canvas)
	review_canvas.stroke_started.connect(func(): review_model.record())
	review_canvas.painted.connect(commit_frame)
	var actions = row(edit)
	btn(actions, "↶ Deshacer", review_undo.bind(true))
	btn(actions, "↷ Rehacer", review_undo.bind(false))
	btn(actions, "Restaurar cuadro", reset_frame).tooltip_text = "Quitar todos los retoques de este cuadro"
	var footer = panel(review_panel, false)
	txt(
		footer,
		"Los trazos afectan solo al cuadro elegido. La hoja incluye también las piezas ocultas en el editor.",
		muted,
		13
	)


func begin_review(action):
	if action == "export" and not finish_drawing_piece():
		return
	dock_parts()
	if review_model != null:
		return
	playing = false
	drag.clear()
	review_action = action
	review_model = preload("res://model.gd").new()
	if not review_model.install(m.p.duplicate(true)):
		review_model = null
		note.text = "Revisá los datos del proyecto antes de exportar"
		return
	review_model.unlocked = m.unlocked.duplicate()
	review_model.f = m.f
	review_title.text = (
		tr("%s   ·   %d cuadros   ·   %d × %d px por cuadro   ·   %d FPS")
		% [m.p.name, m.n(), m.w(), m.h(), m.p.fps]
	)
	review_confirm.text = "Guardar ciclo" if action == "store" else "Elegir carpeta y exportar"
	ui_root.hide()
	review_panel.show()
	review_grid.columns = 4 if m.n() == 8 else 8
	tiles.clear()
	for j in m.n():
		var slot = VBoxContainer.new()
		put(review_grid, slot, true)
		slot.custom_minimum_size.y = 82 if m.n() > 40 else 48
		slot.size_flags_vertical = SIZE_EXPAND_FILL
		var tile = TextureButton.new()
		tile.ignore_texture_size = true
		tile.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.size_flags_vertical = SIZE_EXPAND_FILL
		tile.pressed.connect(pick_frame.bind(j))
		tile.tooltip_text = tr("Retocar cuadro %d") % (j + 1)
		put(slot, tile, true)
		var caption = Label.new()
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size", 12)
		put(slot, caption)
		tiles.append([tile, caption])
	refresh_sheet()


func refresh_sheet():
	review_cleanup.set_pressed_no_signal(review_model.p.seams)
	review_palette.set_pressed_no_signal(review_model.p.clean)
	for j in tiles.size():
		var im = review_model.render(j)
		var ratio = (80. if m.n() > 40 else 160.) / maxi(im.get_width(), im.get_height())
		im.resize(
			maxi(1, roundi(im.get_width() * ratio)),
			maxi(1, roundi(im.get_height() * ratio)),
			Image.INTERPOLATE_NEAREST
		)
		tiles[j][0].texture_normal = ImageTexture.create_from_image(im)
	pick_frame(review_model.f)


func pick_frame(j):
	review_model.f = j
	if m.n() > 40:
		sheet_scroll.ensure_control_visible.call_deferred(tiles[j][0])
	review_label.text = tr("RETOQUE    /    Cuadro %02d") % (j + 1)
	var keep_zoom = review_canvas.source != null
	var old_factor = review_canvas.factor
	var old_origin = review_canvas.origin
	review_canvas.display(review_model.render(j))
	if keep_zoom:
		review_canvas.factor = old_factor
		review_canvas.origin = old_origin
	highlight_tiles()


func highlight_tiles():
	strip.queue_redraw()
	for i in tiles.size():
		var label = tiles[i][1]
		label.text = ("◆  " if review_model.p.paint.has(str(i)) else "") + "%02d" % (i + 1)
		label.add_theme_color_override("font_color", gold if review_model.f == i else muted)
		tiles[i][0].modulate = Color.WHITE if review_model.f == i else Color(0.76, 0.76, 0.76)


func commit_frame():
	var id = str(review_model.f)
	if not review_model.p.paint.has(id):
		review_model.p.paint[id] = {}
	review_model.p.paint[id].merge(review_canvas.edits, true)
	tiles[review_model.f][0].texture_normal = review_canvas.tex
	highlight_tiles()


func reset_frame():
	review_model.record()
	review_model.p.paint.erase(str(review_model.f))
	refresh_sheet()


func clean_review(value):
	review_model.record()
	review_model.p.seams = value
	refresh_sheet()


func review_undo(back):
	review_model.undo(back)
	refresh_sheet()


func cancel_review():
	review_canvas.display(null)
	review_model = null
	for slot in review_grid.get_children():
		review_grid.remove_child(slot)
		slot.queue_free()
	tiles.clear()
	review_panel.hide()
	ui_root.show()


func accept_review():
	if (
		review_model.p.paint != m.p.paint
		or review_model.p.seams != m.p.seams
		or review_model.p.clean != m.p.clean
	):
		m.record()
		m.p.paint = review_model.p.paint.duplicate(true)
		m.p.seams = review_model.p.seams
		m.p.clean = review_model.p.clean
		changed()
	cancel_review()
	if review_action == "store":
		store_clip()
	else:
		choose("export")


func draw_strip():
	if not review_model:
		return
	var grid = review_model.metadata().grilla
	var cell = Vector2(review_model.w(), review_model.h())
	var extent = cell * Vector2(grid.columnas, grid.filas)
	var ratio = minf(strip.size.x / extent.x, strip.size.y / extent.y)
	var pos = (strip.size - extent * ratio) * 0.5
	strip.draw_rect(Rect2(pos, extent * ratio), skin.colors.paper)
	for i in tiles.size():
		var rect = Rect2(
			pos + Vector2(i % grid.columnas, floori(float(i) / grid.columnas)) * cell * ratio, cell * ratio
		)
		strip.draw_texture_rect(tiles[i][0].texture_normal, rect, false)
		if i == review_model.f:
			strip.draw_rect(rect, gold, false, 1)


var library_panel = CenterContainer.new()
var clip_list = ItemList.new()
var clip_name = LineEdit.new()
var clip_id = SpinBox.new()
var clip_count = SpinBox.new()
var clip_rate = SpinBox.new()
var clip_loop = CheckButton.new()
var clip_template = OptionButton.new()
var clip_status = Label.new()
var clip_submit = Button.new()
var clip_heading = Label.new()
var clip_tip = Label.new()
var delete_button
var clip_kind = "edit"
var clip_index = 0
var presets = [
	["Personalizado", 8, 10, true],
	["Idle", 40, 40, true],
	["Walk", 40, 40, true],
	["Attack", 24, 40, false],
	["Death", 40, 40, false],
	["Run", 16, 20, true],
	["Salto", 20, 20, false],
	["Daño", 8, 10, false]
]


func build_library():
	add_child(library_panel)
	library_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	library_panel.hide()
	var box = panel(library_panel, true, 910)
	var head = row(box)
	heading(head, "FORJA    /    CICLOS")
	put(head, Control.new(), true)
	btn(head, "Volver al editor", close_library).tooltip_text = "Cerrar sin aplicar el formulario · Esc"
	var body = row(box)
	var left = panel(body, true, 395)
	var actions = row(left)
	btn(actions, "+ Nuevo", start_clip.bind("new"), true)
	btn(actions, "Editar", start_clip.bind("edit"))
	btn(actions, "Duplicar", start_clip.bind("copy")).tooltip_text = "Crear una variante con las claves y retoques de la selección"
	delete_button = btn(actions, "Eliminar", ask_delete)
	clip_list.custom_minimum_size = Vector2(360, 320)
	clip_list.size_flags_vertical = SIZE_EXPAND_FILL
	put(left, clip_list, true)
	clip_list.item_selected.connect(select_clip)
	clip_list.item_activated.connect(open_selected)
	btn(left, "Abrir selección", func(): open_selected(clip_index))
	var right = panel(body, true)
	put(right, clip_heading)
	clip_heading.add_theme_font_override("font", skin.BOLD)
	clip_heading.add_theme_color_override("font_color", gold)
	for data in [
		["Plantilla", clip_template],
		["Nombre", clip_name],
		["Número", clip_id],
		["Cuadros", clip_count],
		["FPS", clip_rate],
		["Repetir", clip_loop]
	]:
		var line = row(right)
		txt(line, data[0], muted).custom_minimum_size.x = 110
		put(line, data[1], true)
	for preset in presets:
		clip_template.add_item(preset[0])
	clip_template.item_selected.connect(use_template)
	clip_id.max_value = 999999999
	clip_count.max_value = 600
	clip_rate.max_value = 60
	for field in [clip_id, clip_count, clip_rate]:
		field.min_value = 1
		field.value_changed.connect(func(_n): clip_duration())
	clip_id.tooltip_text = "Identificador único. La lista se ordena por este número."
	clip_name.placeholder_text = "Ej. Correr con carga"
	clip_loop.text = "Bucle"
	clip_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(right, clip_tip)
	clip_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clip_status.custom_minimum_size.y = 48
	put(right, clip_status)
	clip_submit.theme_type_variation = "Primary"
	put(right, clip_submit)
	clip_submit.pressed.connect(submit_clip)


func rename_cycle():
	if lesson_guard() or cycles.selected < 0: return
	var index = cycles.selected
	var number = m.p.clips[index].number
	m.stash()
	index = m.index_of_number(number)
	var item = m.p.clips[index]
	var d = ConfirmationDialog.new()
	add_child(d)
	d.title = "Editar ciclo"
	d.ok_button_text = "Guardar"
	d.cancel_button_text = "Cancelar"
	d.dialog_hide_on_ok = false
	var box = put(d,VBoxContainer.new())
	txt(box,"Nombre",muted)
	var field = put(box,LineEdit.new())
	field.custom_minimum_size.x = 350
	field.text = item.name
	txt(box,"Número",muted)
	var code = put(box,SpinBox.new())
	code.min_value = 1
	code.max_value = maxi(99999,number)
	code.value = number
	var err = txt(box,"",gold)
	d.confirmed.connect(func():
		code.apply()
		var label = field.text.strip_edges()
		var id = int(code.value)
		err.text = m.clip_error(label,id,index)
		if not err.text.is_empty(): return
		var active = m.active_index() == index
		m.record()
		item.name = label
		item.number = id
		if active:
			m.p.name = label
			m.p.number = id
		m.p.clips.sort_custom(func(a,b): return a.number < b.number)
		changed(true)
		cycles.select(m.index_of_number(id))
		d.hide()
	)
	d.register_text_enter(field)
	d.visibility_changed.connect(func():
		if not d.visible: d.queue_free()
	)
	d.popup_centered()
	field.grab_focus()
	field.select_all()


func show_library(create = false):
	dock_parts()
	if lesson_guard():
		return
	playing = false
	drag.clear()
	m.stash()
	ui_root.hide()
	library_panel.show()
	refresh_library()
	if create:
		start_clip("new")


func close_library():
	library_panel.hide()
	ui_root.show()
	rebuild_ui()


func refresh_library():
	clip_list.clear()
	for a in m.p.clips:
		var selected = a.name == m.p.name
		var line = "%03d    %s    ·    %d f   /   %d FPS" % [a.number, a.name, a.frames.size(), a.fps]
		var idx = clip_list.add_item(line)
		if selected:
			clip_list.set_item_custom_fg_color(idx, gold)
	delete_button.disabled = m.p.clips.size() < 2
	var index = m.active_index()
	clip_list.select(index)
	clip_list.ensure_current_is_visible()
	select_clip(index)


func select_clip(index):
	clip_index = index
	start_clip("edit")


func start_clip(kind):
	clip_kind = kind
	var a = m.p.clips[clip_index]
	clip_heading.text = {"new": "Nuevo ciclo", "edit": "Editar ciclo", "copy": "Duplicar ciclo"}[kind]
	clip_submit.text = {"new": "Crear y abrir", "edit": "Guardar y abrir", "copy": "Duplicar y abrir"}[kind]
	clip_template.disabled = kind != "new"
	clip_template.select(0)
	clip_id.value = a.number if kind == "edit" else m.next_number()
	clip_count.value = a.frames.size()
	clip_rate.value = a.fps
	clip_loop.button_pressed = a.loop
	clip_name.text = a.name if kind == "edit" else suggested_name(a.name + " copia")
	if kind == "new":
		use_template(0)
	clip_status.text = ""
	clip_duration()
	if kind != "edit":
		clip_name.grab_focus()
		clip_name.select_all()


func use_template(i):
	var preset = presets[i]
	clip_name.text = "" if i == 0 else suggested_name(preset[0])
	clip_count.value = preset[1]
	clip_rate.value = preset[2]
	clip_loop.button_pressed = preset[3]
	clip_duration()


func clip_duration():
	if clip_rate.value < 1:
		return
	var info = {
		"new": "Parte de la pose visible. Las plantillas sugieren tiempos y bucle.",
		"copy": "Copia las claves, curvas y retoques del ciclo seleccionado.",
		"edit": "Cambiar el número reordena la lista. Las claves conservan sus cuadros."
	}
	clip_tip.text = "%.2f s    ·    %s" % [clip_count.value / clip_rate.value, tr(info[clip_kind])]


func open_selected(index):
	m.switch_cycle(index)
	close_library()
	changed(true)


func ask_delete():
	if m.p.clips.size() < 2:
		return
	var d = ConfirmationDialog.new()
	add_child(d)
	d.dialog_text = tr("¿Eliminar el ciclo «") + m.p.clips[clip_index].name + tr("»? Podés deshacer con Ctrl+Z.")
	d.confirmed.connect(delete_selected)
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	d.popup_centered()


func delete_selected():
	if m.drop_clip(clip_index):
		changed(true)
		refresh_library()


func submit_clip():
	var id = int(clip_id.value)
	clip_status.text = m.clip_error(clip_name.text, id, clip_index if clip_kind == "edit" else -1)
	if clip_status.text != "":
		return
	if clip_kind != "new" and clip_count.value < m.p.clips[clip_index].frames.size():
		var d = ConfirmationDialog.new()
		add_child(d)
		d.dialog_text = tr("Se recortarán las claves y retoques posteriores al cuadro %d.") % clip_count.value
		d.confirmed.connect(commit_clip)
		d.confirmed.connect(d.queue_free)
		d.canceled.connect(d.queue_free)
		d.popup_centered()
	else:
		commit_clip()


func commit_clip():
	if not m.edit_clip(
		clip_kind,
		clip_index,
		clip_name.text,
		int(clip_id.value),
		int(clip_count.value),
		int(clip_rate.value),
		clip_loop.button_pressed
	):
		clip_status.text = "Revisá el número y el nombre."
		return
	close_library()
	changed(true)
	note.text = tr("Ciclo activo · ") + m.p.name + tr("    ·    Ctrl+S guarda todo el proyecto")


func suggested_name(base):
	var candidate = base
	var suffix = 2
	while m.p.clips.any(func(c): return c.name.to_lower() == candidate.to_lower()):
		candidate = base + " " + str(suffix)
		suffix += 1
	return candidate


func root_label():
	var label = m.p.get("root_label","Root")
	if label is String and not label.strip_edges().is_empty() and label != "Root":
		return label
	return root_ui_text("Root")


func root_ui_text(caption: String) -> String:
	var label = tr(caption)
	return label.replace("Root","Raíz") if languages.selected.get_slice("_",0) == "es" else label


func sync_root_label():
	if tree_items.has(-1):
		var label = root_label()
		tree_items[-1].set_text(0,label)
		tree_items[-1].set_meta("source_name",label)
	var parent_index = parent_menu.get_item_index(0)
	if parent_index >= 0:
		parent_menu.set_item_text(parent_index,root_label())
	if root_mode:
		piece.text = root_label()
	if rig_popup.item_count > 2:
		rig_popup.set_item_text(2,root_ui_text("Mover a Root"))

var rig_popup = PopupMenu.new()
var rig_source = -1
var before_drag_note = ""
var frame_tools
var frame_entry
var frame_size
var floating: Window
var detached_button
var dock_parent
var dock_slot
var painted_model
var painted_index = -1


var row_edit = LineEdit.new()
var row_index = -2


func init_rig_menu():
	row_edit.hide()
	bones.add_child(row_edit)
	row_edit.text_submitted.connect(func(_text): finish_row_edit(true))
	row_edit.focus_exited.connect(func(): finish_row_edit(true))
	bones.resized.connect(position_row_edit)
	for child in bones.get_children(true):
		if child is VScrollBar:
			child.value_changed.connect(func(_value): position_row_edit())

	bones.add_child(rig_popup)
	for item in ["Renombrar    F2", "Duplicar pieza", "Mover a Root", "Quitar pieza", "Restaurar tamaño PNG 1×", "Subir un nivel    Alt+←", "Anidar bajo el anterior    Alt+→", "Mover arriba    Alt+↑", "Mover abajo    Alt+↓"]:
		rig_popup.add_item(root_ui_text(item) if item == "Mover a Root" else item)
	rig_popup.id_pressed.connect(rig_action)
	bones.gui_input.connect(rig_input)
	bones.set_drag_forwarding(rig_drag, rig_can_drop, rig_drop)


func position_row_edit():
	if row_index < -1 or not tree_items.has(row_index):
		return
	var rect = bones.get_item_area_rect(tree_items[row_index], 0)
	var depth = 0
	var ancestor = tree_items[row_index].get_parent()
	while ancestor:
		depth += 1
		ancestor = ancestor.get_parent()
	var left = minf(13 + depth * bones.get_theme_constant("item_margin"), maxf(2, bones.size.x - 112))
	row_edit.size = Vector2(maxf(55, bones.size.x - left - 12 - 25 * tree_items[row_index].get_button_count(0)), rect.size.y)
	row_edit.position = Vector2(left, rect.get_center().y - row_edit.size.y / 2.0).round()


func start_row_edit(index):
	if lesson_guard() or not tree_items.has(index) or index < -1:
		return
	select_bone(index)
	row_index = index
	row_edit.text = root_label() if index == -1 else m.p.names[index]
	position_row_edit()
	row_edit.show()
	row_edit.grab_focus()
	row_edit.select_all()


func finish_row_edit(commit):
	var index = row_index
	if index < -1:
		return
	row_index = -2
	row_edit.hide()
	var value = row_edit.text.strip_edges()
	if commit and index == -1 and root_mode:
		rename_root(value)
	elif commit and index == m.k and not value.is_empty() and value != m.p.names[index]:
		rename_piece(value)


func rename_root(value):
	if not value.is_empty() and value != root_label():
		m.record()
		m.p.root_label = value
		changed(true)


func begin_rig_rename(index):
	if lesson_guard() or index < -1 or index >= m.images.size():
		return
	select_bone(index)
	var dialog = ConfirmationDialog.new()
	dialog.title = "Renombrar pieza"
	dialog.ok_button_text = "Renombrar"
	dialog.cancel_button_text = "Cancelar"
	var edit = LineEdit.new()
	edit.text = root_label() if index == -1 else m.p.names[index]
	edit.custom_minimum_size.x = 280
	dialog.add_child(edit)
	add_child(dialog)
	dialog.register_text_enter(edit)
	edit.gui_input.connect(func(event):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			dialog.set_input_as_handled()
			dialog.hide()
	)
	edit.text_changed.connect(func(value): dialog.get_ok_button().disabled = value.strip_edges().is_empty())
	dialog.confirmed.connect(func():
		var value = edit.text.strip_edges()
		if index == -1 and root_mode:
			rename_root(value)
		elif m.k == index and not value.is_empty() and value != m.p.names[index]:
			rename_piece(value)
	)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
	)
	dialog.popup_centered()
	edit.grab_focus()
	edit.select_all()


func rig_input(e):
	if e is InputEventMouseButton and e.pressed and e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
		var row = bones.get_item_at_position(e.position)
		if row and bones.get_button_id_at_position(e.position) == -1:
			bones.accept_event()
			start_row_edit.call_deferred(row.get_metadata(0))
		return
	if not e is InputEventMouseButton or not e.pressed or e.button_index != MOUSE_BUTTON_RIGHT:
		return
	var node = bones.get_item_at_position(e.position)
	if not node:
		return
	select_bone(node.get_metadata(0))
	rig_popup.set_item_disabled(1, m.images.size() >= 64)
	rig_popup.set_item_disabled(2, m.p.rig[m.k][0] < 0)
	rig_popup.set_item_disabled(3, m.images.size() == 1)
	rig_popup.set_item_disabled(4, m.p.sizes[m.k] == 1 and m.p.scales[m.k] == 100)
	var above = sibling(-1)
	rig_popup.set_item_disabled(5, root_mode or m.p.rig[m.k][0] < 0)
	rig_popup.set_item_disabled(6, above < 0)
	rig_popup.set_item_disabled(7, above < 0)
	rig_popup.set_item_disabled(8, sibling(1) < 0)
	if root_mode:
		for id in range(1,5): rig_popup.set_item_disabled(id,true)
	rig_popup.position = Vector2i(get_screen_position() + e.position + bones.global_position)
	rig_popup.popup()
	bones.accept_event()


func sibling(direction):
	if root_mode or not tree_items.has(m.k):
		return -1
	var node = tree_items[m.k]
	var other = node.get_prev() if direction < 0 else node.get_next()
	return other.get_metadata(0) if other and other.visible else -1


func organize_rig(code):
	if root_mode or lesson_guard():
		return
	var parent = int(m.p.rig[m.k][0])
	if code == KEY_LEFT:
		if parent >= 0:
			reparent_part(int(m.p.rig[parent][0])+1)
		return
	var other = sibling(1 if code == KEY_DOWN else -1)
	if other < 0:
		return
	if code == KEY_RIGHT:
		reparent_part(other+1)
		return
	var order = m.tree_order()
	var a = order.find(m.k)
	var b = order.find(other)
	m.record()
	order[a] = other
	order[b] = m.k
	m.p.tree_order = order
	changed(true)
	bones.scroll_to_item(tree_items[m.k])


func rig_action(id):
	if lesson_guard() or (root_mode and id != 0):
		return
	match id:
		5,6,7,8:
			organize_rig([KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN][id-5])
		0:
			begin_rig_rename(-1 if root_mode else m.k)
		1:
			if m.duplicate_piece():
				reset_selection()
				changed(true)
		2:
			reparent_part(0)
		3:
			remove_piece()
		4:
			m.record()
			var original = m.p.sizes[m.k]
			for axis in [3, 4]:
				m.p.rig[m.k][axis] = roundi(m.p.rig[m.k][axis] * original)
			m.p.sizes[m.k] = 1
			m.p.scales[m.k] = 100
			changed()
			note.text = "Tamaño original restaurado · Ctrl+Z para deshacer"


func rig_drag(pos):
	if tutorial_step >= 0:
		return null
	var item = bones.get_item_at_position(pos)
	if not item or item.get_metadata(0) < 0:
		return null
	before_drag_note = note.text
	rig_source = item.get_metadata(0)
	var label = Label.new()
	label.text = "  " + m.p.names[rig_source] + "  "
	bones.set_drag_preview(label)
	bones.drop_mode_flags = Tree.DROP_MODE_ON_ITEM | Tree.DROP_MODE_INBETWEEN
	return {"forja_bone": rig_source}


# On another row the entire label cell is a parent target. Blank space on the source row detaches.
func rig_target(pos):
	if not Rect2(Vector2.ZERO, bones.size).has_point(pos):
		return -2
	var item = bones.get_item_at_position(pos)
	if not item:
		return -1
	if bones.get_button_id_at_position(pos) != -1:
		return -2
	if item.get_metadata(0) != rig_source:
		return item.get_metadata(0)
	return -1 if pos.x > rig_label_end(item) else item.get_metadata(0)


func rig_label_end(item) -> float:
	var depth = 0
	var ancestor = item.get_parent()
	while ancestor:
		depth += 1
		ancestor = ancestor.get_parent()
	var font = skin.BOLD if item.get_child_count() else bones.get_theme_font("font")
	var label = root_label() if item.get_metadata(0) < 0 else m.p.names[item.get_metadata(0)]
	var label_width = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, bones.get_theme_font_size("font")).x
	if item.get_child_count() > 0:
		label_width += 24 if item.get_child_count() < 10 else 30
	return (depth + 1) * bones.get_theme_constant("item_margin") + label_width + 12


func rig_insert_target(pos):
	var item = bones.get_item_at_position(pos)
	if not item or bones.get_button_id_at_position(pos) != -1:
		return {}
	var id: int = item.get_metadata(0)
	if id < 0 or id == rig_source:
		return {}
	var section := bones.get_drop_section_at_position(pos)
	if section not in [-1, 1]:
		return {}
	return {"near": id, "after": section == 1, "parent": int(m.p.rig[id][0])}


func rig_insert_order(source: int, near: int, after: bool):
	var order = m.tree_order()
	order.erase(source)
	order.insert(order.find(near) + int(after), source)
	return order


func rig_can_drop(pos, data):
	if (
		not data is Dictionary
		or data.get("forja_bone", -1) != rig_source
		or rig_source < 0
		or rig_source >= m.images.size()
	):
		return false
	var insert = rig_insert_target(pos)
	var parent = rig_target(pos) if insert.is_empty() else insert.parent
	if parent < -1:
		note.text = before_drag_note
		return false
	if insert.is_empty():
		note.text = m.p.names[rig_source] + " → " + (root_label() if parent == -1 else m.p.names[parent])
		if parent == m.p.rig[rig_source][0]:
			return false
	else:
		note.text = "%s · %s %s" % [m.p.names[rig_source], "Después de" if insert.after else "Antes de", m.p.names[insert.near]]
		if parent == int(m.p.rig[rig_source][0]) and rig_insert_order(rig_source, insert.near, insert.after) == m.tree_order():
			return false
	var test = m.p.rig.duplicate(true)
	test[rig_source][0] = parent
	if not m.valid_rig(test):
		note.text = "La jerarquía no admite ciclos"
		return false
	return true


func rig_drop(pos, data):
	if not rig_can_drop(pos, data):
		return
	var insert = rig_insert_target(pos)
	var parent = rig_target(pos) if insert.is_empty() else insert.parent
	select_bone(rig_source)
	if insert.is_empty():
		reparent_part(parent + 1)
		if parent == -1:
			note.text = m.p.names[m.k] + root_ui_text(" · Sin padre (Root)")
	else:
		if parent == int(m.p.rig[rig_source][0]):
			m.record()
		elif not m.reparent_bone(parent):
			return
		m.p.tree_order = rig_insert_order(rig_source, insert.near, insert.after)
		changed(true)
		bones.scroll_to_item(tree_items[m.k])
	rig_source = -1
	bones.drop_mode_flags = Tree.DROP_MODE_DISABLED


func size_input(host):
	var width = SpinBox.new()
	width.min_value = 1
	width.max_value = 32
	width.suffix = "px"
	width.custom_minimum_size.x = 94
	width.tooltip_text = "Ctrl + clic aumenta · Ctrl + rueda ajusta · Ctrl + Shift + clic reduce"
	put(host, width)
	return width


func begin_piece():
	painted_model = m
	painted_index = m.k
	m.record()


func toggle_detached():
	parts_canvas.finish_stroke()
	if is_instance_valid(floating):
		dock_parts()
		return
	floating = Window.new()
	floating.visible = false
	floating.force_native = true
	floating.title = "Forja · Retoque de pieza"
	floating.theme = theme
	floating.size = Vector2i(680, 650)
	floating.min_size = Vector2i(345, 320)
	floating.close_requested.connect(dock_parts)
	floating.window_input.connect(floating_input)
	add_child(floating)
	parts_panel.reparent(floating, false)
	parts_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detached_button.text = "Acoplar"
	floating.popup_centered()
	parts_canvas.fit.call_deferred()


func floating_input(e):
	if not e is InputEventKey or not e.pressed:
		return
	var typing = floating.gui_get_focus_owner() is LineEdit or floating.gui_get_focus_owner() is TextEdit
	if not typing and parts_canvas.draft and parts_canvas.transform_key(e):
		floating.set_input_as_handled()
		return
	if e.keycode == KEY_ESCAPE and not e.echo:
		floating.set_input_as_handled()
		switch_parts.call_deferred()
	elif not typing:
		if painting_key(e):
			floating.set_input_as_handled()
			return
		var mapped = key_bindings.remap(e)
		if mapped != null and is_history_shortcut(mapped):
			floating.set_input_as_handled()
			undo(mapped.keycode == KEY_Z and not mapped.shift_pressed)


func dock_parts():
	if not is_instance_valid(floating):
		return
	parts_canvas.finish_stroke()
	parts_panel.reparent(dock_parent, false)
	parts_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	dock_parent.move_child(parts_panel, dock_slot)
	floating.hide()
	floating.queue_free()
	floating = null
	detached_button.text = "Desacoplar"
	parts_canvas.fit.call_deferred()


func finish_dab():
	if not drag.is_empty() and drag.get("op", -1) in [6, 7]:
		drag = {}
		changed()

const NativePreview = preload("res://native_preview.gd")
var native_win: Window

func toggle_native():
	if is_instance_valid(native_win) and native_win.visible:
		native_win.hide()
		return
	if not is_instance_valid(native_win):
		native_win = NativePreview.new()
		native_win.name = "NativePixelPreview"
		native_win.visible = false
		native_win.force_native = DisplayServer.get_name() != "headless"
		native_win.transient = true
		native_win.exclusive = false
		native_win.unfocusable = true
		native_win.borderless = true
		native_win.unresizable = true
		native_win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		native_win.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
		add_child(native_win)
	# Establish real client size and placement before mapping the native window.
	native_win.refresh(texture_for(m.f), center_paper(), get_window())
	native_win.show()

func sync_native():
	if is_instance_valid(native_win) and native_win.visible:
		native_win.refresh(texture_for(m.f), center_paper(), get_window())

func palette_report(model):
	var colors={}
	for c in model.p.palette:
		colors[Color8(int(c[0]),int(c[1]),int(c[2])).to_rgba32()]=true
	var count=0
	var bad=[]
	for j in model.n():
		var im=model.render(j,false,false)
		var area=im.get_used_rect()
		var before=count
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var color=im.get_pixel(x,y)
				if color.a>0 and not colors.has(color.to_rgba32()|255):count+=1
		if count!=before:bad.append(j+1)
	return {"count":count,"frames":bad,"colors":colors.size()}

func validate_cycle():
	var result=palette_report(review_model)
	var info=AcceptDialog.new()
	add_child(info)
	info.title="Paleta · sin filtros"
	info.dialog_text=tr("%d colores únicos · %d píxeles fuera de paleta\n%d cuadros afectados · %s\nIncluye retoques y piezas ocultas. No modifica el proyecto.")%[result.colors,result.count,result.frames.size(),str(result.frames.slice(0,10))]
	info.visibility_changed.connect(func():
		if not info.visible:info.queue_free()
	)
	info.popup_centered()

# Eight-neighbor flood fill. Store only island pixels, even if bounding boxes overlap.
func islands(im:Image,limit:int,include_layout:bool=false):
	var size=im.get_size()
	var seen=PackedByteArray()
	seen.resize(size.x*size.y)
	var pieces=[]
	var area=0
	for y in size.y:
		for x in size.x:
			var start=y*size.x+x
			if seen[start] or im.get_pixel(x,y).a==0:continue
			if pieces.size()>=limit:return []
			var pts=PackedVector2Array([Vector2(x,y)])
			var lo=Vector2i(x,y)
			var hi=lo
			seen[start]=1
			var cursor=0
			while cursor<pts.size():
				var q=Vector2i(pts[cursor])
				cursor+=1
				lo=lo.min(q)
				hi=hi.max(q)
				for yy in range(maxi(0,q.y-1),mini(size.y,q.y+2)):
					for xx in range(maxi(0,q.x-1),mini(size.x,q.x+2)):
						var idx=yy*size.x+xx
						if seen[idx]:continue
						seen[idx]=1
						if im.get_pixel(xx,yy).a>0:pts.append(Vector2(xx,yy))
			var dim=hi-lo+Vector2i.ONE
			area+=dim.x*dim.y
			if area>8388608:return []
			var part=Image.create(dim.x,dim.y,false,Image.FORMAT_RGBA8)
			for pos in pts:
				var at=Vector2i(pos)
				part.set_pixelv(at-lo,im.get_pixelv(at))
			pieces.append({"image":part,"offset":lo,"canvas_size":size} if include_layout else part)
	return pieces

# Optional source metadata bound to the exact source PNG. Never infer a pivot.
func sheet_pair_matches(value, target):
	return value is Array and value.size()==2 and value.all(m.good) and value[0]==target.x and value[1]==target.y

func sheet_pivots(path, parts, dim):
	var sidecar = path + ".layout.json"
	if not FileAccess.file_exists(sidecar): return {"pivots":{}}
	var doc = JSON.parse_string(FileAccess.get_file_as_string(sidecar))
	if not doc is Dictionary or doc.get("sha256", "") != FileAccess.get_sha256(path) or not sheet_pair_matches(doc.get("canvas_size"),dim) or not doc.get("parts") is Array:
		return {"error":tr("Metadatos de origen inválidos o no corresponden al PNG.")}
	var pivots = {}
	var seen = {}
	for item in doc.parts:
		if not item is Dictionary or not item.get("offset") is Array or not item.get("size") is Array:
			return {"error":tr("Geometría de metadatos inválida.")}
		var matches = []
		for i in parts.size():
			var a = parts[i]
			if sheet_pair_matches(item.offset,a.offset) and sheet_pair_matches(item.size,a.image.get_size()): matches.append(i)
		if matches.size() != 1 or seen.has(matches[0]): return {"error":tr("Pieza de metadatos ausente, ambigua o duplicada.")}
		var idx = matches[0]
		seen[idx] = true
		var p = item.get("pivot_global")
		if p == null: continue
		if not p is Array or p.size() != 2 or not p.all(func(v):return m.good(v) and absf(v)<=8192 and v==int(v)):
			return {"error":tr("Pivote de origen inválido.")}
		pivots[idx] = Vector2(p[0],p[1])
	return {"pivots":pivots}

func sheet_can_preserve(dim):
	return m.images.size()==1 and m.has_blank_helper() and scale_png.selected==0 and dim.x>=8 and dim.y>=8 and dim.x<=1024 and dim.y<=1024

func show_sheet(path):
	var image=Image.load_from_file(path)
	if not image or image.get_width()*image.get_height()>4194304:
		note.text=tr("No se pudo abrir el PNG o supera los 4 megapíxeles.")
		return
	var parts=islands(image,256,true)
	if parts.is_empty():
		note.text=tr("El PNG está vacío o tiene demasiadas zonas separadas. Usá menos de 256 piezas.")
		return
	var popup=ConfirmationDialog.new()
	popup.title=tr("Elegí qué piezas agregar")
	add_child(popup)
	var sc=ScrollContainer.new()
	var host=VBoxContainer.new()
	popup.add_child(host)
	var instruction := Label.new()
	instruction.custom_minimum_size.x = 470
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.text = tr("Detectamos %d zonas separadas por transparencia. Marcá las que querés agregar como piezas del RIG.") % parts.size()
	host.add_child(instruction)
	var preserve=CheckBox.new()
	preserve.text=tr("Conservar lienzo y posiciones originales (1×)")
	preserve.disabled=not sheet_can_preserve(image.get_size())
	preserve.tooltip_text=tr("Solo proyecto vacío, PNG 1×, lienzo 8–1024 px. Los pivotes requieren metadatos.")
	host.add_child(preserve)
	var info=Label.new()
	info.text=tr("Sin metadatos de origen: pivotes desconocidos.")
	host.add_child(info)
	var metadata=sheet_pivots(path,parts,image.get_size())
	if metadata.has("error"):
		preserve.disabled=true
		info.text=metadata.error
	elif not metadata.pivots.is_empty():
		info.text=tr("Pivotes suministrados: %d / %d")%[metadata.pivots.size(),parts.size()]
	host.add_child(sc)
	sc.custom_minimum_size=Vector2(490,310)
	var grid=GridContainer.new()
	grid.columns=4
	sc.add_child(grid)
	var buttons=[]
	for i in parts.size():
		var b=Button.new()
		b.toggle_mode=true
		b.icon=ImageTexture.create_from_image(parts[i].image)
		b.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		b.expand_icon=true
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size=Vector2(114,108)
		b.text="%02d · %d×%d"%[i+1,parts[i].image.get_width(),parts[i].image.get_height()]
		b.clip_text=true
		b.tooltip_text=b.text
		grid.add_child(b)
		buttons.append(b)
	var owner_model=m
	var sync=func():
		var count=buttons.filter(func(b):return b.button_pressed).size()
		popup.get_ok_button().text=tr("Importar %d / %d")%[count,m.available_slots()]
		popup.get_ok_button().disabled=count==0 or count>m.available_slots()
	for b in buttons:b.pressed.connect(sync)
	var all_button=popup.add_button(tr("Todas / Ninguna"),true)
	all_button.pressed.connect(func():
		var state=not buttons.all(func(b):return b.button_pressed)
		for b in buttons:b.button_pressed=state
		sync.call()
	)
	popup.confirmed.connect(func():
		if m!=owner_model or buttons.filter(func(b):return b.button_pressed).size()>m.available_slots():return
		var keep = preserve.button_pressed
		if keep and (not sheet_can_preserve(image.get_size()) or metadata.has("error")):
			note.text=tr("No se puede conservar el montaje en el proyecto actual.")
			return
		if not buttons.any(func(b):return b.button_pressed): return
		reset_selection()
		m.record()
		for i in parts.size():
			if buttons[i].button_pressed:
				m.add_png(parts[i].image,path.get_file().get_basename()+"_%02d"%(i+1),scale_png.selected+1,false,false)
		if keep:
			m.p.W=image.get_width()
			m.p.H=image.get_height()
			m.p.origin=[0,0]
			for anim in [m.p]+m.p.clips: anim.west=false
			var j=0
			var unknown=0
			for i in parts.size():
				if not buttons[i].button_pressed: continue
				var offset=Vector2(parts[i].offset)
				var known=metadata.pivots.has(i)
				var pivot=metadata.pivots.get(i,offset)
				var local=pivot-offset
				m.p.rig[j]=[-1,pivot.x,pivot.y,local.x,local.y]
				m.p.pivot_status[j]="source" if known else "unknown"
				m.p.rotation_modes[j]=1
				unknown+=int(not known)
				j+=1
			m.invalidate_art()
			changed(true)
			fit()
			note.text=tr("Montaje original conservado · %d pivotes desconocidos")%unknown
		else:
			changed(true)
			note.text=tr("Piezas centradas en el lienzo · Ctrl+Z deshace el lote")
	)
	popup.visibility_changed.connect(func():
		if not popup.visible:popup.queue_free()
	)
	sync.call()
	popup.popup_centered()


func language_entries():
	var available = []
	for locale in languages.names:
		available.append([("✓  " if languages.selected == locale else "") + languages.names[locale], set_language.bind(locale)])
	available.append(["Abrir carpeta de idiomas",open_languages])
	available.append(["Recargar idiomas",reload_languages])
	return available


var part_preview: ImageTexture

func preview_part(image, shift):
	part_preview = null
	if image and assembly and not root_mode:
		var temp = preload("res://model.gd").new()
		temp.p = m.p.duplicate()
		temp.p.rig = m.p.rig.duplicate(true)
		temp.images = m.images.duplicate()
		temp.hidden = m.hidden
		temp.preview_revealed = m.preview_revealed
		temp.unlocked = m.unlocked
		temp.k = m.k
		temp.f = m.f
		replace_art(temp,image,shift)
		part_preview = ImageTexture.create_from_image(temp.render(m.f,true,checks.effects.button_pressed))
	board.queue_redraw()

func replace_art(model,image,shift):
	var i = model.k
	if shift != Vector2i.ZERO or image.get_size() != model.images[i].get_size():
		model.clear_exact_attachments_for_piece(i)
	model.images[i] = image
	if shift == Vector2i.ZERO: return
	var delta = Vector2(shift)/float(model.p.sizes[i])
	model.p.rig[i][3] += delta.x
	model.p.rig[i][4] += delta.y

func apply_part(image,shift):
	if root_mode or not assembly or parts_canvas.raw != m.images[m.k]:
		return
	begin_piece()
	replace_art(m,image,shift)
	commit_piece()

func show_decontam():
	if root_mode or m.k<0 or m.k>=m.images.size():
		note.text=tr("Seleccioná una pieza")
		return
	if m.images[m.k].get_width()*m.images[m.k].get_height()>262144:
		note.text=tr("Límite experimental: 262144 píxeles")
		return
	parts_canvas.finish_stroke()
	finish_dab()
	playing=false
	var original=m.images[m.k]
	var model=m
	var index=m.k
	var d=preload("res://decontam_dialog.gd").new()
	add_child(d)
	d.setup(original)
	d.apply_result.connect(func(im):
		if m!=model or m.k!=index or m.images[index]!=original:return
		if im.get_data()==original.get_data():return
		begin_piece()
		replace_art(m,im,Vector2i.ZERO)
		commit_piece())
	d.popup_centered(Vector2i(900,460))
	return d


func center_fill(point: Vector2i):
	var image := drawing_ink_image()
	var target := image.get_pixelv(point).to_rgba32()
	var ink: Color = brush.color
	if target == ink.to_rgba32():
		return
	var pending: Array[Vector2i] = [point]
	var edits := {}
	var bounds := Rect2i(Vector2i.ZERO, image.get_size())
	while not pending.is_empty():
		var p: Vector2i = pending.pop_back()
		if not bounds.has_point(p) or edits.has(p) or image.get_pixelv(p).to_rgba32() != target:
			continue
		edits[p] = ink
		if edits.size() > 262144:
			note.text = retouch_text("Relleno demasiado grande", "Fill area is too large")
			return
		pending.append_array([p + Vector2i.LEFT, p + Vector2i.RIGHT, p + Vector2i.UP, p + Vector2i.DOWN])
	apply_drawing_ink(edits)


# Temporary new-part ink. It never goes into the current frame's p.paint.
var drawing_draft_model
var drawing_draft: Image
var drawing_draft_texture: ImageTexture
var drawing_draft_undo: Array[Dictionary] = []
var drawing_draft_redo: Array[Dictionary] = []

func drawing_ink_image() -> Image:
	if drawing_draft_model == m and drawing_draft != null and drawing_draft.get_size() == Vector2i(m.w(),m.h()):
		return drawing_draft
	return Image.create(m.w(),m.h(),false,Image.FORMAT_RGBA8)

func reset_drawing_ink():
	drawing_draft_model = null
	drawing_draft = null
	drawing_draft_texture = null
	drawing_draft_undo.clear()
	drawing_draft_redo.clear()
	board.queue_redraw()

func redraw_drawing_ink():
	if drawing_draft_texture == null:
		drawing_draft_texture = ImageTexture.create_from_image(drawing_draft)
	else:
		drawing_draft_texture.update(drawing_draft)
	board.queue_redraw()

func apply_drawing_ink(edits: Dictionary) -> String:
	if edits.is_empty() or edits.size() > FrameCenterOps.MAX_SELECTION:
		return "empty"
	var layer := drawing_ink_image()
	var bounds := Rect2i(Vector2i.ZERO,layer.get_size())
	var before := {}
	for point in edits:
		var ink: Color = edits[point]
		if not bounds.has_point(point):
			continue
		var old := layer.get_pixelv(point)
		if old.to_rgba32() != ink.to_rgba32():
			before[point] = old
			layer.set_pixelv(point,ink)
	if before.is_empty():
		return "empty"
	if drawing_draft_model != m or layer != drawing_draft:
		reset_drawing_ink()
	drawing_draft_model = m
	drawing_draft = layer
	drawing_draft_undo.append(before)
	drawing_draft_redo.clear()
	redraw_drawing_ink()
	return ""

func undo_drawing_ink(back: bool) -> bool:
	var src := drawing_draft_undo if back else drawing_draft_redo
	if src.is_empty() or drawing_draft == null:
		return false
	var dst := drawing_draft_redo if back else drawing_draft_undo
	var changes: Dictionary = src.pop_back()
	var other := {}
	for point in changes:
		other[point] = drawing_draft.get_pixelv(point)
		drawing_draft.set_pixelv(point,changes[point])
	dst.append(other)
	redraw_drawing_ink()
	return true

func finish_drawing_piece() -> bool:
	if drawing_draft_model != m or drawing_draft == null:
		return true
	var used := drawing_draft.get_used_rect()
	if not used.has_area():
		reset_drawing_ink()
		return true
	if not m.has_method("add_drawn_piece"):
		return false
	var result: Dictionary = m.add_drawn_piece(drawing_draft.get_region(used), used.position, retouch_text("Dibujo", "Drawing"))
	if not result.get("ok",false):
		match result.get("error",""):
			"piece_limit":
				note.text = retouch_text("El rig llegó a 64 piezas. El dibujo sigue disponible.", "The rig is full (64 parts). Your drawing is still available.")
			"retouch_conflict":
				note.text = retouch_text("Este proyecto tiene retoques por cuadro. No los voy a alterar. Tu dibujo sigue disponible.", "This project has frame retouches. They were not altered. Your drawing is still available.")
			_:
				note.text = retouch_text("No se pudo crear la pieza. El dibujo sigue disponible.", "Could not create the part. The drawing is still available.")
		return false
	reset_drawing_ink()
	root_mode = false
	selected_piece = int(result.piece)
	changed(true)
	return true


func drawing_can_switch_document() -> bool:
	if drawing_draft_model == m and drawing_draft != null and drawing_draft.get_used_rect().has_area():
		note.text = retouch_text("Guardá tu dibujo o salí de Dibujo antes de cambiar de proyecto.", "Save your drawing or leave Drawing before changing projects.")
		return false
	return true

	
## Experimental finishing tools. The regular canvas, project and exports ignore
## the transient preview until a user explicitly applies the generated layer.
const ExperimentalLightPanel = preload("res://experimental_light_panel.gd")
const ExperimentalLightDemoPath := "res://demo_luz_experimental.json"
var experimental_light_panel: Window
var experimental_light_owner
var experimental_light_hidden_owner
var experimental_light_options := {"assignments": {}, "strength": 1.0, "range": 5, "whole_cycle": false}
var experimental_light_position := Vector2.ZERO
var experimental_light_preview: ImageTexture
var experimental_light_frame := -1
var experimental_light_render_cycle := -1
var experimental_light_original := false
var experimental_light_drag := false
var experimental_light_drag_offset := Vector2.ZERO
var experimental_light_closed_grab := false
var experimental_light_closed_grab_start := Vector2.ZERO
var experimental_light_closed_moved := false
var experimental_light_closed_preview_cycle := -1
var experimental_light_preview_cache: Dictionary = {}
var experimental_light_editing := false
var experimental_light_recorded := false
var experimental_light_dirty := false
var experimental_light_queued := false

func experimental_light_visible() -> bool:
	return is_instance_valid(experimental_light_panel) and experimental_light_panel.visible and experimental_light_owner == m and workspace != 3

func experimental_light_hidden() -> bool:
	return experimental_light_hidden_owner == m

func experimental_light_toggle_visibility() -> void:
	experimental_light_hidden_owner = null if experimental_light_hidden() else m
	if is_instance_valid(experimental_light_panel):
		experimental_light_panel.set_sun_hidden(experimental_light_hidden())
	experimental_light_drag = false
	experimental_light_closed_grab = false
	cache.clear()
	update_view(false)
	experimental_light_refresh()

func experimental_light_preview_active() -> bool:
	if experimental_light_hidden():
		return false
	return experimental_light_visible() or (workspace != 3 and experimental_light_owner == m and experimental_light_closed_preview_cycle == int(m.p.get("number",-2)))

func experimental_light_demo_data() -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(ExperimentalLightDemoPath))
	return data if data is Dictionary else {}

func experimental_light_frame_options() -> Dictionary:
	var saved: Dictionary = m.experimental_light_saved_options(m.f)
	if not saved.get("assignments",{}).is_empty() or not (m.experimental_light_saved_position(m.f) is Vector2):
		return saved
	# Recover only missing recipes from the identical bundled rig, never guess
	# materials on arbitrary projects or write changes just by opening them.
	var demo := experimental_light_demo_data()
	if m.p.get("names") != demo.get("names") or m.p.get("png") != demo.get("png"):
		return saved
	var demo_entries: Dictionary = demo.get("experimental_light", {})
	var first: Dictionary = demo_entries.get("%d:0" % int(demo.get("number",0)), {})
	return first.get("recipe", {}).duplicate(true)

func experimental_light_load_frame() -> void:
	experimental_light_preview_cache.clear()
	experimental_light_owner = m
	var saved_pos = m.experimental_light_saved_position(m.f)
	experimental_light_position = saved_pos if saved_pos is Vector2 else Vector2(0.18*m.w(),0.24*m.h())
	experimental_light_options = {"assignments": {}, "strength": 1.0, "range": 5, "whole_cycle": false}
	experimental_light_options.merge(experimental_light_frame_options(),true)

func open_experimental_light() -> void:
	if lesson_guard() or m.p.is_empty():
		return
	if m.w()*m.h() > m.EXPERIMENTAL_LIGHT_PX:
		note.text = retouch_text("Este lienzo supera el límite de la prueba de luz.", "This canvas exceeds the experimental light limit.")
		return
	if not is_instance_valid(experimental_light_panel):
		experimental_light_panel = ExperimentalLightPanel.new()
		experimental_light_panel.hide()
		add_child(experimental_light_panel)
		experimental_light_panel.options_changed.connect(experimental_light_change)
		experimental_light_panel.confirm_requested.connect(experimental_light_apply)
		experimental_light_panel.cancel_requested.connect(experimental_light_cancel)
		experimental_light_panel.original_requested.connect(experimental_light_toggle_original)
		experimental_light_panel.retouch_requested.connect(experimental_light_start_retouch)
		experimental_light_panel.visibility_toggle_requested.connect(experimental_light_toggle_visibility)
	experimental_light_panel.set_english(languages.selected.get_slice("_",0)=="en")
	experimental_light_panel.set_sun_hidden(experimental_light_hidden())
	if not experimental_light_visible() and (not experimental_light_preview_active() or experimental_light_hidden()):
		experimental_light_load_frame()
	experimental_light_closed_preview_cycle = -1
	experimental_light_editor_reset()
	experimental_light_panel.set_pieces(PackedStringArray(m.p.names), experimental_light_options.get("assignments",{}),m.k)
	experimental_light_panel.update_options(experimental_light_options)
	experimental_light_panel.set_status(retouch_text("Elegí una pieza y un material. Después arrastrá el sol en el lienzo.", "Select a part and material, then drag the sun on the canvas."))
	experimental_light_panel.show_panel()
	if workspace != 1:
		stop_for_edit()
	experimental_light_refresh()

func experimental_light_editor_reset():
	experimental_light_closed_grab = false
	experimental_light_closed_moved = false
	experimental_light_drag = false
	experimental_light_recorded = false
	experimental_light_editing = false
	experimental_light_original = false

func experimental_light_change(options: Dictionary) -> void:
	experimental_light_preview_cache.clear()
	experimental_light_options.merge(options.duplicate(true),true)
	experimental_light_original = false
	experimental_light_editing = false
	experimental_light_queue()

func experimental_light_set_position(pos: Vector2) -> void:
	if pos != experimental_light_position:
		experimental_light_preview_cache.clear()
	experimental_light_position = pos
	experimental_light_queue()

func experimental_light_queue() -> void:
	if experimental_light_queued:
		return
	experimental_light_queued = true
	experimental_light_refresh.call_deferred()

func experimental_light_refresh() -> void:
	experimental_light_queued = false
	if not experimental_light_preview_active() or experimental_light_editing:
		return
	var key := Vector2i(int(m.p.number),m.f)
	if playing and experimental_light_preview_cache.has(key):
		experimental_light_preview = experimental_light_preview_cache[key]
		experimental_light_frame = m.f
		experimental_light_render_cycle = key.x
		board.queue_redraw()
		return
	var image: Image
	if experimental_light_original:
		image = m.render(m.f,false,true,-1,false)
	elif experimental_light_options.get("assignments",{}).is_empty():
		image = m.render(m.f)
	else:
		image = m.experimental_light_preview_frame(m.f,experimental_light_position,experimental_light_options)
	experimental_light_preview = ImageTexture.create_from_image(image)
	if playing:
		var limit := clampi(int(12000000.0 / maxi(1, 4*m.w()*m.h())), 1, 64)
		if experimental_light_preview_cache.size() >= limit:
			experimental_light_preview_cache.erase(experimental_light_preview_cache.keys()[0])
		experimental_light_preview_cache[key] = experimental_light_preview
	experimental_light_render_cycle = key.x
	experimental_light_frame = m.f
	board.queue_redraw()

func experimental_light_toggle_original():
	experimental_light_preview_cache.clear()
	experimental_light_original = not experimental_light_original
	experimental_light_editing = false
	experimental_light_refresh()

func experimental_light_cancel():
	experimental_light_preview_cache.clear()
	experimental_light_closed_preview_cycle = -1
	experimental_light_editor_reset()
	experimental_light_preview = null
	experimental_light_frame = -1
	if is_instance_valid(experimental_light_panel):
		experimental_light_panel.hide()
	board.queue_redraw()

func experimental_light_apply(options: Dictionary = {}) -> void:
	if not experimental_light_visible():
		return
	experimental_light_options.merge(options.duplicate(true),true)
	if experimental_light_options.get("assignments",{}).is_empty():
		experimental_light_panel.set_status(retouch_text("Asigná un material para volver a aplicar la luz.", "Assign a material to reapply the light."))
		return
	var result: String = m.experimental_light_bake(experimental_light_position,experimental_light_options)
	if result == "":
		experimental_light_editor_reset()
		experimental_light_preview = null
		experimental_light_panel.set_status(retouch_text("Aplicado. Deshacer recupera el estado anterior. Retocar acabado quita luz por píxel.", "Applied. Undo restores the previous state. Retouch finish removes light per pixel."))
		changed()
	elif result == "same":
		experimental_light_panel.set_status(retouch_text("No hay cambios para aplicar.", "There are no changes to apply."))
	else:
		experimental_light_panel.set_status(retouch_text("Demasiados píxeles para esta prueba. Probá un solo cuadro.", "Too many pixels for this test. Try a single frame."))

func experimental_light_start_retouch():
	if not experimental_light_visible() or m.experimental_light_entry(m.f).is_empty():
		if experimental_light_visible():
			experimental_light_panel.set_status(retouch_text("Primero aplicá un acabado en este cuadro.", "Apply a finish to this frame first."))
		return
	experimental_light_editing = true
	stop_for_edit()
	experimental_light_preview = null
	experimental_light_panel.set_status(retouch_text("Arrastrá sobre el brillo para quitarlo de esos píxeles. No modifica tu dibujo.", "Drag across the highlight to remove it. Your drawing stays unchanged."))
	board.queue_redraw()

func experimental_light_input(e) -> bool:
	if not experimental_light_visible():
		return experimental_light_closed_input(e)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			var was_drag := experimental_light_drag
			experimental_light_drag = false
			experimental_light_recorded = false
			return was_drag
		if experimental_light_hidden() or (not experimental_light_editing and not experimental_sun_hit(e.position,experimental_light_position)):
			return false
		board.grab_focus()
		if workspace != 1 or experimental_light_editing:
			stop_for_edit()
		experimental_light_drag = true
		experimental_light_recorded = false
		experimental_light_drag_offset = (e.position-offset)/zoom-experimental_light_position
		if not experimental_light_editing:
			return true # Merely selecting the sun must not move the light.
	elif not (e is InputEventMouseMotion and experimental_light_drag):
		return false
	elif not (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		experimental_light_drag = false
		experimental_light_recorded = false
		return false
	var point: Vector2 = (e.position-offset)/zoom
	if experimental_light_editing:
		if m.experimental_light_erase(m.f,Vector2i(point.floor()),not experimental_light_recorded):
			experimental_light_recorded = true
			changed()
	else:
		experimental_light_original = false
		experimental_light_set_position(point-experimental_light_drag_offset)
	return true

func experimental_light_closed_input(e) -> bool:
	if workspace == 3 or m.p.is_empty() or tutorial_step >= 0 or experimental_light_hidden():
		experimental_light_closed_grab = false
		return false
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			if not experimental_light_closed_grab:
				return false
			experimental_light_closed_grab = false
			if not experimental_light_closed_moved:
				open_experimental_light()
			return true
		var marker = experimental_light_canvas_sun()
		if not marker is Vector2 or not experimental_sun_hit(e.position,marker):
			return false
		if not experimental_light_preview_active():
			experimental_light_load_frame()
		experimental_light_closed_grab = true
		experimental_light_closed_moved = false
		experimental_light_closed_grab_start = e.position
		experimental_light_drag_offset = (e.position-offset)/zoom-marker
		return true
	if not e is InputEventMouseMotion or not experimental_light_closed_grab:
		return false
	if not (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		experimental_light_closed_grab = false
		return false
	if not experimental_light_closed_moved:
		if e.position.distance_squared_to(experimental_light_closed_grab_start) < 9.0:
			return true
		experimental_light_closed_moved = true
		experimental_light_closed_preview_cycle = int(m.p.number)
		experimental_light_original = false
		experimental_light_editing = false
		board.grab_focus()
		if workspace != 1:
			stop_for_edit()
	experimental_light_set_position((e.position-offset)/zoom-experimental_light_drag_offset)
	return true

func experimental_sun_hit(on_board: Vector2, where: Vector2) -> bool:
	var relative: Vector2 = on_board-(offset+where*zoom)
	return absf(relative.x)<=19.0 and absf(relative.y)<=19.0

func experimental_light_canvas_sun():
	if workspace == 3 or m.p.is_empty() or experimental_light_hidden():
		return null
	if experimental_light_preview_active() and not experimental_light_editing:
		return experimental_light_position
	return m.experimental_light_saved_position(m.f)

func draw_experimental_light_sun(sun_position: Vector2):
	var point: Vector2 = (offset + sun_position * zoom).round()
	var glyph := [".....o.....","..o..y..o..",".o..yyy..o.","...yyyyy...","..yyyyyyy..","oyyyyywyyyo","..yyyyyyy..","...yyyyy...",".o..yyy..o.","..o..y..o..",".....o....."]
	var colors := {"o":Color("#d38832"),"y":Color("#ffcb63"),"w":Color("#fff1b2")}
	for y in glyph.size():
		var row_pixels: String = glyph[y]
		for x in row_pixels.length():
			var c := row_pixels[x]
			if colors.has(c):
				board.draw_rect(Rect2(point+Vector2(x*3-16,y*3-16),Vector2(3,3)),colors[c])
