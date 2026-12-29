extends "res://ui/pack.gd"
const P=preload("res://scripts/progression.gd")
var direction=0
var note=""
var old_mode=""
var scrollframe
var desk_key=""
func columns():return 8
func _init():
 super._init()
 remove_child(box)
 scrollframe=ScrollContainer.new()
 scrollframe.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
 scrollframe.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
 add_child(scrollframe)
 scrollframe.add_child(box)
 box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 box.add_theme_constant_override("separation",7)

func title_bar():
 var header=box.get_child(0)
 if mode=="skills":header.custom_minimum_size.y=48
 if old_mode!=mode:
  old_mode=mode
  scrollframe.scroll_vertical=0
 var both=w.desk.both()
 for i in [1,2,3]:
  var b=header.get_child(i)
  for c in b.pressed.get_connections():b.pressed.disconnect(c.callable)
  if i==3:
   b.pressed.connect(w.journal)
  elif i==(2 if mode=="skills" else 1):
   b.visible=both
   b.text="Разделить" if w.desk.joined() else "Соединить"
   b.modulate=Color.WHITE
   b.pressed.connect(w.desk.dock)
  else:
   b.visible=not both
   b.pressed.connect(w.desk.toggle.bind("profile" if i==2 else "bag"))
 var ident=grip.text
 grip.tooltip_text=ident
 grip.text="B   Персонаж" if mode=="skills" else " I   Инвентарь"
 grip.add_theme_font_size_override("font_size",22 if mode!="skills" else 25)
 if mode=="skills":
  var stone=load("res://assets/atlas/terrain1.webp")
  for i in range(3):
   var tile=AtlasTexture.new()
   tile.atlas=stone
   tile.region=Rect2(0,0,384 if i<2 else 260,114)
   var part=TextureRect.new()
   part.texture=tile
   part.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
   part.show_behind_parent=true
   part.modulate=Color("97826e")
   part.mouse_filter=Control.MOUSE_FILTER_IGNORE
   w.art.place(grip,part,169*i,-6,169 if i<2 else 111,49)
  var edge=w.art.box(grip,0,43,448,2,w.art.EDGE,w.art.EDGE,0)
  edge.mouse_filter=Control.MOUSE_FILTER_IGNORE
 header.get_child(4).text="×"
 header.get_child(4).custom_minimum_size.x=29
 var hero_row=box.get_child(1)
 for b in hero_row.get_children():
  b.add_theme_font_size_override("font_size",14)
  b.visible=b.text in w.party().map(func(id):return w.model.characters[id].name) or b.text==w.model.characters[hero].name
 var all=MenuButton.new()
 all.text="Герои ▾"
 for id in w.model.progress:
  all.get_popup().add_item(w.model.characters[id].name)
  all.get_popup().set_item_metadata(-1,id)
 all.get_popup().index_pressed.connect(func(i):choose_hero(all.get_popup().get_item_metadata(i)))
 hero_row.add_child(all)
 if mode!="skills" and can_edit and hero in w.step_trail:button(hero_row,"Вести отряд",w.lead.bind(hero))
var family_open=false
var faith_open=false
func inline_faith():return false
func bring_forward():
 w.model.promote_row(hero,row)
 w.hud()
 w.autosave()
 redraw()
func fold_families():
 family_open=not family_open
 redraw()
func fold_faith():
 faith_open=not faith_open
 redraw()
func info_row(text,accent=false):
 var l=label(box,text)
 l.add_theme_font_override("font",w.art.serif if accent else w.art.sans)
 l.add_theme_font_size_override("font_size",17 if accent else 15)
 l.add_theme_color_override("font_color",Color(w.art.GOLD if accent else w.art.PAPER))
 l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 return l

func disclosure(title,expanded,action):
 var b=button(box,title,action)
 b.alignment=HORIZONTAL_ALIGNMENT_LEFT
 b.custom_minimum_size.y=44
 b.add_theme_font_override("font",w.art.serif)
 b.add_theme_font_size_override("font_size",19)
 b.add_theme_color_override("font_color",Color(w.art.GOLD))
 b.add_theme_stylebox_override("normal",w.art.style("10121472","5c482f"))
 var sign=w.art.caption(b,"−" if expanded else "+",398,0,26,43,20,w.art.GOLD)
 sign.mouse_filter=Control.MOUSE_FILTER_IGNORE
