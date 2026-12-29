extends PanelContainer
var w
var hero=""
var category="all"
var chosen=""
var mode="bag"
var row=0
var pick=0
var dragging=false
var grip
var box=VBoxContainer.new()
var grid
var bag_owner="shared"
const Grid=preload("res://scripts/grid.gd")
var hand
var cells=[]
var can_edit=false
func _init():
 position=Vector2(85,82)
 size=Vector2(1060,588)
 var s=StyleBoxFlat.new()
 s.bg_color=Color("15212afa")
 s.border_color=Color("be9e67")
 s.set_border_width_all(2)
 s.set_content_margin_all(16)
 add_theme_stylebox_override("panel",s)
 add_child(box)
 box.add_theme_constant_override("separation",10)
 hide()
func row_box(parent):
 var r=HBoxContainer.new()
 r.add_theme_constant_override("separation",7)
 parent.add_child(r)
 return r
func label(parent,t):
 var l=Label.new()
 l.text=t
 l.add_theme_color_override("font_color",Color("f1d79b"))
 parent.add_child(l)
 return l
func button(parent,t,cb,active=false):
 var b=Button.new()
 b.text=t
 b.pressed.connect(cb)
 if active:b.modulate=Color("92f0d4")
 parent.add_child(b)
 return b
func drag(e):
 if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:dragging=e.pressed
 if e is InputEventMouseMotion and dragging:
  position=(position+e.relative).clamp(Vector2.ZERO,(get_viewport_rect().size-size).max(Vector2.ZERO))
func close():
 hide()
 w.actionbar.show()
 w.resume_view()
func choose_hero(id):
 chosen=""
 hero=id
 bag_owner="shared"
 redraw()
func show_for(world,id):
 w=world
 w.panel.hide()
 w.choices=[]
 w.actionbar.hide()
 mode="bag"
 show()
 choose_hero(id)
func redraw():
 for n in box.get_children():
  box.remove_child(n)
  n.queue_free()
 var m=w.model
 w.hero_view=hero
 var c=m.characters[hero]
 var p=m.progress[hero]
 can_edit=w.fight.battle.is_empty() and w.current_dialog.is_empty() and not w.episode_phase
 var head=row_box(box)
 grip=label(head,"✥    "+c.name+"   ·   "+c.role+"    /    Ур. %d    ОП %d    ОЗ %d    Мана %d"%[p.level,p.xp,p.hp,p.mana])
 grip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 grip.mouse_filter=Control.MOUSE_FILTER_STOP
 grip.mouse_default_cursor_shape=Control.CURSOR_MOVE
 grip.gui_input.connect(drag)
 button(head,"Сумка",func():mode="bag";redraw(),mode=="bag")
 button(head,"Умения",func():mode="skills";redraw(),mode=="skills")
 button(head,"Журнал",func():hide();w.journal())
 button(head,"Закрыть  [I]",close)
 var heroes=row_box(box)
 for id in m.progress:button(heroes,m.characters[id].name,choose_hero.bind(id),hero==id)
 if mode=="skills":skills(m)
 else:inventory(m)
func icon(b,path):
 if path and not path.ends_with("/") and ResourceLoader.exists("res://"+path):
  b.icon=load("res://"+path)
  b.expand_icon=true
  b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
func change_tab(k):
 category=k
 chosen=""
 redraw()
func select_item(uid):
 chosen=uid
 redraw()
func switch_owner(id):
 bag_owner=id
 chosen=""
 redraw()
func drag_begin(_pos,it,n):
 if not can_edit or not it:return null
 var preview=Label.new()
 preview.text=w.model.item_defs[it.id].name
 set_drag_preview(preview)
 return {"uid":it.uid,"origin":n,"bag_owner":bag_owner}
func drag_accept(_pos,data):
 return can_edit and data is Dictionary and data.get("bag_owner")==bag_owner and data.has("uid") and data.has("origin")
func drop_at(pos,data,n):
 if drag_accept(pos,data) and Grid.move(w.model,bag_owner,data.uid,n,Input.is_key_pressed(KEY_SHIFT),data.origin):select_item(data.uid)
func arrange(split):
 if Grid.arrange(w.model,bag_owner,chosen,split):redraw()
