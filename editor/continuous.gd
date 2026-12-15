extends RefCounted

# The editing view keeps the full affine transform until the screen sample.
# Only retain textures of the current rig. Never rasterize a zoom-sized image.
var textures := {}

func sync(model):
	var next = {}
	for image in model.images:
		var id = image.get_instance_id()
		next[id] = textures[id] if textures.has(id) else ImageTexture.create_from_image(image)
	textures = next

func transform(model, row, id, offset, zoom):
	return Transform2D(Vector2.RIGHT*zoom,Vector2.DOWN*zoom,offset)*model.art(row,id)

func hit(model, point):
	if not Rect2(Vector2.ZERO,Vector2(model.w(),model.h())).has_point(point):
		return -1
	var row = model.p.frames[model.f]
	var ids = model.layers(row)
	ids.reverse()
	for i in ids:
		if model.hidden_in_preview(i): continue
		var pixel = Vector2i((model.art(row,i).affine_inverse()*point).floor())
		var image = model.images[i]
		if Rect2i(Vector2i.ZERO,image.get_size()).has_point(pixel) and image.get_pixelv(pixel).a > 0:
			return i
	return -1

func draw(board,model,j,area,zoom,alpha,paper):
	var row = model.p.frames[j]
	var tint = Color(Color.WHITE,alpha)
	var clip = PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)])
	for i in model.layers(row):
		if model.hidden_in_preview(i): continue
		var image = model.images[i]
		var tex = textures.get(image.get_instance_id())
		if not tex: continue
		var size = Vector2(image.get_size())
		var basis = transform(model,row,i,area.position,zoom)
		var rect = basis * Rect2(Vector2.ZERO,size)
		if not area.intersects(rect): continue
		if area.encloses(rect):
			board.draw_set_transform_matrix(basis)
			board.draw_texture(tex,Vector2.ZERO,tint)
			board.draw_set_transform_matrix(Transform2D.IDENTITY)
		else:
			# Clip only pieces crossing a canvas edge. UVs stay in source space.
			var quad = basis * PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)])
			for polygon in Geometry2D.intersect_polygons(clip,quad):
				if polygon.size() < 3: continue
				var uv = basis.affine_inverse()*polygon
				for k in uv.size(): uv[k] /= size
				board.draw_polygon(polygon,PackedColorArray([tint]),uv,tex)
	var paint = model.p.paint.get(str(j),{})
	for key in paint:
		var pair = key.split(",")
		if pair.size()!=2: continue
		var cell = Rect2(area.position+Vector2(int(pair[0]),int(pair[1]))*zoom,Vector2.ONE*zoom)
		if area.intersects(cell):
			var color = Color(paint[key])
			board.draw_rect(cell.intersection(area),Color(paper.lerp(color,color.a),alpha))
