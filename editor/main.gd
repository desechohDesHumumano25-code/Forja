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
	return workspace == 1 and not baked.button_pressed and not checks.effects.button_pressed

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
	b.tooltip_text = tr(caption) + "    ·    " + tr(shortcut)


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
		"Cambiar": "Ctrl+Shift+I",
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
		"Cambiar": "Reemplazar la pieza por un PNG",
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
	var d = AcceptDialog.new()
	add_child(d)
	d.title = "Atajos de Forja"
	d.dialog_text = "Herramientas     G / W  mover     R  girar     P  pivote     I  IK     V  vista\nH  cuadrícula     C  centro     F  reflejar pieza     Shift+F  oeste     Q / E  giro de 1°     Flechas  lienzo 1 px / RIG navegar    Enter  plegar o abrir rama\n\nTiempo     Espacio  reproducir o pausar     J / L  cuadro anterior o siguiente\n, / .  avanzar de a un cuadro     Inicio  encuadrar     K  crear clave     Supr  quitar\nClic en número o 1–9 y Supr  borrar claves del cuadro completo    Esc  cancelar\nA  cuadro anterior superpuesto     B  bucle     Shift+D  pasar de 8 a 40 y volver\n\nArchivo     Ctrl+O  abrir     Ctrl+S  guardar     Ctrl+Shift+S  guardar como\nCtrl+E  exportar     Ctrl+Shift+E  exportar cuadro     Ctrl+I  agregar PNG\n\nEdición     Ctrl+Z  deshacer     Ctrl+Y o Ctrl+Shift+Z  rehacer\nCtrl+C / V  sprite en RIG o Retoque, pose al animar     Ctrl+Shift+C / V  copiar o pegar canal\n\nPaneles     Alt+1 a Alt+6  abrir o cerrar secciones     Tab  paneles    Shift+Tab  laterales    F6/F7/F8  RIG/propiedades/claves\nD  capas   F5  recargar   Ctrl+B  poses   N/U  pincel y goma\nF4  ciclos     F3  retoque     F2  renombrar pieza     Ctrl+F  buscar pieza     T  tema     F1  ayuda     Esc  salir del campo de edición"
	d.confirmed.connect(d.queue_free)
	d.close_requested.connect(d.queue_free)
	d.popup_centered()


func save_project():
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
	note.text = tr("Herramienta   ·   ") + tr(mode.get_item_text(i))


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


const WORKSPACES = ["Retoque", "Animación", "Edición por cuadro", "Revisión"]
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


func build_dropdown(host, caption, entries):
	var button = MenuButton.new()
	button.text = caption
	button.focus_mode = FOCUS_NONE
	button.flat = true
	put(host, button)
	menu_buttons[caption] = button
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
				popup.add_submenu_node_item(pair[0], child)
				var options = pair[1]
				for option in options:
					child.add_item(option[0])
				child.index_pressed.connect(func(idx): options[idx][1].call_deferred())
			else:
				popup.add_item(pair[0])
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
		["Importar PNG    Ctrl+I", choose.bind("add")], ["Importar plancha", choose.bind("sheet")],
		["Exportar cuadro PNG    Ctrl+Shift+E", choose.bind("png")], ["Exportar    Ctrl+E", begin_review.bind("export")],
		[], ["Carpeta MCP    Ctrl+M", trigger.bind("Carpeta MCP")]]


