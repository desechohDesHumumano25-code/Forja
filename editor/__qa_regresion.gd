extends SceneTree
const Model = preload("res://model.gd")
func digest(data: PackedByteArray) -> String:
 var h=HashingContext.new()
 h.start(HashingContext.HASH_SHA256)
 h.update(data)
 return h.finish().hex_encode()

func _initialize():
 var m=Model.new()
 var path=ProjectSettings.globalize_path("res://../examples/Chispa.json")
 if not m.install(JSON.parse_string(FileAccess.get_file_as_string(path))):
  quit(2)
  return
 var sig: PackedStringArray=[]
 for j in range(m.n()):
  sig.append(digest(m.render(j).get_data()))
 var src=Image.create(20,12,false,Image.FORMAT_RGBA8)
 src.fill_rect(Rect2i(1,1,16,3),Color("ab4000"))
 src.fill_rect(Rect2i(6,2,3,8),Color("117733"))
 m=Model.new()
 m.images=[src]
 var row=[[0,0,0,0,false]]
 m.p={"W":64,"H":64,"origin":[0,0],"west":false,"rig":[[-1,32,32,3.5,5.5]],"scales":[100],"sizes":[1],"order":[0],"frames":[row],"seams":false,"clean":false,"paint":{},"rotation_modes":[1]}
 for west in [false,true]:
  m.p.west=west
  for angle in range(361):
   row[0][2]=angle
   sig.append(digest(m.render(0,false,false).get_data()))
 print("REGRESION ",sig.size()," ",str(sig).sha256_text())
 quit()
