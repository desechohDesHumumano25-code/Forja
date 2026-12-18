extends Control
## Holds to detach, then shows only the corresponding return target while dragging.

signal detach_requested(index: int, pointer: Vector2)
signal attach_requested(index: int)

const HOLD_SECONDS := 0.65
const SNAP_DRAG_MINIMUM_SQUARED := 144.0

var active := false
var over_target := false
var _index := -1
var _token := 0
var _timer: SceneTreeTimer
var _anchor := Vector2.ZERO
var _pointer := Vector2.ZERO
var _press := Vector2.ZERO
var _target := Rect2()
var _outline := Rect2()
var _leaving := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	hide()


func _exit_tree() -> void:
	cancel()


func busy() -> bool:
	return _index >= 0


func arm(index: int, pointer: Vector2) -> void:
	cancel()
	if index < 0 or not pointer.is_finite() or not is_inside_tree():
		return
	_index = index
	_pointer = pointer
	_press = pointer
	_timer = get_tree().create_timer(HOLD_SECONDS, true, false, true)
	_timer.timeout.connect(_hold_elapsed.bind(_token), CONNECT_ONE_SHOT)


func _hold_elapsed(token: int) -> void:
	if token != _token or not busy() or not is_inside_tree():
		return
	_timer = null
	detach_requested.emit(_index, _pointer)
	if not active:
		cancel()


func begin_drag(index: int, pointer: Vector2, target: Rect2, outline: Rect2) -> void:
	var detaching := busy() and not active
	cancel()
	_index = index
	_leaving = detaching
	_anchor = pointer
	_pointer = pointer
	active = true
	set_snap_rects(target, outline)
	show()


func set_snap_rects(target: Rect2, outline: Rect2) -> void:
	_target = target
	_outline = outline
	_sync_target()


func motion(pos: Vector2) -> void:
	if not busy() or not pos.is_finite() or pos == _pointer:
		return
	if not active and _press.distance_squared_to(pos) >= SNAP_DRAG_MINIMUM_SQUARED:
		_hold_elapsed(_token)
		if not active:
			return
	_pointer = pos
	if active:
		_sync_target()


func release(pos: Vector2) -> void:
	if not busy():
		return
	if active:
		motion(pos)
	var index := _index
	var attach := active and pos.is_finite() and over_target
	cancel()
	if attach:
		attach_requested.emit(index)


func cancel() -> void:
	if _timer != null:
		var callback := _hold_elapsed.bind(_token)
		if _timer.timeout.is_connected(callback):
			_timer.timeout.disconnect(callback)
		_timer.time_left = 0.0
		_timer = null
	_token += 1
	_index = -1
	active = false
	over_target = false
	hide()


func _sync_target() -> void:
	if not _target.has_point(_pointer):
		_leaving = false
	over_target = active and not _leaving and _target.has_point(_pointer) and _anchor.distance_squared_to(_pointer) >= SNAP_DRAG_MINIMUM_SQUARED
	queue_redraw()


func _draw() -> void:
	if not active or not _target.has_area():
		return
	if _outline.has_area():
		draw_rect(_outline, Color(0.30, 0.65, 0.90, 0.16 if over_target else 0.07))
		draw_rect(_outline.grow(-1.0), Color(0.65, 0.86, 1.0, 0.98 if over_target else 0.78), false, 3.0)
	draw_rect(_target, Color(0.32, 0.67, 0.94, 0.29 if over_target else 0.15))
	draw_rect(_target.grow(-1.0), Color(0.67, 0.89, 1.0, 0.94 if over_target else 0.66), false, 2.0)
