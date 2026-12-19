extends RefCounted
var p = {}
var images = []
var f = 0
var k = 1
var history = []
var future = []
var clip_fields = ["name", "fps", "loop", "west", "frames", "keys", "curves"]


func n():
	return p.frames.size()


func w():
	return int(p.W)


func h():
	return int(p.H)


func pose():
	return p.frames[f][k]


# Logical history has no step limit. RAM holds compressed data up to this
# budget; additional checkpoints can spill to a private session cache.
var history_ram_budget := 16 * 1024 * 1024
var history_ram_bytes := 0
var _history_dir := ""
var _checkpoint_id := 0


func _checkpoint() -> Array:
	var raw := var_to_bytes([p, f, k, unlocked])
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	var algorithm := FileAccess.COMPRESSION_ZSTD
	if packed.is_empty() or packed.size() >= raw.size():
		packed = raw
		algorithm = -1
	if history_ram_bytes + packed.size() > history_ram_budget:
		if _history_dir.is_empty():
			_history_dir = OS.get_cache_dir().path_join("Forja-history").path_join(
				"%d-%s" % [OS.get_process_id(), Crypto.new().generate_random_bytes(12).hex_encode()]
			)
		if DirAccess.make_dir_recursive_absolute(_history_dir) == OK:
			_checkpoint_id += 1
			var path := _history_dir.path_join("%d.bin" % _checkpoint_id)
			var output := FileAccess.open(path, FileAccess.WRITE)
			if output != null:
				output.store_buffer(packed)
				output.flush()
				var complete := output.get_error() == OK and output.get_length() == packed.size()
				output.close()
				if complete:
					return [raw.size(), algorithm, path]
				DirAccess.remove_absolute(path)
		# A full/unavailable disk is not a reason to discard Undo.
	history_ram_bytes += packed.size()
	return [raw.size(), algorithm, packed]


func _read_checkpoint(entry: Array) -> Array:
	var payload: PackedByteArray
	if entry[2] is String:
		payload = FileAccess.get_file_as_bytes(entry[2])
	else:
		payload = entry[2]
	if payload.is_empty():
		return []
	if entry[1] >= 0:
		payload = payload.decompress(entry[0], entry[1])
	if payload.size() != entry[0]:
		return []
	var data = bytes_to_var(payload)
	return data if data is Array and data.size() == 4 else []


func _release_checkpoint(entry: Array) -> void:
	if entry[2] is String:
		DirAccess.remove_absolute(entry[2])
	else:
		history_ram_bytes -= entry[2].size()


func _clear_history_stack(stack: Array) -> void:
	for entry in stack:
		_release_checkpoint(entry)
	stack.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not _history_dir.is_empty():
		# The final RefCounted notification cannot call methods on self.
		for filename in DirAccess.get_files_at(_history_dir):
			DirAccess.remove_absolute(_history_dir.path_join(filename))
		DirAccess.remove_absolute(_history_dir)


func record():
	_clear_history_stack(future)
	history.append(_checkpoint())


func undo(back = true) -> bool:
	var src = history if back else future
	if src.is_empty():
		return false
	var dst = future if back else history
	var previous: Array = _read_checkpoint(src.back())
	if previous.is_empty():
		return false # Keep both stacks and the live project unchanged.
	var current := _checkpoint()
	if not install(previous[0]):
		_release_checkpoint(current)
		return false
	_release_checkpoint(src.pop_back())
	dst.append(current)
	f = previous[1]
	k = previous[2]
	unlocked = previous[3]
	return true


func good(v):
	return typeof(v) in [TYPE_FLOAT, TYPE_INT] and is_finite(v)


func valid_rig(r):
	for i in r.size():
		if not r[i] is Array or r[i].size() != 5 or not r[i].all(good):
			return false
	for i in r.size():
		var j = i
		for step in r.size() + 1:
			if j == -1:
				break
			if j < 0 or j >= r.size():
				return false
			j = int(r[j][0])
		if j != -1:
			return false
	return true


func install(a):
	if not a is Dictionary or not a.has_all(["png", "frames", "fps", "loop"]):
		return false
	if not a.has("rig") or not valid_experimental_light(a.get("experimental_light", {})):
		return false
	if not a.has_all(["W", "H", "rig", "sizes", "names", "palette", "clips", "clean", "west", "name"]):
		return false
	if a.has("exact_attachments") or a.has("frame_retouch") or a.clips is Array and a.clips.any(func(anim): return anim is Dictionary and anim.has("frame_retouch")):
		a = a.duplicate(true)
	if not good(a.W) or not good(a.H) or a.W < 8 or a.W > 1024 or a.H < 8 or a.H > 1024:
		return false
	for field in ["png", "rig", "sizes", "names", "palette", "clips"]:
		if not a[field] is Array:
			return false
	var count = a.png.size()
	if (
		count < 1
		or count > 64
		or count != a.rig.size()
		or a.names.size() != count
		or a.sizes.size() != count
		or not valid_rig(a.rig)
	):
		return false
	if a.palette.is_empty() or a.palette.size() > 256:
		return false
	for rgb in a.palette:
		if not rgb is Array or rgb.size() != 3 or not rgb.all(good):
			return false
	for anim in [a] + a.clips:
		if anim is Dictionary and not anim.has("west"):
			anim.west = false
		if (
			not anim is Dictionary
			or not anim.has_all(clip_fields)
			or not anim.frames is Array
			or anim.frames.size() < 1
			or anim.frames.size() > 600
			or not good(anim.fps)
		):
			return false
		if not anim.get("manual_fps", false):
			if anim.frames.size() == 8:
				anim.fps = 10
			elif anim.frames.size() == 40:
				anim.fps = 40
		anim.manual_fps = bool(anim.get("manual_fps", false))
		anim.fps = clampi(int(anim.fps), 1, 60)
		for t in ["frames", "keys", "curves"]:
			if not anim[t] is Array or anim[t].size() != anim.frames.size():
				return false
			for row in anim[t]:
				if not row is Array or row.size() != count:
					return false
				if t == "frames":
					for v in row:
						if not v is Array or v.size() != 5 or not v.all(good):
							return false
	var pics = []
	for i in count:
		if not a.names[i] is String or not a.png[i] is String or not good(a.sizes[i]) or a.sizes[i] < 1:
			return false
		var pic = Image.new()
		if pic.load_png_from_buffer(Marshalls.base64_to_raw(a.png[i].get_slice(",", 1))) != OK:
			return false
		if pic.get_width() > 4096 or pic.get_height() > 4096:
			return false
		pic.convert(Image.FORMAT_RGBA8)
		pics.append(pic)
	if a.has("exact_attachments"):
		if not _valid_exact_attachment_data(a, pics):
			return false
		if a.exact_attachments.is_empty():
			a.erase("exact_attachments")
	if not a.has("order"):
		a.order = range(count)
	if not a.order is Array or a.order.size() != count or not a.order.all(good):
		return false
	# Provenance, not an inferred anatomical pivot. Old files remain readable.
	if not a.has("pivot_status"):
		a.pivot_status = []
		a.pivot_status.resize(count)
		a.pivot_status.fill("legacy")
	if not a.pivot_status is Array or a.pivot_status.size() != count:
		return false
	for status in a.pivot_status:
		if not status in ["legacy", "unknown", "source", "authored"]:
			return false
	if not a.has("rotation_modes"):
		a.rotation_modes = []
		a.rotation_modes.resize(count)
		a.rotation_modes.fill(0)
	if not a.rotation_modes is Array or a.rotation_modes.size() != count:
		return false
	for v in a.rotation_modes:
		if not good(v) or v != int(v) or int(v) not in [0, 1, 2, 3, 4, 5, 6]:
			return false
	if not a.has("scales"):
		a.scales = []
		a.scales.resize(count)
		a.scales.fill(100)
	if not a.scales is Array or a.scales.size() != count or not a.scales.all(good):
		return false
	for v in a.scales:
		if v < 1 or v > 800:
			return false
	if not a.has("origin"):
		a.origin = [0, 0]
	if not a.origin is Array or a.origin.size() != 2 or not a.origin.all(good):
		return false
	if not a.has("seams"):
		a.seams = false
	for anim in [a] + a.clips:
		if not _valid_frame_retouch_data(anim, pics, int(a.W), int(a.H)):
			return false
		if not anim.has("paint"):
			anim.paint = {}
		if not anim.paint is Dictionary:
			return false
		for layer in anim.paint.values():
			if not layer is Dictionary:
				return false
			for key in layer:
				if not key is String or not layer[key] is String or not layer[key].is_valid_html_color():
					return false
	var used = {}
	var next_id = 1
	var current = -1
	var labels = {}
	if not a.name is String:
		return false
	for i in a.clips.size():
		var clip = a.clips[i]
		if not clip.name is String:
			return false
		var base = clip.name
		var suffix = 2
		while labels.has(clip.name.to_lower()):
			clip.name = base + " " + str(suffix)
			suffix += 1
		labels[clip.name.to_lower()] = true
		var id = clip.get("number", 0)
		if not good(id) or id < 1 or id > 999999999 or used.has(int(id)):
			while used.has(next_id):
				next_id += 1
			id = next_id
		clip.number = int(id)
		used[clip.number] = true
		if clip.name == a.name:
			current = i
	while used.has(next_id):
		next_id += 1
	a.number = a.clips[current].number if current >= 0 else next_id
	unlocked.clear()
	var links = a.get("open_links", [])
	if links is Array:
		for id in links:
			if good(id) and id >= 0 and id < count and id == int(id) and a.rig[int(id)][0] >= 0:
				unlocked[int(id)] = true
	a.erase("open_links")
	p = a
	stash()
	images = pics
	invalidate_art()
	f = 0
	k = mini(1, count - 1)
	return true


func cycle():
	var a = {"number": p.number, "manual_fps": p.get("manual_fps", false), "paint": p.paint}
	for field in clip_fields:
		a[field] = p[field]
	if not p.get("frame_retouch", {}).is_empty():
		a.frame_retouch = p.frame_retouch
	return a.duplicate(true)


func active_index():
	for i in p.clips.size():
		if p.clips[i].name == p.name:
			return i
	return -1


func stash():
	var i = active_index()
	if i < 0:
		p.clips.append(cycle())
	else:
		p.clips[i] = cycle()
	p.clips.sort_custom(func(a, b): return a.number < b.number)


func save_json():
	stash()
	var doc = p.duplicate()
	if not unlocked.is_empty(): doc.open_links = unlocked.keys()
	var has_moves: bool = not p.get("frame_retouch", {}).is_empty()
	if not has_moves:
		for clip in p.clips:
			if not clip.get("frame_retouch", {}).is_empty():
				has_moves = true
				break
	return JSON.stringify(doc, "", true, has_moves or a_has_experimental_light())


func activate(i):
	var a = p.clips[i].duplicate(true)
	for field in clip_fields:
		p[field] = a[field]
	p.number = a.number
	p.paint = a.get("paint", {})
	p.erase("frame_retouch")
	if a.has("frame_retouch"):
		p.frame_retouch = a.frame_retouch
	p.manual_fps = a.get("manual_fps", false)
	f = 0


