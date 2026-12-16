extends RefCounted
# Experimental Lab 27. Encoded RGB model, not an alpha estimator.
const TEAM = [Vector3i(176,0,176),Vector3i(255,0,255),Vector3i(255,144,255)]
static func rgb(c: Color) -> Vector3i:
	return Vector3i(c.r8,c.g8,c.b8)
static func palette(im: Image) -> Array:
	var unique = {}
	for y in im.get_height():
		for x in im.get_width():
			var c = im.get_pixel(x,y)
			var v = rgb(c)
			if c.a8 == 255 and not v in TEAM:
				unique[v] = true
				if unique.size()>256: return []
	var values = unique.keys()
	values.sort_custom(func(a,b): return a.x*65536+a.y*256+a.z < b.x*65536+b.y*256+b.z)
	return values
static func selection(im: Image) -> Image:
	var mask = Image.create(im.get_width(),im.get_height(),false,Image.FORMAT_L8)
	for y in im.get_height():
		for x in im.get_width():
			var a = im.get_pixel(x,y).a8
			if a==0: continue
			var edge = a<255
			for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var q = Vector2i(x,y)+d
				if not Rect2i(Vector2i.ZERO,im.get_size()).has_point(q) or im.get_pixelv(q).a8<255: edge=true
			if edge: mask.set_pixel(x,y,Color.WHITE)
	return mask
static func read_mask(im: Image, dim: Vector2i) -> Image:
	if im.get_size()!=dim: return null
	var out = Image.create(dim.x,dim.y,false,Image.FORMAT_L8)
	for y in dim.y:
		for x in dim.x:
			var c=im.get_pixel(x,y)
			if c.r8!=c.g8 or c.r8!=c.b8: return null
			var v=float(c.r8*c.a8)/65025.0
			out.set_pixel(x,y,Color(v,v,v))
	return out
static func rounded(v:float) -> int:
	var f=floori(v)
	if absf(v-f-0.5)<0.00000001: return f if f%2==0 else f+1
	return roundi(v)
static func apply_reference(src: Image, mask: Image, protect: Image, pal: Array, bg: Color, partial: float, opaque: float) -> Image:
	if mask==null or mask.get_size()!=src.get_size() or (protect!=null and protect.get_size()!=src.get_size()): return null
	if partial<0 or partial>1 or opaque<0 or opaque>1 or (opaque>0 and pal.is_empty()): return null
	var out=src.duplicate()
	if partial==0 and opaque==0: return out
	var b=Vector3(rgb(bg))
	var entries=[]
	var exact={}
	for value in pal:
		if value in TEAM: continue
		var p=Vector3(value)
		var v=b-p
		entries.append([p,v,maxf(v.length_squared(),0.000000001)])
		exact[value]=true
	if opaque>0 and entries.is_empty(): return null
	var cache={}
	for y in src.get_height():
		for x in src.get_width():
			var c=src.get_pixel(x,y)
			var v=rgb(c)
			var w=mask.get_pixel(x,y).r8/255.0
			if c.a8==0 or w==0 or v in TEAM or (protect!=null and protect.get_pixel(x,y).r8>0): continue
			var col=Vector3(v)
			var target=col
			if c.a8<255:
				if partial==0: continue
				var a=c.a8/255.0
				target=((col-(1-a)*b)/a).clamp(Vector3.ZERO,Vector3(255,255,255))
				w*=partial
			else:
				if opaque==0 or exact.has(v): continue
				if cache.has(v): target=cache[v]
				else:
					var best=INF
					for e in entries:
						var d=col-e[0]
						var t=clampf(d.dot(e[1])/e[2],0,0.65)
						var score=(d-t*e[1]).length_squared()+4*t*t
						if score<best:
							best=score
							target=e[0]
					cache[v]=target
				w*=opaque
			var q=col.lerp(target,w)
			out.set_pixel(x,y,Color8(rounded(q.x),rounded(q.y),rounded(q.z),c.a8))
	return out

