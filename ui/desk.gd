extends RefCounted
# Stage 3.4 src/ui/windows.js. Positions are fractions of remaining travel.
var w
var panels={}
var top
var grabbed
var initial
var cursor
var moved=false
var snap=false
var redrawing=false
var hint=Label.new()
var dim=ColorRect.new()

func _init(world):
 w=world
 panels.bag=w.pack_ui
 panels.profile=load("res://ui/player_pack.gd").new()
 var parent=w.pack_ui.get_parent()
 parent.add_child(panels.profile)
 dim.color=Color("0306095c")
 dim.hide()
 parent.add_child(dim)
 hint.text="Отпустите, чтобы соединить"
 hint.add_theme_font_size_override("font_size",19)
 hint.add_theme_color_override("font_color",Color("ffde98"))
 hint.add_theme_constant_override("outline_size",6)
 hint.add_theme_color_override("font_outline_color",Color.BLACK)
 hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
 hint.hide()
 parent.add_child(hint)
 for key in panels:
  var pane=panels[key]
  pane.theme=w.pack_ui.theme
  var style=w.art.style()
  if key=="profile":
   style.set_content_margin_all(5)
   style.content_margin_left=22
   style.content_margin_right=14
   style.bg_color=Color("121617f9")
   style.border_color=Color("b18b4a")
   var bar=pane.scrollframe.get_v_scroll_bar()
   for kind in ["scroll","grabber","grabber_highlight","grabber_pressed"]:
    var track=w.art.style("25262344" if kind=="scroll" else ("77644566" if kind=="grabber" else "b69049dd"),"00000000",0)
    track.set_content_margin_all(1)
    bar.add_theme_stylebox_override(kind,track)
   style.set_border_width_all(2)
   style.shadow_size=12
   style.shadow_color=Color("0000008c")
  pane.add_theme_stylebox_override("panel",style)
  pane.w=w
  pane.mode="skills" if key=="profile" else "bag"
  pane.desk_key=key
  pane.visibility_changed.connect(hidden.bind(pane))

func hidden(pane):
 if not redrawing and not pane.visible and pane==w.pack_ui:hide_all()

func hide_all():
 redrawing=true
 for n in panels.values():
  n.hide()
  n.modulate=Color.WHITE
 dim.hide()
 hint.hide()
 grabbed=null
 top=null
 w.pack_ui=panels.bag
 redrawing=false

func both():return panels.bag.visible and panels.profile.visible
func joined():return both() and w.model.paths.state.get("docked",false)
func remember(key,point,room):
 var state=w.model.paths.state
 if not state.has("positions"):state.positions={}
 state.positions[key]=[clampf(point.x/room.x,0,1) if room.x>0 else .5,clampf(point.y/room.y,0,1) if room.y>0 else .5]

func anchor(key,room,default_pos):
 var pos=w.model.paths.state.get("positions",{}).get(key,[])
 if pos.size()==2:return room*Vector2(pos[0],pos[1])
 return default_pos.clamp(Vector2.ZERO,room)

func focus(pane):
 top=pane
 pane.move_to_front()
 hint.move_to_front()

func show_panel(key,id):
 if w.busy or w.study_form or w.stone_ui.visible or not w.model.progress.has(id):return
 w.panel.hide()
 w.choices=[]
 w.actionbar.hide()
 var pane=panels[key]
 if not pane.visible:
  pane.chosen=""
  pane.bag_owner="shared"
  pane.old_mode=""
  pane.pick=0
  pane.row=0
  pane.category=w.model.paths.state.get("tab","all")
 dim.show()
 dim.move_to_front()
 pane.show()
 for n in panels.values():
  if n.visible:n.move_to_front()
 w.pack_ui=panels.bag if panels.bag.visible else panels.profile
 focus(pane)
 pane.hero=id
 refresh(pane)

func toggle(key):
 if panels[key].visible:close_panel(panels[key])
 else:show_panel(key,top.hero if top else w.model.who)

func close_panel(pane):
 if not both():
  hide_all()
  w.actionbar.show()
  w.resume_view()
  w.hud()
 else:
  var other=peer(pane)
  w.pack_ui=other
  pane.hide()
  grabbed=null
  hint.hide()
  other.modulate=Color.WHITE
  focus(other)
  refresh(other)
 w.autosave()

func peer(pane):return panels.profile if pane==panels.bag else panels.bag

func refresh(pane):
 if redrawing:return
 redrawing=true
 for n in panels.values():
  if not n.visible:continue
  if n.hero!=pane.hero:
   n.chosen=""
   n.bag_owner="shared"
   n.pick=0
  n.hero=pane.hero
  n.redraw()
 redrawing=false
 layout()

func layout():
 if not top:return
 var screen=w.size_px
 dim.size=screen
 var height=minf(670,screen.y-16)
 var width=minf(1204,screen.x-8)
 var x0=roundf((width-4)*.36) if joined() else 430.0
 var gap=maxf(8,(screen.x-1298)*.5)
 var pair_pos=anchor("pair",screen-Vector2(width,height),(screen-Vector2(width,height))*.5)
 for key in panels:
  var n=panels[key]
  if not n.visible:continue
  var left=key=="profile"
  var native_width=486 if left else 911
  var panel_width=(x0 if left else width-4-x0) if joined() else (430 if left else 852)
  var panel_height=height if joined() or left else minf(680,screen.y-16)
  var factor=float(panel_width)/native_width
  n.scale=Vector2.ONE*factor
  n.size=Vector2(native_width,panel_height/factor)
  if joined():
   n.position=pair_pos+(Vector2.ZERO if left else Vector2(x0+4,0))
  else:
   var room=(screen-n.size*n.scale).max(Vector2.ZERO)
   var pt=room*.5
   if both():
    pt.x=gap if left else room.x-gap
    if screen.x<1300:pt.y=8 if left else room.y-8
   n.position=anchor(key,room,pt)
 hint.position=Vector2((screen.x-hint.get_minimum_size().x)/2,8)

func dock():
 if not both():return
 var flag=not joined()
 w.model.paths.state.docked=flag
 refresh(top)
 w.autosave()

func drag(pane,e):
 var point=pane.grip.get_global_transform()*e.position
 var target=panels.profile if joined() else pane
 var bounds=target.size*target.scale
 if joined():bounds.x+=4+panels.bag.size.x*panels.bag.scale.x
 var room=(w.size_px-bounds).max(Vector2.ZERO)
 if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
  if e.pressed:
   focus(pane)
   grabbed=pane
   initial=target.position
   cursor=point
   moved=false
   snap=false
  elif grabbed==pane:
   grabbed=null
   hint.hide()
   peer(pane).modulate=Color.WHITE
   if moved:
    remember("pair" if joined() else pane.desk_key,target.position,room)
    if snap:dock()
    else:w.autosave()
 elif e is InputEventMouseMotion and grabbed==pane:
  var delta=point-cursor
  if not moved and absf(delta.x)+absf(delta.y)<4:return
  moved=true
  target.position=(initial+delta).clamp(Vector2.ZERO,room)
  if joined():
   panels.bag.position=target.position+Vector2(target.size.x*target.scale.x+4,0)
  elif both():
   var a=pane.get_global_rect()
   var b=peer(pane).get_global_rect()
   var near=minf(absf(a.end.x-b.position.x),absf(b.end.x-a.position.x))<32
   snap=b.has_point(point) or (near and minf(a.end.y,b.end.y)>maxf(a.position.y,b.position.y)+25)
   hint.visible=snap
   peer(pane).modulate=Color(1.2,1.12,.91) if snap else Color.WHITE