func switch_cycle(i):
	if i < 0 or i >= p.clips.size() or i == active_index():
		return
	record()
	var target = p.clips[i].number
	stash()
	activate(index_of_number(target))


func index_of_number(id):
	for i in p.clips.size():
		if p.clips[i].number == id:
			return i
	return -1


func store():
	record()
	stash()


func next_number():
	var id = 1
	while index_of_number(id) >= 0:
		id += 1
	return id


func clip_error(label, id, except_index = -1):
	if label.strip_edges().is_empty():
		return "Escribí un nombre."
	if id < 1:
		return "El número debe ser positivo."
	for j in p.clips.size():
		if j == except_index:
			continue
		if p.clips[j].name.to_lower() == label.strip_edges().to_lower():
			return "Ese nombre ya existe. Elegí otro."
		if p.clips[j].number == id:
			return tr("Número ocupado por ") + p.clips[j].name + tr(". Elegí otro.")
	return ""


# New clips start from the visible pose, duplicates retain every key and retouch.
func edit_clip(kind, index, label, id, count, rate, repeat):
	label = label.strip_edges()
	if kind not in ["new", "copy", "edit"] or count < 1 or count > 600 or rate < 1 or rate > 60:
		return false
	if index < 0 or index >= p.clips.size():
		return false
	if clip_error(label, id, index if kind == "edit" else -1) != "":
		return false
	record()
	var from_id = p.clips[index].number
	stash()
	index = index_of_number(from_id)
	var old_frame = f
	var same = index == active_index()
	if kind == "new":
		var row = p.frames[f].duplicate(true)
		p.frames = [row]
		p.keys = [p.keys[f].duplicate()]
		p.keys[0].fill(true)
		p.curves = [p.curves[f].duplicate()]
		p.curves[0].fill("linear")
		p.paint = {}
		p.erase("frame_retouch")
		f = 0
	else:
		activate(index)
		if kind == "edit":
			p.clips.remove_at(index)
			if same:
				f = old_frame
	p.name = label
	p.number = id
	p.fps = rate
	p.manual_fps = true
	var loop_changed = p.loop != repeat
	p.loop = repeat
	if count != n():
		set_length(count)
	elif loop_changed:
		for bone in images.size():
			rebuild(bone)
	stash()
	return true


func drop_clip(index):
	if p.clips.size() < 2 or index < 0 or index >= p.clips.size():
		return false
	record()
	var active = index == active_index()
	p.clips.remove_at(index)
	if active:
		activate(mini(index, p.clips.size() - 1))
	return true


func export_prefix(name_override = ""):
	var label = ""
	for c in str(p.name if name_override == "" else name_override):
		label += c if c.is_valid_identifier() or c.is_valid_int() or c == "-" else "_"
	return "%02d_%s" % [p.number, label.left(70)]


func curve(e, t):
	match e:
		"smooth":
			return smoothstep(0., 1., t)
		"hold":
			return 0.
		"in":
			return t * t
		"out":
			return 1. - (1. - t) * (1. - t)
	return t


# Preserve the existing world trajectory, including non-keyed samples.
# Only the first disconnected joint on each path needs compensation.
func capture_links(edited, before = null):
	var tracks = {}
	for child in unlocked:
		if child in edited or child >= images.size(): continue
		var parent = int(p.rig[child][0])
		while parent >= 0:
			if parent in edited:
				var samples = []
				for j in n():
					samples.append(world(before if j == f and before != null else p.frames[j],child))
				tracks[child] = samples
				break
			if unlocked.has(parent): break
			parent = int(p.rig[parent][0])
	return tracks


func set_world_sample(j, child, target):
	var r = p.rig[child]
	var row = p.frames[j]
	var parent = world(row,int(r[0]))
	var pos = parent.basis_xform_inv(target.origin - parent.origin)
	var axis = parent.basis_xform_inv(target.x)
	var v = row[child]
	v[0] = pos.x - r[1]
	v[1] = pos.y - r[2]
	v[2] = wrapf(rad_to_deg(axis.angle()),-180.,180.)
	p.keys[j][child] = true


func restore_links(tracks, keep_keys = true):
	var ordered = tracks.keys()
	if ordered.size() > 1:
		var depths = {}
		for child in ordered:
			var ancestor = int(p.rig[child][0])
			var depth = 0
			while ancestor >= 0:
				depth += 1
				ancestor = int(p.rig[ancestor][0])
			depths[child] = depth
		ordered.sort_custom(func(a,b): return depths[a] < depths[b])
	for child in ordered:
		for j in n():
			var target = tracks[child][j]
			var now = world(p.frames[j],child)
			if now.origin != target.origin or now.x != target.x:
				var was_key = p.keys[j][child]
				set_world_sample(j,child,target)
				if not keep_keys: p.keys[j][child] = was_key


func rebuild(i, before = null):
	var tracks = capture_links([i],before)
	_interpolate(i)
	restore_links(tracks)


func _interpolate(i):
	var ids = []
	for j in n():
		if p.keys[j][i]:
			ids.append(j)
	if ids.is_empty():
		# A track with no keys retains its static pose until the next edit.
		return
	for j in n():
		if p.keys[j][i]:
			continue
		var lo = -1
		var hi = n()
		for a in ids:
			if a < j:
				lo = a
			elif a > j:
				hi = a
				break
		if not p.loop and (lo == -1 or hi == n()):
			p.frames[j][i] = p.frames[ids[0] if lo == -1 else ids[-1]][i].duplicate()
			continue
		if lo == -1:
			lo = ids[-1] - n()
		if hi == n():
			hi = ids[0] + n()
		var a = p.frames[lo][i]
		var b = p.frames[hi % n()][i]
		var t = curve(p.curves[lo][i], float(j - lo) / (hi - lo))
		p.frames[j][i] = [
			lerpf(a[0], b[0], t),
			lerpf(a[1], b[1], t),
			wrapf(a[2] + wrapf(b[2] - a[2], -180, 180) * t, -180, 180),
			a[3],
			a[4]
		]


func mark(i, before = null):
	p.keys[f][i] = true
	rebuild(i,before)


func set_length(count):
	count = clampi(count, 1, 600)
	if count == n():
		return
	var old = n()
	for field in ["frames", "keys", "curves"]:
		var rows = p[field]
		if count < old:
			rows.resize(count)
		else:
			for j in range(old, count):
				var entry = rows[old - 1].duplicate(true)
				if field == "keys":
					entry.fill(false)
				rows.append(entry)
	for key in p.paint.keys():
		if int(key) >= count:
			p.paint.erase(key)
	var retouches: Dictionary = p.get("frame_retouch", {})
	for key in retouches.keys():
		if int(key) >= count:
			retouches.erase(key)
	if retouches.is_empty():
		p.erase("frame_retouch")
	f = mini(f, count - 1)
	p.manual_fps = true
	for i in images.size():
		rebuild(i)


func resize():
	var expand = n() == 8
	var mapped = {}
	for key in p.paint:
		if expand or int(key) % 5 == 0:
			mapped[str(int(key) * 5 if expand else int(int(key) / 5))] = p.paint[key]
	p.paint = mapped
	var retouches := {}
	for key in p.get("frame_retouch", {}):
		if expand or int(key) % 5 == 0:
			retouches[str(int(key) * 5 if expand else int(int(key) / 5))] = p.frame_retouch[key]
	if retouches.is_empty():
		p.erase("frame_retouch")
	else:
		p.frame_retouch = retouches
	for field in ["frames", "keys", "curves"]:
		var src = p[field]
		var dst = []
		for j in 40 if expand else 8:
			var row = src[int(j / 5) if expand else j * 5].duplicate(true)
			if field == "keys" and (not expand or j % 5 != 0):
				row.fill(not expand)
			dst.append(row)
		p[field] = dst
	f = f * 5 if expand else int(f / 5)
	p.manual_fps = false
	p.fps = 40 if expand else 10
	for i in images.size():
		rebuild(i)


func world(row, i):
	if i < 0:
		var base = (
			Transform2D(Vector2.LEFT, Vector2.DOWN, Vector2(w(), 0)) if p.west else Transform2D.IDENTITY
		)
		return base.translated_local(Vector2(p.origin[0], p.origin[1]))
	var r = p.rig[i]
	var a = row[i]
	return world(row, int(r[0])) * Transform2D(deg_to_rad(a[2]), Vector2(r[1] + a[0], r[2] + a[1]))


func art(row, i):
	var r = p.rig[i]
	var tr = world(row, i)
	if row[i][4]:
		tr.x = -tr.x
	return tr.scaled_local(Vector2.ONE * scale_of(i)).translated_local(-Vector2(r[3], r[4])).scaled_local(
		Vector2.ONE / p.sizes[i]
	)


func layers(row):
	var a = range(images.size())
	var rank = {}
	for slot in p.order.size():
		rank[int(p.order[slot])] = slot
	a.sort_custom(
		func(i, j):
			return row[i][3] < row[j][3] if row[i][3] != row[j][3] else rank.get(i, i) < rank.get(j, j)
	)
	return a


# Quantize only the finished world transform. Keeping subpixel local keys avoids
# accumulating drift under a rotated parent. A tie always rounds toward +infinity.
func _raster_plan(row, i):
	var tr = art(row, i)
	var factor = scale_of(i) / p.sizes[i]
	var angle = atan2(-tr.y.x, tr.y.y)
	var quarter = roundi(angle / (PI * .5))
	var residual = angle - quarter * PI * .5
	if absf(residual) < 0.00001:
		residual = 0.
	var flip = tr.determinant() < 0
	var dim = images[i].get_size()
	var extent = Vector2i((Vector2(dim) * factor).round()).max(Vector2i.ONE)
	var pivot = Vector2(p.rig[i][3], p.rig[i][4]) * scale_of(i)
	var snapped = pivot.round()
	var anchor = tr.origin + tr.basis_xform(snapped / factor)
	var location = Vector2i((anchor + Vector2.ONE * 0.50005).floor())
	var bounds = Rect2i((tr * Rect2(Vector2.ZERO, Vector2(dim))).grow(5))
	return {
		"angle": angle,
		"base": location,
		"pivot": Vector2i(snapped),
		"flip": flip,
		"turn": posmod(quarter, 4),
		"a": -tan(residual * .5),
		"b": sin(residual),
		"extent": extent,
		"size": dim,
		"bounds": bounds
	}


# Optional project data: [parent index, socket x/y, grip x/y].
func _valid_exact_attachment_data(doc: Dictionary, pics: Array) -> bool:
	var entries = doc.exact_attachments
	if not entries is Dictionary or entries.size() > pics.size():
		return false
	for key in entries:
		if not key is String or key.length() > 2 or not key.is_valid_int():
			return false
		var child := int(key)
		if child < 0 or child >= pics.size() or str(child) != key:
			return false
		var entry = entries[key]
		if not entry is Array or entry.size() != 5 or not entry.all(good):
			return false
		if not entry.all(func(value): return value == floorf(value)):
			return false
		var parent := int(doc.rig[child][0])
		if parent < 0 or parent >= pics.size() or entry[0] != parent:
			return false
		if entry[1] < 0 or entry[2] < 0 or entry[1] >= pics[parent].get_width() or entry[2] >= pics[parent].get_height():
			return false
		if entry[3] < 0 or entry[4] < 0 or entry[3] >= pics[child].get_width() or entry[4] >= pics[child].get_height():
			return false
	return true


