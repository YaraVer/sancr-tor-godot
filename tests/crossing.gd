extends SceneTree
func _initialize():call_deferred("run")

func observe(f):
 var b=f.battle
 var rows=[]
 var m=f.model.maps[b.id]
 for a in b.units:
  var cells=[]
  if a.hp>0 and a.ap>0 and not a.enemy and not (b.lost or b.won):
   for y in range(int(m.h)):
    for x in range(int(m.w)):
     if abs(a.x-x)+abs(a.y-y)>a.steps:continue
     var path:Variant=f.route(a,Vector2i(x,y))
     if path and path.size()<=a.steps:cells.append([x,y])
  rows.append([a.id,a.hp,a.x,a.y,a.dir,a.ap,a.steps,a.guarding,a.reaction,a.mana,a.stamina,a.exhaustion,cells])
 return [b.turn,b.seq,b.seed,b.selected,rows]

func run():
 if not OS.get_environment("XDG_DATA_HOME").contains("test-user"):
  quit(3)
  return
 var args=OS.get_cmdline_user_args()
 var dir=args[0]+"/"
 var w=load("res://scenes/Game.tscn").instantiate()
 root.add_child(w)
 await process_frame
 var job=JSON.parse_string(FileAccess.get_file_as_string(dir+args[1]+".job"))
 for op in job:
  var k=op[0]
  if k=="read":
   var raw=FileAccess.get_file_as_string(dir+op[1]+".json")
   var snap=w.Exchange.parse(raw)
   if not snap:print("PARSE ",op[1]," ",w.Exchange.States.last_problem)
   assert(snap,"import "+op[1])
   w.apply_save(snap)
   assert(w.model.origin==raw)
  elif k=="invalid":
   var raw=FileAccess.get_file_as_string(dir+op[1]+".json")
   assert(not w.Exchange.parse(raw),"accepted "+op[1])
  elif k=="walk":
   var pt=Vector2i(op[1].x,op[1].y)
   assert(w.follow_step(pt,int(op[1].dir)))
   w.model.tile=pt
   assert(w.facing==op[1].dir and w.Exchange.States.copy_equal(w.step_trail,op[2]))
   await process_frame
  elif k=="support":
   assert(w.model.choose_school("celestina","support"))
   assert(w.model.assign_skill("celestina",8,"heal"))
   assert(w.model.promote_row("celestina",1))
   assert(w.model.invoke("celestina",true))
   assert(w.model.invoke("celestina",false))
   assert(not w.model.invoke("celestina",true))
   assert(preload("res://scripts/progression.gd").practice_magic(w.model,"pyrokar",false))
  elif k=="grid":
   assert(not w.current_dialog and not w.fight.battle and not w.episode_phase)
   assert(w.model.Grid.move(w.model,op[2],op[1],int(op[3]),op[4]))
  elif k=="arrange":assert(w.model.Grid.arrange(w.model,"shared",op[1],op[2]))
  elif k=="hand":assert(w.model.hand_item(op[1],op[2]))
  elif k=="wear":assert(w.model.equip(op[1],op[3],op[2]))
  elif k=="potion":assert(w.model.field_drink(op[1],"pyrokar"))
  elif k=="invalid_pack":
   for ix in range(9):
    var n=w.data()
    var item=n.pack.items.filter(func(t):return t.uid=="it41")[0]
    match ix:
     0:item.uid="it45"
     1:item.owner="bronn"
     2:n.pack.items.append(item)
     3:item.cell=137
     4:n.pack.serial+=1
     5:n.packOps.append(n.packOps.front())
     6:n.packOps[0][3]=50
     7:n.packOps[0][4]=-2
     8:n.packOps=[]
    assert(not w.Exchange.encode(n),"invalid pack "+str(ix))
   print("BLOCKED 9 inventory mutations")
  elif k=="damage_trace":
   for j in range(12):
    var n=w.data()
    var row=n.journey.back()
    match j:
     0:row.player.x+=1
     1:row.followers.tan.dir=(int(row.followers.tan.dir)+1)%4
     2:row.log.pop_back()
     3:row.resources.faith+=1
     4:row.trail="331000"
     5:row.answer="wrong"
     6:row.tags.C+=1
     7:n.journey.pop_back()
     8:n.journey.append(row)
     9:n.visit-=1
     10:n.history.cauldron_hall.log.pop_back()
     11:n.progress.tan.xp+=50
    assert(not w.Exchange.encode(n),"unsafe trace "+str(j))
   print("BLOCKED 12 changed positions, routes, logs, XP and flags")
  elif k=="origin":assert(w.model.origin==FileAccess.get_file_as_string(dir+op[1]+".json"))
  elif k=="approach":
   var target=w.model.maps[w.model.area].objects.filter(func(o):return o.get("id")=="advance")[0]
   var expected=op[1].back()
   Engine.time_scale=8
   await w.walk_to(target)
   Engine.time_scale=1
   assert(w.episode_phase=="choice" and w.model.tile==Vector2i(expected[0].x,expected[0].y))
   assert(w.facing==expected[0].dir and w.Exchange.States.copy_equal(w.step_trail,expected[1]))
  elif k=="episode":
   w.episode_phase="choice"
   w.episode_panel()
  elif k=="page":w.flip(false,op[1])
  elif k=="history":w.toggle_history()
  elif k=="choose":w.notify_event(op[1])
  elif k=="reload":
   var saved=w.Store.load_slot(op[1])
   var prior=w.model
   w.apply_save(saved)
   assert(w.model!=prior and w.episode_phase==op[2] and w.model.area==op[3])
  elif k=="slot":assert(w.Store.store(op[1],w.data()))
  elif k=="restore":
   var saved=w.Store.load_slot(op[1])
   assert(saved)
   w.apply_save(saved)
   assert(w.fight.battle and w.fight.battle.seq==saved.battle.seq)
  elif k=="write":
   var out=w.Exchange.encode(w.data())
   if not out:print("EXPORT ",op[1]," ",w.Exchange.States.last_problem)
   assert(out and w.Exchange.create_file(dir+op[1]+".json",out),"export "+op[1])
   var f=FileAccess.open(dir+op[1]+".obs",FileAccess.WRITE)
   f.store_string(JSON.stringify(observe(w.fight)))
   f.close()
   var b=w.fight.battle
   print(op[1]," turn=",b.turn," seq=",b.seq," selected=",b.selected," [x,y,AP,steps] ",[b.units[0].x,b.units[0].y,b.units[0].ap,b.units[0].steps])
  elif k=="prepare":
   w.select_unit(op[1])
   assert(w.fight.can_prepare(op[2]))
   w.fight.ability=op[2]
  elif k=="aim":assert(w.fight.ability==op[1])
  elif k=="cancel":w.fight.ability="attack"
  elif k=="target":
   var f=w.fight
   var t=op[1]
   if t is Array:t=Vector2i(t[0],t[1])
   else:t=f.battle.units.filter(func(u):return u.id==op[1])[0]
   assert(f.act(f.selected(),f.ability,t))
   w.render()
  elif k=="end":w.end_round()
  elif k=="retry":w.retry()
  elif k=="leave":w.leave_battle()
  elif k=="world":
   var out=w.Exchange.encode(w.data())
   assert(out and w.Exchange.create_file(dir+op[1]+".json",out),"world "+op[1])
  else:
   var f=w.fight
   var a=f.battle.units.filter(func(u):return u.id==op[1])[0]
   f.battle.selected=a.id
   var t=op[2]
   if t is Array:t=Vector2i(t[0],t[1])
   elif k=="drink":
    assert(f.drink(a,t))
    w.render()
    continue
   elif t is String:t=f.battle.units.filter(func(u):return u.id==op[2])[0]
   assert(f.act(a,k,t),"act "+str(op))
   w.render()
 print("CROSS_OK ",args[1])
 w.queue_free()
 await process_frame
 quit()
