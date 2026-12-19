extends RefCounted
# Pure raster/selection helpers; stored edits use the existing current-frame paint layer.
const MAX_CHANGES := 8192

static func line_cells(a: Vector2i, b: Vector2i, bounds: Rect2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if a.x > b.x or (a.x == b.x and a.y > b.y):
		var tmp := a
		a = b
		b = tmp
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	for i in maxi(dx, -dy) + 1:
		if bounds.has_point(a):
			result.append(a)
		if a == b:
			break
		var e2 := err * 2
		if e2 >= dy:
			err += dy
			a.x += 1
		if e2 <= dx:
			err += dx
			a.y += sy
	return result


static func tip_rects(center: Vector2i, width: int, tip: int, bounds: Rect2i) -> Array[Rect2i]:
	var n := clampi(width,1,32)
	var stamp := Rect2i(center-Vector2i.ONE*int(n/2),Vector2i.ONE*n)
	var area := stamp.intersection(bounds)
	var result: Array[Rect2i] = []
	if not area.has_area():
		return result
	if tip == 0 or n == 1:
		result.append(area)
		return result
	if tip == 1:
		var middle := Vector2(stamp.get_center()) + (Vector2(.5,.5) if n%2==1 else Vector2.ZERO)
		var radius := float(n)*.5
		for y in range(area.position.y,area.end.y):
			var dy := float(y)+.5-middle.y
			var reach := sqrt(maxf(0.,radius*radius-dy*dy))
			var left := maxi(area.position.x,ceili(middle.x-reach-.5))
			var right := mini(area.end.x-1,floori(middle.x+reach-.5))
			if right>=left:
				result.append(Rect2i(left,y,right-left+1,1))
	else:
		for y in range(area.position.y,area.end.y):
			var x0 := area.position.x+posmod(y+area.position.x,2)
			for x in range(x0,area.end.x,2):
				result.append(Rect2i(x,y,1,1))
	return result


static func selection_rect(a: Vector2i, b: Vector2i) -> Rect2i:
	return Rect2i(a.min(b), (a-b).abs() + Vector2i.ONE)


const MAX_SELECTION := 262144
const MAX_VERTICES := 4096


static func lasso_cells(vertices: Array[Vector2i], bounds: Rect2i) -> Dictionary:
	if vertices.is_empty() or vertices.size() > MAX_VERTICES:
		return {}
	var mask := {}
	var extent := Rect2i(vertices[0], Vector2i.ONE)
	for i in vertices.size():
		var from := vertices[i]
		var to := vertices[(i + 1) % vertices.size()]
		extent = extent.expand(from + Vector2i.ONE).expand(from)
		# Include the stroke itself so that touching a pixel selects it.
		for point in line_cells(from, to, bounds):
			mask[point] = true
		if mask.size() > MAX_SELECTION:
			return {}
	if vertices.size() < 3:
		return mask
	extent = extent.intersection(bounds)
	# Even–odd fill at pixel centres. The half-open edge test counts shared
	# vertices once; concave polygons and self-crossings work as expected.
	var crossings: Dictionary = {}
	for i in vertices.size():
		var a := vertices[i]
		var b := vertices[(i + 1) % vertices.size()]
		if a.y == b.y:
			continue
		if a.y > b.y:
			var swap := a
			a = b
			b = swap
		var slope := float(b.x - a.x) / float(b.y - a.y)
		for y in range(maxi(a.y, extent.position.y), mini(b.y, extent.end.y)):
			if not crossings.has(y):
				crossings[y] = PackedFloat32Array()
			var row: PackedFloat32Array = crossings[y]
			row.append(float(a.x) + (y-a.y)*slope)
			crossings[y] = row
	for y in crossings:
		var row: PackedFloat32Array = crossings[y]
		row.sort()
		for i in range(0, row.size() - 1, 2):
			var first := maxi(extent.position.x, ceili(row[i]))
			var last := mini(extent.end.x - 1, floori(row[i+1]))
			for x in range(first, last + 1):
				mask[Vector2i(x,y)] = true
			if mask.size() > MAX_SELECTION:
				return {}
	return mask


static func protected_cells(m) -> Dictionary:
	var protected := {}
	var row: Array = m.p.frames[m.f]
	for key in m.p.get("exact_attachments", {}):
		var child := int(key)
		var link: Dictionary = m.get_exact_attachment(child)
		for part in [[child,link.grip],[link.parent,link.socket]]:
			var plan: Dictionary = m.raster(row, part[0])
			protected[plan.base + m._raster_texel(plan, part[1])] = true
	# Painting on either endpoint disables previous pixel moves, so fail closed.
	for entry in m.p.get("frame_retouch", {}).get(str(m.f), {}).get("moves", []):
		var plan: Dictionary = m.raster(row, int(entry[0]))
		protected[plan.base + m._raster_texel(plan, Vector2i(entry[1],entry[2]))] = true
		protected[Vector2i(entry[3],entry[4])] = true
	return protected


static func selected_ink(image: Image, rect: Rect2i, mask: Dictionary = {}) -> Dictionary:
	var from := {}
	var bounds := Rect2i(Vector2i.ZERO, image.get_size())
	if mask.is_empty():
		if not rect.has_area() or rect.get_area() > MAX_SELECTION or not bounds.encloses(rect):
			return {}
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var point := Vector2i(x,y)
				var ink := image.get_pixelv(point)
				if ink.a > 0:
					from[point] = ink
	else:
		if mask.size() > MAX_SELECTION:
			return {}
		for point in mask:
			if not point is Vector2i or not bounds.has_point(point):
				return {}
			var ink := image.get_pixelv(point)
			if ink.a > 0:
				from[point] = ink
	return from


static func shifted_ink(image: Image, from: Dictionary, shift: Vector2i, drawing_layer: Dictionary = {}) -> Dictionary:
	if shift == Vector2i.ZERO:
		return {}
	var bounds := Rect2i(Vector2i.ZERO, image.get_size())
	var result := {}
	for point in from:
		var dst: Vector2i = point + shift
		if not bounds.has_point(dst):
			return {}
		if not from.has(dst) and image.get_pixelv(dst).a > 0:
			# Allow replacing ink drawn on this frame, not silently covering rig pixels.
			var painted := Color.html(str(drawing_layer.get("%d,%d" % [dst.x, dst.y], "00000000")))
			if painted.a == 0:
				return {}
		result[point] = Color(0,0,0,0)
	for point in from:
		result[point + shift] = from[point]
	return result if result.size() <= MAX_SELECTION else {}


static func moved_cells(image: Image, rect: Rect2i, shift: Vector2i, mask: Dictionary = {}) -> Dictionary:
	return shifted_ink(image, selected_ink(image, rect, mask), shift)


static func apply(m, changes: Dictionary, reference: Image, max_changes: int = MAX_CHANGES) -> String:
	if changes.is_empty() or changes.size() > max_changes:
		return "empty"
	var protected := protected_cells(m)
	var edits := {}
	var bounds := Rect2i(Vector2i.ZERO, reference.get_size())
	for pixel in changes:
		if not bounds.has_point(pixel):
			return "bounds"
		if protected.has(pixel):
			return "protected"
		var ink: Color = changes[pixel]
		if reference.get_pixelv(pixel).to_rgba32() != ink.to_rgba32():
			edits[pixel] = ink
	if edits.is_empty():
		return "empty"
	m.record()
	for pixel in edits:
		m.paint(pixel.x, pixel.y, edits[pixel])
	return ""