func can_set_exact_attachment(child: int, socket: Vector2i, grip: Vector2i) -> bool:
	if child < 0 or child >= images.size():
		return false
	var parent := int(p.rig[child][0])
	if parent < 0 or parent >= images.size() or not _exact_1x_pair(parent, child):
		return false
	return Rect2i(Vector2i.ZERO, images[parent].get_size()).has_point(socket) and Rect2i(Vector2i.ZERO, images[child].get_size()).has_point(grip)


func get_exact_attachment(child: int) -> Dictionary:
	if not p.has("exact_attachments") or not p.exact_attachments.has(str(child)):
		return {}
	var e: Array = p.exact_attachments[str(child)]
	return {"parent": int(e[0]), "socket": Vector2i(int(e[1]), int(e[2])), "grip": Vector2i(int(e[3]), int(e[4]))}


func set_exact_attachment(child: int, socket: Vector2i, grip: Vector2i) -> bool:
	if not can_set_exact_attachment(child, socket, grip):
		return false
	var old := get_exact_attachment(child)
	if not old.is_empty() and old.socket == socket and old.grip == grip:
		return false
	var entries: Dictionary = p.get("exact_attachments", {}).duplicate()
	entries[str(child)] = [int(p.rig[child][0]), socket.x, socket.y, grip.x, grip.y]
	p.exact_attachments = entries
	return true


func remove_exact_attachment(child: int) -> bool:
	if not p.has("exact_attachments") or not p.exact_attachments.has(str(child)):
		return false
	var entries: Dictionary = p.exact_attachments.duplicate()
	entries.erase(str(child))
	_write_exact_attachments(entries)
	return true


func clear_exact_attachments_for_piece(piece: int):
	if not p.has("exact_attachments"):
		return
	var entries: Dictionary = p.exact_attachments.duplicate()
	for key in entries.keys():
		if int(key) == piece or int(entries[key][0]) == piece:
			entries.erase(key)
	_write_exact_attachments(entries)


func _write_exact_attachments(entries: Dictionary):
	if entries.is_empty():
		p.erase("exact_attachments")
	else:
		p.exact_attachments = entries


func _remap_exact_attachments_after_remove(piece: int):
	if not p.has("exact_attachments"):
		return
	var entries := {}
	for key in p.exact_attachments:
		var child := int(key)
		var entry: Array = p.exact_attachments[key]
		var parent := int(entry[0])
		if child == piece or parent == piece:
			continue
		var updated: Array = entry.duplicate()
		updated[0] = parent - int(parent > piece)
		entries[str(child - int(child > piece))] = updated
	_write_exact_attachments(entries)


func _exact_1x_pair(parent: int, child: int) -> bool:
	for i in [parent, child]:
		if int(p.rotation_modes[i]) != 1 or scale_of(i) != 1.0 or float(p.sizes[i]) != 1.0:
			return false
	return not p.rig.any(func(entry): return int(entry[0]) == child)


func raster(row, i):
	var plan = _raster_plan(row, i)
	if not p.has("exact_attachments") or unlocked.has(i):
		return plan
	var link := get_exact_attachment(i)
	if link.is_empty():
		return plan
	var parent := int(p.rig[i][0])
	if parent != link.parent or not can_set_exact_attachment(i, link.socket, link.grip):
		return plan
	var socket: Vector2i = link.socket
	var grip: Vector2i = link.grip
	var parent_at: Vector2 = art(row, parent) * (Vector2(socket) + Vector2(0.5, 0.5))
	var child_at: Vector2 = art(row, i) * (Vector2(grip) + Vector2(0.5, 0.5))
	if parent_at.distance_squared_to(child_at) > 0.00000001:
		return plan # Do not override an authored gap or other offset.
	var other = _raster_plan(row, parent)
	var shift: Vector2i = other.base + _raster_texel(other, socket) - plan.base - _raster_texel(plan, grip)
	plan.base += shift
	var bounds: Rect2i = plan.bounds
	bounds.position += shift
	plan.bounds = bounds
	return plan


# Same forward mapping as pixel_map(), evaluated for a single texel.
func _raster_texel(plan, texel: Vector2i) -> Vector2i:
	var q: Vector2i = texel - plan.pivot
	if plan.flip:
		q.x = -1 - q.x
	match plan.turn:
		1: q = Vector2i(-1 - q.y, q.x)
		2: q = Vector2i(-1 - q.x, -1 - q.y)
		3: q = Vector2i(q.y, -1 - q.x)
	q.x += roundi(plan.a * (q.y + 0.5))
	q.y += roundi(plan.b * (q.x + 0.5))
	q.x += roundi(plan.a * (q.y + 0.5))
	return q


# Invert three reversible integer shears about pixel centers, preceded by an
# exact quadrant rotation. At native scale no two source cells share a cell.
func source_at(plan, point):
	var q = point - plan.base
	var x = int(q.x)
	var y = int(q.y)
	if plan.b != 0:
		x -= roundi(plan.a * (y + .5))
		y -= roundi(plan.b * (x + .5))
		x -= roundi(plan.a * (y + .5))
	match plan.turn:
		0:
			q = Vector2i(x, y)
		1:
			q = Vector2i(y, -1 - x)
		2:
			q = Vector2i(-1 - x, -1 - y)
		3:
			q = Vector2i(-1 - y, x)
	if plan.flip:
		q.x = -1 - q.x
	q += plan.pivot
	if q.x < 0 or q.y < 0 or q.x >= plan.extent.x or q.y >= plan.extent.y:
		return Vector2i(-1, -1)
	if plan.size == plan.extent:
		return q
	return Vector2i(((Vector2(q) + Vector2.ONE * .5) * Vector2(plan.size) / Vector2(plan.extent)).floor())


# The rotation is evaluated in piece coordinates. A change to the world
# position never changes the grid being sampled.
var corners = {}
var block_sizes = {}


func block_size(src: Image):
	var id = src.get_instance_id()
	if block_sizes.has(id):
		return block_sizes[id]
	var size = src.get_size()
	for step in [4, 3, 2]:
		if size.x % step or size.y % step or size.x * size.y > 1048576:
			continue
		var small = src.duplicate()
		small.resize(size.x / step, size.y / step, Image.INTERPOLATE_NEAREST)
		small.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
		if small.get_data() == src.get_data():
			block_sizes[id] = step
			return step
	block_sizes[id] = 1
	return 1


func rotation_kind(i, plan):
	if plan.b == 0:
		return 1
	var choice = int(p.rotation_modes[i])
	if choice != 0:
		return choice
	var block = block_size(images[i])
	return 3 if block > 1 and plan.extent.x * block >= plan.size.x * 2 else 1


# Each source cell gets four independent corner samples. Replace a corner
# only if the two adjacent edges agree, leaving single-cell strokes intact.
# Ramp the corner correction over the first few degrees of each quadrant.
func corner_image(src: Image, strength: int, variant = 3):
	var id = [src.get_instance_id(), strength, variant]
	if corners.has(id):
		return corners[id]
	var step = block_size(src)
	if step > 1:
		src = src.duplicate()
		src.resize(src.get_width() / step, src.get_height() / step, Image.INTERPOLATE_NEAREST)
	var w0 = src.get_width()
	var h0 = src.get_height()
	var pad = Image.create(w0 + 2, h0 + 2, false, Image.FORMAT_RGBA8)
	pad.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ONE)
	var n = (8 if variant == 3 else 12) if step > 1 else (2 if variant==3 else 6)
	var out = src.duplicate()
	out.resize(w0 * n, h0 * n, Image.INTERPOLATE_NEAREST)
	for y in h0:
		for x in w0:
			var u = pad.get_pixel(x + 1, y)
			var b = pad.get_pixel(x + 1, y + 2)
			var l = pad.get_pixel(x, y + 1)
			var r = pad.get_pixel(x + 2, y + 1)
			if u == b or l == r:
				continue
			var radius = mini(strength, n / 2)
			for j in radius:
				for i in radius if variant == 6 else radius - j:
					if (
						variant == 6
						and Vector2(radius - i - .5, radius - j - .5).length_squared() <= radius * radius
					):
						continue
					if u == l:
						out.set_pixel(n * x + i, n * y + j, u)
					if u == r:
						out.set_pixel(n * x + n - 1 - i, n * y + j, u)
					if b == l:
						out.set_pixel(n * x + i, n * y + n - 1 - j, b)
					if b == r:
						out.set_pixel(n * x + n - 1 - i, n * y + n - 1 - j, b)
	if corners.size() >= 16:
		corners.clear()
	corners[id] = out
	return out


func rotation_tile(i, plan, kind, canvas):
	var src: Image = images[i]
	var key = [kind, src.get_instance_id(), plan.extent, plan.angle, plan.flip, plan.pivot]
	if stamps.has(key):
		return stamps[key]
	var basis = Transform2D(plan.angle, Vector2.ZERO)
	if plan.flip:
		basis.x = -basis.x
	var bounds: Rect2 = basis * Rect2(-Vector2(plan.pivot), Vector2(plan.extent))
	var start = Vector2i(bounds.position.floor())
	var region = Rect2i(start, Vector2i(bounds.end.ceil()) - start)
	var keep = region.get_area() <= 262144
	if not keep:
		region = region.intersection(Rect2i(-plan.base, canvas.size))
		if not region.has_area():
			return null
	if kind == 3 and plan.size.x * plan.size.y <= 131072:
		src = corner_image(src, clampi(roundi(absf(plan.b) * 22), 0, 4))
	if kind >= 4 and plan.size.x * plan.size.y <= 65536:
		var amount = clampf(absf(plan.b) * 5.7, 0, 1)
		var strength = roundi(6 * amount) if block_size(src) > 1 else roundi(3*amount)
		src = corner_image(src, strength, kind)
	var size: Vector2i = src.get_size()
	var ratio = Vector2(size) / Vector2(plan.extent)
	var inverse = basis.inverse()
	var dx: Vector2 = inverse.x * ratio
	var dy: Vector2 = inverse.y * ratio
	var origin: Vector2 = (
		(inverse * (Vector2(region.position) + Vector2(.5, .5)) + Vector2(plan.pivot)) * ratio
	)
	# Move the sampling phase by less than half a cell near a quadrant.
	# The phase is independent of frame history and world position.
	if kind in [5, 6]:
		var near = absf(plan.b)
		var phase = smoothstep(0., .019, near) * (1. - smoothstep(.023, .15, near))
		origin += Vector2(.25, .26) * phase * ratio
	var out = Image.create(region.size.x, region.size.y, false, Image.FORMAT_RGBA8)
	for y in region.size.y:
		var line: Vector2 = origin + dy * y
		for x in region.size.x:
			var u: int = floori(line.x + dx.x * x)
			var v: int = floori(line.y + dx.y * x)
			if u >= 0 and v >= 0 and u < size.x and v < size.y:
				out.set_pixel(x, y, src.get_pixel(u, v))
	var tile = [out, region.position]
	if keep:
		if stamp_area + region.get_area() > 2000000 or stamps.size() >= 512:
			stamps.clear()
			stamp_area = 0
		stamp_area += region.get_area()
		stamps[key] = tile
	return tile