func status_text(m,unit):
 if unit:
  return "Без сознания" if not unit.hp else "Прикрытие" if unit.guarding else "Действие потрачено" if not unit.ap else "Готов к действию"
 var title="Ведёт отряд" if hero==m.who else "В отряде" if hero in w.party() else "Вне отряда"
 var state={"celestina":"Спит" if m.flags.get("prologue2Complete") and not m.flags.get("campaignStarted") else "На ногах","charles":"Восстановлен магией и зельем · Может двигаться" if m.flags.get("charlesRecovered") else "Раны затягиваются" if m.flags.get("charlesSpellHealed") else "Тяжело ранен · Тяжёлые раны"}.get(hero,"В строю")
 if hero in ["celestina","katarina"]:state+=" · Состояние устойчивое"
 return title+" · "+state

func faith_details(m,g,rules):
 var f=g.priest
 var level=m.devotion(hero)
 var left=2-(f.calls if f.visit==m.visit else 0)
 disclosure("Связь с Богом · %d/100 · %s"%[f.sense,rules.tiers[level-1]],faith_open,fold_faith)
 if not faith_open:return
 if f.name=="Мелиокс":
  var bio=Control.new()
  bio.custom_minimum_size=Vector2(410,123)
  box.add_child(bio)
  w.art.picture(bio,"res://assets/codex/meliox.png",0,0,122,122,true)
  var desc=w.art.caption(bio,"Бог Света. Покровитель паладинов, доблести, закона и порядка. Звёздное отражение — драконье крыло.",136,0,283,119,16,w.art.PAPER,false)
  desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 info_row("Покровитель · "+f.name,true)
 info_row("Энергия %d/%d · осталось обращений %d"%[f.energy,m.max_energy(hero),left])
 if level>=3:info_row("Ответ использован." if w.fight.battle and not f.free else "Один бесплатный ответ за бой.")
 if level>=4:info_row("Аура защиты +1.")
 if level==5:info_row("Благословение +2 к силе действий.")
 for virtue in [true,false]:
  var b=button(box,("Добродетель · защита +%d · −2 выносл."%(level+1)) if virtue else ("Искушение · сила +%d · броня −%d"%[level+1,level]),invoke.bind(virtue))
  b.disabled=not can_edit or left<=0 or virtue and g.stamina<2 or hero not in m.roster()
  if b.disabled:b.tooltip_text="Лимит визита исчерпан" if not left else "Мало выносливости" if virtue and g.stamina<2 else "Обращения доступны вне боя и разговора для участника отряда."
 for e in f.history:
  if e is Dictionary and e.get("reason") is String and m.whole(e.get("change")):info_row(e.reason+" · %+d"%e.change)

func katarina_action(board):
 if not can_edit or not w.model.flags.get("katarinaJoined") or w.model.flags.get("campaignStarted"):return
 w.desk.hide_all()
 w.actionbar.show()
 if board:w.show_stones()
 else:w.dialogue("invite")

func use_hero():
 w.desk.hide_all()
 w.actionbar.show()
 if w.fight.battle:w.select_unit(hero)
 else:w.lead(hero)
 w.hud()
 w.autosave()

