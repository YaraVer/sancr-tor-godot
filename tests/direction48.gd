extends SceneTree
func _initialize():call_deferred("test")
func test():
 var world=load("res://scenes/World.tscn").instantiate()
 root.add_child(world)
 await process_frame
 world.studio.clips["celestina.walk"]={"mode":"loop","asset":"characters/pixel/celestina_walk.png","frames":[{"dir":0,"w":80,"h":112,"x":80,"y":112,"ms":280,"dx":0,"dy":0,"px":40,"py":105}]}
 world.render()
 world.player.play("walk0")
 var bank=world.player.sprite_frames
 assert(bank.get_frame_texture("walk0",0).region.position==Vector2(80,112))
 assert(bank.get_frame_duration("walk0",0)==2)
 print("PASS Godot direction 0 uses body row 1, duration 280 ms")
 world.queue_free()
 await process_frame
 quit()