# Sparse per-frame overrides. Both the source texel and destination are in
# integer cells, but only the destination uses canvas coordinates. The guard
# disables corrections as soon as the authored raster/scene changes.
const FRAME_RETOUCH_LIMIT := 48
var _retouch_png_hashes := {}


func _clear_all_frame_retouchements():
	for anim in [p] + p.clips:
		anim.erase("frame_retouch")


func prune_frame_retouch_sources(piece: int):
	var size: Vector2i = images[piece].get_size()
	for anim in [p] + p.clips:
		var edits: Dictionary = anim.get("frame_retouch", {})
		for key in edits.keys():
			var moves: Array = edits[key].moves
			var safe := moves.filter(func(move): return int(move[0]) != piece or (int(move[1]) < size.x and int(move[2]) < size.y))
			if safe.size() == moves.size():
				continue
			if safe.is_empty():
				edits.erase(key)
			else:
				edits[key].moves = safe
		if edits.is_empty():
			anim.erase("frame_retouch")


func _valid_frame_retouch_data(anim: Dictionary, pics: Array, width: int, height: int) -> bool:
	if not anim.has("frame_retouch"):
		return true
	var edits = anim.frame_retouch
	if not edits is Dictionary or edits.size() > anim.frames.size():
		return false
	for key in edits:
		if not key is String or key.length() > 3 or not key.is_valid_int():
			return false
		var frame := int(key)
		if str(frame) != key or frame < 0 or frame >= anim.frames.size():
			return false
		var entry = edits[key]
		if not entry is Dictionary or not entry.has_all(["guard", "moves"]) or entry.size() != 2:
			return false
		if not entry.guard is String or entry.guard.length() != 64 or not entry.guard.is_valid_hex_number():
			return false
		var moves = entry.moves
		if not moves is Array or moves.is_empty() or moves.size() > FRAME_RETOUCH_LIMIT:
			return false
		var sources := {}
		var destinations := {}
		for move in moves:
			if not move is Array or move.size() != 5 or not move.all(good):
				return false
			if not move.all(func(value): return floorf(value) == value and value >= 0 and value <= 4096):
				return false
			var piece := int(move[0])
			if piece >= pics.size() or move[1] >= pics[piece].get_width() or move[2] >= pics[piece].get_height():
				return false
			if move[3] >= width or move[4] >= height:
				return false
			var source := Vector3i(piece, int(move[1]), int(move[2]))
			var dest := Vector2i(int(move[3]), int(move[4]))
			if sources.has(source) or destinations.has(dest):
				return false
			sources[source] = true
			destinations[dest] = true
	return true


func _retouch_signature_value(value):
	# JSON reads stored numerals as floats. Canonicalize numbers before hashing
	# so save/reopen, duplicate, and undo produce exactly the same guard.
	if value is float or value is int:
		return float(value)
	if value is Array:
		return value.map(_retouch_signature_value)
	if value is Dictionary:
		var result := {}
		for key in value:
			result[str(key)] = _retouch_signature_value(value[key])
		return result
	return value


func _frame_retouch_guard(j: int) -> String:
	var fingerprints := []
	for i in images.size():
		var id: int = images[i].get_instance_id()
		if not _retouch_png_hashes.has(id):
			if _retouch_png_hashes.size() >= 128:
				_retouch_png_hashes.clear()
			_retouch_png_hashes[id] = p.png[i].sha256_text()
		fingerprints.append(_retouch_png_hashes[id])
	var links: Array = unlocked.keys()
	links.sort()
	var comparable = _retouch_signature_value([
		1, w(), h(), p.frames[j], p.rig, p.order, p.sizes, p.get("scales", []),
		p.rotation_modes, p.origin, p.west, p.get("exact_attachments", {}), links,
		fingerprints
	])
	return JSON.stringify(comparable, "", true, true).sha256_text()


func _retouch_native(i: int) -> bool:
	return int(p.rotation_modes[i]) == 1 and scale_of(i) == 1.0 and float(p.sizes[i]) == 1.0


func _retouch_is_grip(i: int, source: Vector2i) -> bool:
	for key in p.get("exact_attachments", {}):
		var child := int(key)
		var link := get_exact_attachment(child)
		if (i == child and source == link.grip) or (i == link.parent and source == link.socket):
			return true
	return false


func _retouch_occupied(row: Array, plans: Dictionary, point: Vector2i, excluded = -1) -> bool:
	for i in images.size():
		if i == excluded:
			continue
		if not plans.has(i):
			plans[i] = raster(row, i)
		var plan: Dictionary = plans[i]
		var kind = rotation_kind(i, plan)
		if kind != 1:
			if not plans.has(-1):
				plans[-1] = {}
			var tiles: Dictionary = plans[-1]
			if not tiles.has(i):
				tiles[i] = rotation_tile(i, plan, kind, Rect2i(0, 0, w(), h()))
			var tile = tiles[i]
			if tile != null:
				var q: Vector2i = point - plan.base - tile[1]
				if Rect2i(Vector2i.ZERO, tile[0].get_size()).has_point(q) and tile[0].get_pixelv(q).a > 0:
					return true
			continue
		var texel: Vector2i = source_at(plan, point)
		if texel.x >= 0 and images[i].get_pixelv(texel).a > 0:
			return true
	return false


func _retouch_painted(j: int, point: Vector2i) -> bool:
	return p.paint.get(str(j), {}).has("%d,%d" % [point.x, point.y])


func _retouch_near(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) <= 1 and absi(a.y - b.y) <= 1


# Returns validated entries [piece, source_texel, original, destination].
# Malformed serialized records are rejected on install; stale or unsafe entries
# fail closed here, including independently authored overlaps and deleted grips.
func _active_frame_retouch(j: int) -> Array:
	if p.get("clean", false) or p.get("seams", false):
		return []
	var entry: Dictionary = p.get("frame_retouch", {}).get(str(j), {})
	if entry.is_empty() or entry.guard != _frame_retouch_guard(j):
		return []
	var row: Array = p.frames[j]
	var canvas := Rect2i(0, 0, w(), h())
	var plans := {}
	var result := []
	for move in entry.moves:
		var piece := int(move[0])
		var source := Vector2i(int(move[1]), int(move[2]))
		var destination := Vector2i(int(move[3]), int(move[4]))
		if not _retouch_native(piece) or _retouch_is_grip(piece, source) or images[piece].get_pixelv(source).a <= 0:
			return []
		if not plans.has(piece):
			plans[piece] = raster(row, piece)
		var plan: Dictionary = plans[piece]
		var original: Vector2i = plan.base + _raster_texel(plan, source)
		if original == destination or not canvas.has_point(original) or not canvas.has_point(destination) or not _retouch_near(original, destination):
			return []
		if _retouch_painted(j, original) or _retouch_painted(j, destination):
			return []
		if _retouch_occupied(row, plans, original, piece) or _retouch_occupied(row, plans, destination):
			return []
		result.append([piece, source, original, destination])
	return result


func has_frame_retouch() -> bool:
	return p.get("frame_retouch", {}).has(str(f))


func clear_frame_retouch() -> bool:
	if not has_frame_retouch():
		return false
	record()
	p.frame_retouch.erase(str(f))
	if p.frame_retouch.is_empty():
		p.erase("frame_retouch")
	return true


func retouch_frame_pixel(piece: int, from: Vector2i, to: Vector2i) -> String:
	if p.get("clean", false) or p.get("seams", false):
		return "filters"
	if piece < 0 or piece >= images.size() or not _retouch_native(piece):
		return "mode"
	var canvas := Rect2i(0, 0, w(), h())
	if not canvas.has_point(from) or not canvas.has_point(to):
		return "bounds"
	if from == to or not _retouch_near(from, to):
		return "distance"
	var row: Array = p.frames[f]
	var plan: Dictionary = raster(row, piece)
	var plans := {piece: plan}
	var active := _active_frame_retouch(f)
	var existing := -1
	var source: Vector2i = source_at(plan, from)
	if hidden_in_preview(piece):
		return "empty"
	for i in active.size():
		var move: Array = active[i]
		if move[3] == from:
			if move[0] != piece:
				return "occupied"
			existing = i
			source = move[1]
		elif move[2] == from and move[0] == piece:
			return "empty"
		if move[3] == to:
			return "occupied"
	if source.x < 0 or images[piece].get_pixelv(source).a <= 0:
		return "empty"
	if _retouch_is_grip(piece, source):
		return "grip"
	var original: Vector2i = plan.base + _raster_texel(plan, source)
	if not _retouch_near(original, to):
		return "distance"
	if (
		_retouch_painted(f, from) or _retouch_painted(f, to)
		or _retouch_occupied(row, plans, original, piece)
		or (to != original and _retouch_occupied(row, plans, to))
	):
		return "occupied"
	if existing < 0 and active.size() >= FRAME_RETOUCH_LIMIT:
		return "limit"
	record()
	var result := []
	for i in active.size():
		if i != existing:
			var move: Array = active[i]
			result.append([move[0], move[1].x, move[1].y, move[3].x, move[3].y])
	if original != to:
		result.append([piece, source.x, source.y, to.x, to.y])
	var edits: Dictionary = p.get("frame_retouch", {})
	if result.is_empty():
		edits.erase(str(f))
	else:
		edits[str(f)] = {"guard": _frame_retouch_guard(f), "moves": result}
	if edits.is_empty():
		p.erase("frame_retouch")
	else:
		p.frame_retouch = edits
	return ""


func _apply_frame_retouch(target: Image, j: int, preview: bool, only_piece: int):
	# Guaranteed by the validator: no original or destination overlaps any
	# other layer, so this preserves the regular render/blit on every other cell.
	for move in _active_frame_retouch(j):
		var piece: int = move[0]
		if (only_piece >= 0 and piece != only_piece) or (preview and hidden_in_preview(piece)):
			continue
		target.set_pixelv(move[2], Color(0, 0, 0, 0))
		target.set_pixelv(move[3], images[piece].get_pixelv(move[1]))


