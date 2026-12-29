extends SceneTree
func _initialize():call_deferred("check")
func check():
 var w=load("res://scenes/World.tscn").instantiate()
 root.add_child(w)
 await process_frame
 var m=w.model
 var status=JSON.parse_string(FileAccess.get_file_as_string("res://migration.json"))
 assert(w.current_dialog=="awake" and w.panel.visible and w.choices.size()>0)
 assert(status.maps.size()==m.maps.size() and w.objects.size()==m.maps.size())
 var n=0
 for key in m.maps:
  assert(w.objects.has(key))
  for obj in w.objects[key]:
   if obj.path:
    assert(ResourceLoader.exists(obj.path),obj.path)
    n+=1
 for v in m.read_data("vfx").values():assert(ResourceLoader.exists("res://"+v.src))
 for key in w.tracks:
  var stream=w.track_stream(key)
  assert(stream and stream.get_length()>0,key)
  print("AUDIO ",key," ",stream.get_class()," ",stream.get_length())
 assert(FileAccess.file_exists("res://compat/html34.json"))
 print("ST_PACKAGE_OK ",m.maps.size()," maps, ",n," visual paths, ",w.tracks.size()," tracks, ",m.read_data("vfx").size()," vfx, awake")
 w.queue_free()
 await process_frame
 quit()
