extends Window
## Native-pixel preview. A borderless client avoids OS caption minimum widths.

var picture: TextureRect
var matte: ColorRect
var source_size := Vector2i.ZERO
var has_position := false

func _ready() -> void:
	matte = ColorRect.new()
	matte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(matte)
	matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture = TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	close_requested.connect(hide)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		set_input_as_handled()
		hide()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			set_input_as_handled()
			hide()
		elif event.button_index == MOUSE_BUTTON_LEFT and DisplayServer.get_name() != "headless" and not is_embedded():
			set_input_as_handled()
			start_drag()

static func clamp_preview_position(p: Vector2i, extent: Vector2i, region: Rect2i) -> Vector2i:
	return p.clamp(region.position, region.position.max(region.end - extent))

func refresh(texture: Texture2D, paper: Color, owner_window: Window) -> void:
	if texture == null or not is_instance_valid(picture):
		return
	var extent := Vector2i(texture.get_size())
	var changed := source_size != extent
	source_size = extent
	picture.texture = texture
	matte.color = paper
	if changed or not visible:
		size = extent
		title = "1:1  ·  %d × %d" % [extent.x, extent.y]
	if DisplayServer.get_name() == "headless":
		return
	if not has_position or changed or not visible:
		var usable := DisplayServer.screen_get_usable_rect(owner_window.current_screen)
		var candidate := position
		if not has_position:
			# Place within Forja's bounds, not at desktop coordinate (0, 0).
			var parent_origin := Vector2i(owner_window.get_screen_transform() * Vector2.ZERO)
			var parent_extent := Vector2i(owner_window.get_visible_rect().size)
			candidate = parent_origin + Vector2i(maxi(16,parent_extent.x - extent.x - 22), 96)
		position = clamp_preview_position(candidate, extent, usable)
		has_position = true
