extends SceneTree
func _initialize():call_deferred("check")
func check():
 var w=load("res://scenes/World.tscn").instantiate()
 root.add_child(w)
 await process_frame
 var outcomes=[]
 for route in ["C","G","D"]:
  var m=w.Model.new()
  var ids=[]
  for i in range(w.episodes.size()):
   var e=w.episodes[i]
   m.episode_index=i
   var choices=e.choice.options.filter(func(a):return a.tag==route)
   assert(not choices.is_empty())
   m.resolve_option(choices[0])
   ids.append(choices[0].id)
  assert(m.tags[route]==10)
  outcomes.append(m.tags.D*2+m.tags.G)
  print("ROUTE ",route," ",JSON.stringify({"resources":m.resources,"tags":m.tags,"ids":ids}))
 assert(outcomes==[0,10,20])
 for id in w.fight.rules.objectives:
  w.begin_battle(id,true)
  for a in w.fight.side(false):w.fight.wound(a,999)
  w.end_round()
  assert(w.fight.battle.lost)
  w.retry()
  assert(not w.fight.battle.lost and w.fight.side(false).size()==3)
  var b=w.fight.battle
  assert(not w.fight.act(w.fight.selected(),"attack",w.fight.side(true)[0]))
  assert(w.fight.selected().ap==2)
  if id=="cauldron_hall":
   var a=w.fight.side(false)[2]
   var e=w.fight.side(true)[0]
   var before=b.seed
   a.x=e.x-1
   a.y=e.y
   assert(w.fight.act(a,"fire",e))
   assert(a.mana==12 and b.seed!=before and e.status.has("burn"))
 w.restart()
 var x=w.model.carried.filter(func(item):return item.id=="suit_celestina")[0]
 var uid=x.uid
 assert(w.model.equip(uid,""))
 assert(w.model.equip(uid,"armor"))
 assert(not w.model.equip(uid,"left"))
 w.save_slot=9054
 w.save_game()
 w.restart()
 w.load_game()
 assert(w.model.carried.filter(func(it):return it.uid==uid and it.slot=="armor" and it.owner=="celestina").size()==1)
 var old=w.data()
 assert(not w.model.restore({"mode":"study"}))
 assert(w.data()==old)
 print("ST_BRANCH_OK 3 routes, 3 defeats/retries, fire, UID and slot, study rejected")
 w.queue_free()
 await process_frame
 quit()
