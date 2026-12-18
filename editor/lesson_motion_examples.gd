extends RefCounted
## Adds two editable examples to the isolated lesson project.

const Model = preload("res://model.gd")
const WALK_ANKLE := [
	Vector2(5,69), Vector2(2,69), Vector2(-1,69), Vector2(-5,69),
	Vector2(-5,69), Vector2(-2,65), Vector2(2,63), Vector2(5,66)
]
static func _leg(row: Array, index: int, ankle: Vector2, hip: Vector2, sole: float) -> void:
	var d := ankle - hip
	var aim := d.angle() - PI * 0.5
	var flex := acos(clampf(d.length() / 16.0, 0.0, 1.0))
	var thigh := rad_to_deg(aim - flex)
	var knee := rad_to_deg(2.0 * flex)
	row[index][2] = thigh
	row[index + 1][2] = knee
	row[index + 2][2] = sole - thigh - knee


static func _walk_pose(sample, frame: int) -> Array:
	var row: Array = sample.p.frames[0].duplicate(true)
	var opposite := (frame + 4) % 8
	var dip: float = [0.0,0.7,1.4,0.7,0.0,0.7,1.4,0.7][frame]
	# Feet alternate a fixed ground height and upward swing. Arm motion offsets it.
	row[1][1] = dip
	_leg(row, 6, Vector2(36,0) + WALK_ANKLE[frame], Vector2(36,54 + dip), -7.0 if frame == 5 or frame == 6 else 0.0)
	_leg(row, 9, Vector2(44,0) + WALK_ANKLE[opposite], Vector2(44,54 + dip), -7.0 if opposite == 5 or opposite == 6 else 0.0)
	row[2][2] = 10.0 - WALK_ANKLE[frame].x * 5.2
	row[4][2] = -10.0 - WALK_ANKLE[opposite].x * 5.2
	row[3][2] = -19.0
	row[5][2] = -18.0
	row[0][2] = 2.3 if frame < 4 else -2.3
	row[12][2] = -4.0 + dip * 4.0
	row[13][2] = 3.0 + WALK_ANKLE[frame].x * 0.8
	return row


static func add_to(practice, english: bool) -> bool:
	if practice == null or practice.p.is_empty() or practice.n() != 8:
		return false
	var sample = Model.new()
	sample.demo()
	if practice.p.rig.size() != sample.p.rig.size():
		return false
	# The existing animated exercise stays active and keeps every recorded key.
	practice.stash()
	var idle: Dictionary = sample.cycle()
	idle.name = "Idle" if english else "Reposo"
	idle.number = practice.next_number()
	idle.loop = true
	idle.paint = {}
	practice.p.clips.append(idle)
	var walk: Dictionary = idle.duplicate(true)
	walk.name = "Walk" if english else "Caminata"
	walk.number = practice.next_number()
	walk.fps = 8
	walk.manual_fps = true
	for j in walk.frames.size():
		walk.frames[j] = _walk_pose(sample, j)
		walk.keys[j].fill(true)
		walk.curves[j].fill("linear")
	practice.p.clips.append(walk)
	practice.p.clips.sort_custom(func(left, right): return left.number < right.number)
	return true