# Lab29: shared target cache; raw RGBA8/L8 path, cooperative batches.
# Cache is valid only for the same ordered palette and encoded RGB background.
static func begin_apply(src:Image,mask:Image,protect:Image,pal:Array,bg:Color,partial:float,opaque:float,shared:Dictionary={}) -> Dictionary:
	if mask==null or mask.get_size()!=src.get_size() or (protect!=null and protect.get_size()!=src.get_size()):return {"done":true,"result":null}
	if partial<0 or partial>1 or opaque<0 or opaque>1 or (opaque>0 and pal.is_empty()):return {"done":true,"result":null}
	if partial==0 and opaque==0:return {"done":true,"result":src.duplicate()}
	if src.get_format()!=Image.FORMAT_RGBA8 or mask.get_format()!=Image.FORMAT_L8 or (protect!=null and protect.get_format()!=Image.FORMAT_L8):
		return {"done":true,"result":apply_reference(src,mask,protect,pal,bg,partial,opaque)}
	var bv=rgb(bg)
	if shared.get("bg")!=bv or shared.get("palette")!=pal:
		shared.clear()
		shared["bg"]=bv;shared["palette"]=pal.duplicate()
		shared["targets"]={};shared["partial_targets"]={};shared["exact"]={};shared["entries"]=[]
		var b=Vector3(bv)
		for value in pal:
			if value in TEAM:continue
			var p=Vector3(value);var v=b-p
			shared.entries.append([p,v,maxf(v.length_squared(),0.000000001)])
			shared.exact[value.x*65536+value.y*256+value.z]=true
	if opaque>0 and shared.entries.is_empty():return {"done":true,"result":null}
	return {"done":false,"result":null,"data":src.get_data(),"mask":mask.get_data(),"protect":protect.get_data() if protect!=null else PackedByteArray(),"size":src.get_size(),"pos":0,"partial":partial,"opaque":opaque,"shared":shared}

static func step_apply(job:Dictionary,budget_us:int=4000)->bool:
	if job.done:return true
	var deadline=Time.get_ticks_usec()+budget_us
	var data:PackedByteArray=job.data
	# Release dictionary's reference before writes (avoid copy-on-write per pixel).
	job.erase("data")
	var mask:PackedByteArray=job.mask;var protect:PackedByteArray=job.protect
	var shared:Dictionary=job.shared
	var cache:Dictionary=shared.targets;var pcache:Dictionary=shared.partial_targets
	var exact:Dictionary=shared.exact;var entries:Array=shared.entries
	var b=Vector3(shared.bg);var partial:float=job.partial;var opaque:float=job.opaque
	var pos:int=job.pos;var count:int=mask.size()
	while pos<count:
		if pos%32==0 and budget_us>0 and Time.get_ticks_usec()>=deadline:break
		var i=pos*4;var m=int(mask[pos]);pos+=1
		var a=int(data[i+3])
		if a==0 or m==0 or (not protect.is_empty() and protect[pos-1]>0):continue
		if (a==255 and opaque==0) or (a<255 and partial==0):continue
		var r=int(data[i]);var g=int(data[i+1]);var bl=int(data[i+2]);var key=r*65536+g*256+bl
		if key==0xb000b0 or key==0xff00ff or key==0xff90ff:continue
		var col=Vector3(r,g,bl);var target=col;var w=m/255.0
		if a<255:
			var pk=key*256+a
			if pcache.has(pk):target=pcache[pk]
			else:
				var af=a/255.0
				target=((col-(1-af)*b)/af).clamp(Vector3.ZERO,Vector3(255,255,255))
				if pcache.size()<262144:pcache[pk]=target
			w*=partial
		else:
			if exact.has(key):continue
			if cache.has(key):target=cache[key]
			else:
				var best=INF
				for e in entries:
					var d=col-e[0];var t=clampf(d.dot(e[1])/e[2],0,0.65)
					var score=(d-t*e[1]).length_squared()+4*t*t
					if score<best:best=score;target=e[0]
				if cache.size()<262144:cache[key]=target
			w*=opaque
		var q=col.lerp(target,w)
		data[i]=rounded(q.x);data[i+1]=rounded(q.y);data[i+2]=rounded(q.z)
	job["data"]=data;job.pos=pos
	if pos==count:
		var dim:Vector2i=job.size
		job.result=Image.create_from_data(dim.x,dim.y,false,Image.FORMAT_RGBA8,data)
		job.done=true
	return job.done

static func apply(src:Image,mask:Image,protect:Image,pal:Array,bg:Color,partial:float,opaque:float,shared:Dictionary={}) -> Image:
	var job=begin_apply(src,mask,protect,pal,bg,partial,opaque,shared)
	while not step_apply(job,0):pass
	return job.result

