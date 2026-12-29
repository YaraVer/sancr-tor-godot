extends Node2D
const Model=preload("res://scripts/model.gd")
const PanelView=preload("res://ui/panel.gd")
var pack_ui=preload("res://ui/pack.gd").new()
var armed=""
var interaction_data
var stone_pick=null
var stone_ui=PanelContainer.new()
const Exchange=preload("res://scripts/exchange.gd")
var model=Model.new()
var lamp=model.read_data("fixtures").sconce
var panel=PanelView.new()
var glossary=preload("res://ui/glossary.gd").new()
var menu=HBoxContainer.new()
var tip=Label.new()
var player: AnimatedSprite2D
var hits=[]
var busy=false
var objects:Dictionary
var choices=[]
const Combat=preload("res://scripts/combat.gd")
const Store=preload("res://scripts/storage.gd")
var fight
var actionbar=HBoxContainer.new()
var current_dialog=""
var episodes=[]
var before_campaign={}
var training_return={}
var hero_view=""
var music=AudioStreamPlayer.new()
var music_key=""
var tracks={}
var volume=HSlider.new()
var save_slot=1
var studio={}
var anchors={}
var storage_menu=MenuButton.new()
var bottom=Label.new()
var episode_phase=""
var options_menu=MenuButton.new()
var camera_pan=false
var camera_auto=true
var previous_room=""
var material_cache={}



func _ready():
 $UI.add_child(stone_ui)
 stone_ui.position=Vector2(425,90)
 stone_ui.hide()
 interaction_data=model.read_data("interactions")
 tracks=model.read_data("tracks")
 add_child(music)
 music.finished.connect(func():music.play())
 volume.min_value=0
 volume.max_value=100
 volume.custom_minimum_size=Vector2(85,25)
 volume.tooltip_text="Громкость музыки"
 volume.value_changed.connect(func(_value):update_music())
 objects=model.read_data("visual-map")
 studio=model.read_data("studio")
 anchors=model.read_data("anchors")
 grips=model.read_data("grips")
 cuts=model.read_data("tailoring")
 episodes=model.read_data("episodes").episodes
 $UI.add_child(actionbar)
 actionbar.position=Vector2(24,776)
 $UI.add_child(bottom)
 bottom.position=Vector2(25,740)
 bottom.add_theme_color_override("font_color",Color("edd4a3"))

 $UI.add_child(menu)
 menu.position=Vector2(20,14)
 var select=OptionButton.new()
 for k in model.maps:
  select.add_item(model.maps[k].title+"   ·  "+k)
 select.item_selected.connect(func(i):
  if not busy and not in_study():
   panel.hide()
   current_dialog=""
   episode_phase=""
   fight=Combat.new(model)
   model.enter(model.maps.keys()[i])
   render())
 menu.add_child(select)
 add_button("Пробуждение",restart)
 add_button("Герой и сумка",inventory)
 add_button("+",func():zoom_camera(get_viewport_rect().size/2,1.2))
 add_button("−",func():zoom_camera(get_viewport_rect().size/2,1.0/1.2))
 add_button("1:1",func():zoom_camera(get_viewport_rect().size/2,1.0/$Camera2D.zoom.x))
 add_button("Вписать",fit_camera)
 options_menu.text="Поход и бои"
 menu.add_child(options_menu)
 var pop=options_menu.get_popup()
 pop.add_item("Глава I · E1",0)
 for i in range(3):pop.add_item(model.read_data("battles").maps[i].title,i+1)
 pop.id_pressed.connect(func(i):
  if busy or in_study():return
  if i==0:
   start_chapter()
  else:begin_battle(model.read_data("battles").maps[i-1].id,true))
 storage_menu.text="Записи · 1"
 menu.add_child(storage_menu)
 var slots=storage_menu.get_popup()
 for n in range(1,6):slots.add_item("Выбрать слот "+str(n),n)
 slots.add_separator()
 slots.add_item("Сохранить",10)
 slots.add_item("Загрузить",11)
 slots.add_item("Открыть предыдущую копию",12)
 slots.add_separator()
 slots.add_item("Импорт HTML 3.4 · JSON…",13)
 slots.add_item("Экспорт HTML 3.4 · новый JSON…",14)
 slots.id_pressed.connect(func(i):
  if i<=5:
   save_slot=i
   storage_menu.text="Записи · "+str(i)
  elif i==10:save_game()
  elif i in [13,14]:exchange_dialog(i==13)
  else:load_game(i==12))
 menu.add_child(volume)
 menu.add_child(tip)
 tip.custom_minimum_size=Vector2(180,30)
 tip.clip_text=true
 $UI.add_child(panel)
 panel.position=Vector2(144,505)
 panel.size=Vector2(1078,324)
 $UI.add_child(pack_ui)
 cancel_test.text="Прервать тест без записи"
 cancel_test.pressed.connect(discard_study)
 cancel_test.hide()
 menu.add_child(cancel_test)
 restart()

# A standalone export embeds the tracks. Only the suite export opts into
# sharing the original bytes already present in the bundled Stage 3.4 folder.
func track_stream(key):
 var file=tracks.get(key,"")
 if not file or file.get_file()!=file or file.contains("\\") or file.contains(":"):return null
 var path="res://assets/audio/"+file
 if ResourceLoader.exists(path):return load(path)
 if not FileAccess.file_exists("res://compat/shared_audio.json"):return null
 var root=OS.get_executable_path().get_base_dir()
 var source=root.path_join("../../../Sancr-Tor_Stage_3_4/assets/audio").path_join(file).simplify_path()
 if not FileAccess.file_exists(source):return null
 match file.get_extension().to_lower():
  "mp3":return AudioStreamMP3.load_from_file(source)
  "ogg":return AudioStreamOggVorbis.load_from_file(source)
 return null

func update_music():
 if volume.value==0:
  music.stop()
  return
 var style=model.maps[model.area].style
 var key=style if style in ["hall","winter","crypt"] else "room"
 if fight and not fight.battle.is_empty():key="battle"
 if episode_phase=="ending":key="end"
 if key!=music_key:
  music.stream=track_stream(key)
  if not music.stream:
   music_key=""
   return
  music_key=key
 music.volume_db=linear_to_db(volume.value/100.0)
 if not music.playing:music.play()

func add_button(title,callback):
 var b=Button.new()
 b.text=title
 b.pressed.connect(callback)
 menu.add_child(b)

func restart():
 if busy or in_study():return
 reset_play()

func reset_play():
 pack_ui.hide()
 stone_ui.hide()
 armed=""
 model=Model.new()
 fight=Combat.new(model)
 episode_phase=""
 training_return={}
 before_campaign={}
 render()
 dialogue("awake")

var study=null
var study_form=false
var study_order=[]
var cancel_test=Button.new()
func in_study():return study!=null
func inventory():
 if study_form:return
 if stone_ui.visible:return
 if pack_ui.visible:pack_ui.close()
 else:show_bag(model.who)
func show_bag(id):
 if not busy:pack_ui.show_for(self,id)

func give_kit():
 model.issue_kit()
 show_bag(hero_view)

func move_item(uid):
 if model.chest_move(uid):pack_ui.chosen="";pack_ui.redraw()