func hit(pos):
	var row = p.frames[f]
	var moves := _active_frame_retouch(f)
	var point := Vector2i(Vector2(pos).floor())
	var ids = layers(row)
	ids.reverse()
	for i in ids:
		if hidden_in_preview(i):
			continue
		var vacated := false
		for move in moves:
			if move[0] == i:
				if move[3] == point:
					return i
				vacated = vacated or move[2] == point
		if vacated:
			continue
		var plan = raster(row, i)
		var kind = rotation_kind(i, plan)
		if kind != 1:
			var tile = rotation_tile(i, plan, kind, Rect2i(0, 0, w(), h()))
			if tile != null:
				var q = point - plan.base - tile[1]
				if Rect2i(Vector2i.ZERO, tile[0].get_size()).has_point(q) and tile[0].get_pixelv(q).a > 0:
					return i
			continue
		var v = source_at(plan, point)
		if v.x >= 0 and images[i].get_pixelv(v).a > 0:
			return i
	return -1


# Cache only geometry. Color reads always come from the live piece, including
# after a stroke or undo. A translation never changes the source mapping.
var maps = {}
var map_budget = 0


func pixel_map(plan):
	var key = [plan.size, plan.extent, plan.turn, plan.a, plan.flip, plan.pivot]
	if maps.has(key):
		return maps[key]
	var points = PackedVector2Array()
	var samples = PackedVector2Array()
	for y in plan.extent.y:
		for x in plan.extent.x:
			var q = Vector2i(x, y) - plan.pivot
			if plan.flip:
				q.x = -1 - q.x
			match plan.turn:
				1:
					q = Vector2i(-1 - q.y, q.x)
				2:
					q = Vector2i(-1 - q.x, -1 - q.y)
				3:
					q = Vector2i(q.y, -1 - q.x)
			q.x += roundi(plan.a * (q.y + .5))
			q.y += roundi(plan.b * (q.x + .5))
			q.x += roundi(plan.a * (q.y + .5))
			points.append(Vector2(q))
			samples.append(((Vector2(x + .5, y + .5) * Vector2(plan.size)) / Vector2(plan.extent)).floor())
	if map_budget + points.size() > 350000 or maps.size() >= 512:
		maps.clear()
		map_budget = 0
	map_budget += points.size()
	maps[key] = [points, samples]
	return maps[key]


func place_pixel(target, src, v, pos, filters, exact_1x = false):
	var color = src.get_pixelv(v)
	if color.a == 0:
		return
	if filters and p.seams and color.to_rgba32() == 0x09090bff:
		color = soften_overlap(src, v, target.get_pixelv(pos))
	if color.a != 1:
		var under = target.get_pixelv(pos)
		if not exact_1x or under.a != 0:
			color = under.blend(color)
	target.set_pixelv(pos, color)


# Freeze a transformed piece independently of its world position. Keep the
# original image for editing and restart the cache on load, undo or paint.
var stamps = {}
var stamp_area = 0


func invalidate_art():
	corners.clear()
	block_sizes.clear()
	stamps.clear()
	stamp_area = 0
	_retouch_png_hashes.clear()


func stamp(src, plan):
	var key = [src.get_instance_id(), plan.extent, plan.turn, plan.a, plan.flip, plan.pivot]
	if stamps.has(key):
		return stamps[key]
	var mapped = pixel_map(plan)
	var points: PackedVector2Array = mapped[0]
	var samples: PackedVector2Array = mapped[1]
	var low = points[0]
	var high = low
	for point in points:
		low = low.min(point)
		high = high.max(point)
	var size = Vector2i(high - low) + Vector2i.ONE
	# A long diagonal can have a huge bounding box.
	if size.x * size.y > 262144:
		return null
	var output = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for n in points.size():
		output.set_pixelv(Vector2i(points[n] - low), src.get_pixelv(Vector2i(samples[n])))
	if stamp_area + size.x * size.y > 2000000 or stamps.size() >= 512:
		invalidate_art()
	stamp_area += size.x * size.y
	stamps[key] = [output, Vector2i(low)]
	return stamps[key]


func blit(target, src, dst, canvas, exact_1x = false):
	var region = canvas.intersection(Rect2i(dst, src.get_size()))
	if not region.has_area():
		return
	var rect = Rect2i(region.position - dst, region.size)
	if not exact_1x:
		target.blend_rect(src, rect, region.position)
		return
	# Copy straight RGBA over empty pixels. Only use the blend where alpha existed.
	var under = target.get_region(region)
	target.blit_rect_mask(src, src, rect, region.position)
	if not under.is_invisible():
		var mixed = under.duplicate()
		mixed.blend_rect(src, rect, Vector2i.ZERO)
		target.blit_rect_mask(mixed, under, Rect2i(Vector2i.ZERO, region.size), region.position)


func render(j, preview = false, filters = true, only_piece = -1, include_experimental_light = true):
	var target = Image.create(w(), h(), false, Image.FORMAT_RGBA8)
	var row = p.frames[j]
	var canvas = Rect2i(Vector2i.ZERO, target.get_size())
	for i in ([only_piece] if only_piece >= 0 else layers(row)):
		if preview and hidden_in_preview(i):
			continue
		var plan = raster(row, i)
		var src = images[i]
		var kind = rotation_kind(i, plan)
		if kind != 1:
			var rotated = rotation_tile(i, plan, kind, canvas)
			if rotated != null:
				var dst = plan.base + rotated[1]
				if filters and p.seams:
					var clipped = canvas.intersection(Rect2i(dst, rotated[0].get_size()))
					for y in range(clipped.position.y, clipped.end.y):
						for x in range(clipped.position.x, clipped.end.x):
							var pos = Vector2i(x, y)
							place_pixel(target, rotated[0], pos - dst, pos, true)
				else:
					blit(target, rotated[0], dst, canvas)
			continue
		var exact_1x = int(p.rotation_modes[i]) == 1 and scale_of(i) == 1.0 and float(p.sizes[i]) == 1.0
		if plan.turn == 0 and plan.b == 0 and plan.size == plan.extent and not (filters and p.seams):
			var dst = plan.base - plan.pivot
			if plan.flip:
				dst.x = plan.base.x + plan.pivot.x - plan.size.x
				src = src.duplicate()
				src.flip_x()
			blit(target, src, dst, canvas, exact_1x)
			continue
		if plan.extent.x * plan.extent.y <= 32768:
			if not (filters and p.seams):
				var tile = stamp(src, plan)
				if tile != null:
					blit(target, tile[0], plan.base + tile[1], canvas, exact_1x)
					continue
			var mapped = pixel_map(plan)
			var points: PackedVector2Array = mapped[0]
			var samples: PackedVector2Array = mapped[1]
			var origin: Vector2i = plan.base
			for index in points.size():
				var pos = origin + Vector2i(points[index])
				if canvas.has_point(pos):
					place_pixel(target, src, Vector2i(samples[index]), pos, filters, exact_1x)
			continue
		var region = canvas.intersection(plan.bounds)
		for y in range(region.position.y, region.end.y):
			for x in range(region.position.x, region.end.x):
				var v = source_at(plan, Vector2i(x, y))
				if v.x < 0:
					continue
				place_pixel(target, src, v, Vector2i(x, y), filters, exact_1x)
	_apply_frame_retouch(target, j, preview, only_piece)
	if filters and p.clean:
		clean(target)
	if only_piece < 0:
		if include_experimental_light:
			experimental_light_overlay(target, j)
		paint_over(target, j)
	return target


const TEAM=[0xb000b0ff,0xff00ffff,0xff90ffff]

func clean(im):
	var pal = []
	for v in p.palette:
		pal.append(Color8(int(v[0]), int(v[1]), int(v[2])))
	var cache = {}
	var orig = im.duplicate()
	var area = im.get_used_rect()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var c = orig.get_pixel(x, y)
			if c.a == 0:
				if x == 0 or y == 0 or x == w() - 1 or y == h() - 1:
					continue
				if (
					(
						orig.get_pixel(x - 1, y).a
						* orig.get_pixel(x + 1, y).a
						* orig.get_pixel(x, y - 1).a
						* orig.get_pixel(x, y + 1).a
					)
					== 0
				):
					continue
				c = orig.get_pixel(x, y - 1)
				if c.to_rgba32() in TEAM:continue
			if c.to_rgba32() in TEAM:
				im.set_pixel(x,y,c)
				continue
			if not cache.has(c):
				cache[c]=c
				var best = INF
				for col in pal:
					if col.to_rgba32() in TEAM:continue
					var d = Vector3(c.r - col.r, c.g - col.g, c.b - col.b).length_squared()
					if d < best:
						best = d
						cache[c] = col
			im.set_pixel(x, y, cache[c])


# Presentation only. p.order resolves Z ties and must remain independent.
func tree_order():
	var result = []
	var stored = p.get("tree_order",[])
	if stored is Array:
		for id in stored:
			if good(id) and id == int(id) and id >= 0 and id < images.size() and not result.has(int(id)):
				result.append(int(id))
	for id in images.size():
		if not result.has(id):
			result.append(id)
	return result


func reparent_bone(parent):
	var r = p.rig.duplicate(true)
	r[k][0] = parent
	if not valid_rig(r):
		return false
	record()
	for a in [p] + p.clips:
		for j in a.frames.size():
			var row = a.frames[j]
			var t = world(row, parent).affine_inverse() * world(row, k)
			row[k][0] = t.origin.x - r[k][1]
			row[k][1] = t.origin.y - r[k][2]
			row[k][2] = rad_to_deg(t.get_rotation())
			a.keys[j][k] = true
	if int(p.rig[k][0]) != int(parent):
		remove_exact_attachment(k)
	p.rig = r
	unlocked.erase(k)
	return true


func pivot(delta):
	if delta != Vector2.ZERO: p.pivot_status[k] = "authored"
	var r = p.rig[k]
	r[3] += delta.x
	r[4] += delta.y
	for a in [p] + p.clips:
		for row in a.frames:
			var v = row[k]
			var offset = Vector2(-delta.x if v[4] else delta.x, delta.y) * scale_of(k)
			var d = offset.rotated(deg_to_rad(v[2]))
			v[0] += d.x
			v[1] += d.y
			for i in images.size():
				if int(p.rig[i][0]) == k:
					row[i][0] -= offset.x
					row[i][1] -= offset.y


func endpoint():
	var size = Vector2(images[k].get_size()) / p.sizes[k]
	return Vector2(size.x - p.rig[k][3], 0) if size.x > size.y else Vector2(0, size.y - p.rig[k][4])


func solve(target):
	var parent = int(p.rig[k][0])
	if parent < 0:
		return false
	var row = p.frames[f]
	var space = world(row, int(p.rig[parent][0])).affine_inverse()
	var aim = space * target - space * world(row, parent).origin
	var v = Vector2(p.rig[k][1] + pose()[0], p.rig[k][2] + pose()[1])
	var end = endpoint()
	var l = v.length()
	var b = end.length()
	if minf(l, b) < 0.001:
		return false
	var bend = (
		acos(clampf((aim.length_squared() - l * l - b * b) / (2 * l * b), -1, 1))
		* (-1 if sin(deg_to_rad(pose()[2]) + end.angle() - v.angle()) < 0 else 1)
	)
	var theta = aim.angle() - Vector2(l + b * cos(bend), b * sin(bend)).angle()
	var pins = capture_links([parent,k])
	row[parent][2] = wrapf(rad_to_deg(theta - v.angle()), -180, 180)
	pose()[2] = wrapf(rad_to_deg(theta + bend - end.angle()) - row[parent][2], -180, 180)
	p.keys[f][parent] = true
	p.keys[f][k] = true
	_interpolate(parent)
	_interpolate(k)
	restore_links(pins)
	return true