func open_recent(path):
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
	for entry in translated_tips:
		entry[0].tooltip_text = tr(entry[1]) + "    ·    " + tr(entry[2])
	for pair in numeric_labels:
		pair[0].text = tr(pair[1]) + "  ↔"
	for i in sections.size():
		var b = sections[i]
		var cap = tr(b.get_meta("title"))
		b.text = ("−   " if b.button_pressed else "+   ") + cap
		b.tooltip_text = cap + "    ·    Alt+" + str(i+1)
	for i in gizmo_buttons.size():
		gizmo_buttons[i].tooltip_text = tr("Mostrar u ocultar ") + tr(gizmo_buttons[i].text).to_lower()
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
	dialog.dialog_text = tr("Forja v0.9.8 Beta · por ") + AUTHOR + tr("\nAnimación 2D por piezas · GNU GPL v3.0")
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
	build_dropdown(header, "Ver", [["Alternar guías",toggle_gizmos],["Cuadrícula de píxeles    H", toggle_grid],["Centro    C",func(): center_toggle.button_pressed = not center_toggle.button_pressed],
		["Círculo",func(): gizmo_buttons[0].button_pressed = not circle],["Ejes",func(): gizmo_buttons[1].button_pressed = not axes],
		["Vista 1:1",toggle_native],["Acercar    +",magnify.bind(1.25)],["Alejar    −",magnify.bind(0.8)],["Encuadrar    Inicio",fit]])
	build_dropdown(header, "Ventana", window_entries)
	build_dropdown(header, "Ayuda", [["Tutorial", start_lesson], ["Atajos    F1",help_keys], ["Documentación",show_docs], ["Acerca de Forja",about_forja]])
	language_button = build_dropdown(header, languages.selected.to_upper(), language_entries)
	language_button.tooltip_text = "Idioma / Language"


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
	var shown = [[true,true,false],[true,true,true],[false,false,true],[false,false,true]][id]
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
		if state.shown[i]:
			state.sizes[i] = [rig_split,prop_split,divider][i].split_offset
	var current_scroll = [bones.get_scroll().y,inspector_scroll.scroll_vertical,track_scroll.scroll_vertical,time_scroll.value]
	for i in 4:
		if state.shown[mini(i,2)]:
			state.scroll[i] = current_scroll[i]


func save_layout():
	if not layout_ready or tutorial_step >= 0:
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
	for i in 3:
		var dock = docks()[i]
		var owner = get_viewport().gui_get_focus_owner()
		if not shown[i] and owner and (owner == dock or dock.is_ancestor_of(owner)):
			board.grab_focus()
		dock.visible = shown[i]
		edges[i].visible = not shown[i]
	if not shown[2]:
		scrub_frames = false
		stop_time_pan()
		start_key = Vector2i(-1,-1)


func toggle_panel(index):
	remember_layout()
	var shown = docks().map(func(d): return d.visible)
	shown[index] = not shown[index]
	set_visibility(shown)
	if shown[index]:
		[rig_split,prop_split,divider][index].split_offset = layouts[workspace].sizes[index]
	elif not get_viewport().gui_get_focus_owner():
		board.grab_focus()


func toggle_panels(sides_only = false):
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
	if remember:
		remember_layout()
	parts_canvas.finish_stroke()
	finish_dab()
	dock_parts()
	stop_for_edit()
	drag.clear()
	parts_canvas.choose(parts_canvas.tool)
	workspace = id
	set_assembly(id == 0)
	for i in workspace_tabs.size():
		workspace_tabs[i].set_pressed_no_signal(id == i)
	tool_row.size_flags_horizontal = SIZE_EXPAND_FILL if id < 2 else SIZE_SHRINK_BEGIN
	for b in tool_row.get_children():
		b.custom_minimum_size.x = 80 if id >= 2 else 0
		b.visible = (id == 1 or (id == 0 and b.get_meta("mode") != 3) or (id in [2,3] and b.get_meta("mode") == 4))
	frame_entry.visible = id == 2
	frame_tools.visible = id == 2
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


func open_swatches():
	var pop = PopupPanel.new()
	add_child(pop)
	var grid = GridContainer.new()
	pop.add_child(grid)
	grid.columns = 10
	for rgb in m.p.palette:
		var color = Color8(int(rgb[0]),int(rgb[1]),int(rgb[2]))
		var swatch = Button.new()
		swatch.custom_minimum_size = Vector2(25,25)
		var fill = StyleBoxFlat.new()
		fill.bg_color = color
		swatch.add_theme_stylebox_override("normal",fill)
		swatch.add_theme_stylebox_override("hover",fill)
		swatch.tooltip_text = "#" + color.to_html(false)
		swatch.pressed.connect(func():
			brush.color = color
			select_mode(6)
			pop.hide()
		)
		grid.add_child(swatch)
	if grid.get_child_count() == 0:
		btn(grid,"Cargar GPL",func():
			pop.hide()
			choose.call_deferred("gpl")
		)
	pop.popup_hide.connect(pop.queue_free)
	pop.popup_centered()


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
	var glyph = {"Guardar":"save", "Exportar":"export", "Revisar":"review", "+ Ciclo":"cycle", "Reproducir":"play"}.get(text)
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
	if playing or not drag.is_empty() or cache_warm >= m.n() or m.w() * m.h() * m.n() > 2000000:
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
var tutorial_step = -1
var saved_session = {}
var lesson_messages = [
	"Abrí Torso con la flecha del árbol. Ahí están la cabeza y las extremidades.",
	"Seleccioná Cabeza. La fila correspondiente se ilumina en la línea de tiempo.",
	"En la fila Cabeza, elegí el cuadro 5. El cuadro 1 ya tiene la pose inicial.",
	"Incliná la cabeza. Mantené E hasta llegar a 12° o escribí 12 en Giro y pulsá Enter.",
	"Pulsá Espacio. Las poses intermedias hacen que la cabeza baje y vuelva a subir.",
	"¡Primer ciclo listo! Guardá una copia si querés conservarlo. Volver restaura tu proyecto."
]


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