func columns():return 10
func inventory(m):
 var layout=m.paths.layout
 var top=row_box(box)
 for tab in layout.tabs:button(top,layout.tabs[tab],change_tab.bind(tab),category==tab)
 var store=row_box(box)
 button(store,"Общая сумка",switch_owner.bind("shared"),bag_owner=="shared")
 button(store,"Личные вещи",switch_owner.bind(hero),bag_owner==hero)
 if m.chest_open():button(store,"Сундук",switch_owner.bind("chest"),bag_owner=="chest")
 label(store,"Перетащите стопку   ·   Shift — один предмет")
 var body=row_box(box)
 var left=VBoxContainer.new()
 body.add_child(left)
 left.custom_minimum_size.x=305
 var worn={}
 for it in m.carried:
  if it.owner==hero and it.slot:worn[it.slot]=it
 var line
 for slot in layout.slots:
  if slot=="head" or slot=="cloak" or slot=="right" or slot=="ring1" or slot=="belt":line=row_box(left)
  var it=worn.get(slot)
  var b=button(line,layout.slots[slot],select_item.bind(it.uid if it else ""),it and chosen==it.uid)
  b.custom_minimum_size=Vector2(150,60)
  if it:
   b.tooltip_text=m.item_defs[it.id].name
   icon(b,m.item_defs[it.id].get("image",""))
   b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
  else:b.disabled=true
  if slot=="left":
   hand=b
   if worn.has("right") and m.item_defs[worn.right.id].get("hands",1)==2:
    b.text="Занята · 2 руки"
    b.disabled=true
 label(left,"Золото   "+str(int(m.bag.gold)))
 var scroll=ScrollContainer.new()
 scroll.custom_minimum_size=Vector2(678,346)
 body.add_child(scroll)
 grid=GridContainer.new()
 grid.columns=columns()
 scroll.add_child(grid)
 var selected
 var layout_data=Grid.layout(m.carried,m.item_defs,bag_owner)
 for it in m.carried:
  if it.uid==chosen and it.owner in [bag_owner,hero]:selected=it
 var last=layout_data.cells.keys().max() if layout_data.cells else -1
 var span=maxi(48 if columns()==8 else 50,ceili((last+2)/float(columns()))*columns())
 for n in range(mini(4096,span)):
  var group=layout_data.cells.get(n,[])
  var it=group[0] if group else null
  var d=m.item_defs[it.id] if it else {}
  var visible_item=it!=null and (category=="all" or d.get("category")==category)
  var b=button(grid,"",select_item.bind(it.uid if visible_item else ""),visible_item and chosen==it.uid)
  b.custom_minimum_size=Vector2(60,60)
  b.set_drag_forwarding(drag_begin.bind(it,n),drag_accept,drop_at.bind(n))
  if not visible_item:
   b.disabled=true
   if it:
    b.modulate=Color("665e50")
    b.set_drag_forwarding(Callable(),Callable(),Callable())
   continue
  b.tooltip_text=d.name+"  ×"+str(group.size())+"\n"+d.get("description","")
  b.set_meta("uid",it.uid)
  icon(b,d.get("image",""))
  if not b.icon:b.text=d.name.left(4)
  if group.size()>1:
   var badge=label(b,str(group.size()))
   badge.position=Vector2(40,34)
   badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
   badge.add_theme_color_override("font_outline_color",Color.BLACK)
   badge.add_theme_constant_override("outline_size",5)
 var footer=row_box(box)
 if selected:
  var d=m.item_defs[selected.id]
  label(footer,d.name)
  if can_edit and selected.owner!="chest":
   if selected.slot:button(footer,"Снять",w.wear.bind(chosen,""))
   else:
    for slot in m.allowed_slots(selected.id):button(footer,"Надеть · "+(m.equipment[slot].label if m.equipment.has(slot) else layout.slots[slot]),w.wear.bind(chosen,slot)).disabled=slot=="left" and hand.text.begins_with("Занята")
  if can_edit and Grid.stackable(selected,m.item_defs):
   button(footer,"Разделить",arrange.bind(true))
   button(footer,"Объединить",arrange.bind(false))
  if can_edit and m.chest_open() and not selected.slot and selected.owner in ["shared","chest"]:button(footer,"Забрать" if selected.owner=="chest" else "В сундук",w.move_item.bind(chosen))
  if can_edit and not selected.slot and selected.owner in ["shared",hero]:
   button(footer,"В общую" if bag_owner==hero else "В личную",transfer.bind(selected))
  if can_edit and hero=="pyrokar" and selected.owner in ["shared",hero] and d.has("potion") and not w.fight.battle:
   var b=button(footer,"Выпить",field_potion.bind(chosen))
   b.disabled=m.progress[hero].mana>=m.read_data("tactics").heroes[hero].mana+m.gear(hero).mana or (d.potion=="small" and m.read_data("tactics").schoolThresholds.filter(func(t):return t<=m.progress[hero].school).size()>=3)
  if selected.owner=="shared" and d.has("potion") and not w.fight.battle.is_empty() and w.fight.battle.selected=="pyrokar":button(footer,"Выпить",w.drink.bind(chosen))
  if selected.id=="healing_potion" and can_edit:button(footer,"Помочь Шарлю",w.arm.bind("potion"))
  label(box,d.get("description","")).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 else:
  label(footer,"Выберите предмет. Наведите указатель для описания.")
  if can_edit and not m.flags.get("kit34") and not w.in_study():button(footer,"Комплект для примерки",w.give_kit)