func drink(uid):
 if fight.drink(fight.selected(),uid):
  pack_ui.hide()
  panel.hide()
  render()
 else:tip.text="  Проверьте ману и ОД"

func sprite(path,xy,width,depth_value,flipped=false,angle=0,record={}):
 if not ResourceLoader.exists(path):return
 var s=Sprite2D.new()
 s.texture=load(path)
 s.position=xy
 var dim=s.texture.get_size()
 var ratio=float(width)/dim.x
 var rug=record.get("asset")=="room_rug"
 var px=float(record.get("pivotX",0.5))
 var py=float(record.get("pivotY",0.5 if rug else 1.0))
 if record.get("asset")=="wall_sconce":
  var left=record.get("side")=="l"
  px=float(record.get("pivotX",1-lamp.mountX if left else lamp.mountX))
  py=float(record.get("pivotY",lamp.mountY))
  if left:flipped=not flipped
 s.offset=dim*(Vector2(0.5,0.5)-Vector2(px,py))
 s.scale=Vector2(ratio,float(record.get("height",dim.y*ratio))/dim.y)
 if rug:
  # The HTML rug scales around center bottom after its half-height translation.
  s.position.y+=dim.y*s.scale.y*(1.0-0.685)*0.5
  s.scale.y*=0.685
  s.modulate.a=0.82
 if record.get("kind")=="wall" and record.get("asset")!="wall_sconce":
  var sign_wall=-1 if record.side=="l" else 1
  var up=11.0 if record.asset=="shutter_window" else 26.565
  s.skew=deg_to_rad(-up*sign_wall)
  angle+=up*sign_wall
  s.scale.x/=cos(deg_to_rad(up))
  if record.asset=="shutter_window" and sign_wall>0:flipped=not flipped
 if not record.is_empty():s.set_meta("native_record",record)

 s.z_index=clampi(depth_value,-4096,4096)
 s.flip_h=flipped
 s.rotation_degrees=angle
 $Floor.add_child(s)
 return s

# Child positions in bed texture pixels. The parent's pivot, flip, angle and depth
# apply to the entire composite, even when width and height are edited separately.
func layered_bed(bed,record):
 if not bed or record.get("asset")!="bed":return
 var sleeper=""
 if record.get("id")=="bed_charles" and not model.flags.get("charlesRecovered"):sleeper="charles"
 if record.get("id")=="rest" and model.flags.get("prologue2Complete"):sleeper="celestina"
 if sleeper.is_empty():return
 var body=terrain_asset("characters/pixel/"+sleeper+"_lying.png")
 var quilt=terrain_asset("atlas/room/linen_"+sleeper+".png")
 if body==null or quilt==null:
  push_error("Missing native bed layers for "+sleeper)
  return
 var dimensions=bed.texture.get_size()
 var unit=dimensions.x/175.0
 var origin=bed.offset-dimensions/2.0
 # flip_h on a Sprite2D does not transform children. Mirror their local frame.
 var frame=Node2D.new()
 frame.name="Bedding"
 frame.position=origin
 if bed.flip_h:
  frame.position.x+=dimensions.x
  frame.scale.x=-1
 bed.add_child(frame)
 var patient=Sprite2D.new()
 patient.name="Patient"
 patient.texture=body
 patient.scale=Vector2.ONE*109.0*unit/body.get_width()
 patient.position=unit*Vector2(34.0 if sleeper=="charles" else 35.0,52.0)+body.get_size()*patient.scale/2.0
 patient.rotation_degrees=-26.565
 frame.add_child(patient)
 var qsize=quilt.get_size()*dimensions.x/quilt.get_width()
 var hem=masked_layer(frame,"Hem",quilt,qsize,[8,54,43,72,90,46,90,65,40,92,7,65])
 hem.position.y=unit*(1.65 if sleeper=="charles" else 2.0)
 hem.modulate=Color(.7,.7,.7,1)
 var linen=Sprite2D.new()
 linen.name="Linen"
 linen.texture=quilt
 linen.centered=false
 linen.scale=Vector2.ONE*dimensions.x/quilt.get_width()
 frame.add_child(linen)
 var lip=masked_layer(frame,"Turn",quilt,qsize,[29,42,54,26,90,47,90,60,52,40,35,49])
 lip.position.y=-unit*(1.5 if sleeper=="charles" else 1.7)
 lip.modulate=Color(1.1,1.1,1.1,1)
 masked_layer(frame,"Post",bed.texture,dimensions,[35.5,90,35.5,70,37.2,68,37,67,35.6,65,35.6,62.5,36.8,60.7,38.7,60,39.1,58.9,40.1,58.9,40.6,60,42.3,60.8,43.5,62.7,43.5,65.2,41.9,67.5,42,68.5,44,70,44,90])

func masked_layer(parent,layer_name,tex,size,percent):
 var mesh=Polygon2D.new()
 mesh.name=layer_name
 mesh.texture=tex
 var points=PackedVector2Array()
 var uv=PackedVector2Array()
 for i in range(0,percent.size(),2):
  var rel=Vector2(percent[i],percent[i+1])/100.0
  points.append(rel*size)
  uv.append(rel*tex.get_size())
 mesh.polygon=points
 mesh.uv=uv
 parent.add_child(mesh)
 return mesh

func map_actor(record,xy,dep):
 var id=record.asset.substr(1)
 var width=float(record.get("width",80))
 var height=float(record.get("height",width*112.0/80.0))
 if not model.characters.get(id,{}).get("spriteKey"):
  return sprite(record.path,xy,width,dep,record.get("flip",false),record.get("angle",0),record)
 var a=actor(id,xy,int(record.get("dir",1)))
 if not a:
  push_error("Missing sheet for "+record.asset+" in "+model.area)
  return null
 a.set_meta("native_record",record)
 a.z_index=clampi(dep,-4096,4096)
 a.rotation_degrees=record.get("angle",0)
 a.scale=Vector2(width/80.0,height/112.0)
 var pivot=Vector2(80*float(record.get("pivotX",.5)),106*float(record.get("pivotY",1)))
 var offset=Vector2(40,56)-pivot
 if record.get("flip",false):
  a.scale.x*=-1
  offset.x*=-1
 a.offset=offset
 for child in a.get_children():
  if child is Node2D:child.position=a.offset+Vector2(0,49)
 return a