func start_lesson():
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
	lesson_count.text = "1 MIN   ·   %d / 5    " % mini(5, tutorial_step + 1)
	lesson_label.text = lesson_messages[tutorial_step]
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
		lesson_prompt()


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
		tab.tooltip_text = ["Editar articulaciones y PNG original · F3", "Animar con claves", "Pintar solo el cuadro actual · N / U", "Previsualizar el ciclo y revisar la hoja"][i]
		workspace_tabs.append(tab)
	put(header, Control.new(), true)
	btn(header, "Guardar", save_project).text = ""
	btn(header, "Exportar", begin_review.bind("export"), true)
	tutorial_bar(root)
	var tools = panel(root, false)
	var transport = HBoxContainer.new()
	play_button = btn(transport, "Reproducir", toggle)
	play_button.custom_minimum_size.x = 110
	btn(transport, "<", step_frame.bind(-1))
	btn(transport, ">", step_frame.bind(1))
	frame_label.add_theme_font_override("font", skin.MONO)
	put(transport, frame_label)
	frame_label.custom_minimum_size.x = 76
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
			"Mover   G",
			"Girar   R",
			"Pivote   P",
			"IK   I",
			"Vista   V",
			"Orden Z   D",
			"Pincel   N",
			"Goma   U"
		]
	)
	mode.theme_type_variation = "ActiveMode"
	mode.tooltip_text = "G Mover · R Girar · D Profundidad · P Pivote · I IK · V Vista · N Pincel · U Goma"
	mode.item_selected.connect(select_mode)
	put(tools, tool_row, true)
	tools.move_child(tool_row, 0)
	for i in [0, 1, 5, 2, 3, 4]:
		var item = Button.new()
		item.icon = icons[["move","rotate","pivot","ik","review","layers"][i]]
		item.add_theme_constant_override("icon_max_width", 15)
		item.text = ["Mover G", "Girar R", "Pivote P", "IK I", "Vista V", "Orden Z D"][i]
		item.tooltip_text = [
			"Mover    ·    G / W",
			"Girar    ·    R",
			"Mover el pivote    ·    P",
			"Cinemática inversa    ·    I",
			"Desplazar la vista    ·    V",
			"Orden Z · D · arrastrá verticalmente o usá ↑ ↓"
		][i]
		item.focus_mode = FOCUS_NONE
		item.toggle_mode = true
		item.button_pressed = i == 0
		item.pressed.connect(select_mode.bind(i))
		put(tool_row, item, true)
		item.theme_type_variation = "Tool"
		tools_group.append(item)
		item.set_meta("mode", i)
	resized.connect(compact_tools)
	compact_tools()
	for i in 8:
		mode.get_popup().set_item_tooltip(i, mode.get_item_text(i))
	cycles.tooltip_text = "Cargar el ciclo seleccionado    ·    Ctrl+Alt+O"
	scale_png.tooltip_text = "Escala del PNG de entrada    ·    Agregar con Ctrl+I"
	baked.text = "1×"
	baked.toggle_mode = true
	baked.focus_mode = FOCUS_NONE
	baked.tooltip_text = "Vista 1× · Ver píxeles finales en vez de movimiento continuo"
	baked.toggled.connect(func(on):
		if not on: checks.effects.button_pressed = false
		update_view()
	)
	put(tools,baked)
	btn(tools, "−", magnify.bind(0.8))
	btn(tools, "+", magnify.bind(1.25))
	btn(tools, "Encuadrar", fit)
	divider = VSplitContainer.new()
	put(root, divider)
	divider.size_flags_vertical = SIZE_EXPAND_FILL
	divider.split_offset = -48
	var body = row(divider)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.size_flags_stretch_ratio = 2.9
	var rig_edge = btn(body, "»", toggle_panel.bind(0))
	rig_edge.tooltip_text = "Mostrar RIG · F6"
	rig_edge.size_flags_vertical = SIZE_EXPAND_FILL
	put(body, rig_split, true)
	var prop_edge = btn(body, "«", toggle_panel.bind(1))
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
	var key_edge = btn(root, "⌃   Claves   F8", toggle_panel.bind(2))
	key_edge.tooltip_text = "Mostrar claves · F8"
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
		var paint_tool = btn(entry, "Pincel · N" if i == 6 else "Goma · U", select_mode.bind(i))
		paint_tool.tooltip_text = "Retocar solo el cuadro actual" if i == 6 else "Borrar píxeles del cuadro actual"
		paint_tool.theme_type_variation = "Tool"
		paint_tool.toggle_mode = true
		paint_tool.set_meta("mode", i)
		tools_group.append(paint_tool)
	frame_tools = put(tools, HBoxContainer.new())
	tools.move_child(frame_tools, 1)
	frame_tools.hide()
	var edit_row = row(frame_tools)
	brush.color = Color("09090b")
	brush.custom_minimum_size.x = 40
	put(edit_row, brush, true)
	frame_size = size_input(edit_row)
	btn(edit_row, "Esc", select_mode.bind(0))
	dropper = btn(frame_tools, "Cuentagotas", func(): sampling = dropper.button_pressed)
	dropper.toggle_mode = true
	dropper.tooltip_text = "Tomar un color del lienzo sin modificar el cuadro"
	btn(frame_tools, "Paleta", open_swatches)
	btn(frame_tools, "Limpiar cuadro", clear_paint).tooltip_text = "Borrar únicamente los retoques del cuadro actual"
	var tree_top = row(left)
	tree_top.add_theme_constant_override("separation", 3)
	heading(tree_top, "RIG")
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
	btn(tree_top, "«", toggle_panel.bind(0)).tooltip_text = "Ocultar RIG · F6"
	bones.button_clicked.connect(toggle_bone_button)
	bones.item_selected.connect(on_tree_select)
	bones.item_collapsed.connect(on_fold)
	init_rig_menu()
	var r = row(left)
	btn(r, "+ PNG", choose.bind("add")).text = "+ PNG"
	btn(r,"Plancha",choose.bind("sheet")).tooltip_text="Importar plancha PNG · separar por transparencia"
	btn(r, "Cambiar", choose.bind("replace"))
	btn(r, "Quitar pieza", remove_piece).text = "−"
	r = row(left)
	txt(r, "Escala PNG", muted)
	menu(r, scale_png, ["1×", "2×", "3×", "4×"])
	scale_png.select(0)
	btn(r,"1:1",toggle_native).tooltip_text="Vista flotante a resolución nativa"
	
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
	board.resized.connect(fit)

	rig_split.split_offset = 269
	build_parts(mid)
	build_review()
	side_panel = VBoxContainer.new()
	side_panel.custom_minimum_size.x = 235
	put(prop_split, side_panel)
	var prop_title = panel(side_panel, false)
	heading(prop_title, "PROPIEDADES")
	put(prop_title, Control.new(), true)
	btn(prop_title, "»", toggle_panel.bind(1)).tooltip_text = "Ocultar propiedades · F7"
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
	heading(bar, "CLAVES")
	menu(bar, cycles, [])
	btn(bar,"✎",rename_cycle).tooltip_text = "Editar nombre y número del ciclo seleccionado"
	btn(bar, "Cargar ciclo", load_clip).text = "Cargar"
	btn(bar, "+ Ciclo", show_library.bind(true), true).tooltip_text = "Crear un ciclo personalizado o usar una plantilla"
	btn(bar, "+ Clave", set_key.bind(true))
	btn(bar, "Quitar", set_key.bind(false))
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
	btn(bar, "⌄", toggle_panel.bind(2)).tooltip_text = "Ocultar claves · F8"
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
	txt(foot, "G  mover    R  girar    F  reflejar    J / L  cuadro    Tab  paneles    F1  atajos", muted, 12)
	m.demo()
	if FileAccess.file_exists(autosave_path):
		var a = JSON.parse_string(FileAccess.get_file_as_string(autosave_path))
		if m.install(a):
			note.text = "Sesión recuperada"
	link_path = ProjectSettings.globalize_path("user://")
	configure_bridge()
	rebuild_ui()
	init_layout()
	for field in [project_label,bones,piece,cycles,parent_menu,clip_name,clip_list,row_edit,parts_caption]:
		field.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	rig_popup.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	board.grab_focus()
	fit.call_deferred()
	if not FileAccess.file_exists("user://welcome-v1"):
		write_text("user://welcome-v1", "1")
		start_lesson.call_deferred()