# Older projects may have a blank helper at index zero. Leave authored bones intact.
func has_blank_helper():
	if images.is_empty() or p.names[0] != "Raíz" or images[0].get_size() != Vector2i.ONE:
		return false
	var r = p.rig[0]
	if r[0] != -1 or r[1] != 40 or r[2] != 78 or r[3] != 0 or r[4] != 0:
		return false
	if images[0].get_pixel(0, 0).a > 0 or p.rig.any(func(entry): return entry[0] == 0):
		return false
	for clip in [p] + p.clips:
		for frame in clip.frames:
			for value in frame[0]:
				if value != 0:
					return false
	return true


func available_slots():
	return 64 if images.size() == 1 and has_blank_helper() else 64 - images.size()


# Commit an independent image from the Drawing workspace, already expressed
# in visible 1x canvas pixels. Validate before recording or mutating anything.
func add_drawn_piece(ink: Image, at: Vector2i, label: String = "Dibujo") -> Dictionary:
	if ink == null or ink.is_empty():
		return {"ok": false, "error": "empty"}
	var used := ink.get_used_rect()
	if not used.has_area():
		return {"ok": false, "error": "empty"}
	if images.size() >= 64:
		return {"ok": false, "error": "piece_limit"}
	var bounds := Rect2i(at + used.position, used.size)
	if not Rect2i(0, 0, w(), h()).encloses(bounds) or used.size.x > 4096 or used.size.y > 4096:
		return {"ok": false, "error": "bounds"}
	for anim in [p] + p.clips:
		if not anim.get("frame_retouch", {}).is_empty():
			# The retouch guard covers the entire old rig and compositing order.
			# Do not silently invalidate authored frame corrections.
			return {"ok": false, "error": "retouch_conflict"}
	var crop := ink.get_region(used)
	crop.convert(Image.FORMAT_RGBA8)
	var root_transform: Transform2D = world(p.frames[f], -1)
	var anchor: Vector2 = Vector2(bounds.position)
	if p.west:
		anchor.x += bounds.size.x
		crop.flip_x()
	var local: Vector2 = root_transform.affine_inverse() * anchor
	var png := crop.save_png_to_buffer()
	if png.is_empty():
		return {"ok": false, "error": "encode"}
	var name := label.strip_edges()
	if name.is_empty():
		name = "Dibujo"
	var unique := name
	var suffix := 2
	while unique in p.names:
		unique = "%s %d" % [name, suffix]
		suffix += 1
	record()
	var id := images.size()
	images.append(crop)
	p.png.append("data:image/png;base64," + Marshalls.raw_to_base64(png))
	p.names.append(unique)
	p.rig.append([-1, local.x, local.y, 0, 0])
	p.pivot_status.append("authored")
	p.sizes.append(1)
	p.scales.append(100)
	p.rotation_modes.append(1)
	p.order.append(id)
	for anim in [p] + p.clips:
		for j in anim.frames.size():
			var top := 0.0
			for existing in anim.frames[j]:
				top = maxf(top, float(existing[3]))
			anim.frames[j].append([0, 0, 0, top, 0])
			anim.keys[j].append(j == 0)
			anim.curves[j].append("linear")
	k = id
	return {"ok": true, "piece": id}


func add_png(im, label, scale, replace, snapshot=true):
	if snapshot:record()
	if not replace and images.size() == 1 and has_blank_helper():
		k = 0
		p.names[0] = label
		p.rig[0] = [-1, roundi(w() / 2.), roundi(h() / 2.), roundi(im.get_width() / (2. * scale)), roundi(im.get_height() / (2. * scale))]
		p.scales[0] = 100
		p.rotation_modes[0] = 0
		hidden.clear()
		preview_revealed.clear()
		unlocked.clear()
		replace = true
	if not replace:
		k = images.size()
		p.rotation_modes.append(0)
		p.scales.append(100)
		p.names.append(label)
		p.pivot_status.append("unknown")
		p.sizes.append(scale)
		p.order.append(k)
		p.rig.append(
			[
				-1,
				roundi(w() / 2.),
				roundi(h() / 2.),
				roundi(im.get_width() / (2. * scale)),
				roundi(im.get_height() / (2. * scale))
			]
		)
		images.append(im)
		p.png.append("")
		for a in [p] + p.clips:
			for j in a.frames.size():
				var top = 0
				for pose_data in a.frames[j]:
					top = maxi(top, int(pose_data[3]) + 1)
				a.frames[j].append([0, 0, 0, top, 0])
				a.keys[j].append(j == 0)
				a.curves[j].append("linear")
	if replace:
		_clear_all_frame_retouchements()
		clear_exact_attachments_for_piece(k)
	im.convert(Image.FORMAT_RGBA8)
	images[k] = im
	p.pivot_status[k] = "unknown"
	p.sizes[k] = scale
	p.png[k] = "data:image/png;base64," + Marshalls.raw_to_base64(im.save_png_to_buffer())


func remove():
	if images.size() < 2:
		return false
	for r in p.rig:
		if int(r[0]) == k:
			return false
	record()
	_clear_all_frame_retouchements()
	_remap_exact_attachments_after_remove(k)
	if p.has("tree_order"):
		var order = tree_order()
		order.erase(k)
		p.tree_order = order.map(func(id): return id-1 if id > k else id)
	for arr in [p.names, p.rig, p.png, p.sizes, p.scales, p.rotation_modes, p.pivot_status, images]:
		arr.remove_at(k)
	for r in p.rig:
		if r[0] > k:
			r[0] -= 1
	var state = {}
	for key in p.get("branches", {}):
		var id = int(key)
		if id != k:
			state[str(id - 1 if id > k else id)] = p.branches[key]
	p.branches = state
	p.order = range(images.size())
	hidden.clear()
	preview_revealed.clear()
	unlocked.clear()
	for a in [p] + p.clips:
		for field in ["frames", "keys", "curves"]:
			for row in a[field]:
				row.remove_at(k)
	k = 0
	return true


func metadata():
	var cols = mini(n(), int(8192 / w()))
	return {
		"animacion": p.name,
		"cuadros_exportados": n(),
		"fps": p.fps,
		"loop": p.loop,
		"west": p.west,
		"numero_ciclo": p.number,
		"archivo_hoja": export_prefix() + "_hoja_nativa.png",
		"archivo_mascara_equipo": export_prefix() + "_mascara_equipo.png",
		"grilla": {"columnas": cols, "filas": ceili(float(n()) / cols)},
		"celda": {"ancho": w(), "alto": h()},
		"pivote_pies": {"x": floori(w() / 2.), "y": h() - 2}
	}


const ACTIONS = ["IDLE", "WALK", "ATTACK", "DEATH"]


func pack(folder, action = ""):
	var prefix = action if ACTIONS.has(action) else export_prefix(action)
	var ids = range(n())
	if action.length() > 128 or (action != "" and action.strip_edges() == ""):
		return false
	var total = 0
	var team = 0
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	var data = metadata()
	data.numero_ciclo = p.number
	if action != "":
		data.animacion = action
	data.archivo_hoja = prefix + "_hoja_nativa.png"
	data.archivo_mascara_equipo = prefix + "_mascara_equipo.png"
	data.cuadros_originales = n()
	data.cuadros_exportados = ids.size()
	data.indices_usados = ids
	data.paleta_colores = p.palette.size()
	var cols = data.grilla.columnas
	if data.grilla.filas * h() > 16384 or w() * cols * h() * data.grilla.filas > 67108864:
		return false
	var sheet = Image.create(w() * cols, h() * data.grilla.filas, false, Image.FORMAT_RGBA8)
	var mask = Image.create(sheet.get_width(), sheet.get_height(), false, Image.FORMAT_RGBA8)
	var tres = '[gd_resource type="SpriteFrames" format=3]\n[ext_resource type="Texture2D" path="FORJA_hoja_nativa.png" id="1"]\n'
	var items = []
	for j in ids.size():
		var im = render(ids[j])
		var pos = Vector2i(j % cols * w(), int(j / cols) * h())
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), pos)
		var rect = im.get_used_rect()
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				if im.get_pixel(x, y).a > 0:
					total += 1
				if im.get_pixel(x, y).to_rgba32() in [0xb000b0ff, 0xff00ffff, 0xff90ffff]:
					mask.set_pixelv(pos + Vector2i(x, y), Color.WHITE)
					team += 1
		tres += (
			'[sub_resource type="AtlasTexture" id="a%d"]\natlas = ExtResource("1")\nregion = Rect2(%d,%d,%d,%d)\n'
			% [j, pos.x, pos.y, w(), h()]
		)
		items.append('{"duration":1.0,"texture":SubResource("a%d")}' % j)
	data.pixeles_equipo_pct = round(10000. * team / maxi(1, total)) / 100.
	var title = JSON.stringify(str(data.animacion).validate_filename().replace("&", "_"))
	tres += (
		'[resource]\nanimations = [{"frames":['
		+ ",".join(items)
		+ '],"loop":'
		+ JSON.stringify(data.loop)
		+ ',"name":&'
		+ title
		+ ',"speed":'
		+ str(float(data.fps))
		+ "}]\n"
	)
	var scene = (
		'[gd_scene format=3]\n[ext_resource type="SpriteFrames" path="FORJA.tres" id="1"]\n[node name="Unidad" type="AnimatedSprite2D"]\ntexture_filter = 1\nsprite_frames = ExtResource("1")\nanimation = &'
		+ title
		+ "\nautoplay = "
		+ title
		+ "\ncentered = false\noffset = Vector2(%d,%d)\n" % [-data.pivote_pies.x, -data.pivote_pies.y]
	)
	if (
		sheet.save_png(folder.path_join(data.archivo_hoja)) != OK
		or mask.save_png(folder.path_join(data.archivo_mascara_equipo)) != OK
	):
		return false
	var files = {
		prefix + ".tres": tres.replace("FORJA_hoja", prefix + "_hoja"),
		prefix + ".tscn": scene.replace("FORJA.tres", prefix + ".tres"),
		prefix + "_godot.json": JSON.stringify(data, "  ")
	}
	for filename in files:
		var path = folder.path_join(filename)
		var bytes = files[filename].to_utf8_buffer()
		var stream = FileAccess.open(path, FileAccess.WRITE)
		if not stream:
			return false
		var stored = stream.store_buffer(bytes)
		stream.flush()
		var write_error = stream.get_error()
		stream.close()
		if not stored or write_error != OK:
			return false
		# Some buffered writes can fail only when flushing or closing.
		var written = FileAccess.open(path, FileAccess.READ)
		if not written:
			return false
		var complete = written.get_length() == bytes.size()
		written.close()
		if not complete:
			return false
	return true


