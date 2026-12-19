extends Window

## Inspector no exclusivo: el lienzo del editor conserva su entrada.
## No lee, cambia ni guarda el modelo. El host aplica y confirma por separado.
signal options_changed(options: Dictionary)
signal original_requested
signal confirm_requested(options: Dictionary)
signal cancel_requested
signal retouch_requested
signal visibility_toggle_requested

var _options := {"piece_index": -1, "material": "neutral", "assignments": {}, "strength": 0.65, "range": 5.0, "whole_cycle": false}
var _pieces := PackedStringArray()
const MATERIAL_IDS := ["neutral", "glass", "cloth", "leather", "metal", "wood"]
var _materials := PackedStringArray(["Neutro", "Vidrio", "Tela", "Cuero", "Metal", "Madera"])
var _updating := false
var _english := false
var _sun_hidden := false
var _sun_visibility: Button
var _translated_controls: Array[Control] = []
var _whole_cycle: CheckBox
var _default_material_labels := true
var _status_text := ""
var _piece: OptionButton
var _material: OptionButton
var _strength: SpinBox
var _reach: SpinBox
var _apply: Button
var _status: Label

func _ready() -> void:
	title = "Luz experimental"
	size = Vector2i(420, 365)
	min_size = Vector2i(400, 365)
	transient = true
	exclusive = false
	wrap_controls = false
	close_requested.connect(_cancel)

	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	var box := VBoxContainer.new()
	margin.add_child(box)
	box.add_theme_constant_override("separation", 7)
	var warning := Label.new()
	_localize(warning, "Experimental · prueba primero en una copia. La vista previa no modifica el original.", "Experimental · test on a copy first. Preview leaves your original unchanged.")
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(warning)

	var fields := GridContainer.new()
	fields.columns = 2
	box.add_child(fields)
	fields.add_theme_constant_override("h_separation", 12)
	fields.add_theme_constant_override("v_separation", 4)
	_piece = OptionButton.new()
	_piece.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_piece.fit_to_longest_item = false
	_field(fields, "Pieza", "Part", _piece)
	_material = OptionButton.new()
	_field(fields, "Material", "Material", _material)
	_strength = SpinBox.new()
	_strength.max_value = 200
	_strength.step = 1
	_strength.suffix = "%"
	_field(fields, "Fuerza", "Strength", _strength)
	_reach = SpinBox.new()
	_reach.min_value = 1
	_reach.max_value = 11
	_reach.step = 1
	_reach.suffix = "px"
	_field(fields, "Alcance", "Range", _reach)

	var scope := HBoxContainer.new()
	box.add_child(scope)
	_whole_cycle = CheckBox.new()
	_localize(_whole_cycle, "Aplicar al ciclo", "Apply to cycle")
	scope.add_child(_whole_cycle)
	_whole_cycle.toggled.connect(func(on: bool):
		if not _updating:
			_options["whole_cycle"] = on
			options_changed.emit(get_options())
	)
	_button(scope, "Retocar acabado", "Touch up finish", func(): retouch_requested.emit())

	var view_row := HBoxContainer.new()
	box.add_child(view_row)
	_sun_visibility = Button.new()
	_sun_visibility.name = "SunVisibilityButton"
	_sun_visibility.pressed.connect(func(): visibility_toggle_requested.emit())
	view_row.add_child(_sun_visibility)

	_status = Label.new()
	_status.clip_text = true
	box.add_child(_status)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	_button(actions, "Abrir original / control", "Open original / control", func(): original_requested.emit())
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	_button(actions, "Cancelar", "Cancel", _cancel)
	_apply = _button(actions, "Aplicar", "Apply", func(): confirm_requested.emit(_options.duplicate(true)))

	_piece.item_selected.connect(_choose_piece)
	_material.item_selected.connect(_choose_material)
	_strength.value_changed.connect(func(value: float): _set_option("strength", value / 100.0))
	_reach.value_changed.connect(func(value: float): _set_option("range", value))
	set_english(_english)

func _field(parent: GridContainer, caption: String, en: String, field: Control) -> void:
	var label := Label.new()
	_localize(label, caption, en)
	label.set_meta("field", field)
	parent.add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.accessibility_name = caption
	parent.add_child(field)

func _button(parent: Container, caption: String, en: String, call: Callable) -> Button:
	var button := Button.new()
	_localize(button, caption, en)
	button.pressed.connect(call)
	parent.add_child(button)
	return button

func _localize(control: Control, es: String, en: String) -> void:
	control.set_meta("es", es)
	control.set_meta("en", en)
	_translated_controls.append(control)

