extends RefCounted
const UI = preload("res://fonts/Inter_400Regular.ttf")
const BOLD = preload("res://fonts/Inter_700Bold.ttf")
const MONO = preload("res://fonts/DejaVuSansMono.ttf")
var colors = {}
var radius = 6


func box(key, pad = 6, line = ""):
	var b = StyleBoxFlat.new()
	b.bg_color = colors[key]
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(pad)
	if line != "":
		b.set_border_width_all(1)
		b.border_color = colors[line]
	return b


func surface(fill, edge, strength, pad):
	var style = box(fill, pad, edge)
	style.border_color = colors[fill].lerp(colors[edge], strength)
	return style


func build(data):
	colors.clear()
	for key in data:
		if key != "radius":
			colors[key] = Color(data[key])
	radius = int(data.radius)
	var t = Theme.new()
	t.default_font = UI
	t.default_font_size = 13
	for control in [
		"Label",
		"Button",
		"LineEdit",
		"CheckButton",
		"ItemList",
		"OptionButton",
		"PopupMenu",
		"Tree",
		"TooltipLabel",
		"RichTextLabel",
		"TabBar"
	]:
		for prop in [
			"font_color",
			"font_hover_color",
			"font_focus_color",
			"font_pressed_color",
			"font_selected_color",
			"font_hover_pressed_color"
		]:
			t.set_color(prop, control, colors.text)
		t.set_color("font_disabled_color", control, colors.muted)
		t.set_color("font_placeholder_color", control, colors.muted)
		t.set_color("caret_color", control, colors.accent)
		t.set_color("selection_color", control, colors.select)
		t.set_color("icon_normal_color", control, colors.text)
		t.set_color("icon_hover_color", control, colors.text)
		t.set_color("icon_pressed_color", control, colors.text)
	# Shared resources are built once per theme change.
	var normal = surface("control", "border", .52, 6)
	var hover = surface("hover", "accent", .55, 6)
	var pressed = surface("select", "accent", 1.0, 6)
	var disabled = surface("panel", "border", .45, 6)
	for control in ["Button", "OptionButton", "CheckButton"]:
		t.set_constant("h_separation", control, 4)
		t.set_stylebox("normal", control, normal if control != "CheckButton" else box("panel", 6))
		t.set_stylebox("hover", control, hover)
		t.set_stylebox("pressed", control, pressed)
		t.set_stylebox("hover_pressed", control, pressed)
		t.set_stylebox("disabled", control, disabled)
		t.set_color("icon_disabled_color", control, colors.muted)
		t.set_stylebox("focus", control, StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", surface("panel", "border", .4, 8))
	t.set_stylebox("panel", "PopupPanel", box("panel", 5, "border"))
	t.set_stylebox("separator", "VSeparator", box("border", 0))
	t.set_constant("separation", "VSeparator", 1)
	t.set_type_variation("Receipt", "Label")
	t.set_stylebox("normal", "Receipt", surface("select", "mint", .7, 4))
	t.set_color("font_color", "Receipt", colors.mint)
	t.set_font("font", "Receipt", BOLD)
	t.set_stylebox("panel", "Panel", box("panel", 8))
	t.set_stylebox("panel", "PopupMenu", box("panel", 6, "border"))
	t.set_stylebox("panel", "TooltipPanel", box("panel", 9, "border"))
	t.set_stylebox("hover", "PopupMenu", box("select", 5))
	t.set_constant("v_separation", "PopupMenu", 9)
	t.set_stylebox("normal", "LineEdit", box("field", 6, "border"))
	t.set_stylebox("focus", "LineEdit", box("field", 6, "accent"))
	t.set_stylebox("panel", "ItemList", box("panel", 1))
	t.set_stylebox("panel", "Tree", box("panel", 1))
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	t.set_color("guide_color", "Tree", colors.border)
	t.set_color("children_hl_line_color", "Tree", colors.accent)
	t.set_color("relationship_line_color", "Tree", colors.border)
	t.set_color("arrow_color", "Tree", colors.text)
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus", "hovered"]:
		t.set_stylebox(state, "Tree", box("hover" if state == "hovered" else "select", 3))
	for prop in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		t.set_stylebox(prop, "ItemList", box("select", 3))
	t.set_stylebox("hovered", "ItemList", box("hover", 3))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	for control in ["HScrollBar", "VScrollBar"]:
		t.set_stylebox("scroll", control, box("panel", 5))
		for prop in ["grabber", "grabber_pressed", "grabber_highlight"]:
			t.set_stylebox(prop, control, box("border" if prop == "grabber" else "muted", 5))
	var primary = surface("primary", "bright", .7, 7)
	var bright = surface("bright", "primary", .7, 7)
	var down = surface("primary", "ink", .6, 7)
	var active = surface("primary", "bright", .85, 6)
	for variation in ["Primary", "Fold", "Tool"]:
		t.set_type_variation(variation, "Button")
		t.set_font("font", variation, BOLD)
		t.set_stylebox("disabled", variation, disabled)
		t.set_color("font_disabled_color", variation, colors.muted)
		t.set_color("icon_disabled_color", variation, colors.muted)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var is_down = state in ["pressed", "hover_pressed"]
			var style = hover if state == "hover" else normal
			if variation == "Primary":
				style = down if is_down else (bright if state == "hover" else primary)
			elif is_down:
				style = active if variation == "Tool" else pressed
			t.set_stylebox(state, variation, style)
			var ink = variation == "Primary" or (variation == "Tool" and is_down)
			var color = colors.ink if ink else colors.text
			t.set_color("font_color" if state == "normal" else "font_" + state + "_color", variation, color)
			t.set_color("icon_" + state + "_color", variation, color)
		t.set_color("font_focus_color", variation, colors.ink if variation == "Primary" else colors.text)
	t.set_type_variation("PanelHandle", "Button")
	t.set_font("font", "PanelHandle", BOLD)
	t.set_font_size("font_size", "PanelHandle", 15)
	t.set_stylebox("normal", "PanelHandle", surface("control", "accent", .64, 6))
	t.set_stylebox("hover", "PanelHandle", surface("hover", "accent", .90, 6))
	t.set_type_variation("ViewButton", "Button")
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var compact = t.get_stylebox(state, "Button").duplicate()
		compact.content_margin_left = 4
		compact.content_margin_right = 4
		t.set_stylebox(state, "ViewButton", compact)
	t.set_type_variation("ActiveMode", "OptionButton")
	t.set_stylebox("normal", "ActiveMode", pressed)
	t.set_color("font_color", "ActiveMode", colors.accent)
	t.set_constant("separation", "HSplitContainer", 10)
	t.set_stylebox("split_bar_background", "HSplitContainer", surface("base", "border", .3, 0))
	var grip = Image.create(6, 24, false, Image.FORMAT_RGBA8)
	for y in [3, 11, 19]:
		grip.fill_rect(Rect2i(1, y, 4, 3), colors.muted)
	t.set_icon("grabber", "HSplitContainer", ImageTexture.create_from_image(grip))
	t.set_type_variation("Workspace", "Button")
	var tab = box("control", 7, "accent")
	tab.set_border_width_all(0)
	tab.border_width_bottom = 2
	tab.corner_radius_bottom_left = 0
	tab.corner_radius_bottom_right = 0
	t.set_stylebox("normal", "Workspace", box("panel", 7))
	t.set_stylebox("hover", "Workspace", box("hover", 7))
	t.set_stylebox("pressed", "Workspace", tab)
	t.set_stylebox("hover_pressed", "Workspace", tab)
	t.set_color("font_pressed_color", "Workspace", colors.accent)
	t.set_color("font_hover_pressed_color", "Workspace", colors.accent)
	t.set_constant("separation", "VSplitContainer", 10)
	t.set_stylebox("split_bar_background", "VSplitContainer", surface("base", "border", .3, 0))
	grip.rotate_90(CLOCKWISE)
	t.set_icon("grabber", "VSplitContainer", ImageTexture.create_from_image(grip))
	return t