const Wardrobe=preload("res://scripts/wardrobe.gd")
var grips={}
var cuts={}
func actor(id,xy,d):
 var sp=AnimatedSprite2D.new()
 var bank=SpriteFrames.new()
 var key=model.characters.get(id,{}).get("spriteKey",id)
 var dressed=Wardrobe.baked(Wardrobe.slots(model,id),id)
 var folder="wardrobe" if anchors.has(id) and not dressed else "pixel"
 var timing={}
 var clip=studio.clips.get(id+".walk",{})
 for anim in ["idle","walk"]:
  var source="characters/"+folder+"/"+key+"_"+anim+".png"
  var path="res://assets/"+studio.images.get(source,source)
  if not ResourceLoader.exists(path):
   sp.free()
   return null
  var tex=load(path)
  for row in range(4):
   var name_id=anim+str(row)
   bank.add_animation(name_id)
   bank.set_animation_speed(name_id,1000.0/140.0)
   var seq=[]
   if anim=="walk" and clip.get("asset")=="characters/pixel/"+id+"_walk.png":
    for v in clip.frames:
     if v.dir==row and v.w==80 and v.h==112 and v.x==80*int(v.x/80) and v.x<320 and int(v.y)%112==0 and v.y>=0 and v.y<448:seq.append(v)
    if clip.mode=="ping" and seq.size()>2:
     var reverse=seq.slice(1,-1)
     reverse.reverse()
     seq.append_array(reverse)
    if seq:bank.set_animation_loop(name_id,clip.mode!="once")
   if not seq:
    for col in range(4 if anim=="walk" else 1):seq.append({"x":80*col,"ms":140,"dx":0,"dy":0,"px":40,"py":105})
   timing[name_id]=seq
   for info in seq:
    var frame=AtlasTexture.new()
    frame.atlas=tex
    frame.region=Rect2(info.x,info.get('y',112*row),80,112)
    bank.add_frame(name_id,frame,info.ms/140.0)
 sp.sprite_frames=bank
 sp.offset.y=-49
 sp.position=xy
 sp.play("idle"+str(int(d)))
 $Floor.add_child(sp)
 sp.set_meta("timing",timing)
 var position_frame=align_actor.bind(sp)
 sp.frame_changed.connect(position_frame)
 sp.animation_changed.connect(position_frame)
 position_frame.call()
 if anchors.has(id):
  var layer=Node2D.new()
  sp.add_child(layer)
  var update=update_gear.bind(sp,layer,id,dressed)
  sp.frame_changed.connect(update)
  sp.animation_changed.connect(update)
  update.call()
 return sp

func align_actor(sp):
 var seq=sp.get_meta("timing")[str(sp.animation)]
 var v=seq[mini(sp.frame,seq.size()-1)]
 sp.offset=Vector2(v.dx+40-v.px,v.dy+56-v.py)

func update_gear(sp,layer,id,dressed):
 for child in layer.get_children():child.free()
 var pose="walk" if str(sp.animation).begins_with("walk") else "idle"
 var d=int(str(sp.animation).right(1))
 var seq=sp.get_meta("timing")[str(sp.animation)]
 if pose=="walk":d=int(seq[mini(sp.frame,seq.size()-1)].get("y",112*d)/112)
 var frame=1+int(seq[mini(sp.frame,seq.size()-1)].x/80) if pose=="walk" else 0
 layer.position=sp.offset+Vector2(0,49)
 Wardrobe.paint(self,layer,id,d,frame,dressed)
 var fit=anchors[id].directions[d].frames[frame]
 var selected={}
 for v in studio.profiles.values():
  if v.hero!=id or (v.pose!="*" and v.pose!=pose) or (v.dir>=0 and v.dir!=d) or (v.frame>=0 and v.frame!=frame):continue
  var rank=int(v.pose!="*")+2*int(v.dir>=0)+4*int(v.frame>=0)
  if selected.get(v.slot,[-1])[0]<=rank:selected[v.slot]=[rank,v]
 for entry in selected.values():
  var v=entry[1]
  var xy=fit.get("outfit",{}).get(v.slot,fit.get(v.slot)) if dressed else fit.get(v.slot)
  if not xy or xy[0] is Array:continue
  var path="res://assets/"+studio.images.get(v.asset,v.asset)
  if not ResourceLoader.exists(path):continue
  var piece=Sprite2D.new()
  piece.texture=load(path)
  piece.centered=false
  piece.position=Vector2(xy[0]+v.x-40,xy[1]+v.y-105)
  piece.offset=-piece.texture.get_size()*Vector2(v.px,v.py)
  piece.scale=Vector2(-1 if v.flip else 1,1)*float(v.width)/piece.texture.get_width()
  piece.rotation_degrees=v.angle
  piece.z_index=int(v.z)
  piece.modulate.a=v.opacity
  layer.add_child(piece)

func render():
 actionbar.show()
 pack_ui.hide()
 stone_ui.hide()
 update_music()
 hits.clear()
 for n in $Floor.get_children():
  $Floor.remove_child(n)
  n.queue_free()
 var m=model.maps[model.area]
 menu.get_child(0).select(model.maps.keys().find(model.area))
 if previous_room!=model.area or camera_auto:fit_camera()
 previous_room=model.area
 var meta=location_meta(m)
 queue_redraw()
 for o in objects[model.area]:
  if not model.visible(o):continue
  if o.get("asset")=="reagents34" and fight and fight.battle.get("secured"):continue
  var xy=Model.iso(o.x,o.y,o.get("z",0))
  var dep=Model.depth(o.x,o.y,o.get("z",0))+int(o.get("depthOffset",0))
  if o.kind=="wall":dep=(Model.depth(o.x,o.y,0) if o.asset=="wall_sconce" else 5)+int(o.get("depthOffset",0))
  if o.asset=="room_rug":dep=2
  if o.get("id","")!="" and (not o.id in meta.get("authored",[]) or model.doors.get(model.area,{}).has(o.id)):
   var anchor=o
   if o.kind=="wall":
    for obj in m.objects:
     if obj.get("id")==o.id and model.visible(obj):
      anchor=obj
      break
   hits.append([xy,anchor])
  if o.asset.begins_with("@"):
   map_actor(o,xy,dep)
  elif o.path:
   var art=sprite(o.path,xy,o.width,dep,o.get("flip",false),o.get("angle",0),o)
   layered_bed(art,o)
 if fight and not fight.battle.is_empty():
  draw_fight()
  return
 clear_actions()
 player=actor(model.who,Model.iso(model.tile.x,model.tile.y),model.heading)
 player.z_index=Model.depth(model.tile.x,model.tile.y)
 tip.text="  Щелчок по клетке или объекту"
 if model.area=="hall_1f" and model.flags.get("chapter1Unlocked") and not model.flags.get("campaignStarted"):
  command("В катакомбы",fork)
 if model.flags.get("prologue2Complete") and not model.flags.get("chapter1Unlocked"):
  var left=[]
  for person in ["Katarina","Tan","Bronn","Pyrokar","Xand"]:
   if not model.flags.get("talked"+person):left.append(model.characters[person.to_lower()].name)
  bottom.text="Осталось встретить · "+", ".join(left)

func display_speaker(row):
 return row.get("speakerDisplay",model.characters.get(row.get("speaker",""),{}).get("name",""))

func location_meta(m):
 var md=m.get("editorMeta",{})
 if md is Dictionary and md.get("schema")=="sancr.location" and md.get("version")==1:return md
 return {}

func terrain_asset(key):
 if not material_cache.has(key):
  var source="res://assets/"+studio.get("images",{}).get(key,key)
  material_cache[key]=load(source) if not ".." in key and ResourceLoader.exists(source) else null
 return material_cache[key]

func fit_camera():
 var m=model.maps[model.area]
 var height=0.0 if m.style in ["winter","outside"] else float(m.get("wallHeight",160))
 $Camera2D.position=Model.iso((m.w-1)/2.0,(m.h-1)/2.0)-Vector2(0,height/2.0)
 $Camera2D.zoom=Vector2.ONE*minf(1.25,minf(1240.0/((m.w+m.h)*48+40),640.0/((m.w+m.h)*24+height+40)))
 camera_auto=true

