extends SceneTree
func _initialize():call_deferred("check")
func check():
 var world=load("res://scenes/World.tscn").instantiate()
 root.add_child(world)
 await process_frame
 var m=world.model
 var count=0
 for id in m.maps:
  m.enter(id)
  var map=m.maps[id]
  assert(not m.blocked(m.tile))
  for x in range(map.w):
   for y in range(map.h):
    assert(m.inverse(m.iso(x,y,0.5),0.5)==Vector2(x,y))
    count+=1
  world.render()
  assert(world.player.sprite_frames.get_frame_count("walk3")==4)
 world.restart()
 assert(m.maps.size()>=24)
 m=world.model
 assert(m.route(m.maps.charles_room.objects[1],true)!=null)
 world.choices[0].pressed.emit()
 assert(m.use("bed_charles")=="healed")
 assert(m.use("table_potion")=="")
 assert(m.use("bed_charles")=="recover")
 assert(m.bag.healing_potion==0 and m.who=="charles")
 print("ST_GODOT_OK maps=",m.maps.size()," cells=",count," heal+table+recover")
 world.queue_free()
 await process_frame
 await process_frame
 quit()
