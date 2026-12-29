extends SceneTree
func _initialize():call_deferred("check")
func check():
 var w=load("res://scenes/World.tscn").instantiate()
 root.add_child(w)
 await process_frame
 var m=w.model
 for key in m.maps:
  m.enter(key)
  w.render()
  var obj=w.objects[key]
  assert(obj.size()==m.maps[key].objects.size()+m.maps[key].walls.size())
  var count=0
  for v in obj:
   if v.path and not v.asset.begins_with("@"):
    assert(ResourceLoader.exists(v.path))
    count+=1
  var blocked=[]
  for x in range(m.maps[key].w):
   for y in range(m.maps[key].h):
    if m.blocked(Vector2i(x,y)):blocked.append([x,y])
  print("MAP_RESULT ",JSON.stringify({"id":key,"data":m.maps[key],"blocked":blocked,"spawn":[m.tile.x,m.tile.y],"nodes":w.get_node("Floor").get_child_count(),"visual":obj}, "", false, true))
 print("TRANSITIONS ",JSON.stringify(m.doors))
 w.queue_free()
 await process_frame
 quit()
