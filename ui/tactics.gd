extends RefCounted
const Model=preload("res://scripts/model.gd")
const NAMES={"burn":"Горение","curse":"Скверна","slow":"Медленно","stun":"Оглушение","fear":"Страх","ward":"Защита","valor":"Доблесть"}
var w
var art
var reachable=[]
var figures={}
var hover=Vector2i(-1000,-1000)
func _init(window):
 w=window
 art=w.art

func statuses(a):
 var list=[]
 for k in a.status:list.append(NAMES.get(k,k)+" "+str(int(a.status[k])))
 if a.pending:list.append("Мана +"+str(int(a.pending)))
 if a.exhaustion:list.append("Истощение "+str(int(a.exhaustion)))
 return " · ".join(list)

func prompt():
 var f=w.fight
 var a=f.selected()
 if f.battle.won:return "Победа · продолжите путь"
 if f.battle.lost:return "Поражение · Отряд отступил"
 var text="%s · %d ОД · шаги %d"%[a.name,a.ap,a.steps] if a else "Конец раунда"
 if a and a.id=="pyrokar":text+=" · мана %d"%a.mana
 var info=f.battle.log.front() if f.battle.log else f.goal.goal
 if f.ability!="attack":info=f.abilities[f.ability].name+" · укажите цель или Esc"
 return text+"  |  "+info

func forecast(a,t):
 if not a or not t.hp or not a.ap:return ""
 var f=w.fight
 var mode=f.ability
 var skill=f.abilities.get(mode,{})
 if mode=="dash":return "Выберите свободную клетку."
 if a.ap<skill.get("ap",1):return "Недостаточно ОД."
 if f.distance(a,t)>skill.get("range",a.gear.weapon.get("range",1)):return "Вне дальности."
 if not f.free_line(a,t):return "Линия огня перекрыта."
 if skill.get("energy"):
  if t.enemy and not (mode=="cleanse" and t.id.begins_with("pale")):return "Нужен союзник."
  return skill.name+" · "+skill.effect
 if not t.enemy:return ""
 if a.status.has("fear"):return "Страх мешает атаковать."
 var details="Урон по цели · %d"%f.damage(a,t,mode)
 if mode=="fire":details+=" · шанс %d%%"%f.arcana(a).chance
 elif f.flank(a,t):details+=" · фланг"
 elif f.distance(a,t)>1 and f.cover_at(t):details+=" · укрытие"
 var reply=str(int(f.damage(t,a,"attack"))) if f.distance(t,a)<=1 else "вне досягаемости"
 return details+"\nУрон в ответ с текущей позиции · "+reply

func draw_ground():
 var f=w.fight
 reachable.clear()
 if not f or not f.battle:return
 var a=f.selected()
 if a and a.ap and f.ability in ["attack","dash"]:
  var limit=int(a.steps)*(2 if f.ability=="dash" else 1)
  var fringe=[f.point(a)]
  var visited={f.point(a):true}
  for step in range(limit):
   var next=[]
   for p in fringe:
    for d in Model.steps:
     var cell=p+d
     if visited.has(cell) or w.model.blocked(cell) or f.at(cell):continue
     visited[cell]=true
     reachable.append(cell)
     next.append(cell)
     var pos=Model.iso(cell.x,cell.y)
     var shape=PackedVector2Array([pos+Vector2(-48,0),pos+Vector2(0,-24),pos+Vector2(48,0),pos+Vector2(0,24)])
     w.draw_colored_polygon(shape,Color("75cbbb48"))
     w.draw_polyline(shape+PackedVector2Array([shape[0]]),Color("b5ece955"),1.6)
   fringe=next
 if not w.model.blocked(hover) and not f.at(hover):
  var h=Model.iso(hover.x,hover.y)
  w.draw_colored_polygon(PackedVector2Array([h+Vector2(-46,0),h+Vector2(0,-23),h+Vector2(46,0),h+Vector2(0,23)]),Color("ffde827a"))
 for u in f.battle.units:
  if not u.hp:continue
  var sel=a and u.id==a.id
  var c=Color("e76651" if u.enemy else ("ffd870" if sel else "74b6ad"))
  w.draw_set_transform(Model.iso(u.x,u.y),0,Vector2(1,.32))
  w.draw_circle(Vector2.ZERO,32,Color("170e0a88"))
  if sel:
   for radius in [42,37,34]:w.draw_circle(Vector2.ZERO,radius,Color("ffc34b33"))
  w.draw_arc(Vector2.ZERO,33,0,TAU,48,c,4 if sel else 2.5,true)
  w.draw_set_transform(Vector2.ZERO)

