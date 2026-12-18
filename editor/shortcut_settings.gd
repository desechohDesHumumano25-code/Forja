extends Window

const Book = preload("res://shortcut_book.gd")
const GROUP_ES := ["Herramientas","Edición y archivos","Animación","Interfaz","Navegación y RIG"]
const GROUP_EN := ["Tools","Editing and files","Animation","Interface","Navigation and Rig"]

var owner_ui: Node
var key_bindings: RefCounted
var english := false
var capture_id := ""
var actions: Dictionary = {}
var group_labels: Dictionary = {}
var info: Label
var pending: Label
var search: LineEdit
var list: VBoxContainer

func present() -> void:
	title = say("Ajustes · Atajos de teclado","Settings · Keyboard shortcuts")
	popup_centered_clamped(Vector2i(750,655),0.94)
	search.grab_focus()

func say(es: String, en: String) -> String:
	return en if english else es

func _ready() -> void:
	min_size = Vector2i(400,330)
	transient = true
	exclusive = true
	close_requested.connect(queue_free)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,14)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation",8)
	margin.add_child(page)
	search = LineEdit.new()
	search.name = "ShortcutSearch"
	search.placeholder_text = say("Buscar acción…","Search actions…")
	search.clear_button_enabled = true
	search.text_changed.connect(filter_actions)
	page.add_child(search)
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = say("Elegí una acción y pulsá la combinación nueva. Los cambios se guardan solos.","Select an action and press a new key combination. Changes are saved automatically.")
	page.add_child(info)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for category in GROUP_ES.size():
		var section := Label.new()
		section.text = GROUP_EN[category] if english else GROUP_ES[category]
		section.add_theme_font_size_override("font_size",16)
		group_labels[category] = section
		list.add_child(section)
		for action in key_bindings.rows:
			if action.group != category:
				continue
			var bar := HBoxContainer.new()
			list.add_child(bar)
			var name_label := Label.new()
			name_label.text = action.en if english else action.es
			name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.add_child(name_label)
			var button := Button.new()
			button.name = "Shortcut_" + action.id
			button.custom_minimum_size.x = 151
			button.pressed.connect(begin_capture.bind(action.id))
			bar.add_child(button)
			actions[action.id] = {"bar":bar,"key":button,"label":name_label,"group":category}
	pending = Label.new()
	pending.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(pending)
	var footer := HBoxContainer.new()
	page.add_child(footer)
	var reset := Button.new()
	reset.text = say("Restablecer todos","Reset all")
	footer.add_child(reset)
	reset.pressed.connect(confirm_reset)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	var close := Button.new()
	close.text = say("Cerrar","Close")
	close.pressed.connect(queue_free)
	footer.add_child(close)
	sync_labels()

func begin_capture(id: String) -> void:
	if not actions.has(id):
		return
	capture_id = id
	pending.text = say("Pulsá el atajo nuevo para «%s». Esc cancela.","Press a new shortcut for “%s”. Esc cancels.") % actions[id].label.text
	sync_labels()

func _input(event: InputEvent) -> void:
	if visible and get_last_exclusive_window() == self:
		capture(event)

func capture(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		set_input_as_handled()
		if capture_id.is_empty():
			queue_free()
		else:
			capture_id = ""
			pending.text = say("Cambio cancelado.","Change cancelled.")
			sync_labels()
		return
	if capture_id.is_empty():
		return
	set_input_as_handled()
	if event.keycode in [KEY_CTRL,KEY_ALT,KEY_SHIFT,KEY_META]:
		return
	var value := Book.chord(event)
	var problem: String = key_bindings.conflict(capture_id,value)
	if problem == "@reserved":
		pending.text = say("Esa tecla está reservada. Probá otra.","That key is reserved. Try another.")
		return
	if not problem.is_empty():
		pending.text = say("Ese atajo ya corresponde a «%s». Probá otro.","That shortcut already belongs to “%s”. Try another.") % actions[problem].label.text
		return
	if not key_bindings.set_binding(capture_id,value):
		pending.text = say("No se pudo guardar el cambio.","Could not save the change.")
		return
	pending.text = say("Atajo guardado: %s","Shortcut saved: %s") % key_bindings.label(capture_id)
	capture_id = ""
	sync_labels()
	owner_ui.refresh_shortcuts()

func sync_labels() -> void:
	for id in actions:
		actions[id].key.text = say("Pulsá una tecla…","Press a key…") if capture_id == id else key_bindings.label(id)
		actions[id].key.accessibility_name = actions[id].label.text + " · " + actions[id].key.text

func filter_actions(pattern: String) -> void:
	var query := pattern.strip_edges().to_lower()
	var shown: Dictionary = {}
	for id in actions:
		var action: Dictionary = actions[id]
		action.bar.visible = query.is_empty() or query in action.label.text.to_lower() or query in key_bindings.label(id).to_lower()
		if action.bar.visible:
			shown[action.group] = true
	for group in group_labels:
		group_labels[group].visible = shown.has(group)

func confirm_reset() -> void:
	var prompt := ConfirmationDialog.new()
	add_child(prompt)
	prompt.dialog_text = say("¿Volver a los atajos de fábrica?","Restore the default shortcuts?")
	prompt.confirmed.connect(func():
		if key_bindings.reset_all():
			capture_id = ""
			sync_labels()
			owner_ui.refresh_shortcuts()
			pending.text = say("Atajos de fábrica restaurados.","Default shortcuts restored.")
		else:
			pending.text = say("No se pudo guardar el cambio.","Could not save the change.")
		prompt.queue_free()
	)
	prompt.canceled.connect(prompt.queue_free)
	prompt.popup_centered()