func apply_keys(list):
	if not list is Array or list.is_empty() or list.size() > 38400:
		return false
	list = list.duplicate(true)
	var spans = {}
	var isolated = {}
	var relative_ids = {}
	var required = n()
	for a in list:
		if not a is Dictionary or not a.has_all(["bone", "frame"]):
			return false
		for field in ["bone", "frame", "x", "y", "rotation", "depth"]:
			if a.has(field) and not good(a[field]):
				return false
		var i = int(a.bone)
		var j = int(a.frame) - 1
		if j < 0 or j >= 600 or i < 0 or i >= images.size() or i != a.bone or j + 1 != a.frame:
			return false
		for key in ["dX","dY","dGiro","dx","dy","dgiro"]:
			if not a.has(key): continue
			if j > 0: relative_ids[i] = true
			var axis = ["dx","dy","dgiro"].find(key.to_lower())
			var channel = ["x","y","rotation"][axis]
			if a.has(channel) or not good(a[key]) or absf(a[key]) > 4096: return false
			a[channel] = p.frames[0][i][axis] + a[key]
		var solo = a.get("solo",a.get("anclar_hijos",0))
		if not solo is bool and (not good(solo) or solo not in [0,1,0.,1.]): return false
		if solo:
			if j > 0: relative_ids[i] = true
			if not isolated.has(i): isolated[i] = {}
			isolated[i][j] = true
		if a.has("flip") and not a.flip is bool:
			return false
		if not a.get("easing", "linear") in ["linear", "smooth", "hold", "in", "out"]:
			return false
		if j >= n():
			required = maxi(required, j + 1)
		if not spans.has(i):
			spans[i] = Vector2i(j, j)
		spans[i] = Vector2i(mini(spans[i].x, j), maxi(spans[i].y, j))
	record()
	for id in relative_ids: p.keys[0][id] = true
	if required > n():
		set_length(required)
	var pinned = capture_links(spans.keys())
	# Evaluate a reference track without the isolated edits. This also pins
	# intermediate frames under curved rotations, including looping intervals.
	var reference = null
	if not isolated.is_empty():
		reference = get_script().new()
		reference.p = {"frames":p.frames.duplicate(true),"keys":p.keys.duplicate(true),
			"curves":p.curves.duplicate(true),"loop":p.loop}
	for i in spans:
		for j in range(spans[i].x + 1, spans[i].y):
			p.keys[j][i] = false
	for a in list:
		var i = int(a.bone)
		var j = int(a.frame) - 1
		var v = p.frames[j][i]
		p.frames[j][i] = [
			a.get("x", v[0]),
			a.get("y", v[1]),
			wrapf(a.get("rotation", v[2]), -180, 180),
			a.get("depth", v[3]),
			int(a.get("flip", v[4]))
		]
		p.keys[j][i] = true
		p.curves[j][i] = a.get("easing", "linear")
	for i in spans:
		_interpolate(i)
	if reference:
		for i in isolated:
			var mixed = false
			for a in list:
				if int(a.bone) != i: continue
				var j = int(a.frame)-1
				if isolated[i].has(j): continue
				mixed = true
				reference.p.frames[j][i] = p.frames[j][i].duplicate()
				reference.p.keys[j][i] = true
				reference.p.curves[j][i] = p.curves[j][i]
			if mixed: reference.rebuild(i)
		var raw = p.frames.duplicate(true)
		for child in images.size():
			var parent = int(p.rig[child][0])
			if not isolated.has(parent): continue
			var r = p.rig[parent]
			var c = p.rig[child]
			for j in n():
				var src = reference.p.frames[j][parent]
				var dst = raw[j][parent]
				if src[0]==dst[0] and src[1]==dst[1] and src[2]==dst[2]: continue
				var old = Transform2D(deg_to_rad(src[2]),Vector2(r[1]+src[0],r[2]+src[1]))
				var now = Transform2D(deg_to_rad(dst[2]),Vector2(r[1]+dst[0],r[2]+dst[1]))
				var v = p.frames[j][child]
				var pos = now.affine_inverse() * (old * Vector2(c[1]+v[0],c[2]+v[1]))
				v[0] = pos.x-c[1]
				v[1] = pos.y-c[2]
				v[2] = wrapf(v[2]+src[2]-dst[2],-180,180)
				p.keys[j][child] = true
	restore_links(pinned)
	return true


func set_size(width, height):
	if width != w() or height != h():
		_clear_all_frame_retouchements()
	for r in p.rig:
		if r[0] == -1:
			r[1] += floor(width / 2.) - floor(w() / 2.)
			r[2] += height - h()
	p.W = width
	p.H = height


func demo():
	install(preload("res://mannequin.gd").make())
	_clear_history_stack(history)
	_clear_history_stack(future)
	hidden.clear()
	preview_revealed.clear()
	unlocked.clear()


# View-only switches are intentionally absent from JSON and export.
var hidden = {}
var preview_revealed = {}
# Open links are indexed by the child, independently of its siblings.
var unlocked = {}


# An open chain isolates the bone's eye in both directions.
const HIDE_BRANCH = "branch"


func parent_hides_in_preview(i):
	if hidden.is_empty():
		return false
	while i >= 0 and not unlocked.has(i):
		i = int(p.rig[i][0])
		if i < 0 or unlocked.has(i) or preview_revealed.has(i):
			break
		if is_same(hidden.get(i), HIDE_BRANCH):
			return true
	return false


func inherits_hidden(i):
	return not preview_revealed.has(i) and parent_hides_in_preview(i)


func hidden_in_preview(i):
	return hidden.has(i) or inherits_hidden(i)


func toggle_eye_preview(i: int):
	if hidden_in_preview(i):
		hidden.erase(i)
		if parent_hides_in_preview(i):
			preview_revealed[i] = true
	else:
		preview_revealed.erase(i)
		if not parent_hides_in_preview(i):
			hidden[i] = HIDE_BRANCH
	for key in preview_revealed.keys():
		if not parent_hides_in_preview(key):
			preview_revealed.erase(key)


func scale_of(i):
	return float(p.scales[i]) / 100.


func linked_depth_pieces(i):
	var ids = [i]
	for child in images.size():
		if child == i:
			continue
		var current = child
		while current >= 0 and not unlocked.has(current):
			current = int(p.rig[current][0])
			if current == i:
				ids.append(child)
				break
	return ids


func set_linked_depth(before, i, target, skip_occupied = false):
	var ids = linked_depth_pieces(i)
	var delta = int(target) - int(before[i][3])
	var lower = -1998
	var upper = 1998
	for member in ids:
		lower = maxi(lower, -999 - int(before[member][3]))
		upper = mini(upper, 999 - int(before[member][3]))
	delta = clampi(delta, lower, upper)
	if skip_occupied and delta != 0:
		var occupied = {}
		for j in images.size():
			if j not in ids:
				occupied[int(before[j][3])] = true
		var step = signi(delta)
		while delta >= lower and delta <= upper:
			if not ids.any(func(member): return occupied.has(int(before[member][3]) + delta)):
				break
			delta += step
		if delta < lower or delta > upper:
			delta = 0
	for member in ids:
		var z = int(before[member][3]) + delta
		if p.frames[f][member][3] != z:
			p.frames[f][member][3] = z
			mark(member)


func linked_move_roots(ids) -> Dictionary:
	var selected := {}
	for i in ids:
		var top = i
		while not unlocked.has(top) and p.rig[top][0] >= 0:
			top = int(p.rig[top][0])
		selected[top] = true
	return selected


# Use the original drag pose for the active frame and the full previous
# trajectory elsewhere. Never interpolate a negative delta independently.
func move_linked(before, ids, delta):
	var selected := linked_move_roots(ids)
	var tracks = capture_links(selected.keys(),before)
	var row = p.frames[f]
	for i in selected:
		var parent = int(p.rig[i][0])
		var ancestor = parent
		while ancestor >= 0 and not selected.has(ancestor) and not unlocked.has(ancestor):
			ancestor = int(p.rig[ancestor][0])
		var local = Vector2.ZERO if selected.has(ancestor) else world(before,parent).basis_xform_inv(delta)
		row[i][0] = before[i][0] + local.x
		row[i][1] = before[i][1] + local.y
		p.keys[f][i] = true
		_interpolate(i)
	restore_links(tracks)


func translate_group(before, ids, delta):
	var row = p.frames[f]
	var roots = []
	for i in ids:
		var parent = int(p.rig[i][0])
		var ancestor = parent
		while ancestor >= 0 and not ids.has(ancestor):
			ancestor = int(p.rig[ancestor][0])
		if ancestor >= 0:
			continue
		roots.append(i)
		var local = world(before, parent).basis_xform_inv(delta)
		row[i][0] = before[i][0] + local.x
		row[i][1] = before[i][1] + local.y
		mark(i,before)


func paint(x, y, color):
	if x < 0 or y < 0 or x >= w() or y >= h():
		return
	var frame = str(f)
	if not p.paint.has(frame):
		p.paint[frame] = {}
	p.paint[frame]["%d,%d" % [x, y]] = color.to_html(true)


func paint_over(target, j):
	var layer = p.paint.get(str(j), {})
	for pos in layer:
		var xy = pos.split(",")
		if xy.size() != 2:
			continue
		var x = int(xy[0])
		var y = int(xy[1])
		if x >= 0 and y >= 0 and x < w() and y < h():
			target.set_pixel(x, y, Color(layer[pos]))


# Replace dark seams only when the underlying sprite is opaque and
# the current sprite has a colored neighbour. Preserve the silhouette.
func soften_overlap(src, v, under):
	if under.a < 0.5:
		return Color("09090b")
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var next = v + d
		if not Rect2i(Vector2i.ZERO, src.get_size()).has_point(next):
			continue
		var sample = src.get_pixelv(next)
		if sample.a > 0.5 and sample.to_rgba32() != 0x09090bff and sample.to_rgba32() not in TEAM:
			return sample
	return Color("09090b") if under.to_rgba32() in TEAM else under


