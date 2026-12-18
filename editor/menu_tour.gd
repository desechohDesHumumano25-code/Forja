extends Window
## A read-only tour of the top bar. Menu providers supply labels; their commands
## are never run. The little bar highlights the location of the current menu.

const IDS := ["Archivo", "Editar", "Ver", "Ventana", "Ajustes", "Ayuda", "Idioma"]
const EN := ["File", "Edit", "View", "Window", "Settings", "Help", "Language"]
const DESCRIPTIONS := [
	["Abrí o guardá proyectos, importá imágenes y exportá el resultado.", "Open or save projects, import images, and export your work."],
	["Encontrá el historial y los comandos que cambian piezas, poses o ciclos.", "Find history and actions that edit parts, poses, or cycles."],
	["Cambiá cómo ves el lienzo sin tocar el dibujo ni el PNG.", "Change how you see the canvas without editing drawing pixels or the PNG."],
	["Mostrá paneles, ajustá la distribución y elegí un tema.", "Show panels, change the layout, and choose a theme."],
	["Personalizá los controles y el funcionamiento del editor.", "Customize the editor controls and behavior."],
	["Encontrá la práctica, los atajos, la documentación y este recorrido.", "Find the practice lesson, keyboard shortcuts, documentation, and this tour."],
	["Elegí el idioma del editor.", "Choose the editor language."],
]
var host: Control
var step := 0
var pages: Array[Dictionary] = []
var nav: HFlowContainer
var heading: Label
var summary: Label
var readout: RichTextLabel
var prior: Button
var onward: Button
var exit_button: Button
var shortcut_button: Button
var previous_focus: Control


func words(es: String, en: String) -> String:
	return host.retouch_text(es, en)


func _ready() -> void:
	transient = true
	exclusive = true
	min_size = Vector2i(480, 325)
	close_requested.connect(finish)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","top","right","bottom"]:
		margin.add_theme_constant_override("margin_"+side, 12)
	var column := VBoxContainer.new()
	margin.add_child(column)
	nav = HFlowContainer.new()
	column.add_child(nav)
	heading = Label.new()
	heading.add_theme_font_size_override("font_size", 18)
	column.add_child(heading)
	summary = Label.new()
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(summary)
	column.add_child(HSeparator.new())
	readout = RichTextLabel.new()
	readout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	readout.selection_enabled = true
	column.add_child(readout)
	column.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	column.add_child(row)
	prior = Button.new()
	prior.pressed.connect(go.bind(-1))
	row.add_child(prior)
	onward = Button.new()
	onward.pressed.connect(go.bind(1))
	row.add_child(onward)
	shortcut_button = Button.new()
	shortcut_button.pressed.connect(open_keys)
	row.add_child(shortcut_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	exit_button = Button.new()
	exit_button.pressed.connect(finish)
	row.add_child(exit_button)
	for control in [heading, summary, readout, prior, onward, exit_button, shortcut_button]:
		control.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	visibility_changed.connect(restore_focus)


func menu_provider(id: String) -> MenuButton:
	if id == "Idioma":
		return host.language_button
	return host.menu_buttons.get(id) as MenuButton


func start() -> void:
	if visible:
		grab_focus()
		return
	pages.clear()
	for i in IDS.size():
		var button := menu_provider(IDS[i])
		if is_instance_valid(button) and button.has_meta("tour_entries"):
			pages.append({"ord":i,"button":button})
	if pages.is_empty():
		return
	# Keep the real left-to-right order, even when optional menus are present.
	pages.sort_custom(func(a, b): return a.button.get_index() < b.button.get_index())
	previous_focus = host.get_viewport().gui_get_focus_owner()
	title = words("Forja · Recorrido de menús", "Forja · Menu tour")
	step = 0
	show_page()
	popup_centered_clamped(Vector2i(590,455), .92)
	onward.grab_focus()


func show_page() -> void:
	for child in nav.get_children():
		nav.remove_child(child)
		child.queue_free()
	for i in pages.size():
		var label := Button.new()
		label.text = page_name(pages[i].ord)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.toggle_mode = true
		label.set_pressed_no_signal(i == step)
		label.pressed.connect(jump.bind(i))
		nav.add_child(label)
	var page := pages[step]
	var details: Array = DESCRIPTIONS[page.ord]
	heading.text = "%d / %d   ·   %s" % [step+1,pages.size(),page_name(page.ord)]
	summary.text = words(details[0],details[1])
	var provider = page.button.get_meta("tour_entries")
	var items: Array = provider.call() if provider is Callable else provider
	readout.text = words("Opciones de este menú (solo vista previa)", "Options in this menu (preview only)") + "\n\n" + list_labels(items)
	shortcut_button.visible = IDS[page.ord] == "Ajustes" and host.has_method("open_shortcut_settings")
	if shortcut_button.visible:
		readout.text += "\n\n" + words(
			"Ver y cambiar atajos\n1. Abrí Atajos de teclado: la lista muestra la tecla actual de cada acción.\n2. Para cambiar un atajo, pulsá el botón que muestra la tecla actual de la acción. Después presioná la combinación nueva. Si ya está ocupada, elegí otra.\n3. En la misma ventana podés restaurar los valores predeterminados.",
			"View and change shortcuts\n1. Open Keyboard shortcuts to see the current key for every action.\n2. To change a shortcut, press the button showing its current key. Then press the new combination. If it is already taken, choose another.\n3. You can restore the default bindings from the same window."
		)
	shortcut_button.text = words("Abrir atajos", "Open shortcuts")
	readout.scroll_to_line(0)
	prior.disabled = step == 0
	prior.text = words("Anterior", "Previous")
	onward.text = words("Terminar", "Done") if step == pages.size()-1 else words("Siguiente", "Next")
	exit_button.text = words("Cerrar", "Close")


func list_labels(items: Array, depth := 0) -> String:
	var lines := PackedStringArray()
	for entry in items:
		if entry.is_empty():
			lines.append("")
			continue
		# One translated line per item, even for nested menus; no input is forwarded.
		var label := tr(str(entry[0]))
		lines.append("    ".repeat(depth) + "•  " + label)
		if entry.size() > 1 and entry[1] is Array:
			lines.append(list_labels(entry[1], depth+1))
	return "\n".join(lines)


func page_name(ord: int) -> String:
	return words(IDS[ord], EN[ord])


func jump(target: int) -> void:
	step = clampi(target, 0, pages.size()-1)
	show_page()


func go(delta: int) -> void:
	if delta > 0 and step == pages.size()-1:
		finish()
	else:
		jump(step+delta)
		if delta > 0:
			onward.grab_focus()
		elif step > 0:
			prior.grab_focus()
		else:
			onward.grab_focus()


func _input(event: InputEvent) -> void:
	if not visible or event is not InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			set_input_as_handled()
			finish()
		KEY_LEFT:
			set_input_as_handled()
			go(-1)
		KEY_RIGHT:
			set_input_as_handled()
			go(1)


func open_keys() -> void:
	if host.has_method("open_shortcut_settings"):
		finish()
		host.call_deferred("open_shortcut_settings")


func finish() -> void:
	hide()


func restore_focus() -> void:
	if not visible and is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()
	previous_focus = null if not visible else previous_focus