func zoom_camera(where:Vector2,step:float):
 var cam=$Camera2D
 var now=cam.zoom.x
 var target=clampf(now*step,0.1,16.0)
 var delta=where-get_viewport_rect().size/2.0
 cam.position+=delta*(1.0/now-1.0/target)
 cam.zoom=Vector2.ONE*target
 camera_auto=false

func _draw():
 var m=model.maps[model.area]
 var meta=location_meta(m)
 var custom=meta.get("floor",{})
 var terrain=3 if m.style in ["winter","outside"] else (2 if m.style in ["crypt","cellar","hall"] else 0)
 var default_key="atlas/terrain"+str(terrain)+".webp"
 var diamond=PackedVector2Array([Vector2(-48,0),Vector2(0,-24),Vector2(48,0),Vector2(0,24)])
 var colors=PackedColorArray([Color(0.78,0.76,0.73)])
 var tactical=fight and not fight.battle.is_empty()
 if tactical:
  var outline=PackedVector2Array([Vector2(0,-24),Model.iso(m.w,0)-Vector2(0,24),Model.iso(m.w,m.h)-Vector2(0,24),Model.iso(0,m.h)-Vector2(0,24)])
  for offset in [8,4]:
   draw_set_transform(Vector2(0,offset))
   draw_colored_polygon(outline,Color("161f2a" if offset==8 else "2c3944"))
 var uv=PackedVector2Array([Vector2(0,1),Vector2.ZERO,Vector2(1,0),Vector2.ONE])
 texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
 for x in range(int(m.w)):
  for y in range(int(m.h)):
   draw_set_transform(Model.iso(x,y))
   var key=str(x)+","+str(y)
   var tile=terrain_asset(custom.get(key,default_key))
   var samples=PackedVector2Array()
   for pt in uv:samples.append(pt if key in custom else (Vector2(x,y)+pt)/6.0)
   if (tactical or terrain==2) and not key in custom:
    colors.clear()
    samples.clear()
    var period=5.0 if m.style in ["crypt","cellar","hall"] else 6.0
    for pt in uv:
     var loc=Vector2(x,y)+pt
     var edge=minf(minf(loc.x,m.w-loc.x),minf(loc.y,m.h-loc.y))
     var shade=lerpf(.41,.78,smoothstep(-.45,2.6,edge))
     colors.append(Color(shade,shade,shade))
     samples.append((loc-Vector2(m.w,m.h)/2)/period+Vector2(.5,.5))
   elif tactical or terrain==2:colors=PackedColorArray([Color.WHITE])
   if tile:draw_polygon(diamond,colors,samples,tile)
   else:draw_colored_polygon(diamond,Color("69523d"))
   draw_polyline(diamond+PackedVector2Array([diamond[0]]),Color(0.12,0.10,0.08,0.26),1)
 draw_set_transform(Vector2.ZERO)
 if m.style in ["winter","outside"]:return
 for side in ["l","r"]:
  var distance=float(m.h if side=="l" else m.w)
  var start=Vector2(0,-24)
  var end=start+Vector2(-48 if side=="l" else 48,24)*distance
  var top=Vector2(0,-float(m.get("wallHeight",160)))
  var corners=PackedVector2Array([start,start+top,end+top,end])
  var points=PackedVector2Array()
  for pt in [Vector2(0,1),Vector2.ZERO,Vector2(1,0),Vector2.ONE]:points.append(pt*Vector2(distance*48/195.0,-top.y/162.0))
  var tex=terrain_asset(meta.get("wallTextures",{}).get(side,"atlas/terrain1.webp"))
  var tint=Color("a39486") if side=="l" else Color("837363")
  if m.style in ["crypt","cellar"]:tint=Color("928fa0") if side=="l" else Color("797a89")
  if tex:draw_polygon(corners,PackedColorArray([tint]),points,tex)
  else:draw_colored_polygon(corners,Color("352e27"))
  draw_line(start,end,Color("332720"),5)
  draw_line(start+top,end+top,Color("89684e"),4)

func fork():
 if busy or current_dialog or not fight.battle.is_empty():return
 model.who="charles"
 model.enter("fork")
 if in_study():
  start_chapter()
  return
 episode_phase="fork"
 render()
 episode_panel()

func start_chapter():
 if not fight.battle.is_empty() or busy:return
 if before_campaign.is_empty():before_campaign=model.snapshot()
 model.episode_index=-1
 model.who="celestina"
 model.flags.campaignStarted=true
 next_episode()

func resume_inn():
 episode_phase=""
 model.who="charles"
 model.enter("hall_1f")
 panel.hide()
 render()

func replay_chapter():
 if model.restore(before_campaign.duplicate(true)):
  before_campaign={}
  fork()

func show_exit():
 episode_phase="exit"
 model.flags.charlesAtExit=true
 episode_panel()

func dialogue(key):
 if key=="#stones":
  current_dialog=""
  choices=[]
  panel.hide()
  show_stones()
  return
 if key=="#chest":
  show_bag("charles")
  return
 if key=="#chapter":
  start_chapter()
  return
 if key=="#episode":
  episode_phase="choice"
  episode_panel()
  return
 if key=="#exit":
  show_exit()
  return
 if key.begins_with("#bio") or key=="#hearth":
  panel.clear()
  choices=[]
  panel.show()
  panel.prose("Очаг Последнего Приюта" if key=="#hearth" else model.read_data("bios").get(key.substr(4),""))
  panel.button("Вернуться",resume_view)
  return
 if key=="#battle":
  begin_battle("patrol_road_battle",false)
  return
 current_dialog=key if model.graph.has(key) else ""
 panel.clear()
 choices=[]
 if not model.graph.has(key):
  panel.hide()
  if key=="?":tip.text="  Действие недоступно в срезе"
  return
 panel.show()
 var n=model.graph[key]
 var feed=panel.prose("")
 for row in n.lines:glossary.write(feed,row,display_speaker(row))
 for o in n.options:
  var b=panel.button(str(choices.size()+1)+". "+o.label,answer.bind(o))
  var why=model.reason(o)
  if why!="":
   b.disabled=true
   b.text+=" · "+why
   b.tooltip_text=why
  if model.seen.has(o.id):b.modulate=Color("a8b5c1")
  choices.append(b)

 if key=="awake" and not in_study():panel.button("Тест исследования · до пролога",consent)

func answer(o):
 if study_form or model.reason(o):return
 if in_study():study.observe(model,current_dialog,model.graph[current_dialog].options,o)
 var next=model.choose(o,current_dialog)
 render()
 dialogue(next)
 if o.to=="!heal":tip.text="  Исцеление · укажите кровать"
 if o.to=="!table":tip.text="  Подойдите к столу"