func set_english(enabled: bool) -> void:
	_english = enabled
	title = "Experimental light" if enabled else "Luz experimental"
	for control in _translated_controls:
		var label := str(control.get_meta("en" if enabled else "es"))
		control.set("text", label)
		if control.has_meta("field"):
			control.get_meta("field").accessibility_name = label
	if _default_material_labels:
		_materials = PackedStringArray(["Neutral", "Glass", "Cloth", "Leather", "Metal", "Wood"] if enabled else ["Neutro", "Vidrio", "Tela", "Cuero", "Metal", "Madera"])
	_sync()
	set_sun_hidden(_sun_hidden)

func set_sun_hidden(hidden: bool) -> void:
	_sun_hidden = hidden
	if not is_instance_valid(_sun_visibility):
		return
	if _english:
		_sun_visibility.text = "Show sun and highlights" if hidden else "Hide sun and highlights"
		_sun_visibility.tooltip_text = "Changes the canvas view only. Does not remove applied lighting."
	else:
		_sun_visibility.text = "Mostrar sol y brillo" if hidden else "Ocultar sol y brillo"
		_sun_visibility.tooltip_text = "Solo cambia la vista del lienzo. No borra la luz aplicada."

func show_panel() -> void:
	if not visible:
		# Center only on first show so a later call doesn't move the inspector.
		if not has_meta("placed"):
			set_meta("placed", true)
			popup_centered()
		else:
			show()

func set_materials(labels: PackedStringArray) -> void:
	if labels.size() != MATERIAL_IDS.size():
		return
	_default_material_labels = false
	_materials = labels.duplicate()
	_sync()

func set_pieces(names: PackedStringArray, assignments: Dictionary = {}, selected_index: int = -1) -> void:
	_pieces = names.duplicate()
	_options["assignments"] = assignments.duplicate(true)
	_options["piece_index"] = selected_index
	_sync()

func set_status(text: String) -> void:
	_status_text = text
	if is_instance_valid(_status):
		_status.text = _status_text
		_status.tooltip_text = _status_text

func update_options(options: Dictionary) -> void:
	for key in ["piece_index", "material", "assignments", "strength", "range", "whole_cycle"]:
		if options.has(key):
			var value = options[key]
			_options[key] = value.duplicate(true) if value is Dictionary else value
	if options.has("material") and not options.has("assignments"):
		var piece_index := int(_options["piece_index"])
		if piece_index >= 0 and str(options["material"]) in MATERIAL_IDS:
			_options["assignments"].erase(str(piece_index))
			_options["assignments"][piece_index] = str(options["material"])
	_sync()

func get_options() -> Dictionary:
	return _options.duplicate(true)

func _cancel() -> void:
	hide()
	cancel_requested.emit()

func _set_option(key: String, value: float) -> void:
	if not _updating:
		_options[key] = value
		options_changed.emit(get_options())

func _choose_piece(index: int) -> void:
	if _updating:
		return
	_options["piece_index"] = index
	_sync()
	options_changed.emit(get_options())

func _choose_material(index: int) -> void:
	if _updating or int(_options["piece_index"]) < 0:
		return
	var piece_index := int(_options["piece_index"])
	_options["assignments"].erase(str(piece_index))
	_options["assignments"][piece_index] = MATERIAL_IDS[index]
	_options["material"] = MATERIAL_IDS[index]
	options_changed.emit(get_options())

func _sync() -> void:
	if not is_instance_valid(_piece):
		return
	_updating = true
	_piece.clear()
	_material.clear()
	for label in _pieces:
		_piece.add_item(label)
	for label in _materials:
		_material.add_item(label)
	var piece_index := int(_options["piece_index"])
	if piece_index < 0 or piece_index >= _pieces.size():
		piece_index = -1
	_options["piece_index"] = piece_index
	_piece.disabled = _pieces.is_empty()
	_piece.select(piece_index)
	_material.disabled = piece_index < 0
	var assignments: Dictionary = _options["assignments"]
	var material_id := str(assignments.get(piece_index, assignments.get(str(piece_index), "neutral")))
	var material_index := maxi(0, MATERIAL_IDS.find(material_id))
	_options["material"] = MATERIAL_IDS[material_index]
	_material.select(material_index)
	_options["strength"] = clampf(float(_options["strength"]), 0.0, 2.0)
	_options["range"] = clampf(float(_options["range"]), 1.0, 11.0)
	_strength.set_value_no_signal(float(_options["strength"]) * 100.0)
	_reach.set_value_no_signal(float(_options["range"]))
	_options["whole_cycle"] = bool(_options["whole_cycle"])
	_whole_cycle.set_pressed_no_signal(_options["whole_cycle"])
	set_status(_status_text)
	_updating = false