func parse_poses(text):
	var frame = f + 1
	var pending = {}
	var aliases = {
		"dx":"dX","dy":"dY","dgiro":"dGiro","solo":"solo","anclar_hijos":"solo",
		"x": "x",
		"y": "y",
		"giro": "rotation",
		"rot": "rotation",
		"rotation": "rotation",
		"z": "depth",
		"depth": "depth"
	}
	var line_no = 0
	for original in text.split("\n"):
		line_no += 1
		var line = original.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var err = tr("Línea %d · ") % line_no
		var prefix = line.get_slice(":", 0).strip_edges()
		if line.contains(":") and prefix.to_upper().begins_with("F") and prefix.substr(1).is_valid_int():
			frame = int(prefix.substr(1))
			if frame < 1 or frame > 600:
				return {"error": err + tr("cuadro fuera de rango")}
			line = line.substr(line.find(":") + 1).strip_edges()
			if line == "":
				continue
		var fields = line.split("|")
		if fields.size() < 2:
			return {"error": err + tr("faltan valores separados por |")}
		var name = fields[0].strip_edges().to_lower()
		var id = -1
		for i in p.names.size():
			if p.names[i].to_lower() == name:
				if id != -1:
					return {"error": err + tr("nombre repetido en el rig")}
				id = i
		if id < 0:
			return {"error": err + tr("no existe ") + fields[0]}
		var key = "%d-%d" % [frame, id]
		var entry = pending.get(key, {"bone": id, "frame": frame})
		for token in fields.slice(1):
			var pair = token.split(":")
			if pair.size() != 2:
				return {"error": err + tr("se esperaba Campo:valor")}
			var field = aliases.get(pair[0].strip_edges().to_lower(), "")
			var val = pair[1].strip_edges().replace(",", ".")
			if (
				field == ""
				or not val.is_valid_float()
				or not is_finite(float(val))
				or absf(float(val)) > 4096
			):
				return {"error": err + tr("valor inválido en ") + token}
			if field == "depth" and (not val.is_valid_int() or absf(float(val)) > 999):
				return {"error": err + tr("Z debe ser un entero entre -999 y 999")}
			if field == "solo" and val not in ["0","1"]:
				return {"error":err+"solo: 0 / 1"}
			var opposite = {"dX":"x","dY":"y","dGiro":"rotation","x":"dX","y":"dY","rotation":"dGiro"}
			if opposite.has(field) and entry.has(opposite[field]):
				return {"error":err + field + " / " + opposite[field]}
			entry[field] = float(val)
		pending[key] = entry
	if pending.is_empty():
		return {"error": "Pegá al menos una pose."}
	return {"keys": pending.values()}


func copy_parts(ids):
	var parts = []
	for i in ids:
		var parent = int(p.rig[i][0])
		var part = {"index":i, "label":p.names[i], "image":images[i].duplicate(),
			"parent_name":p.names[parent] if parent >= 0 else "",
			"png":p.png[i], "rig":p.rig[i].duplicate(), "size":p.sizes[i],
			"mode":p.rotation_modes[i], "scale":p.scales[i], "pivot_status":p.pivot_status[i], "tracks":{}, "pose":p.frames[f][i].duplicate()}
		for anim in p.clips + [p]:
			var track = []
			for j in anim.frames.size():
				track.append([anim.frames[j][i].duplicate(), anim.keys[j][i], anim.curves[j][i]])
			part.tracks[anim.name] = track
		parts.append(part)
	return parts


func paste_parts(parts):
	if parts.is_empty() or images.size() + parts.size() > 64:
		return false
	record()
	var mapping = {}
	for part in parts:
		mapping[part.index] = images.size() + mapping.size()
	var original_count = images.size()
	for part in parts:
		var idx = images.size()
		var label = part.label + " copia"
		var suffix = 2
		while p.names.has(label):
			label = part.label + " copia " + str(suffix)
			suffix += 1
		var rig = part.rig.duplicate()
		var parent = int(rig[0])
		if mapping.has(parent):
			rig[0] = mapping[parent]
		elif parent >= original_count or (parent >= 0 and p.names[parent] != part.parent_name):
			rig[0] = -1
		p.names.append(label)
		p.png.append(part.png)
		p.rig.append(rig)
		p.pivot_status.append(part.get("pivot_status", "legacy"))
		p.sizes.append(part.size)
		p.rotation_modes.append(part.mode)
		p.scales.append(part.scale)
		p.order.append(idx)
		images.append(part.image.duplicate())
		for anim in [p] + p.clips:
			var track = part.tracks.get(anim.name, [])
			for j in anim.frames.size():
				var sample = track[mini(j, track.size()-1)] if track else [part.pose, true, "linear"]
				var v = sample[0].duplicate()
				if not mapping.has(parent):
					v[0] += 1
				anim.frames[j].append(v)
				anim.keys[j].append(sample[1])
				anim.curves[j].append(sample[2])
		k = idx
	return true


func duplicate_piece():
	return paste_parts(copy_parts([k]))

const EXPERIMENTAL_LIGHT = preload("res://experimental_light.gd")
const EXPERIMENTAL_LIGHT_PX := 262144
const EXPERIMENTAL_LIGHT_MAX_STORE := 500000

func a_has_experimental_light() -> bool:
	return not p.get("experimental_light", {}).is_empty()

func valid_experimental_light(store) -> bool:
	if not store is Dictionary or store.size() > 6000:
		return false
	var count := 0
	for key in store:
		var entry = store[key]
		if not key is String or not entry is Dictionary or not entry.get("guard","") is String or not entry.get("pixels",{}) is Dictionary:
			return false
		if entry.has("sun"):
			var sun = entry.sun
			if not sun is Array or sun.size() != 2 or not sun.all(good):
				return false
		if entry.has("recipe"):
			var recipe = entry.recipe
			if not recipe is Dictionary or not recipe.get("assignments",{}) is Dictionary or recipe.get("assignments",{}).size()>64 or not good(recipe.get("strength",0)) or not good(recipe.get("range",0)):
				return false
			for piece in recipe.get("assignments",{}):
				var material = recipe.assignments[piece]
				if not str(piece).is_valid_int() or int(piece)<0 or int(piece)>=64 or not material in EXPERIMENTAL_LIGHT.MATERIALS:
					return false
		count += entry.get("pixels", {}).size()
		if count > EXPERIMENTAL_LIGHT_MAX_STORE:
			return false
		for idx in entry.get("pixels", {}):
			var color = entry.pixels[idx]
			if not idx is String or not idx.is_valid_int() or int(idx)<0 or int(idx)>=EXPERIMENTAL_LIGHT_PX or not color is String or color.length()!=8 or not color.is_valid_html_color():
				return false
	return true

func experimental_light_key(j: int) -> String:
	return "%d:%d" % [int(p.number),j]

func experimental_light_guard(j: int) -> String:
	return _frame_retouch_guard(j) + str(p.get("clean",false)) + str(p.get("seams",false))

func experimental_light_entry(j: int) -> Dictionary:
	var entry: Dictionary = p.get("experimental_light",{}).get(experimental_light_key(j),{})
	return entry if not entry.is_empty() and entry.get("guard") == experimental_light_guard(j) else {}

func experimental_light_overlay(target: Image, j: int):
	var entry := experimental_light_entry(j)
	if entry.is_empty():
		return
	for idx in entry.pixels:
		var i := int(idx)
		if i >= 0 and i < w()*h():
			target.set_pixel(i%w(),i/w(),Color.html(entry.pixels[idx]))

func experimental_light_preview_frame(j: int, pos: Vector2, options: Dictionary) -> Image:
	var base: Image = render(j,false,true,-1,false)
	var assignments: Dictionary = options.get("assignments", {})
	if assignments.is_empty() or not EXPERIMENTAL_LIGHT.supports(base):
		return base
	var canvas := Rect2i(Vector2i.ZERO,base.get_size())
	var plain := Image.create(w(),h(),false,Image.FORMAT_RGBA8)
	var lit := Image.create(w(),h(),false,Image.FORMAT_RGBA8)
	var strength := clampf(float(options.get("strength",1.0)),0.0,2.0)
	var reach := clampi(int(options.get("range",5)),1,11)
	for id in layers(p.frames[j]):
		var piece_image: Image = render(j,false,false,id,false)
		blit(plain,piece_image,Vector2i.ZERO,canvas,true)
		var material := str(assignments.get(id,assignments.get(str(id),"neutral")))
		var effect: Image = piece_image if material == "neutral" else EXPERIMENTAL_LIGHT.shade(piece_image,pos,material,strength,reach)
		blit(lit,effect,Vector2i.ZERO,canvas,true)
	var before := plain.get_data()
	var after := lit.get_data()
	var target := base.get_data()
	var paint_data: Dictionary = p.paint.get(str(j),{})
	for i in w()*h():
		var k: int = int(i)*4
		if before[k]==after[k] and before[k+1]==after[k+1] and before[k+2]==after[k+2] and before[k+3]==after[k+3]:
			continue
		if paint_data.has("%d,%d" % [i%w(),i/w()]):
			continue
		for c in 4:
			target[k+c] = after[k+c]
	return Image.create_from_data(w(),h(),false,Image.FORMAT_RGBA8,target)

func experimental_light_bake(position: Vector2, options: Dictionary) -> String:
	if w()*h() > EXPERIMENTAL_LIGHT_PX:
		return "size"
	var whole := bool(options.get("whole_cycle",false))
	if whole and n()*w()*h()*maxi(images.size(),1) > 32000000:
		return "cycle_limit"
	var store: Dictionary = p.get("experimental_light",{}).duplicate(true)
	var assignments := {}
	var chosen: Dictionary = options.get("assignments",{})
	for key in chosen:
		var material := str(chosen[key])
		if str(key).is_valid_int() and int(key)>=0 and int(key)<images.size() and material in EXPERIMENTAL_LIGHT.MATERIALS:
			assignments[str(int(key))] = material
	var recipe := {"assignments":assignments,"strength":clampf(float(options.get("strength",1.0)),0.0,2.0),"range":clampi(int(options.get("range",5)),1,11)}
	for j in (range(n()) if whole else [f]):
		var base: Image = render(j,false,true,-1,false)
		var baked := experimental_light_preview_frame(j,position,options)
		var a := base.get_data()
		var b := baked.get_data()
		var diff := {}
		for i in w()*h():
			var k: int = int(i)*4
			if a[k]!=b[k] or a[k+1]!=b[k+1] or a[k+2]!=b[k+2] or a[k+3]!=b[k+3]:
				diff[str(i)] = "%02x%02x%02x%02x" % [b[k],b[k+1],b[k+2],b[k+3]]
		var key := experimental_light_key(j)
		if diff.is_empty():
			store.erase(key)
		else:
			store[key] = {"guard":experimental_light_guard(j),"pixels":diff,"sun":[position.x,position.y],"recipe":recipe}
	if not valid_experimental_light(store):
		return "store_limit"
	if store == p.get("experimental_light",{}):
		return "same"
	record()
	if store.is_empty():
		p.erase("experimental_light")
	else:
		p.experimental_light = store
	return ""

func experimental_light_erase(j: int, point: Vector2i, snapshot := true) -> bool:
	if not Rect2i(0,0,w(),h()).has_point(point):
		return false
	var entry := experimental_light_entry(j)
	var idx := str(point.y*w()+point.x)
	if entry.is_empty() or not entry.pixels.has(idx):
		return false
	if snapshot:
		record()
	entry.pixels.erase(idx)
	if entry.pixels.is_empty():
		p.experimental_light.erase(experimental_light_key(j))
		if p.experimental_light.is_empty():
			p.erase("experimental_light")
	return true


func experimental_light_saved_position(j: int):
	var entry := experimental_light_entry(j)
	var sun = entry.get("sun",[])
	if sun is Array and sun.size() == 2 and sun.all(good):
		return Vector2(float(sun[0]),float(sun[1]))
	return null


func experimental_light_saved_options(j: int) -> Dictionary:
	var entry := experimental_light_entry(j)
	var recipe: Dictionary = entry.get("recipe",{})
	return recipe.duplicate(true)