# Bounded local estimate: nearest opaque reference within 8 px, median of
# implied matte colors. This is a hypothesis, not a recovered original.
static func estimate_bg_reference(src:Image, mask:Image=null, protect:Image=null) -> Dictionary:
	var dim=src.get_size()
	if (mask!=null and mask.get_size()!=dim) or (protect!=null and protect.get_size()!=dim): return {"ok":false,"count":0}
	var offsets=[]
	for dy in range(-8,9):
		for dx in range(-8,9):
			var dist=dx*dx+dy*dy
			if dist>0 and dist<=64: offsets.append(Vector2i(dx,dy))
	offsets.sort_custom(func(a,b):return a.length_squared()<b.length_squared())
	var rr=[];var gg=[];var bb=[]
	var bounds=Rect2i(Vector2i.ZERO,dim)
	for y in dim.y:
		for x in dim.x:
			var c=src.get_pixel(x,y)
			if c.a8<46 or c.a8>216 or rgb(c) in TEAM:continue
			if (mask!=null and mask.get_pixel(x,y).r8==0) or (protect!=null and protect.get_pixel(x,y).r8>0):continue
			for d in offsets:
				var q=Vector2i(x,y)+d
				if not bounds.has_point(q):continue
				var n=src.get_pixelv(q)
				if n.a8!=255 or rgb(n) in TEAM or (protect!=null and protect.get_pixelv(q).r8>0):continue
				var a=c.a8/255.0
				var v=(Vector3(rgb(c))-a*Vector3(rgb(n)))/(1-a)
				rr.append(v.x);gg.append(v.y);bb.append(v.z)
				break
	if rr.size()<8:return {"ok":false,"count":rr.size()}
	return {"ok":true,"count":rr.size(),"color":Color8(rounded(clampf(median(rr),0,255)),rounded(clampf(median(gg),0,255)),rounded(clampf(median(bb),0,255)))}
static func median(a:Array)->float:
	a.sort()
	var mid=a.size()>>1
	return float(a[mid]) if a.size()%2==1 else (float(a[mid-1])+float(a[mid]))/2.0

# Fast estimator, same nearest-neighbour order and median as reference.
static func estimate_bg(src:Image, mask:Image=null, protect:Image=null, canceled:Callable=Callable()) -> Dictionary:
	var dim=src.get_size()
	if (mask!=null and mask.get_size()!=dim) or (protect!=null and protect.get_size()!=dim):return {"ok":false,"count":0}
	if src.get_format()!=Image.FORMAT_RGBA8 or (mask!=null and mask.get_format()!=Image.FORMAT_L8) or (protect!=null and protect.get_format()!=Image.FORMAT_L8):return estimate_bg_reference(src,mask,protect)
	var raw=src.get_data();var m=mask.get_data() if mask!=null else PackedByteArray();var pr=protect.get_data() if protect!=null else PackedByteArray()
	var valid=PackedByteArray();valid.resize(dim.x*dim.y)
	var candidates=PackedInt32Array();var refs=0
	var lo=dim;var hi=Vector2i.ZERO
	for j in valid.size():
		if j%1024==0 and canceled.is_valid() and canceled.call():return {"ok":false,"count":0}
		var i=j*4;var a=int(raw[i+3])
		if a!=255 and (a<46 or a>216):continue
		if not pr.is_empty() and pr[j]>0:continue
		var key=int(raw[i])*65536+int(raw[i+1])*256+int(raw[i+2])
		if key==0xb000b0 or key==0xff00ff or key==0xff90ff:continue
		if a==255:
			valid[j]=1;refs+=1
			var pt=Vector2i(j%dim.x,j/dim.x);lo=lo.min(pt);hi=hi.max(pt)
		elif m.is_empty() or m[j]>0:candidates.append(j)
	if refs==0 or candidates.is_empty():return {"ok":false,"count":0}
	var offsets=[]
	for dy in range(-8,9):
		for dx in range(-8,9):
			var dist=dx*dx+dy*dy
			if dist>0 and dist<=64:offsets.append(Vector2i(dx,dy))
	offsets.sort_custom(func(a,b):return a.length_squared()<b.length_squared())
	var rr=[];var gg=[];var bb=[]
	var step=0
	for j in candidates:
		step+=1
		if step%64==0 and canceled.is_valid() and canceled.call():return {"ok":false,"count":0}
		var x=j%dim.x;var y=j/dim.x;var i=j*4
		if x<lo.x-8 or x>hi.x+8 or y<lo.y-8 or y>hi.y+8:continue
		for d in offsets:
			var xx=x+d.x;var yy=y+d.y
			if xx<0 or xx>=dim.x or yy<0 or yy>=dim.y:continue
			var n=yy*dim.x+xx
			if valid[n]==0:continue
			var a=raw[i+3]/255.0;var k=n*4
			var v=(Vector3(raw[i],raw[i+1],raw[i+2])-a*Vector3(raw[k],raw[k+1],raw[k+2]))/(1-a)
			rr.append(v.x);gg.append(v.y);bb.append(v.z)
			break
	if rr.size()<8:return {"ok":false,"count":rr.size()}
	return {"ok":true,"count":rr.size(),"color":Color8(rounded(clampf(median(rr),0,255)),rounded(clampf(median(gg),0,255)),rounded(clampf(median(bb),0,255)))}