func _unhandled_input(e):
 if e is InputEventMouseButton and not e.pressed:camera_pan=false
 if busy:return
 if not (panel.visible or pack_ui.visible or stone_ui.visible):
  if e is InputEventMouseButton and e.pressed:
   if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
    zoom_camera(e.position,1.2 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.2)
    return
   if e.button_index==MOUSE_BUTTON_MIDDLE or (e.button_index==MOUSE_BUTTON_LEFT and Input.is_key_pressed(KEY_SPACE)):
    camera_pan=true
    return
  if e is InputEventMouseMotion and camera_pan:
   if not (e.button_mask & (MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_MIDDLE)):camera_pan=false
   else:
    $Camera2D.position-=e.relative/$Camera2D.zoom.x
    camera_auto=false
   return
  if e is InputEventKey and e.pressed and e.ctrl_pressed:
   if e.keycode==KEY_0:fit_camera()
   elif e.keycode in [KEY_EQUAL,KEY_PLUS,KEY_MINUS]:zoom_camera(get_viewport_rect().size/2,1.0/1.2 if e.keycode==KEY_MINUS else 1.2)
   return
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode==KEY_I:
   inventory()
   return
  if e.keycode==KEY_ESCAPE:
   if pack_ui.visible:pack_ui.close()
   elif stone_ui.visible:stone_ui.hide()
   else:armed=""
   return
 if pack_ui.visible or stone_ui.visible:return
 if panel.visible:
  if e is InputEventKey and e.pressed:
   var i=e.keycode-KEY_1
   if i>=0 and i<choices.size() and not choices[i].disabled:choices[i].pressed.emit()
  return
 if not (e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT):return
 var xy=get_global_mouse_position()
 var v=Model.inverse(xy).round()
 if not fight.battle.is_empty():
  select_battle(xy,Vector2i(v))
  return
 var target={"x":v.x,"y":v.y,"solid":false}
 for pair in hits:
  var o=pair[1]
  if (pair[0]-Vector2(0,26)).distance_to(xy)<36 or model.occupied(o,Vector2i(v)):
   target=o
   break
 await walk_to(target)

func follow_step(_pt,_dir):return true
func route_members():return []
func walk_to(target):
 if busy or panel.visible or pack_ui.visible or stone_ui.visible or not fight.battle.is_empty():return
 var route=model.route(target,target.get("solid",true),route_members())
 if route==null:route=model.route(target,target.get("solid",true))
 if route==null:
  tip.text="  Проход закрыт"
  return
 busy=true
 for pt in route:
  var d=Model.steps.find(pt-model.tile)
  if not follow_step(pt,d):
   busy=false
   tip.text="  Отряд не может пройти"
   return
  model.tile=pt
  player.play("walk"+str(d))
  player.z_index=Model.depth(pt.x,pt.y)
  await create_tween().tween_property(player,"position",Model.iso(pt.x,pt.y),0.18).finished
  player.play("idle"+str(d))
 busy=false
 if target.get("id","")!="":
  var id=target.id
  if armed and id!="bed_charles":
   tip.text="Укажите Шарля"
   return
  armed=""
  var k=model.use(id)
  render()
  dialogue(k)
  if id=="bed_charles" and k in ["healed","recover"]:effect("healing-circle" if k=="healed" else "healing-rain",target)
  if not k or k=="?":
   var note={"minzen":"Минзен торгует зельями на первом этаже.","table_potion":"Зелье · вернитесь к Шарлю","market_crates":"Полевые заметки · книги заказов и разносчики.","cold_cellar":"Подвал подготовлен. Вернитесь к Геррику.","shelf_ingredients":"Проверьте припасы в сумке.","barrels_hidden":"Два бочонка заменены. Выведите телегу на дорогу."}
   if k=="?":bottom.text=blocked_reason(id)
   elif note.has(id):bottom.text=note[id]

func wear(uid,slot):
 if model.equip(uid,slot,hero_view):
  render()
  show_bag(hero_view)
 else:tip.text="  Проверьте модель, руки и ранг"

func journal():
 panel.show()
 panel.clear()
 var txt=""
 for k in model.quests:
  var q=model.read_data("quests")[k]
  txt+=q.title+"\n"+q.description+"\n"
 panel.prose(txt+"\n"+"\n".join(model.journal+model.transcript))
 panel.button("Назад",inventory)

func resume_view():
 panel.hide()
 if episode_phase!="":episode_panel()
 elif current_dialog!="":dialogue(current_dialog)
 elif not fight.battle.is_empty():draw_controls()

func data():
 var s=model.snapshot()
 if in_study():s.mode="research"
 s.battle=fight.battle.duplicate(true)
 if s.battle and fight.ability!="attack":s.battle.pendingCommand=fight.ability
 s.volume=volume.value
 s.talk=current_dialog
 s.phase=episode_phase
 if episode_phase=="result" and model.last_check:s.lastCheck=model.last_check.duplicate(true)
 s.beforeCampaign=before_campaign.duplicate(true)
 s.training=training_return.duplicate(true)
 return s

func save_game():
 if busy or in_study():return
 tip.text="  Запись · "+str(save_slot) if Store.store(save_slot,data()) else "  Ошибка · смените слот"

func load_game(backup=false):
 if busy or in_study():return
 apply_save(Store.load_slot(save_slot,backup),backup)

func apply_save(s,backup=false):
 if busy or in_study():return
 var next=Model.new()
 if not next.restore(s):
  tip.text="  Нет допустимой записи"
  return
 if s.get("talk","")!="" and not next.graph.has(s.talk):return
 if not s.get("battle",{}) is Dictionary or not s.get("training",{}) is Dictionary or not s.get("beforeCampaign",{}) is Dictionary:return
 if s.get("phase","") not in ["","fork","exit","choice","result","final","ending"]:return
 if s.get("phase","") in ["choice","result"] and (s.episodeIndex<0 or s.episodeIndex>=episodes.size()):return
 if not s.get("battle",{}).is_empty():
  if not s.battle.has("units") or not s.battle.has("id") or not next.read_data("tactics").objectives.has(s.battle.id):return
  if s.battle.id!=next.area or not valid_combat(s.battle,next):return
 var pending=Combat.new(next)
 pending.battle=s.get("battle",{}).duplicate(true)
 if pending.battle.has("pendingCommand"):
  var command_key=pending.battle.pendingCommand
  if not pending.can_prepare(command_key):
   tip.text="  Недоступная команда боя в записи"
   return
  pending.ability=command_key
  pending.battle.erase("pendingCommand")
 armed=""
 model=next
 fight=pending
 if not fight.battle.is_empty():
  fight.goal=fight.rules.objectives[fight.battle.id]
  for u in fight.battle.units:
   if not u.has("cool"):u.cool={}
   if not u.has("energy"):u.energy=fight.rules.traditions.get(u.id,{}).get("energy",0)
   u.gear=next.gear(u.id)
   if not u.has("pending"):u.pending=0
   if not u.has("stamina"):u.stamina=fight.rules.heroes.get(u.id,{}).get("stamina",0)
   if not u.has("exhaustion"):u.exhaustion=0
   if not u.has("modifiers"):u.modifiers={}
   u.x=int(u.x)
   u.y=int(u.y)
 if Model.whole(s.get("volume")):volume.value=clampi(s.volume,0,100)
 current_dialog=s.get("talk","")
 episode_phase=s.get("phase","")
 training_return=s.get("training",{})
 before_campaign=s.get("beforeCampaign",{})
 render()
 resume_view()
 tip.text=("  Из копии · " if backup else "  Загружено · ")+str(save_slot)