func rebuild_ui():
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
	if selected_column != m.f or playing or assembly:
		selected_column = -1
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
	for key in ["z", "px", "py", "angle", "scale"]:
		nums[key].editable = not root_mode
	checks.flip.disabled = root_mode
	rotation_choice.disabled = root_mode
	rotation_choice.select(int(m.p.rotation_modes[m.k]))
	nums.scale.value = m.p.scales[m.k]
	checks.seams.button_pressed = m.p.seams
	frame_label.text = (" F%d / %d" if m.n() < 100 else "%d/%d") % [m.f + 1, m.n()]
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
	progress_lesson()


func texture_for(j):
	if not cache.has(j):
		if cache.size() >= maxi(2, int(12000000 / (m.w() * m.h()))):
			cache.clear()
		cache[j] = ImageTexture.create_from_image(m.render(j, true, checks.effects.button_pressed))
	return cache[j]


func fit():
	if m.p.is_empty():
		return
	zoom = maxf(0.12, minf((board.size.x - 32) / m.w(), (board.size.y - 48) / m.h()))
	if zoom >= 1:
		zoom = floor(zoom)
	offset = ((board.size - Vector2(m.w(), m.h()) * zoom) / 2).floor()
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
	board.draw_rect(area, skin.colors.paper)
	board.draw_rect(area, skin.colors.edge, false, 1)
	if continuous():
		if checks.ghost.button_pressed and not playing:
			live_view.draw(board,m,posmod(m.f-1,m.n()),area,zoom,.22,skin.colors.paper)
		live_view.draw(board,m,m.f,area,zoom,1.,skin.colors.paper)
	else:
		if workspace != 3 and checks.ghost.button_pressed and ghost and not playing:
			board.draw_texture_rect(ghost, area, false, Color(1, 1, 1, 0.22))
		board.draw_texture_rect(part_preview if assembly and part_preview else board_texture, area, false)
	if grid_visible():
		draw_pixel_grid(area)
	if center_toggle.button_pressed and workspace != 3 and not playing:
		draw_center_guides(area)
	draw_rig_box()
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
var circle = true
var axes = true
var center_toggle = Button.new()
var grid_toggle = Button.new()
var gizmo_eye = Button.new()
var gizmo_buttons = []
var saved_gizmos = [true, true, true, false]
var root_mode = false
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
		"move": '<path d="M2 9H16M9 2V16M6 5L9 2L12 5M6 13L9 16L12 13M5 6L2 9L5 12M13 6L16 9L13 12"/>',
		"rotate": '<path d="M15 9a6 6 0 1 1-2-4M9 5H14V1"/>',
		"pivot": '<circle cx="9" cy="9" r="5"/><circle cx="9" cy="9" r="1"/><path d="M9 1V4M9 14V17M1 9H4M14 9H17"/>',
		"ik": '<circle cx="4" cy="14" r="2"/><circle cx="14" cy="4" r="2"/><path d="M5 12L7 6L12 5"/>',
		"layers": '<path d="M2 6L9 2L16 6L9 10ZM2 10L9 14L16 10M2 13L9 17L16 13"/>',
		"play": '<path d="M5 3L15 9L5 15Z"/>',
		"pause": '<path d="M6 3V15M12 3V15" stroke-width="3"/>',
		"save": '<path d="M2 2H12L16 6V16H2ZM5 2V7H12V2M5 16V10H13V16"/>',
		"export": '<path d="M9 12V2M4 7L9 2L14 7M2 11V16H16V11"/>',
		"review": '<circle cx="7" cy="7" r="5"/><path d="M11 11L16 16"/>',
		"cycle": '<path d="M15 7A6 6 0 1 0 14 13M15 2V7H10"/>',
		"eye": '<path d="M1 9Q9 -2 17 9Q9 20 1 9Z"/><circle cx="9" cy="9" r="2.4"/>',
		"branches": '<path d="M9 2V8M3 13V8H15V13"/><circle cx="3" cy="15" r="1.5"/><circle cx="15" cy="15" r="1.5"/>',
		"link": '<path d="M7 6L10 3A3.5 3.5 0 0 1 15 8L12 11M6 7L3 10A3.5 3.5 0 0 0 8 15L11 12M6 12L12 6"/>',
		"off": '<path d="M2 2L16 16"/>',
		"free": '<path d="M10 4L12 2Q16 1 16 6L14 8M8 14L6 16Q2 17 2 12L4 10M6 3L7 6M11 12L12 15"/>'
	}
	paths["off"] += paths.eye
	for key in paths:
		var pic = Image.new()
		(
			pic
			. load_svg_from_string(
				(
					'<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18"><g stroke="white" stroke-width="1.6" stroke-linecap="round" fill="none">'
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
		tip = tr("Oculta por un antecesor. Desanclá esta pieza para manejar su ojo por separado.")
	node.set_button(0, 0, icons.off if hidden else icons.eye)
	node.set_button_color(0, 0, gold if hidden and not inherited else muted)
	node.set_button_disabled(0, 0, inherited)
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
		if m.inherits_hidden(i):
			return
		if not m.hidden.erase(i):
			m.hidden[i] = m.HIDE_BRANCH
		sync_eyes()
		note.text = m.p.names[i] + (tr(" · Oculta en el editor") if m.hidden.has(i) else tr(" · Visible en el editor"))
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


func reload_project():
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
	b.button_pressed = true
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
		m.pose()[3] = m.depth_order(before, m.k, -dy)
		m.mark(m.k)
	elif turn:
		m.pose()[2] = wrapf(m.pose()[2] + turn, -180, 180)
		m.mark(m.k,before)
	else:
		move_selection(before, Vector2(dx, dy))
	changed()


func choose_piece(i, add = false):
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
	if not m.p.paint.has(str(m.f)):
		return
	m.record()
	m.p.paint.erase(str(m.f))
	changed()


func canvas_input(e):
	if sampling and e is InputEventMouseButton and e.pressed and e.button_index == 1:
		var pixel = Vector2i(((e.position - offset) / zoom).floor())
		if Rect2i(0,0,m.w(),m.h()).has_point(pixel):
			var color = m.render(m.f, true, checks.effects.button_pressed).get_pixelv(pixel)
			if color.a > 0:
				brush.color = color
				select_mode(6)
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
		if e.shift_pressed and e.button_index == 1 and id >= 0 and op < 6:
			choose_piece(id, true)
			update_view(false)
			return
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
		drag = {
			"op": op,
			"start": e.position,
			"off": offset,
			"before": m.p.frames[m.f].duplicate(true),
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
		if not drag.recorded:
			if delta.length() < 1:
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
			var z = clampi(int(drag.pose[3] - round(delta.y / 6.)), -999, 999)
			if z != drag.pose[3]:
				var trial = drag.before.duplicate(true)
				var direction = signi(z - int(drag.pose[3]))
				trial[m.k][3] = z - direction
				z = m.depth_order(trial, m.k, direction)
			m.pose()[3] = z
			m.mark(m.k)
		else:
			if drag.op == 8:
				delta.y = 0
			if drag.op == 9:
				delta.x = 0
			var d = (delta / zoom).round() if assembly else delta / zoom
			if root_mode:
				m.p.origin = [drag.root[0] + d.x * (-1 if m.p.west else 1), drag.root[1] + d.y]
			else:
				move_selection(drag.before, d - drag.prev if assembly else d)
				drag.prev = d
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


func _input(e):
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
	if assembly and parts_canvas.has_focus() and parts_canvas.transform_key(e):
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
	if focus == bones and e.keycode in [KEY_SPACE, KEY_J, KEY_L, KEY_COMMA, KEY_PERIOD, KEY_Q, KEY_E, KEY_K, KEY_DELETE, KEY_G, KEY_W, KEY_P, KEY_R, KEY_N, KEY_U, KEY_I, KEY_V, KEY_D, KEY_F]:
		bones.release_focus()
	var id = ""
	if e.keycode == KEY_ESCAPE and sampling:
		sampling = false
		dropper.set_pressed_no_signal(false)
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
					KEY_I: "Cambiar",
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
	elif e.keycode in [KEY_G, KEY_W, KEY_R, KEY_P, KEY_I, KEY_V]:
		select_mode({KEY_G: 0, KEY_W: 0, KEY_R: 1, KEY_P: 2, KEY_I: 3, KEY_V: 4}[e.keycode])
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
	parts_canvas.finish_stroke()
	finish_dab()
	reset_selection()
	var prev_size = Vector2i(m.w(), m.h())
	m.undo(back)
	changed(true)
	if prev_size != Vector2i(m.w(), m.h()):
		fit()


func set_key(flag):
	if not flag and selected_column == m.f:
		clear_column()
		return
	if root_mode:
		return
	m.record()
	m.p.keys[m.f][m.k] = flag
	m.rebuild(m.k)
	changed()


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


func load_clip():
	if lesson_guard():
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
		note.text = "Arrastrá los hijos a Root u otro padre antes de eliminar"


func confirm(s, callback):
	var d = ConfirmationDialog.new()
	add_child(d)
	d.dialog_text = tr(s) + tr(" Se reemplazará la sesión actual.")
	d.confirmed.connect(callback)
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	d.popup_centered()


func reset_demo():
	if lesson_guard():
		return
	reset_selection()
	current_path = ""
	m.demo()
	changed(true)
	fit()


func blank():
	if lesson_guard():
		return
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
	if m.hidden.is_empty():
		for i in m.images.size():
			m.hidden[i] = m.HIDE_BRANCH
	else:
		m.hidden.clear()
	rebuild_ui()


func paint_tools(host, canvas):
	var bar = row(host)
	var pen = btn(bar, "Pincel", func(): pass)
	var rubber = btn(bar, "Goma", func(): pass)
	canvas.set_meta("pen", pen)
	canvas.set_meta("rubber", rubber)
	var group = ButtonGroup.new()
	for b in [pen, rubber]:
		b.toggle_mode = true
		b.button_group = group
	pen.button_pressed = true
	pen.tooltip_text = "Pintar un píxel o arrastrar para trazar"
	rubber.tooltip_text = "Volver transparentes los píxeles del trazo"
	pen.pressed.connect(func(): canvas.erase = false)
	rubber.pressed.connect(func(): canvas.erase = true)
	var picker = ColorPickerButton.new()
	picker.color = canvas.ink
	picker.edit_alpha = false
	picker.custom_minimum_size.x = 38
	picker.tooltip_text = "Elegir color · clic derecho en la imagen para tomar una muestra"
	put(bar, picker, true)
	picker.color_changed.connect(func(c): canvas.ink = c)
	canvas.sampled.connect(
		func(c):
			if c.a > 0:
				picker.color = c
				canvas.ink = c
				pen.button_pressed = true
				canvas.erase = false
	)
	btn(bar, "Ajustar", canvas.fit).tooltip_text = "Centrar la imagen y ajustar zoom"
	if canvas == parts_canvas:
		var actions = row(host)
		var select = btn(actions,"Selección",func(): canvas.choose(1); canvas.grab_focus())
		var frame = btn(actions,"Lienzo",func(): canvas.choose(2); canvas.grab_focus())
		for button in [select,frame]:
			button.toggle_mode = true
			button.button_group = group
		select.tooltip_text = "Arrastrá para seleccionar, mover o estirar. Ctrl+D duplica. Enter confirma y Esc cancela."
		frame.tooltip_text = "Arrastrá un borde para ajustar el lienzo. Shift permite recortar píxeles pintados."
		pen.pressed.connect(canvas.choose.bind(0))
		rubber.pressed.connect(canvas.choose.bind(0))
		btn(actions,"✓",canvas.accept_transform).tooltip_text = "Confirmar · Enter"
		btn(actions,"×",func(): canvas.choose(canvas.tool)).tooltip_text = "Cancelar · Esc"
	var sizes = row(host)
	txt(sizes, "Brocha", muted, 12)
	var width = size_input(sizes)
	width.value_changed.connect(canvas.set_width)
	canvas.width_changed.connect(width.set_value_no_signal)
	if canvas == parts_canvas:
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
	parts_canvas.stroke_ended.connect(commit_piece)
	var hint = txt(box, "El retoque de la pieza se aplica a todos los ciclos.", mint, 13)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func commit_piece():
	if painted_model != m or painted_index < 0 or painted_index >= m.images.size():
		return
	m.invalidate_art()
	m.p.png[painted_index] = (
		"data:image/png;base64," + Marshalls.raw_to_base64(m.images[painted_index].save_png_to_buffer())
	)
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
	# Assembly moves selected bind points and their connected descendants.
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
	return label if label is String and not label.strip_edges().is_empty() else "Root"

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
		rig_popup.add_item(item)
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
	bones.drop_mode_flags = Tree.DROP_MODE_ON_ITEM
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
	var end = (depth + 1) * bones.get_theme_constant("item_margin") + label_width + 12
	return -1 if pos.x > end else item.get_metadata(0)


func rig_can_drop(pos, data):
	if (
		not data is Dictionary
		or data.get("forja_bone", -1) != rig_source
		or rig_source < 0
		or rig_source >= m.images.size()
	):
		return false
	var parent = rig_target(pos)
	if parent < -1:
		note.text = before_drag_note
		return false
	note.text = m.p.names[rig_source] + " → " + (root_label() if parent == -1 else m.p.names[parent])
	bones.drop_mode_flags = Tree.DROP_MODE_DISABLED if parent == -1 else Tree.DROP_MODE_ON_ITEM
	if parent == m.p.rig[rig_source][0]:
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
	var parent = rig_target(pos)
	select_bone(rig_source)
	reparent_part(parent + 1)
	if parent == -1:
		note.text = m.p.names[m.k] + tr(" · Sin padre (Root)")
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
	add_child(floating)
	parts_panel.reparent(floating, false)
	parts_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detached_button.text = "Acoplar"
	floating.popup_centered()
	parts_canvas.fit.call_deferred()


func floating_input(e):
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	if e.keycode == KEY_ESCAPE:
		switch_parts.call_deferred()
	elif e.ctrl_pressed and e.keycode in [KEY_Z, KEY_Y]:
		undo(e.keycode == KEY_Z and not e.shift_pressed)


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

var native_win:Window
var native_pic:TextureRect

func toggle_native():
	if is_instance_valid(native_win):
		native_win.visible=not native_win.visible
	else:
		native_win=Window.new()
		native_win.visible=false
		native_win.force_native=true
		native_win.always_on_top=true
		native_win.unresizable=true
		native_win.close_requested.connect(native_win.hide)
		add_child(native_win)
		native_pic=TextureRect.new()
		native_pic.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		native_pic.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
		native_win.add_child(native_pic)
		native_pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		native_win.visible=true
	sync_native()

func sync_native():
	if not is_instance_valid(native_win) or not native_win.visible:return
	var dim=Vector2i(m.w(),m.h())
	if native_win.size!=dim:
		native_win.size=dim
	native_win.title="1:1  ·  %d × %d"%[dim.x,dim.y]
	native_pic.texture=texture_for(m.f) if continuous() else board_texture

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
		note.text=tr("Plancha inválida o mayor a 4 megapíxeles")
		return
	var parts=islands(image,256,true)
	if parts.is_empty():
		note.text=tr("Plancha vacía o demasiado compleja. Probá con menos de 256 piezas.")
		return
	var popup=ConfirmationDialog.new()
	popup.title=tr("Plancha · marcá las piezas a importar")
	add_child(popup)
	var sc=ScrollContainer.new()
	var host=VBoxContainer.new()
	popup.add_child(host)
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
		temp.unlocked = m.unlocked
		temp.k = m.k
		temp.f = m.f
		replace_art(temp,image,shift)
		part_preview = ImageTexture.create_from_image(temp.render(m.f,true,checks.effects.button_pressed))
	board.queue_redraw()

func replace_art(model,image,shift):
	var i = model.k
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