func scene():
 figures.clear()
 var f=w.fight
 for u in f.battle.units:
  var id=("patrol_guard" if u.id.begins_with("guard") else "pale_guard") if u.enemy else u.id
  var pos=Model.iso(u.x,u.y)
  if not u.hp:
   w.sprite("res://assets/characters/pixel/"+id+"_shutdown.png",pos+Vector2(0,12),93,Model.depth(u.x,u.y)-1)
   continue
  var sel=f.battle.selected==u.id
  var sp=w.actor(id,pos,u.dir)
  if sp:
   figures[u.id]=sp
   sp.z_index=Model.depth(u.x,u.y)
   if u.enemy:sp.modulate=Color("c490a4")
   elif not u.ap:sp.modulate=Color("b3b4b9")
   if u.guarding:sp.scale.y=.94
   sp.set_meta("base",sp.modulate)
  var text=("◇ " if u.guarding else "")+("%d/%d"%[u.hp,u.maxHp])+("" if u.enemy else " · %d ОД"%u.ap)
  var extra=statuses(u)
  var wide=clampf(art.serif.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+8,83,155)
  if extra:wide=155
  var h=26 if not extra else 43
  var meter=art.box(w.get_node("Floor"),pos.x-32,pos.y-104-h,wide,h,"0b0c0ee8","ffdf90" if sel else "886d47",2 if sel else 1)
  meter.z_index=3500
  meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
  art.caption(meter,text,2,0,wide-4,22,16,"ffde98" if sel else art.PAPER)
  if extra:art.caption(meter,extra,2,20,wide-4,17,13,"96dec2")
  art.box(meter,1,h-5,(wide-2)*u.hp/u.maxHp,4,"c0533d" if u.enemy else "69b79c",art.EDGE,0).mouse_filter=Control.MOUSE_FILTER_IGNORE
 var goal=f.goal
 var mark=goal.get("reach",goal.get("cargo",goal.get("hazard")))
 if mark:
  var title="Обезврежено" if f.battle.secured else ("Реагенты" if goal.has("reach") else ("Телега" if goal.has("cargo") else "Скверна"))
  var p=Model.iso(mark[0],mark[1])
  var width=art.serif.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+12
  var pin=art.box(w.get_node("Floor"),p.x-width/2,p.y-25,width,23,"17130bdd","9b773f")
  pin.z_index=3490
  pin.mouse_filter=Control.MOUSE_FILTER_IGNORE
  art.caption(pin,title,0,0,width,23,16,art.GOLD)
 commands()

func command(label,cb,enabled=true,important=false):
 var btn=w.command(label,cb)
 btn.disabled=not enabled
 btn.custom_minimum_size.y=32
 btn.add_theme_font_size_override("font_size",15)
 if important:btn.add_theme_stylebox_override("normal",art.style("423420","ad884d"))
 return btn

func commands():
 w.clear_actions()
 var f=w.fight
 var a=f.selected()
 var b=f.battle
 if b.won:command("Продолжить　›",w.leave_battle,true,true)
 elif b.lost:command("Повторить бой",w.retry,true,true)
 command("Итоги" if b.won else "Раунд %d"%b.turn,w.popup_screen.bind("combat"))
 if not b.won and not b.lost:
  command("Стойка · 1",w.choose_command.bind("guard"),a and a.ap>0 and not a.guarding)
  if a and a.id=="pyrokar":command("Зелья · 1",w.popup_screen.bind("elixirs"))
  if f.goal.has("reach") and not b.secured:command("Обезвредить · 1",w.choose_command.bind("secure"),a and a.ap>0 and f.near(a,f.goal.reach))
  command("Конец раунда",w.end_round,true,true)
 w.hud()

func slot(id,row,i):
 var k=w.model.paths.line(id)[row*5+i]
 if not k:
  w.profile(id)
  w.desk.panels.profile.change_row(row)
  w.desk.panels.profile.change_slot(i)
 elif k=="guard":w.choose_command(k)
 else:
  var f=w.fight
  if not f.can_prepare(k):return
  f.ability=k if f.ability!=k else "attack"
  w.queue_redraw()
  commands()