func valid_combat(b,m):
 if b.get("engine")!=34 or not b.units is Array or b.units.is_empty() or not b.get("log") is Array:return false
 for k in ["seq","turn","seed"]:
  if not Model.whole(b.get(k)):return false
 for k in ["won","lost","training","secured"]:
  if typeof(b.get(k))!=TYPE_BOOL:return false
 var ids={}
 var def=m.read_data("battles").maps.filter(func(x):return x.id==b.id)[0]
 for u in b.units:
  if not u is Dictionary or not u.get("status") is Dictionary or typeof(u.get("enemy"))!=TYPE_BOOL:return false
  if not u.get("id") is String or ids.has(u.id):return false
  var rows=def.enemyUnits if u.enemy else def.playerUnits
  if not rows.any(func(x):return x.id==u.id):return false
  ids[u.id]=true
  for k in ["x","y","hp","maxHp","ap","steps","mana","attack","defense","dir"]:
   if not Model.whole(u.get(k)) or u[k]<0:return false
  if u.x>=m.maps[b.id].w or u.y>=m.maps[b.id].h or u.dir>3 or u.hp>u.maxHp or u.ap>2:return false
  for k in ["guarding","reaction"]:
   if typeof(u.get(k))!=TYPE_BOOL:return false
  if not u.get("cool",{}) is Dictionary or not u.get("modifiers",{}) is Dictionary:return false
  if not u.get("name") is String:return false
 return b.has("selected") and (not b.selected or ids.has(b.selected))

func clear_actions():
 for c in actionbar.get_children():
  actionbar.remove_child(c)
  c.queue_free()
 bottom.text=""

func command(label,fn):
 var b=Button.new()
 b.text=label
 b.pressed.connect(fn)
 actionbar.add_child(b)
 return b

func begin_battle(id,training):
 if training and fight.battle.get("training") and training_return:
  if not model.restore(training_return.duplicate(true)):return
 if training:training_return=model.snapshot()
 panel.hide()
 current_dialog=""
 episode_phase=""
 fight=Combat.new(model)
 fight.start(id,training)
 render()

func draw_fight():
 for u in fight.battle.units:
  var id=u.id
  if u.enemy:id="patrol_guard" if id.begins_with("guard") else "pale_guard"
  var pos=Model.iso(u.x,u.y)
  var sp=actor(id,pos,u.dir)
  if not sp:continue
  sp.z_index=Model.depth(u.x,u.y)
  var selected=u.id==fight.battle.selected
  if not u.hp:sp.modulate=Color(0.7,0.72,0.74,0.28)
  elif u.enemy:sp.modulate=Color("ffad9a")
  elif selected:sp.modulate=Color("9affde")
  var label=Label.new()
  label.position=pos+Vector2(-54,-126)
  label.z_index=3500
  label.text=("▶ " if selected else "")+u.name+" "+str(int(u.hp))+("/"+str(int(u.ap))+" ОД" if not u.enemy else "")
  label.add_theme_color_override("font_color",Color("ffb9ac") if u.enemy else Color("baeadc"))
  label.add_theme_color_override("font_outline_color",Color.BLACK)
  label.add_theme_constant_override("outline_size",5)
  $Floor.add_child(label)
 draw_controls()

func draw_controls():
 clear_actions()
 var b=fight.battle
 tip.text=" Раунд "+str(int(b.turn))+" · "+fight.ability
 bottom.text=fight.goal.goal
 if b.log.size():bottom.text+="     "+b.log.front()
 if b.won:
  command("Победа · продолжить",leave_battle)
  return
 if b.lost:
  command("Поражение · повторить",retry)
  return
 for u in fight.side(false):
  command(u.name+" · "+str(int(u.ap)),select_unit.bind(u.id))
 for k in ["attack","heavy","fire","guard","dash","secure"]:
  if k=="secure" and fight.goal.type!="secure":continue
  if k=="fire" and b.selected!="pyrokar":continue
  command({"attack":"Удар","heavy":"Сильный","fire":"Огонь","guard":"Защита","dash":"Рывок","secure":"Обезвредить"}[k],choose_command.bind(k))
 var caster=fight.selected()
 if caster:
  var powers=MenuButton.new()
  for key in fight.abilities:
   if not fight.divine_available(caster,key):continue
   var s=fight.abilities[key]
   var pop=powers.get_popup()
   pop.add_item(s.name+" · "+str(int(s.ap))+" ОД · "+str(int(s.energy))+" эн.")
   pop.set_item_metadata(-1,key)
   pop.set_item_disabled(-1,caster.ap<s.ap or caster.cool.get(key,0)>0 or not model.progress[caster.id].priest.free and caster.energy<s.energy)
  if powers.get_popup().item_count:
   powers.text="Поддержка · "+str(int(caster.energy))
   powers.get_popup().index_pressed.connect(func(i):choose_command(powers.get_popup().get_item_metadata(i)))
   actionbar.add_child(powers)
  else:powers.free()
 if caster:
  var quick=MenuButton.new()
  for k in model.paths.line(caster.id):
   if k and action_ready(caster.id,k):
    var popup=quick.get_popup()
    popup.add_item(model.paths.abilities[k].name)
    popup.set_item_metadata(-1,k)
  if quick.get_popup().item_count:
   quick.text="Умения"
   quick.get_popup().index_pressed.connect(func(i):choose_command(quick.get_popup().get_item_metadata(i)))
   actionbar.add_child(quick)
  else:quick.free()
 command("Завершить ход",end_round)

func retry():
 var battle=fight.battle
 var proof={}
 if battle.get("lost") and not battle.get("training") and model.origin:
  var old=battle.duplicate(true)
  for k in ["retry","defeatProof"]:old.erase(k)
  proof={"battle":old,"progress":model.progress,"pack":{"items":model.carried,"serial":model.serial},"inventory":model.bag}.duplicate(true)
 if battle.has("retry") and not model.restore(battle.retry.duplicate(true)):return
 fight.start(battle.id,battle.training)
 fight.battle.restarted=true
 if proof:fight.battle.defeatProof=proof
 render()

func end_round():
 fight.end_turn()
 render()

func choose_command(kind):
 if kind in ["guard","secure"]:
  var ok=fight.act(fight.selected(),kind)
  render()
  if not ok:tip.text="  Проверьте ОД и позицию"
 else:
  fight.ability=kind
  draw_controls()

func select_unit(id):
 fight.battle.selected=id
 fight.ability="attack"
 render()

func select_battle(xy,p):
 var b=fight.battle
 if b.won or b.lost:return
 var t=fight.at(p)
 for a in b.units:
  if a.hp and (Model.iso(a.x,a.y)-Vector2(0,44)).distance_to(xy)<27:t=a
 if t and not t.enemy and not fight.divine_available(fight.selected(),fight.ability):
  select_unit(t.id)
  return
 var ok=false
 var skill=fight.ability
 if t:ok=fight.act(fight.selected(),fight.ability,t)
 else:ok=fight.act(fight.selected(),"dash" if fight.ability=="dash" else "move",p)
 render()
 if ok and t:effect({"heavy":"heavy-cleave","fire":"fireball-impact","attack":"blade-beam-slash","mend":"healing-rain","valor":"magic-motes"}.get(skill,"healing-circle"),t)
 if not ok:tip.text="  Недоступно · ОД или дальность"

