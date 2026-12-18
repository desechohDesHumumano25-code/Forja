extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func quad(x0: int, y0: int, x1: int, y1: int, cut := Vector2i(-1, -1)) -> Dictionary:
	var mask := {}
	for y in range(y0, y1):
		for x in range(x0, x1):
			var pixel := Vector2i(x,y)
			if pixel != cut:
				mask[pixel] = true
	return mask

func test_edges(edges: PackedVector2Array, expected_runs: int, expected_length: float) -> bool:
	var length := 0.0
	for i in range(0, edges.size(), 2):
		var edge := edges[i] - edges[i+1]
		if edge.x != 0 and edge.y != 0:
			return false
		length += edge.length()
	return edges.size() == expected_runs * 2 and length == expected_length

func run() -> void:
	var marker := FileAccess.open("user://welcome-v1", FileAccess.WRITE)
	marker.store_string("1")
	marker.close()
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var single: Dictionary = {Vector2i(3,4): true}
	var solid := quad(0,0,5,4)
	var ring := quad(0,0,5,4,Vector2i(2,2))
	var stepped: Dictionary = {Vector2i(0,0): true, Vector2i(1,0): true, Vector2i(0,1): true}
	var failures: Array[String] = []
	if not test_edges(ui.selection_outline(single), 4, 4.0):
		failures.append("one pixel has four edges")
	if not test_edges(ui.selection_outline(solid), 4, 18.0):
		failures.append("solid rectangle has no internal lines")
	if not test_edges(ui.selection_outline(ring), 8, 22.0):
		failures.append("hole retains only its inner boundary")
	if not test_edges(ui.selection_outline(stepped), 6, 8.0):
		failures.append("concave boundary has no internal grid")
	if not is_same(ui.selection_outline(stepped),ui.selection_outline(stepped)):
		failures.append("unchanged selection reuses its outline")
	if not test_edges(ui.selection_outline(single), 4, 4.0):
		failures.append("changing mask replaces the cached outline")
	ui.queue_free()
	await process_frame
	print("OUTLINE_RESULT ", JSON.stringify({"checks":6,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