func bar():
 var f=w.fight
 var a=f.selected()
 var width=w.size_px.x
 var foot=art.box(w.bar,-1,w.size_px.y-65,width+2,66)
 w.toolbelt.show()
 w.bottom.hide()
 var x=14
 for hero in f.side(false):
  var btn=art.button(foot,"",w.select_unit.bind(hero.id) if hero.ap and a else w.profile.bind(hero.id),x,7,47,48)
  var title=hero.name+" · %d ОД"%hero.ap
  btn.tooltip_text=title
  btn.name="hero_"+hero.id
  if a and hero.id==a.id:btn.add_theme_stylebox_override("normal",art.style("47321e","ffca7d",2))
  art.picture(btn,"res://"+w.model.characters[hero.id].portrait,2,2,43,44,true)
  x+=52
 var span=clampf((width-865)/3.,131,166)
 var start=maxf(x+8,(width-876)*.44)
 if a:
  var order=w.model.paths.state.get("rows",{}).get(a.id,[0,1,2])
  for j in range(3):
   var row=int(order[j])
   var px=start+j*span
   var tint=["e4c998","bab1f7","ffe1aa"][row]
   art.caption(foot,["Тактика","Поддержка","Связь с Богом"][row],px,1,span-4,23,14,tint)
   for i in range(5):
    var key=w.model.paths.line(a.id)[row*5+i]
    var btn=art.button(foot,str(i+1),slot.bind(a.id,row,i),px+i*span/5,26,span/5-3,31,15)
    btn.modulate=Color(tint)
    btn.tooltip_text="Назначить умение · "+a.name
    if key:
     var skill=f.abilities[key]
     btn.text=""
     btn.tooltip_text=skill.name+" · "+skill.get("effect","")
     w.pack_ui.icon(btn,"assets/"+skill.icon)
     btn.disabled=(not a.ap or a.guarding) if key=="guard" else not f.can_prepare(key)
     if key==f.ability:btn.add_theme_stylebox_override("normal",art.style("523c1e","ffe699",2))
 var left=start+3*span+9 if a else x+25
 var available=width-224-left
 w.toolbelt.position=Vector2(left+maxf(0,(available-w.actionbar.get_combined_minimum_size().x)/2),w.size_px.y-49)
 w.toolbelt.size=Vector2(width-224-w.toolbelt.position.x,48)
 art.button(foot,"Сумка　I",w.inventory,width-219,17,70,32,15)
 art.button(foot,"Журнал　J",w.journal,width-145,17,80,32,15)
 if not w.in_study():art.button(foot,"Запись",w.popup_screen.bind("slots"),width-61,17,56,32,15)
 if f.battle.lost:
  var frame=art.frame(w.bar,(width-540)/2,(w.size_px.y-210)/2,540,210)
  art.caption(frame,"Отряд отступил",20,18,500,52,31,art.GOLD)
  art.caption(frame,"Попробуйте заново. Решения перед боем сохранятся.",12,76,516,42,18)
  art.button(frame,"Повторить бой",w.retry,65,140,175,38)
  art.button(frame,"Прервать" if w.in_study() else "В главное меню",w.discard_study if w.in_study() else w.title,258,140,218,38)

func point_at(xy):
 var next=Vector2i(Model.inverse(xy).round())
 for u in w.fight.battle.units:
  if not figures.has(u.id):continue
  var sp=figures[u.id]
  if not is_instance_valid(sp):continue
  var over=xy.distance_to(sp.position-Vector2(0,44))<27
  if over:next=w.fight.point(u)
  sp.modulate=sp.get_meta("base",Color.WHITE)*(1.4 if over else 1.0)
 if hover!=next:
  hover=next
  w.queue_redraw()

func stride(a,origin,steps):
 var sp=figures.get(a.id)
 if not sp:return
 sp.position=Model.iso(origin.x,origin.y)
 var tween=sp.create_tween()
 for p in steps:
  var dir=Model.steps.find(p-origin)
  tween.tween_callback(sp.play.bind("walk"+str(dir)))
  tween.tween_property(sp,"position",Model.iso(p.x,p.y),.18)
  origin=p
 tween.tween_callback(sp.play.bind("idle"+str(int(a.dir))))

func strike(a,t,mode,hp):
 var sp=figures.get(a.id)
 var effect_key={"heavy":"heavy-cleave","fire":"fireball-impact","attack":"blade-beam-slash","mend":"healing-rain","valor":"magic-motes","cleanse":"arcane-burst"}.get(mode,"healing-circle")
 var dest=Model.iso(t.x,t.y)-Vector2(0,40)
 if mode=="fire" and w.fight.battle.log.front().begins_with("Огонь не сформирован"):return
 if sp and mode in ["attack","heavy"]:
  var home=sp.position
  var tw=sp.create_tween().set_trans(Tween.TRANS_SINE)
  tw.tween_property(sp,"position",home.lerp(Model.iso(t.x,t.y),.47),.16)
  tw.tween_property(sp,"position",home,.18)
 if mode=="fire" and sp:
  var bolt=Line2D.new()
  w.get_node("Floor").add_child(bolt)
  bolt.width=7
  bolt.default_color=Color("ffc575")
  bolt.z_index=3480
  bolt.position=sp.position-Vector2(0,40)
  bolt.points=PackedVector2Array([Vector2.ZERO,(dest-bolt.position).normalized()*15])
  var tw=bolt.create_tween()
  tw.tween_property(bolt,"position",dest,.36)
  tw.tween_callback(bolt.queue_free)
  tw.tween_callback(w.effect.bind(effect_key,t))
 elif t.enemy and hp==t.hp:
  var label=art.caption(w.get_node("Floor"),"Поглощено",dest.x-78,dest.y-20,156,32,20,art.GOLD)
  label.z_index=3550
  var tw=label.create_tween()
  tw.tween_property(label,"position:y",dest.y-60,.82)
  tw.tween_callback(label.queue_free)
 else:w.effect(effect_key,t)