func leave_battle():
 var b=fight.battle
 if not b.won:return
 if b.id in ["cauldron_hall","reagent_hall"] and not b.training:
  b.beforeAward=model.progress.duplicate(true)
  if b.id=="cauldron_hall":
   b.beforePack={"items":model.carried.duplicate(true),"serial":model.serial}
   b.beforeCounts=model.bag.duplicate(true)
   b.beforeRpg=model.paths.state.duplicate(true)
 fight.settle()
 fight.battle={}
 if b.training:
  model.restore(training_return)
  training_return={}
  render()
  return
 model.history[b.id]=b
 model.flags[b.id]=true
 for entry in model.read_data("battles").maps:
  if entry.id==b.id:model.journal.push_front(entry.victory)
 if b.id=="patrol_road_battle":
  model.flags.patrolPassed=true
  model.flags.beerRaidComplete=true
  var q=model.quests.get("beer_for_hird",{})
  if not q.has("raid"):q.raid={}
  q.raid.complete=true
  model.quests.beer_for_hird=q
  model.journal.push_front(model.read_data("quests").beer_for_hird.branches.raid.title+" · вернитесь к Тану.")
  model.enter("hall_1f")
  render()
 else:
  model.enter(episodes[model.episode_index].id)
  next_episode()

func next_episode():
 current_dialog=""
 fight.battle={}
 model.episode_index+=1
 episode_phase="choice" if model.episode_index<episodes.size() else "final"
 if episode_phase=="choice":model.enter(episodes[model.episode_index].id)
 render()
 episode_panel()

func episode_panel():
 update_music()
 panel.clear()
 panel.show()
 choices=[]
 if episode_phase in ["fork","exit"]:
  var exit_path=episode_phase=="exit"
  panel.prose("Путь Шарля ведёт к выходу. Здесь заканчивается доступный текст этой линии. Битва за Санкр-Тор в сценарии пока не описана." if exit_path else "Шарль — путь к выходу и битва за Санкр-Тор. Селестина — зачистка катакомб и преследование Зерекса.")
  choices.append(panel.button("1. Селестина · В катакомбы",start_chapter))
  if not exit_path:choices.append(panel.button("2. Шарль · К выходу",show_exit))
  choices.append(panel.button("Вернуться в Приют",resume_inn))
  return
 if episode_phase=="ending":
  panel.prose(model.previous)
  if in_study():
   panel.button("Завершить тест",post_study)
   return
  if not before_campaign.is_empty():panel.button("Заново с развилки",replay_chapter)
  panel.button("К пробуждению",restart)
  return
 if episode_phase=="final":
  for o in model.read_data("finale"):
   choices.append(panel.button(o.label,final_choice.bind(o)))
  return
 var ep=episodes[model.episode_index]
 if episode_phase=="result":
  panel.prose(model.previous)
  choices.append(panel.button("В бой" if ep.has("encounter") and ep.encounter else "Продолжить",advance_episode))
  return
 var feed=panel.prose(ep.title+"\n")
 for row in ep.beats:glossary.write(feed,row,display_speaker(row))
 feed.add_text("\n"+ep.choice.prompt)
 study_order=study.ordered(ep.choice.options,model.episode_index) if in_study() else ep.choice.options
 for o in study_order:
  choices.append(panel.button(str(choices.size()+1)+". "+o.label,pick_episode.bind(o)))

func pick_episode(o):
 if in_study():study.observe(model,episodes[model.episode_index].id,study_order,o)
 model.resolve_option(o)
 episode_phase="result"
 episode_panel()

func advance_episode():
 var id=episodes[model.episode_index].get("encounter","")
 if id in ["battle-cauldron","battle-reagent"]:
  begin_battle("cauldron_hall" if id=="battle-cauldron" else "reagent_hall",false)
 else:next_episode()

func final_choice(o):
 var value=model.tags.D*2+model.tags.G
 for e in model.read_data("endings").endings:
  if e.min<=value and value<=e.max:
   model.previous=e.title+"\n"+o.text+"\n"+e.text
   for loss in e.losses:
    if not loss.get("requiresFlag") or model.flags.get(loss.requiresFlag):model.previous+="\n"+loss.text
   model.previous+="\n\nПисьмо Бронна\n"+model.read_data("endings").letters.mixed
   model.flags.finalChoice=o.id
   model.flags.ending=e.id
   model.flags.chapterComplete=true
   episode_phase="ending"
   episode_panel()
   return

func action_ready(hero,k):
 if current_dialog or episode_phase:return false
 if k=="heal":return hero==model.who and model.area=="charles_room" and model.flags.get("tutorialStarted") and not model.flags.get("charlesSpellHealed")
 return not fight.battle.is_empty() and fight.battle.selected==hero and not fight.battle.won and not fight.battle.lost
func arm(k):
 pack_ui.close()
 if k in ["heal","potion"]:
  armed=k
  tip.text="Укажите Шарля"
 else:choose_command(k)
func effect(key,at):
 var fx=Sprite2D.new()
 fx.texture=load("res://assets/vfx/"+key+".png")
 fx.hframes=8
 fx.vframes=2
 fx.scale=Vector2(840,192)/fx.texture.get_size()
 fx.position=Model.iso(at.x,at.y,0.75)
 fx.z_index=3600
 $Floor.add_child(fx)
 var t=fx.create_tween()
 for i in range(16):
  t.tween_property(fx,"frame",i,0.0)
  t.tween_interval(0.04)
 t.tween_callback(fx.queue_free)
 return fx
func blocked_reason(id):
 var gate=model.doors.get(model.area,{}).get(id,{})
 if gate.get("closed"):return "Дверь закрыта."
 if gate.get("lock") and gate.lock.has("stateId") and not model.bag.get(gate.lock.item) and (not gate.get("require") or model.flags.get(gate.require)):return gate.lock.text
 if id=="room_door":return "Сначала помогите Шарлю."
 if id=="stairs_down":return "Селестине нужен отдых."
 if id=="stairs_cellar":return "Попросите ключ у Геррика."
 if id=="mountain_gate":return "Нужно письмо Хиллми."
 if id in ["road_exit","wagon","patrol_guard"]:return "Телега уже доставлена." if model.flags.get("patrolPassed") else "Сначала замените два бочонка."
 if id=="hillmi":return "Обсудите схрон с Грудо."
 if id=="grudo":return "Сначала спросите Тардина о рейде."
 if id in ["counter","herrick"]:return "Расспросите Тардина о запасах."
 if id=="tardin":return "Сначала поговорите с Таном."
 return interaction_data.get(model.area,{}).get(id,{}).get("label",id)+" · сейчас недоступно"