func change_row(i):
 row=i
 pick=0
 redraw()
func path_choice(k):
 w.model.choose_school(hero,k)
 redraw()
func change_slot(i):
 pick=i
 redraw()
func put(k):
 w.model.assign_skill(hero,row*5+pick,k)
 redraw()
func inline_faith():return true
func skills(m):
 var p=m.paths
 var tab=row_box(box)
 for i in range(3):button(tab,["Боевой стиль","Школа магии","Жречество"][i],change_row.bind(i),i==row)
 var keys=p.candidates(hero,row)
 var key=p.current(hero,row)
 var select=OptionButton.new()
 select.add_item("Выберите направление")
 for k in keys:select.add_item(p.defs[k].name)
 select.select(keys.find(key)+1)
 select.item_selected.connect(func(i):
  if i>0:path_choice(keys[i-1]))
 tab.add_child(select)
 var bar=row_box(box)
 cells=[]
 for i in range(5):
  var v=p.line(hero)[row*5+i]
  var cell=button(bar,"⬡  "+(p.abilities[v].name if v else str(i+1)),change_slot.bind(i),pick==i)
  cell.custom_minimum_size=Vector2(178,70)
  cells.append(cell)
 if inline_faith() and row==2 and m.progress[hero].has("priest"):
  var faith=m.progress[hero].priest
  var r=row_box(box)
  label(r,"%s · связь %d / 100 · энергия %d · выносливость %d"%[faith.name,faith.sense,faith.energy,m.progress[hero].stamina])
  if can_edit and (hero==m.who or hero=="katarina" and m.flags.get("katarinaJoined")):
   for v in [true,false]:
    var b=button(r,"Добродетель · −2" if v else "Искушение",invoke.bind(v))
    b.disabled=faith.visit==m.visit and faith.calls>=2 or v and m.progress[hero].stamina<2
 if not key:
  label(box,"Нет изученных направлений" if not keys else "Выберите направление, затем ячейку и умение.")
  return
 for k in p.defs[key].actions:
  if not p.allowed(hero,key,k):continue
  var a=p.abilities[k]
  var r=row_box(box)
  var b=button(r,a.name,put.bind(k))
  b.custom_minimum_size=Vector2(190,46)
  icon(b,"assets/"+a.get("icon",""))
  b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
  label(r,a.get("requirements","")+"   ·   "+a.get("effect","")).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 var footer=row_box(box)
 button(footer,"Очистить ячейку",put.bind(null))
 var k=p.line(hero)[row*5+pick]
 if k and w.action_ready(hero,k):button(footer,"Применить",w.arm.bind(k))

func invoke(v):
 if w.model.invoke(hero,v):redraw()


func transfer(it):
 if not can_edit or it.slot or it.owner not in ["shared",hero]:return
 if w.model.hand_item(it.uid,hero):switch_owner(it.owner)

func field_potion(uid):
 if can_edit and not w.current_dialog and not w.fight.battle and w.model.field_drink(uid,hero):
  chosen=""
  redraw()
  w.hud()
