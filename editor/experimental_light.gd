extends RefCounted
## CPU renderer, matching the approved PNG adjustable mockup.
## Does not mutate the source. Coordinates are original canvas pixels, not UI.
const MAX_SIDE := 1024
const MAX_PIXELS := 262144
const MATERIALS := ["neutral", "glass", "cloth", "leather", "metal", "wood"]

static func supports(source: Image) -> bool:
	if source == null or source.is_empty():
		return false
	var size := source.get_size()
	return size.x <= MAX_SIDE and size.y <= MAX_SIDE and size.x * size.y <= MAX_PIXELS

static func _alpha(data: PackedByteArray, w: int, h: int, x: int, y: int) -> float:
	if x < 0 or x >= w or y < 0 or y >= h:
		return 0.0
	return data[(y * w + x) * 4 + 3] / 255.0

static func _quant(value: float, count: float) -> float:
	return roundf(clampf(value, 0.0, 1.0) * count) / count

static func shade(source: Image, light: Vector2, material: String, strength: float, reach: int) -> Image:
	if source == null:
		return null
	if material == "neutral" or not MATERIALS.has(material) or not supports(source) or not light.is_finite():
		return source.duplicate()
	var src := source
	if src.get_format() != Image.FORMAT_RGBA8:
		src = source.duplicate()
		src.convert(Image.FORMAT_RGBA8)
	var data := src.get_data()
	var out := data.duplicate()
	var w := source.get_width()
	var h := source.get_height()
	var count := w * h
	var area := src.get_used_rect()
	var limit := float(maxi(w, h)) * 1.15
	var field := PackedFloat32Array()
	var radial := PackedFloat32Array()
	var boundary := PackedByteArray()
	field.resize(count)
	boundary.resize(count)
	radial.resize(count)
	var occupied := PackedInt32Array()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var j := y * w + x
			if data[j * 4 + 3] == 0:
				continue
			occupied.append(j)
			var delta := light - Vector2(x + 0.5, y + 0.5)
			var d := delta.length()
			var amp := _quant(1.0 - d / limit, 8)
			radial[j] = amp
			var l := _alpha(data, w, h, x - 1, y)
			var r := _alpha(data, w, h, x + 1, y)
			var t := _alpha(data, w, h, x, y - 1)
			var b := _alpha(data, w, h, x, y + 1)
			if l == 0.0 or r == 0.0 or t == 0.0 or b == 0.0:
				boundary[j] = 1
				var normal := Vector2(l - r, t - b)
				field[j] = clampf(normal.normalized().dot(delta.normalized()), 0.0, 1.0) * amp
	var last := field.duplicate()
	var next := field.duplicate()
	var safe_reach := clampi(reach, 1, 11)
	var attenuation := 1.0 - 1.0 / (safe_reach + 1.0)
	var interior := PackedInt32Array()
	for j in occupied:
		if not boundary[j]:
			interior.append(j)
	# Only interior sites are written. They always have all four neighbors in-bounds.
	for step in range(1, safe_reach):
		for j in interior:
			next[j] = maxf(last[j], attenuation * maxf(maxf(last[j-1], last[j+1]), maxf(last[j-w], last[j+w])))
		var swap := last
		last = next
		next = swap
	var power := clampf(strength, 0.0, 2.0) if is_finite(strength) else 1.0
	for j in occupied:
		var i := j * 4
		var amp := radial[j]
		var hard := field[j] if boundary[j] else last[j] * 0.70
		var inner := 0.0 if boundary[j] else last[j]
		var lit := 0.0
		var tint := Vector3(1.0, 0.91, 0.75)
		match material:
			"metal":
				lit = 5 * amp + 115 * _quant(hard * hard * hard, 8) + 12 * inner
				tint = Vector3(0.91, 0.96, 1.0)
			"leather":
				lit = 21 * amp + 23 * _quant(hard * hard, 6) + 10 * inner
			"cloth":
				lit = 22 * amp + 7 * hard + 17 * inner
			"wood":
				var x := j % w
				@warning_ignore("integer_division")
				var y := j / w
				var line := y + floori(1.3 * sin(x / 7.0 + y / 11.0) + 0.5)
				var lane := posmod(line, 5)
				var vein := 1.0 if lane == 0 else (-0.62 if lane == 1 else 0.0)
				lit = 17 * amp + 19 * inner + vein * (10 + 7 * amp + 7 * inner)
				tint = Vector3(1.0, 0.73, 0.46)
			"glass":
				var highlight := _quant(hard * hard, 8)
				lit = 11 * amp + 100 * highlight + 15 * inner
				tint = Vector3(0.74, 0.96, 1.0)
				out[i+3] = maxi(1, roundi(data[i+3] * (0.46 + 0.50 * clampf(highlight * power, 0.0, 1.0))))
		for c in range(3):
			out[i+c] = clampi(roundi(data[i+c] + power * lit * tint[c]), 0, 255)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)
