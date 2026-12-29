extends SceneTree
var w
var m
var count=0
var doors=0
var steps=0
func _initialize():call_deferred("run")
func choose(i):
 if w.current_dialog!="" or w.episode_phase in ["fork","choice","result","final"]:
  for guard in range(60):
   if w.text_page>=w.pages.size()-1:break
   w.choices[0].pressed.emit()
  if w.reply_page!=floori(float(i)/2):w.flip(false,floori(float(i)/2)-w.reply_page)
  i=i%2
 assert(i>=0 and i<w.choices.size() and not w.choices[i].disabled,"choice "+str(i)+" in "+w.current_dialog)
 w.choices[i].pressed.emit()
 count+=1
func select(id=""):
 assert(w.panel.visible and w.current_dialog!="","no dialog "+str(id))
 var options=m.graph[w.current_dialog].options
 var index=0 if not str(id) else options.map(func(o):return str(o.id)).find(str(id))
 choose(index)
func visit(id):
 assert(not w.panel.visible and w.fight.battle.is_empty(),id+" blocked by "+w.current_dialog)
 var targets=w.hits.filter(func(pair):return pair[1].get("id")==id)
 assert(targets.size()>0,m.area+" → "+id)
 var target=targets[0][1]
 var path=m.route(target,target.get("solid",true))
 assert(path!=null,id)
 steps+=path.size()
 doors+=1
 if id=="bed_charles":w.heal_click()
 await w.walk_to(target)
 await process_frame
 assert(not w.busy)
func check_save():
 if w.in_study():
  assert(w.data().mode=="research")
  assert(not w.Store.store(w.save_slot,w.data()))
  w.save_game()
  w.load_game()
  assert(w.in_study() and w.Store.load_slot(w.save_slot)==null)
  return
 var before=w.data()
 w.save_game()
 w.restart()
 w.load_game()
 m=w.model
 assert(m.area==before.mapId and w.current_dialog==before.talk and w.episode_phase==before.phase,w.tip.text)
 assert(m.tile==Vector2i(before.player.x,before.player.y) and m.carried.size()==before.pack.items.size())
 assert(w.fight.battle.get("turn")==before.battle.get("turn") and w.fight.battle.get("id")==before.battle.get("id"))
 print("RESUME ",m.area," ",w.current_dialog," ",w.episode_phase)
func battle():
 var f=w.fight
 var id=f.battle.id
 for r in range(24):
  for a in f.side(false):
   for i in range(2):
    if f.finish():break
    if f.goal.type=="secure" and not f.battle.secured:
     if f.act(a,"secure"):continue
     var p=f.goal.reach
     var path:Variant=f.route(a,Vector2i(p[0],p[1]),true)
     if path and a.steps and f.act(a,"move",path[mini(int(a.steps),path.size())-1]):continue
    if not f.decide(a):break
  if f.finish():break
  w.end_round()
  await process_frame
  if r==0:
   check_save()
   f=w.fight
  if f.finish():break
 assert(f.battle.won,id+" "+str(f.battle.log))
 print("WON ",id," round ",f.battle.turn," secure ",f.battle.secured)
 w.render()
 w.actionbar.get_child(0).pressed.emit()
 assert(m.history.has(id))
func export_chapter(key):
 if not "--chapter" in OS.get_cmdline_user_args():return
 var dst=OS.get_cmdline_user_args()[-1]+"/"
 var n=w.data()
 assert(not n.htmlSource)
 assert(w.Store.store(990+int(key),n))
 var raw=w.Exchange.encode(n)
 print("NATIVE CHAPTER ",key," ",m.area," ",raw.length()," ",w.Exchange.States.last_problem)
 assert(raw and w.Exchange.create_file(dst+"fromGodot"+str(key)+".json",raw))
 assert(w.Exchange.States.copy_equal(n,w.data()))

