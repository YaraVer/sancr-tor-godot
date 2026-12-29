extends SceneTree
func _initialize():call_deferred("run")
func run():
 if not OS.get_environment("XDG_DATA_HOME").contains("test-user"):
  quit(3)
  return
 var w=load("res://scenes/Game.tscn").instantiate()
 root.add_child(w)
 w.new_game()
 w.awaken()
 w.flip(true,1)
 await process_frame
 w.choices[0].pressed.emit()
 var m=w.model
 var n=0
 for id in m.progress:
  var armor=m.carried.filter(func(o):return o.owner==id and o.slot=="armor")[0]
  for equipped in [true,false]:
   if not equipped:assert(m.equip(armor.uid,"",id))
   for dir in range(4):
    var sprite=w.actor(id,Vector2.ZERO,dir)
    for anim in ["idle","walk"]:
     var texture=sprite.sprite_frames.get_frame_texture(anim+str(dir),0)
     var path="res://assets/characters/"+("pixel" if equipped else "wardrobe")+"/"+id+"_"+anim+".png"
     assert(texture.atlas==load(path),str(path))
     assert(texture.region.position.y==112*dir)
     n+=1
    sprite.queue_free()
  assert(m.equip(armor.uid,"armor",id))
 var bread=m.carried.filter(func(o):return o.id=="bread")[0]
 w.inventory()
 await process_frame
 var bag=w.pack_ui
 assert(bag.grid.columns==8 and bag.grid.get_child_count()==48)
 var button=bag.find_children("*","Button",true,false).filter(func(b):return b.text=="Надеть · Подсумок")
 assert(button.size()==1)
 button[0].pressed.emit()
 await process_frame
 assert(bread.slot=="pouch" and bread.owner=="celestina")
 for pair in [["healing_potion","flask"],["contact_letter","loop"]]:
  m.grant(pair[0])
  assert(m.equip(m.carried.back().uid,pair[1],"celestina"))
 m.grant("bread")
 assert(not m.equip(m.carried.back().uid,"pouch","celestina"))
 assert(not m.equip(m.carried.back().uid,"loop","celestina"))
 var s=w.data()
 assert(w.Store.store(781,s))
 var restored=load("res://scripts/model.gd").new()
 assert(restored.restore(w.Store.load_slot(781)))
 assert(restored.carried.filter(func(o):return o.slot in ["flask","pouch","loop"]).size()==3)
 print("SLOTS_OK ",n," real hero frames, 8x6 bag, flask pouch loop and reload")
 w.queue_free()
 await process_frame
 quit()
