extends Control
## Tutorial-only spotlight. It highlights the real cycle selector, not a copy.

const DIM_SHADER = """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture: hint_screen_texture, filter_nearest, repeat_disable;
uniform vec4 focus_rect;
void fragment() {
  vec2 p = UV;
  bool inside = p.x >= focus_rect.x && p.y >= focus_rect.y &&
    p.x <= focus_rect.z && p.y <= focus_rect.w;
  vec3 frame = texture(screen_texture, SCREEN_UV).rgb;
  float gray = dot(frame, vec3(0.2126, 0.7152, 0.0722));
  COLOR = inside ? vec4(0.0) : vec4(vec3(gray) * 0.44, 1.0);
}
"""

var selector: Control
var highlight := Rect2()
var dim_size := Vector2.ZERO
var card: PanelContainer
var title: Label
var copy: Label
var okay: Button
var dim: ColorRect
var dim_material: ShaderMaterial

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 240
	hide()
	set_process(false)
	dim_material = ShaderMaterial.new()
	dim_material.shader = Shader.new()
	dim_material.shader.code = DIM_SHADER
	dim = ColorRect.new()
	add_child(dim)
	dim.show_behind_parent = true
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.material = dim_material
	card = PanelContainer.new()
	add_child(card)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#20252b")
	style.border_color = Color("#f7c97e")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		style.set_content_margin(side,14)
	card.add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	card.add_child(column)
	title = Label.new()
	title.add_theme_color_override("font_color",Color("#ffe0a4"))
	title.add_theme_font_size_override("font_size",16)
	column.add_child(title)
	copy = Label.new()
	copy.custom_minimum_size.x = 298
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_theme_color_override("font_color",Color("#f1f2f3"))
	column.add_child(copy)
	okay = Button.new()
	okay.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	okay.pressed.connect(dismiss)
	column.add_child(okay)
	for node in [title,copy,okay]:
		node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

func present(target: Control, english: bool) -> void:
	selector = target
	if not is_instance_valid(selector) or not selector.is_visible_in_tree():
		return
	title.text = "Two animations added" if english else "Dos animaciones añadidas"
	copy.text = (
		"Idle and Walk are already in Keys. Select one from the list to review, play or edit it." if english else
		"Reposo y Caminata ya están en Claves. Elegí una en el desplegable para revisarla, reproducirla o editarla."
	)
	okay.text = "Got it" if english else "Entendido"
	show()
	set_process(true)
	_update_position()
	okay.grab_focus()

func dismiss() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	if is_instance_valid(okay):
		okay.release_focus()

func filter_event(event: InputEvent) -> bool:
	if not visible:
		return false
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			dismiss()
			get_viewport().set_input_as_handled()
		# Suppress shortcut dispatch here, but leave GUI focus and Enter for the card.
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_instance_valid(selector) and selector.get_global_rect().has_point(event.position):
			dismiss()
	return true

func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO,size).has_point(point) and not highlight.has_point(point)

func _process(_delta: float) -> void:
	_update_position()

func _update_position() -> void:
	if not is_instance_valid(selector) or not selector.is_visible_in_tree() or size.x < 1 or size.y < 1:
		dismiss()
		return
	var bounds := selector.get_global_rect()
	var inverse_canvas := get_global_transform_with_canvas().affine_inverse()
	var area := Rect2(inverse_canvas * bounds.position, bounds.size).grow(4.0)
	var target_size := card.get_combined_minimum_size()
	var x := clampf(area.get_center().x - target_size.x * 0.5, 14.0, maxf(14.0,size.x - target_size.x - 14.0))
	var y := area.position.y - target_size.y - 48.0
	if y < 14.0:
		y = area.end.y + 48.0
	var position_next := Vector2(x,clampf(y,14.0,maxf(14.0,size.y - target_size.y - 14.0)))
	if area != highlight or size != dim_size:
		dim_material.set_shader_parameter("focus_rect",Vector4(area.position.x/size.x,area.position.y/size.y,area.end.x/size.x,area.end.y/size.y))
		dim_size = size
	if area != highlight or card.position != position_next or card.size != target_size:
		highlight = area
		card.position = position_next
		card.size = target_size
		queue_redraw()

func _draw() -> void:
	if not highlight.has_area() or not is_instance_valid(card):
		return
	var color := Color("#ffd594")
	draw_rect(highlight,color,false,2.0,true)
	var above := card.position.y < highlight.position.y
	var card_rect := card.get_rect()
	var x := highlight.get_center().x
	var start := Vector2(clampf(x,card_rect.position.x+12.0,card_rect.end.x-12.0),card_rect.end.y if above else card_rect.position.y)
	var tip := Vector2(x, highlight.position.y-3.0 if above else highlight.end.y+3.0)
	draw_line(start,tip,color,3.0,true)
	var direction := 1.0 if above else -1.0
	draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-7,-10*direction),tip+Vector2(7,-10*direction)]),color)
