extends SceneTree
func _initialize():call_deferred("check")
func check():
 var w=load("res://scenes/World.tscn").instantiate()
 root.add_child(w)
 await process_frame
 var m=w.model
 var room=m.maps.charles_room
 var original=room.duplicate(true)
 assert(w.terrain_asset("atlas/terrain0.webp")!=null)
 assert(w.terrain_asset("atlas/terrain1.webp")!=null)
 var line=m.graph.awake.lines[1].duplicate(true)
 assert(w.display_speaker(line)==m.characters.celestina.name)
 line.speakerDisplay=""
 assert(w.display_speaker(line)=="" and line.speaker=="celestina")
 assert(w.location_meta({"editorMeta":{"version":8}}).is_empty())
 var cam=w.get_node("Camera2D")
 var extent=w.get_viewport_rect().size
 var at=Vector2(94,206)
 var origin=(at-extent/2)/cam.zoom+cam.position
 w.zoom_camera(at,1.2)
 assert(origin.distance_to((at-extent/2)/cam.zoom+cam.position)<0.001)
 w.fit_camera()
 assert(room==original)
 # Controlled, in-memory overrides only. The project fixture is unchanged.
 var rec={"pivotX":0.25,"pivotY":0.75,"height":120,"kind":"object"}
 var art=w.sprite("res://assets/atlas/room/bed.png",Vector2(45,76),184,77,false,15,rec)
 assert(abs(art.scale.y*art.texture.get_height()-120.0)<0.01)
 assert(abs(art.offset.x-art.texture.get_width()*0.25)<0.01)
 assert(abs(art.offset.y+art.texture.get_height()*0.25)<0.01)
 assert(art.z_index==77 and abs(art.rotation_degrees-15)<0.01)
 # Both sleepers share the same transform as the bed. The test only changes memory.
 var bed_node=func():
  for child in w.get_node("Floor").get_children():
   if child.get_meta("native_record",{}).get("id") in ["bed_charles","rest"]:return child
  return null
 var saved=m.flags.duplicate(true)
 for cid in ["charles","celestina"]:
  m.enter(cid+"_room")
  for occupied in [true,false]:
   m.flags.charlesRecovered=not occupied
   m.flags.prologue2Complete=occupied
   w.render()
   var bed=bed_node.call()
   assert(bed!=null and bed.has_node("Bedding")==occupied)
   if not occupied:continue
   var frame=bed.get_node("Bedding")
   var patient=frame.get_node("Patient")
   var cover=frame.get_node("Linen")
   assert(patient.texture==w.terrain_asset("characters/pixel/"+cid+"_lying.png"))
   assert(cover.texture==w.terrain_asset("atlas/room/linen_"+cid+".png"))
   assert(patient.get_index()<cover.get_index() and cover.get_index()<frame.get_node("Post").get_index())
   assert(abs(patient.rotation_degrees+26.565)<.001)
   assert(abs(cover.scale.x*cover.texture.get_width()-bed.texture.get_width())<.01)
   var top=(patient.position-patient.texture.get_size()*patient.scale/2.0)*175.0/bed.texture.get_width()
   assert(top.distance_to(Vector2(34 if cid=="charles" else 35,52))<.01)
 m.flags=saved
 var moved=rec.duplicate()
 moved.merge({"asset":"bed","id":"bed_charles"})
 w.layered_bed(art,moved)
 assert(art.get_node("Bedding").position.distance_to(-art.texture.get_size()*Vector2(.25,.75))<.01)
 var npc=w.map_actor({"asset":"@charles","dir":3,"width":120,"height":168,"angle":12,"pivotX":.25,"pivotY":.5,"flip":true},Vector2(3,8),900)
 assert(npc.animation=="idle3" and npc.offset==Vector2(-20,3) and npc.z_index==900)
 assert(is_equal_approx(npc.rotation_degrees,12) and npc.scale.is_equal_approx(Vector2(-1.5,1.5)))
 print("ST_LAYERS_OK both rooms, four flag states, source textures, rotation, hem, blanket, post, anchor and NPC direction")

 var count=0
 for key in m.maps:
  m.enter(key)
  w.render()
  await process_frame
  count+=1
  assert(cam.zoom.x>0)
 print("ST_EDITOR_GEOMETRY_OK ",count," maps, terrain, camera, speaker override, width, height, pivot, depth and rotation")
 w.queue_free()
 await process_frame
 quit()