func skills_view():
 var m=w.model
 var rules=m.paths.rules
 var info=Control.new()
 info.custom_minimum_size=Vector2(429,302)
 box.add_child(info)
 box.move_child(info,2)
 var c=m.characters[hero]
 var p=m.progress[hero]
 var gear=m.gear(hero)
 var h=rules.heroes[hero]
 var unit={}
 for u in w.fight.battle.get("units",[]):
  if u.id==hero:unit=u
 var present=hero in w.party() or unit or m.maps[m.area].objects.any(func(o):return o.get("id")==hero and m.visible(o))
 var rim=w.art.box(info,0,8,99,99,"0c0c0c","937047")
 w.art.picture(rim,"res://"+c.portrait,3,3,93,93,true)
 w.art.caption(info,c.name,116,10,310,35,28,w.art.GOLD,false)
 w.art.caption(info,c.role,116,46,310,23,16,w.art.PAPER,false,true)
 w.art.caption(info,m.maps[m.area].title if present else "Вне сцены",116,70,310,22,15,"b8b2a1",false,true)
 w.art.box(info,0,116,440,1,w.art.EDGE,w.art.EDGE,0)
 var state=status_text(m,unit)
 var status=w.art.caption(info,state,3,118,428,37,15,w.art.PAPER,false,true)
 status.tooltip_text=state
 status.mouse_filter=Control.MOUSE_FILTER_PASS
 var energy="%d/%d"%[p.priest.energy,m.max_energy(hero)] if p.has("priest") else ""
 var vital=[["Здоровье","%d/%d"%[unit.get("hp",p.hp),unit.get("maxHp",h.hp)]],["Выносливость","%d/%d"%[p.stamina,h.stamina]],["Мана","%d/%d"%[p.mana,h.get("mana",0)+gear.mana] if h.has("school") else "—"],["Уровень",str(int(p.level))],["Опыт","%d/%d"%[p.xp,p.level*100]],["Бож. энергия" if energy else "",energy]]
 for i in range(6):
  var row_y=158+i%3*26
  var xx=0 if i<3 else 229
  w.art.caption(info,vital[i][0],xx,row_y,125,24,15,w.art.PAPER,false,true)
  w.art.caption(info,vital[i][1],xx+125,row_y,88,24,15,w.art.GOLD,false,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  w.art.box(info,xx,row_y+23,213,1,"43372b",w.art.EDGE,0)
 w.art.caption(info,"Параметры баланса 3.4 · сила %+d · броня %d"%[h.strength+gear.strength,h.armor+gear.armor],0,240,426,24,15,"bbad92",false,true)
 for xx in [0,340]:w.art.box(info,xx,285,98,1,w.art.EDGE,w.art.EDGE,0)
 w.art.caption(info,"Боевые специализации",105,267,230,34,21,w.art.GOLD)
 var tabs=box.get_child(3)
 var select=tabs.get_child(3)
 var picker=row_box(box)
 select.reparent(picker)
 box.move_child(picker,4)
 select.set_item_text(0,["Выберите стиль боя","Выберите школу","Выберите направление"][row])
 select.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 select.custom_minimum_size.y=36
 button(picker,"В начало",bring_forward).tooltip_text="Сделать ряд первым на панели быстрого доступа"
 for b in tabs.get_children():
  b.tooltip_text=b.text
  b.text=["Тактика","Поддержка","Связь с Богом"][b.get_index()]
  b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  b.add_theme_font_size_override("font_size",16)
  b.custom_minimum_size.y=38
  b.modulate=Color.WHITE
  if b.get_index()==row:b.add_theme_stylebox_override("normal",w.art.style("4d3921","d6ab63",2))
 for i in range(cells.size()):
  var cell=cells[i]
  var key=m.paths.line(hero)[row*5+i]
  cell.tooltip_text=cell.text
  cell.custom_minimum_size=Vector2(77,49)
  cell.add_theme_font_size_override("font_size",21)
  cell.add_theme_color_override("font_color",Color(w.art.GOLD))
  var hint=cell.tooltip_text
  var name=m.paths.abilities[key].name if key else "—"
  var caption=w.art.caption(cell,name,0,51,81,22,13,"bdad94")
  caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  caption.clip_text=true
  caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
  cell.tooltip_text=name if key else hint
  cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  cell.text="" if key else str(i+1)
  cell.clip_text=true
  cell.modulate=Color.WHITE
  cell.add_theme_stylebox_override("normal",w.art.style("00000000","00000000",0))
  if key:icon(cell,"assets/"+m.paths.abilities[key].get("icon",""))
  var hex=Line2D.new()
  hex.default_color=Color("f9dc89") if i==pick else Color("a98647")
  hex.width=2.5
  hex.antialiased=true
  for j in range(7):hex.add_point(Vector2(41,24)+Vector2(0,-23).rotated(j*PI/3.0))
  cell.add_child(hex)
  cell.gui_input.connect(clear_key.bind(i))
 var spacer=Control.new()
 spacer.custom_minimum_size.y=38
 box.add_child(spacer)
 box.move_child(spacer,6)
 for n in box.get_children():
  if n is Label:
   n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
   if n.text.begins_with("Выберите направление, затем"):
    select.tooltip_text=n.text
    n.hide()
 if h.get("school"):
  var a=w.fight.arcana({"id":hero,"gear":gear,"exhaustion":p.exhaustion})
  var rank=rules.spellThresholds.filter(func(v):return v<=p.spell).size()
  info_row("Огонь · школа %d · %d опыта\nЗаклинание · ранг %d · %d опыта · %d%%\nТаланты · %d · усиление +%d"%[a.school,p.school,rank,p.spell,a.chance,p.get("talents",0),2*p.boost])
  if can_edit:
   var row_ui=row_box(box)
   button(row_ui,"Медитация",magic.bind(false))
   button(row_ui,"Усилить огонь · 200 опыта школы",magic.bind(true))
   if note:info_row(note)
 disclosure("Навыки и ремёсла",family_open,fold_families)
 if family_open:
  for key in rules.families:
   var level=p.skills.get(key)
   var rank=rules.ranks.filter(func(v):return v<=level).size()-1 if level!=null else 0
   info_row(rules.families[key]+" · "+("—" if level==null else "%d%% · %s"%[level,rules.rankNames[rank]]))
  var craft=p.get("craft",{})
  info_row("Готовка еды · —      Рыбалка · —      Алхимия · —\nЗачарование · "+str(craft.get("rank","—")))
  for entry in craft.get("journal",[]):info_row(str(entry))
 if p.has("priest"):faith_details(m,p,rules)
 if unit:info_row("Здоровье %d/%d · Атака %d · Защита %d"%[unit.hp,unit.maxHp,unit.attack,unit.defense])
 if m.flags.get("campaignStarted") and not w.in_study():info_row("Отряд · Вера %d · Сплочённость %d · Мороз %d"%[m.resources.faith,m.resources.unity,m.resources.frost])
 if hero=="celestina" and not m.flags.get("charlesRecovered"):info_row("Исцеление · помощь раненому Шарлю")
 if hero=="katarina" and not m.flags.get("patrolPassed"):info_row("Сон · отвлечь патруль")
 if hero=="pyrokar":info_row("Огонь · до %d клеток"%w.fight.abilities.fire.range)
 for it in m.carried:
  if it.owner!=hero or not it.slot:continue
  var gear_btn=button(box,m.item_defs[it.id].name,w.show_bag.bind(hero))
  gear_btn.custom_minimum_size.y=45
  icon(gear_btn,m.item_defs[it.id].get("image",""))
  gear_btn.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
  gear_btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
  gear_btn.add_theme_stylebox_override("normal",w.art.style("0c0e10","463620"))
  gear_btn.add_theme_constant_override("icon_max_width",32)
  gear_btn.tooltip_text=m.item_defs[it.id].get("description","")
 var tools=row_box(box)
 button(tools,"Снаряжение",w.show_bag.bind(hero))
 if unit:button(tools,"Выбрать бойца",use_hero).disabled=not unit.hp or not unit.ap or w.fight.battle.won or w.fight.battle.lost
 elif can_edit and hero in w.step_trail:button(tools,"Вести отряд",use_hero)
 if can_edit and w.action_ready(hero,"heal"):button(tools,"Исцеление",w.arm.bind("heal"))
 if can_edit and hero=="katarina" and m.flags.get("katarinaJoined") and not m.flags.get("campaignStarted"):
  var kat=row_box(box)
  button(kat,"Камешки",katarina_action.bind(true))
  button(kat,"Поговорить",katarina_action.bind(false))
 if can_edit and not m.flags.get("kit34") and not w.in_study():button(box,"Получить проектный комплект",w.give_kit)
 var roster=box.get_child(1)
 box.move_child(roster,-1)
func redraw():
 if w and w.desk and not w.desk.redrawing:
  w.desk.refresh(self)
  return
 if mode=="bag" and not chosen:
  for it in w.model.carried:
   if not it.slot and it.owner==bag_owner and (category=="all" or w.model.item_defs[it.id].get("category")==category):
    chosen=it.uid
    break
 super.redraw()
 if not w:return
 title_bar()
 if mode=="skills":
  skills_view()
  return
 var m=w.model
 var left=box.get_child(4).get_child(0)
 left.custom_minimum_size.x=300
 var layout=box.get_child(4)
 var scroll=layout.get_child(1)
 scroll.custom_minimum_size=Vector2(530,339)
 for cell in grid.get_children():
  cell.custom_minimum_size=Vector2(59,59)
  for n in cell.get_children():
   if n is Label:n.position=Vector2(35,31)
 var doll=Control.new()
 left.add_child(doll)
 left.move_child(doll,0)
 doll.custom_minimum_size=Vector2(303,310)
 var body=w.actor(hero,Vector2(150,239),direction)
 if body:
  body.reparent(doll,false)
  body.scale=Vector2(1.85,1.85)
 var stats=m.progress[hero]
 w.art.caption(doll,"Снаряжение",53,1,198,26,19,w.art.GOLD)
 w.art.caption(doll,"ОЗ %d  ·  Мана %d"%[stats.hp,stats.mana],53,243,198,24,15,w.art.GOLD)
 for i in [-1,1]:
  var t=button(doll,"‹" if i==-1 else "›",turn.bind(i))
  t.position=Vector2(130+i*48,273)
  t.custom_minimum_size=Vector2(38,32)
 var slot_index=0
 for n in left.get_children():
  if n is HBoxContainer:
   for b in n.get_children():
    var side=slot_index%2
    var y=31+int(slot_index/2)*56
    var name=b.text
    b.reparent(doll,false)
    if not b.icon and name!="Занята · 2 руки":
     icon(b,"assets/ui/gear/"+m.paths.layout.slots.keys()[slot_index]+".png")
     b.self_modulate=Color("908675")
    b.text=""
    b.custom_minimum_size=Vector2(41,36)
    b.size=b.custom_minimum_size
    b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
    b.position=Vector2(17+side*226,y)
    if not b.tooltip_text:b.tooltip_text=name
    w.art.caption(doll,name,side*226,y+36,76,19,12,w.art.PAPER)
    slot_index+=1
   n.hide()
 var filter_row=box.get_child(2)
 var owners=box.get_child(3)
 var right=VBoxContainer.new()
 layout.add_child(right)
 right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 var bag_title=label(right,"Рюкзак")
 bag_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 bag_title.add_theme_font_size_override("font_size",21)
 var filters=GridContainer.new()
 filters.columns=4
 right.add_child(filters)
 for n in filter_row.get_children():
  n.reparent(filters)
  n.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  n.add_theme_font_size_override("font_size",16)
 filter_row.hide()
 owners.reparent(right)
 for n in owners.get_children():
  if n is Label:
   n.text="Shift · один предмет"
   n.add_theme_font_size_override("font_size",14)
  else:n.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 scroll.reparent(right)
 scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 var belt_label=label(left,"Крепления пояса")
 belt_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 var belt=row_box(left)
 for k in m.equipment:
  var items=m.carried.filter(func(it):return it.owner==hero and it.slot==k)
  var entry=items[0] if items else null
  var mount=button(belt,m.equipment[k].label,select_item.bind(entry.uid if entry else ""))
  mount.add_theme_font_size_override("font_size",13)
  mount.custom_minimum_size=Vector2(93,39)
  mount.disabled=not entry
  if entry:
   icon(mount,m.item_defs[entry.id].get("image",""))
   mount.tooltip_text=m.item_defs[entry.id].name
 var defense=m.gear(hero)
 var spec=m.paths.rules.heroes[hero]
 label(left,"Броня %d   ·   Огонь %d%%   ·   Магия %d"%[spec.armor+defense.armor,mini(80,spec.get("resist",{}).get("fire",0)+defense.resist.get("fire",0)),defense.resist.get("arcane",0)]).add_theme_font_size_override("font_size",14)
 if not can_edit or hero not in w.party():return
 for it in m.carried:
  if it.uid!=chosen or it.id not in ["plan34","mail34"]:continue
  var controls=row_box(box)
  button(controls,"Изучить",craft.bind("inspect"))
  if it.id=="mail34":
   button(controls,"Подготовить",craft.bind("prepare"))
   button(controls,"Подмастерье",craft.bind("apprentice"))
   button(controls,"Укрепить",craft.bind("commit"))
  label(controls,note).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
func craft(action):
 note=P.work(w.model,hero,chosen,action)
 redraw()
func magic(train):
 note="Готово" if P.practice_magic(w.model,hero,train) else "Недостаточно опыта или нет источника."
 redraw()
func clear_key(e,i):
 if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
  pick=i
  put(null)
func turn(step):
 direction=posmod(direction+step,4)
 redraw()
func change_tab(k):
 w.model.paths.state.tab=k
 super.change_tab(k)

func drag(e):
 w.desk.drag(self,e)

func close():
 if w:w.desk.close_panel(self)

func _input(e):
 if not visible or not w or not w.desk or not w.desk.both():return
 if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
  if get_global_rect().has_point(e.position) and not w.desk.top.get_global_rect().has_point(e.position):
   w.desk.focus(self)
