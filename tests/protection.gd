extends SceneTree
func _initialize():call_deferred("check")
func check():
 var w=load("res://scenes/World.tscn").instantiate()
 root.add_child(w)
 await process_frame
 w.save_slot=9055
 w.begin_battle("reagent_hall",true)
 var fight=w.fight
 var a=fight.selected()
 var b=fight.side(false)[2]
 assert(a.id=="celestina" and b.id=="bronn")
 assert(not fight.act(a,"mend",a))
 fight.wound(a,8)
 a.status.burn=2
 assert(fight.act(a,"mend",a))
 assert(a.hp==a.maxHp-1 and a.energy==8 and not a.status.has("burn"))
 assert(not fight.act(a,"mend",a))
 assert(fight.act(a,"shelter",a) and a.status.ward==2)
 b.status.curse=2
 assert(not fight.act(b,"shelter",b))
 assert(fight.act(b,"ancestors",b) and not b.status.has("curse") and b.status.ward==2)
 b.status.curse=2
 w.save_game()
 var old=w.data()
 w.model.flags.after=true
 w.save_game()
 w.restart()
 w.load_game(true)
 assert(not w.model.flags.has("after") and w.fight.side(false)[0].cool.mend==1)
 assert(w.fight.side(false)[2].status.curse==2)
 w.load_game()
 assert(w.model.flags.after)
 assert(not w.Store.store(9055,{"mode":"study"}))
 w.begin_battle("reagent_hall",true)
 a=w.fight.selected()
 a.status.curse=2
 assert(w.fight.act(a,"cleanse",a) and not a.status.has("curse") and a.ap==0)
 w.begin_battle("reagent_hall",true)
 a=w.fight.selected()
 a.status.fear=2
 assert(w.fight.act(a,"valor",a) and a.status.valor==2 and not a.status.has("fear"))
 w.restart()
 var base={"hero":"celestina","slot":"head","dir":-1,"frame":-1,"pose":"*","asset":"characters/fittings/helm.png","x":0,"y":0,"px":0.5,"py":0.5,"width":23,"z":2,"angle":0,"flip":false,"opacity":1}
 var override=base.duplicate(true)
 override.x=7
 override.dir=2
 override.frame=3
 w.studio.profiles={"all":base,"once":override}
 w.render()
 var sprite=w.player
 var layer=sprite.get_child(0)
 for d in range(4):
  for f in range(5):
   sprite.play(("walk" if f>0 else "idle")+str(d))
   sprite.frame=max(0,f-1)
   assert(layer.get_child_count()==1)
   var xy=w.anchors.celestina.directions[d].frames[f].head
   assert(layer.get_child(0).position==Vector2(xy[0]-40+(7 if d==2 and f==3 else 0),xy[1]-105))
 print("ST_PROTECTION_OK 5 divine abilities, cooldown, native slot and backup, 20 animated sockets")
 w.queue_free()
 await process_frame
 quit()