func show_stones(i=-1):
 var rules=Model.Stones
 if model.stones.is_empty():model.stones=rules.start()
 var g=model.stones
 if i<0:stone_pick=g.chain
 elif not g.result:
  var picked=false
  for m in rules.options(g):
   if m[0]==stone_pick and m[1]==i:
    rules.apply(g,m)
    rules.respond(g)
    stone_pick=g.chain
    picked=true
    break
  if not picked and g.chain==null:stone_pick=i if i!=stone_pick and g.cells[i]>0 else null
 for n in stone_ui.get_children():
  stone_ui.remove_child(n)
  n.queue_free()
 var box=VBoxContainer.new()
 stone_ui.add_child(box)
 var top=pack_ui.row_box(box)
 pack_ui.label(top,"Камешки   ·   "+(g.result if g.result else "Продолжите взятие" if g.chain!=null else "Ваш ход · светлые"))
 pack_ui.button(top,"Закрыть",stone_ui.hide)
 if g.result:pack_ui.button(top,"Заново",func():model.stones={};show_stones())
 var board=GridContainer.new()
 board.columns=8
 box.add_child(board)
 var moves=rules.options(g)
 for n in range(64):
  var legal=moves.any(func(m):return m[0]==stone_pick and m[1]==n)
  var v=g.cells[n]
  var b=pack_ui.button(board,"◆" if abs(v)==2 else "●" if v else "·" if legal else "",show_stones.bind(n))
  b.custom_minimum_size=Vector2(58,58)
  b.add_theme_font_size_override("font_size",32)
  b.add_theme_color_override("font_color",Color("ffac89") if v<0 else Color("e2ffee"))
  b.self_modulate=Color("76ffc6") if legal or stone_pick==n else Color("fff0cd") if (n%8+(n>>3))%2 else Color("455061")
 stone_ui.show()

func study_controls(enable):
 menu.get_child(0).visible=not enable
 menu.get_child(1).visible=not enable
 storage_menu.visible=not enable
 options_menu.visible=not enable
 cancel_test.visible=enable
func discard_study():
 if busy:return
 study=null
 study_form=false
 study_order=[]
 study_controls(false)
 reset_play()
func consent():
 if busy or current_dialog!="awake" or in_study():return
 study=preload("res://scripts/study.gd").new(model)
 study_controls(true)
 study_form=true
 panel.clear()
 choices=[]
 panel.prose("Тестовый протокол · только вымышленные данные. Сбор ответов участников не разрешён.\nДесять вопросов PSS-10 до пролога, затем игровой сценарий и контрольные вопросы. В игре есть сцены утраты и насилия. Прервать тест можно в любой момент.\nДо отдельного согласия всё остаётся в памяти. В локальный файл войдут версии, ответы и суммы шкалы, порядок, коды и доступность решений. Передачи в сеть нет.")
 var adult=CheckBox.new()
 adult.text="Мне исполнилось 18 лет"
 panel.box.add_child(adult)
 var agree=CheckBox.new()
 agree.text="Условия понятны. Согласен на тест с вымышленными ответами"
 panel.box.add_child(agree)
 panel.button("Перейти к PSS-10",func():
  if adult.button_pressed and agree.button_pressed:survey()
  else:tip.text="Нужны оба согласия")
func survey(answer=-1):
 if not study_form or not in_study():return
 var a=study.record.answers
 if answer==-2 and a:a.pop_back()
 elif answer in range(5):a.append(answer)
 var i=a.size()
 if i==10:
  study_form=false
  reset_play()
  return
 var d=study.pss
 panel.clear()
 panel.prose("PSS-10     ·     %d / 10     ·     Вымышленные ответы\n"%[i+1]+d.instruction+"\n"+d.prefix+" "+d.items[i].text+"\n"+d.source)
 var line=pack_ui.row_box(panel.box)
 for j in range(5):pack_ui.button(line,str(j)+" · "+d.answers[j],survey.bind(j))
 if i:panel.button("Назад",survey.bind(-2))
func post_study():
 if not in_study() or episode_phase!="ending":return
 study_form=true
 panel.clear()
 choices=[]
 var first=OptionButton.new()
 for v in ["Первое прохождение?","Да","Нет"]:first.add_item(v)
 var rating=OptionButton.new()
 for v in ["Насколько вы поступали бы так сами?","1","2","3","4","5"]:rating.add_item(v)
 panel.box.add_child(first)
 panel.box.add_child(rating)
 var agree=CheckBox.new()
 agree.text="Подтверждаю запись тестовых данных на этом устройстве"
 panel.box.add_child(agree)
 panel.button("Сохранить локальный JSON",func():
  var path=study.write(first.text,rating.selected,agree.button_pressed)
  if not path:
   tip.text="Проверьте ответы"
   return
  discard_study()
  bottom.text="Записано · "+path
  OS.shell_show_in_file_manager(path))

func exchange_dialog(reading):
 if busy or in_study():return
 var text="" if reading else Exchange.encode(data())
 if not reading and not text:
  bottom.text=Exchange.States.explain(data())
  return
 var d=FileDialog.new()
 d.title="Импорт HTML · Sancr-Tor 3.4" if reading else "Экспорт для HTML · укажите новое имя"
 d.access=FileDialog.ACCESS_FILESYSTEM
 d.file_mode=FileDialog.FILE_MODE_OPEN_FILE if reading else FileDialog.FILE_MODE_SAVE_FILE
 d.filters=PackedStringArray(["*.json ; Sancr-Tor 3.4"])
 d.exclusive=true
 $UI.add_child(d)
 if not reading:d.current_file="sancr-tor-"+str(int(Time.get_unix_time_from_system()))+".json"
 d.canceled.connect(d.queue_free)
 d.file_selected.connect(func(path):
  d.queue_free()
  if busy or in_study():return
  if not reading:
   bottom.text="Записано · "+path if Exchange.create_file(path,text) else "Нужен новый доступный файл .json. Существующие файлы защищены."
   return
  var file=FileAccess.open(path,FileAccess.READ)
  var raw=file.get_as_text() if file and file.get_length()<=2000000 else ""
  var state=Exchange.parse(raw) if raw else {}
  if not state:
   var message=AcceptDialog.new()
   message.title="Импорт отклонён · файл не изменён"
   var j=JSON.new()
   var reason="Нужен корректный файл JSON размером до 2 МБ."
   if j.parse(raw)==OK and j.data is Dictionary:
    reason=Exchange.States.explain(j.data.get("state")) if j.data.get("version")==3 else "Для этой версии нет адаптера Stage 3.4."
   message.dialog_text=reason
   $UI.add_child(message)
   message.confirmed.connect(message.queue_free)
   message.canceled.connect(message.queue_free)
   message.popup_centered()
   return
  var confirm=ConfirmationDialog.new()
  confirm.title="Загрузить в память?"
  confirm.dialog_text="%s · %s · %d предметов\nТекущая игра будет заменена в памяти. Слоты останутся на диске."%[model.maps[state.mapId].title,model.characters[state.activeCharacter].name,state.pack.items.size()]
  $UI.add_child(confirm)
  confirm.confirmed.connect(func():
   apply_save(state)
   bottom.text="Загружено из HTML. Для записи в Godot выберите свободный слот."
   confirm.queue_free())
  confirm.canceled.connect(confirm.queue_free)
  confirm.popup_centered())
 d.popup_centered_ratio(0.72)