func run():
 assert(OS.get_environment("XDG_DATA_HOME").contains("test-user"))
 Engine.time_scale=24
 w=load("res://scenes/Game.tscn").instantiate()
 root.add_child(w)
 await process_frame
 var research="--study" in OS.get_cmdline_user_args()
 w.save_slot=9062 if research else 9061
 if research:
  w.research()
  assert(w.study_form and w.in_study())
  w.panel.box.get_child(-1).pressed.emit()
  assert(w.study.record.answers.is_empty() and w.panel.box.get_child(2) is CheckBox)
  w.panel.box.get_child(2).button_pressed=true
  w.panel.box.get_child(3).button_pressed=true
  w.panel.box.get_child(-1).pressed.emit()
  w.panel.box.get_child(2).get_child(4).pressed.emit()
  w.survey(-2)
  assert(w.study.record.answers.is_empty())
  w.discard_study()
  assert(not w.in_study() and w.storage_menu.visible)
  w.research()
  w.panel.box.get_child(2).button_pressed=true
  w.panel.box.get_child(3).button_pressed=true
  w.panel.box.get_child(-1).pressed.emit()
  for i in range(10):w.panel.box.get_child(2).get_child(i%5).pressed.emit()
  assert(w.page=="intro")
  w.awaken()
  assert(w.study.record.answers.size()==10 and not w.study_form and w.current_dialog=="awake")
  check_save()
 else:
  w.new_game()
  w.awaken()
 m=w.model
 select()
 await visit("bed_charles")
 select()
 await visit("table_potion")
 await visit("bed_charles")
 check_save()
 for i in [53,63,"",70,72]:select(i)
 await visit("rest")
 select(80)
 await visit("room_door")
 await visit("stairs_down")
 for i in [90,92,94,97,102,104,106,""]:select(i)
 await visit("tan")
 select(116)
 select(118)
 await visit("bronn")
 select(123)
 select(125)
 select()
 await visit("tan")
 select(170)
 select()
 await visit("pyrokar")
 select(131)
 select(134)
 select()
 await visit("xand")
 for i in [149,157,163,""]:select(i)
 assert(m.flags.prologue3Complete and m.flags.oldMenStarted)
 print("PASS prologue, companions and quests")
 check_save()
 await visit("minzen")
 await visit("tardin")
 select("plans")
 select("unlock_herrick_route")
 await visit("herrick")
 assert(m.reason(m.graph[w.current_dialog].options[0])!="")
 choose(4)
 for id in ["stairs_cellar","cold_cellar","stairs_hall","kitchen_door","shelf_ingredients","back_hall","herrick"]:await visit(id)
 select("fix_all")
 assert(m.flags.beerHerrickComplete and m.bag.honey==0)
 await visit("tardin")
 select("plans")
 select("unlock_grudo_route")
 await visit("grudo")
 select("cache")
 select("accept_raid")
 await visit("front_door")
 await visit("market_crates")
 await visit("hillmi")
 select("pay_hillmi")
 for id in ["back_to_tavern","front_door","mountain_gate","ancestor_altar"]:await visit(id)
 select("ordinary_offering")
 await visit("barrels_hidden")
 await visit("road_exit")

 # The test pilot must prepare heavy attacks through the ordinary loadout
 # before allowing the planner to use them.
 for id in ["charles","tan","celestina","pyrokar","bronn"]:
  assert(m.paths.select(id,"tactics") and m.paths.assign(id,0,"heavy"))
 select("patrol_fight")
 if "--exchange" in OS.get_cmdline_user_args():
  var out=OS.get_cmdline_user_args()[-1]+"/"
  assert(not w.model.origin)
  for i in range(3):
   if i:assert(w.fight.act(w.fight.selected(),"move",Vector2i(2+i,4)))
   var raw=w.Exchange.encode(w.data())
   if not raw:print("BLOCKED ",w.Exchange.States.last_problem)
   assert(raw and w.Exchange.create_file(out+"native"+str(i)+".json",raw),"native export")
  print("NATIVE_PATROL_OK")
  w.queue_free()
  await process_frame
  quit()
  return
 await battle()
 await visit("tan")
 choose(1)
 assert(m.flags.beerTurnedIn and m.bag.gold==20 and m.bag.beer_keg==0 and m.flags.chapter1Unlocked)
 check_save()
 assert(w.actionbar.get_child(0).text=="В катакомбы")
 w.actionbar.get_child(0).pressed.emit()
 if not research:
  assert(w.episode_phase=="fork")
  choose(0)
 export_chapter(0)
 for i in range(10):
  if i and not research:await visit("advance")
  assert(w.episode_phase=="choice" and m.episode_index==i)
  choose(0)
  assert(w.episode_phase=="result")
  if i==3:check_save()
  if i in [3,6,9]:export_chapter(i+1)
  choose(0)
  if i in [4,9]:await battle()
 assert(w.episode_phase=="final")
 export_chapter(11)
 choose(0)
 assert(w.episode_phase=="ending" and m.flags.chapterComplete and m.history.size()==3)
 check_save()
 export_chapter(12)
 if research:
  w.panel.box.get_child(-1).pressed.emit()
  assert(w.study_form)
  assert(not w.study.write("Да",3,false) and not w.study.write("",2,true))
  var result=w.study.results("Да",3)
  assert(result.A.size()==11 and result.B.size()>0 and result.answers.size()==10)
  var path=w.study.write("Да",3,true)
  assert(path and FileAccess.file_exists(path))
  print("STUDY ",FileAccess.get_file_as_string(path).replace("\n","").replace("\t",""))
  DirAccess.remove_absolute(path)
  w.discard_study()
  assert(not w.in_study() and not w.study_form)
 print("ST_STORY_OK research=",research," visits=",doors," cells=",steps," choices=",count," ending=",m.flags.ending," tags=",m.tags)
 w.queue_free()
 await process_frame
 quit()
