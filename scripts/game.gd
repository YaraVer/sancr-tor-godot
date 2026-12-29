extends "res://scripts/world.gd"
# Ordinary player entry. Developer controls remain available through --developer.
var art=preload("res://ui/ornament.gd").new()
var front=Control.new()
var readout=Control.new()
var bar=Control.new()
var popup_layer=Control.new()
var page="boot"
var dev="--developer" in OS.get_cmdline_user_args()
var text_page=0
var reply_page=0
var pages=[]
var archive=[]
var historic=false
var stage_zoom=1.0
var size_px=Vector2(1366,768)
var music_on=true
var popup_key=""
var save_status=""
var background=CanvasLayer.new()
var last_node=""
var continuation=false
var facing=2
var step_trail={}
var desk
var tactics=preload("res://ui/tactics.gd").new(self)
var toolbelt=ScrollContainer.new()

func _ready():
 if not dev:
  pack_ui.free()
  pack_ui=preload("res://ui/player_pack.gd").new()
 super._ready()
 if dev:return
 if DisplayServer.get_name()!="headless":get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
 DisplayServer.window_set_title("Крипты Санкр-Тор")
 get_window().min_size=Vector2i(1050,650)
 background.layer=-1
 add_child(background)
 var theme=Theme.new()
 theme.default_font=art.serif
 theme.default_font_size=17
 for k in ["normal","hover","pressed","disabled","focus"]:
  var s=art.style("222324ee" if k=="normal" else "392d24ee","957044" if k!="disabled" else "39312b")
  s.set_content_margin_all(4)
  theme.set_stylebox(k,"Button",s)
 for n in [panel,pack_ui,stone_ui,actionbar]:n.theme=theme
 panel.add_theme_stylebox_override("panel",art.style())
 pack_ui.add_theme_stylebox_override("panel",art.style())
 menu.hide()
 $UI.add_child(bar)
 $UI.move_child(bar,0)
 $UI.add_child(readout)
 $UI.add_child(front)
 $UI.add_child(popup_layer)
 for n in [front,bar,readout,popup_layer]:
  n.mouse_filter=Control.MOUSE_FILTER_IGNORE
  n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 $UI.add_child(toolbelt)
 $UI.move_child(toolbelt,1)
 actionbar.reparent(toolbelt)
 toolbelt.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 toolbelt.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
 panel.visibility_changed.connect(func():readout.visible=panel.visible and page=="play" and current_dialog!="" and not study_form)
 desk=preload("res://ui/desk.gd").new(self)
 get_viewport().size_changed.connect(resized)
 page="menu"
 resized()
 if AudioServer.get_driver_name()!="Dummy":volume.value=38
 title()

func resized():
 size_px=get_viewport_rect().size
 var w=size_px.x
 var h=size_px.y
 art.wipe(background)
 art.shade(background,w,h,true)
 panel.get_child(0).custom_minimum_size=Vector2(0,0)
 panel.position=Vector2((w-1100)/2,maxf(60,h*.53))
 panel.size=Vector2(1100,h-panel.position.y-16)
 bottom.position=Vector2(24,h-105)
 bottom.clip_text=true
 bottom.size=Vector2(w-48,28)
 toolbelt.position=Vector2(20,h-64)
 toolbelt.size=Vector2(w-40,62)
 if desk:desk.layout()
 stone_ui.position=Vector2((w-500)/2,72)
 if page=="menu":title()
 if page=="intro":intro()
 if page=="play":
  fit_camera()
  hud()
  if episode_phase=="ending" and not study_form:
   art.wipe(readout)
   ending_view()
  elif (current_dialog or episode_phase) and not study_form:reader()
 if popup_key:popup_screen(popup_key)

func update_music():
 if AudioServer.get_driver_name()=="Dummy":return
 if page in ["menu","intro"]:
  if not music_on or not volume.value or AudioServer.get_driver_name()=="Dummy":
   music.stop()
   return
  if music_key!="title":
   music.stream=track_stream("title")
   if not music.stream:
    music_key=""
    return
   music_key="title"
  music.volume_db=linear_to_db(volume.value/100.0)
  if not music.playing:music.play()
 elif music_on:super.update_music()
 else:music.stop()

func cover(key):
 $UI.move_child(front,$UI.get_child_count()-2)
 panel.add_theme_stylebox_override("panel",art.style())
 page=key
 art.wipe(front)
 close_popup()
 bar.hide()
 readout.hide()
 panel.hide()
 stone_ui.hide()
 pack_ui.hide()
 toolbelt.hide()
 bottom.hide()
 art.picture(front,"res://assets/environment/title.webp",0,0,size_px.x,size_px.y,true)
 art.shade(front,size_px.x,size_px.y)
 update_music()

func title():
 cover("menu")
 var w=size_px.x
 var h=size_px.y
 var width=minf(w*.35,640)
 var x=w*.065
 var px=clampi(roundi(w*.051),55,96)
 continuation=Store.load_slot(0)!=null
 var y=(h-(px*1.35+470+(50 if continuation else 0)))/2
 art.caption(front,"✧",x,y,width,58,52,art.GOLD)
 art.caption(front,"К  Р  И  П  Т  Ы",x,y+69,width,42,30,art.GOLD)
 art.caption(front,"Санкр-Тор",x,y+111,width,px*1.35,px,"ffe3a2").uppercase=false
 y+=px*1.35+140
 art.line(front,x,y,width)
 y+=18
 var entries=[["Новая игра",new_game],["Загрузить игру",popup_screen.bind("slots")],["Управление",popup_screen.bind("help")],["Музыка · "+("вкл" if music_on else "выкл"),toggle_sound]]
 if continuation:entries.push_front(["Продолжить",read_slot.bind(0,false)])
 for v in entries:
  art.button(front,v[0],v[1],x+34,y,width-68,49,24,true)
  y+=50
 y+=19
 art.button(front,"Участие в исследовании",research,x,y,width,42,21,true)
 art.caption(front,"Тестовый режим · 18+",x,y+44,width,25,14,"b6a992",true,true)

func toggle_sound():
 music_on=not music_on
 update_music()
 if page=="menu":title()
 elif popup_key:popup_screen(popup_key)

func new_game():
 page_restored=false
 save_status=""
 archive=[]
 last_node=""
 step_trail={}
 current_dialog=""
 episode_phase=""
 stage_zoom=1
 facing=2
 intro()

func intro():
 cover("intro")
 var w=760
 var h=minf(size_px.y*.9,793)
 art.box(front,0,0,size_px.x,size_px.y,"050607ab",art.EDGE,0)
 var p=art.frame(front,(size_px.x-w)/2,(size_px.y-h)/2,w,h)
 art.caption(p,"П Р О Л О Г      ·      П О С Л Е Д Н И Й   П Р И Ю Т",35,44,w-70,25,13,art.GOLD,true,true)
 art.caption(p,"Мир, каким его знали",24,65,w-48,50,37,art.GOLD)
 art.line(p,37,127,w-74)
 var prose=art.book(p,37,143,w-74,h-241,19)
 for line in model.read_data("intro").opening:
  glossary.write(prose,{"text":line},"",true)
 art.button(p,"Открыть глаза　›",awaken,250,h-78,163,42)
 art.button(p,"Прервать" if in_study() else "В меню",discard_study if in_study() else title,422,h-78,98,42)

func awaken():
 page="play"
 art.wipe(front)
 bar.show()
 bottom.show()
 reset_play()

func research():
 new_game()
 awaken()
 consent()

func survey_frame():
 art.wipe(front)
 art.picture(front,"res://assets/environment/title.webp",0,0,size_px.x,size_px.y,true)
 art.box(front,0,0,size_px.x,size_px.y,"050607bb",art.EDGE,0)
 $UI.move_child(front,0)
 var hh=minf(size_px.y*.9,793)
 panel.position=Vector2((size_px.x-760)*.5,(size_px.y-hh)/2)
 panel.size=Vector2(760,hh)
 var sb=art.style()
 sb.set_content_margin_all(32)
 panel.add_theme_stylebox_override("panel",sb)
 panel.get_child(0).show()
 readout.hide()
 bar.hide()
 toolbelt.hide()
 bottom.hide()

func heading(t,sub):
 var head=Control.new()
 head.custom_minimum_size=Vector2(669,87)
 art.caption(head,sub,0,0,676,22,14,art.GOLD)
 art.caption(head,t,0,27,676,42,33,art.GOLD)
 art.line(head,5,80,670)
 panel.box.add_child(head)
 panel.box.move_child(head,0)
func consent():
 super.consent()
 if dev:return
 survey_frame()
 var body=panel.box.get_child(0)
 body.custom_minimum_size=Vector2(659,panel.size.y-310)
 body.text=FileAccess.get_file_as_string("res://ui/consent.txt")
 body.add_theme_font_override("normal_font",art.serif)
 body.add_theme_constant_override("line_separation",5)
 heading("Участие в исследовании","Т Е С Т О В Ы Й   П Р О Т О К О Л")
 var cancel=panel.button("Отказаться",discard_study)
 panel.box.move_child(cancel,panel.box.get_child_count()-2)

func survey(answer_index=-1):
 if dev:return super.survey(answer_index)
 if study_form and study.record.answers.size()==9 and answer_index in range(5):
  study.record.answers.append(answer_index)
  study_form=false
  new_game()
  return
 survey_frame()
 super.survey(answer_index)
 var body=panel.box.get_child(0)
 var i=study.record.answers.size()
 var d=study.pss
 body.custom_minimum_size=Vector2(666,148)
 body.add_theme_font_override("normal_font",art.serif)
 body.text=d.instruction+"\n\n"+d.prefix+"\n\n"+d.items[i].text
 var row=panel.box.get_child(1)
 var answers=VBoxContainer.new()
 panel.box.add_child(answers)
 panel.box.move_child(answers,2)
 for b in row.get_children():
  b.reparent(answers,false)
  b.alignment=HORIZONTAL_ALIGNMENT_LEFT
  b.custom_minimum_size.y=36
 row.free()
 var source=pack_ui.label(panel.box,d.source)
 source.add_theme_font_size_override("font_size",13)
 source.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 heading("PSS-10     ·     %d / 10"%(i+1),"Т О Л Ь К О   Т Е С Т О В Ы Е   О Т В Е Т Ы     ·     Д О   П Р О Л О Г А")
 panel.button("Прервать без записи",discard_study)

func discard_study():
 super.discard_study()
 if not dev:title()

func fit_camera():
 if dev or page=="boot":return super.fit_camera()
 var m=model.maps[model.area]
 var talk=current_dialog!="" or episode_phase in ["result","choice","fork","final"]
 var available=maxf(180,size_px.y-60-(size_px.y*.41 if talk else 105))
 var fit=minf(1.35,minf((size_px.x-24)/((m.w+m.h)*48+40),available/((m.w+m.h)*24+168)))
 var focus=Vector2((m.w-m.h)*24,(m.w+m.h-2)*12-74)
 if fit<.56:focus=Model.iso(model.tile.x,model.tile.y)
 var k=maxf(.56,fit)*stage_zoom
 $Camera2D.zoom=Vector2(k,k)
 $Camera2D.position=focus+Vector2(0,(size_px.y/2-60-available/2)/k)
 camera_auto=true

func zoom_by(factor):
 stage_zoom=clampf(stage_zoom*factor,.5,3.) if factor else 1.
 fit_camera()

func render():
 if not dev and page=="play" and not episode_phase and not current_dialog:art.wipe(readout)
 super.render()
 if page!="play":return
 hud()
 sync_party()
 refresh_occlusion(model.tile)
 if player and is_instance_valid(player) and fight.battle.is_empty():player.play("idle"+str(facing))

func hud():
 if page!="play":return
 art.wipe(bar)
 var w=size_px.x
 var h=size_px.y
 var m=model.maps[model.area]
 var top=art.box(bar,-1,-1,w+2,61)
 var chapter=model.flags.get("campaignStarted") and model.episode_index>=0
 var ep=episodes[mini(model.episode_index,episodes.size()-1)] if chapter else {}
 var label="Г л а в а   I　·　"+ep.id if chapter else ("Г л а в а   I" if model.area=="fork" else "П р о л о г")
 art.caption(top,label,26,10,280,18,12,"b3a68e",false,true)
 art.caption(top,m.title,26,24,370,29,21,art.GOLD,false)
 var goal="Помогите Шарлю."
 if model.flags.get("tutorialStarted"):goal="Селестина · выберите «Исцеление», затем укажите Шарля."
 if model.flags.get("charlesSpellHealed"):goal="Возьмите зелье со стола." if not model.flags.get("potionTaken") else "Дайте Шарлю зелье."
 if model.flags.get("charlesRecovered"):goal="Поговорите с Шарлем."
 if model.area=="celestina_room":goal="Прилягте на пару минут."
 if model.flags.get("prologue2Complete"):goal="Выйдите в коридор и спуститесь по лестнице в таверну."
 if model.flags.get("prologue3Complete"):goal="Поговорите со спутниками в таверне."
 if model.flags.get("chapter1Unlocked"):goal="В катакомбы"
 if chapter:
  goal=ep.title if episode_phase or model.episode_index==0 else ep.location+" · подойдите к отметке."
 elif model.area=="fork":goal="Выберите, за кем идти."
 if not fight.battle.is_empty():goal=tactics.prompt()
 var status=art.caption(top,goal,250,4,w-(648 if in_study() else 560),51,16)
 status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 for i in range(3):art.button(top,["−","◎","+"][i],zoom_by.bind([.83,0,1.2][i]),w-222+i*42,11,37,38,19)
 art.button(top,"Меню",popup_screen.bind("pause"),w-92,11,78,38)
 if in_study():art.button(top,"Прервать тест",discard_study,w-388,11,151,38)
 var roaming=not current_dialog and not study_form and not episode_phase and fight.battle.is_empty()
 toolbelt.visible=not fight.battle.is_empty() or (roaming and actionbar.get_child_count()>0)
 bottom.visible=roaming or not fight.battle.is_empty()
 if fight.battle:
  tactics.bar()
  return
 if not roaming:return
 var progress_pages=quest_pages()
 if progress_pages and not model.flags.get("campaignStarted"):
  var hint=art.button(bar,progress_pages[0][0],journal,15,73,280,39,16)
  hint.tooltip_text=progress_pages[0][1]
 var foot=art.box(bar,-1,h-65,w+2,66)
 var members=party()
 for i in range(members.size()):
  var id=members[i]
  var b=art.button(foot,"",profile.bind(id),14+i*56,7,50,50)
  b.tooltip_text=model.characters[id].name
  art.picture(b,"res://"+model.characters[id].portrait,2,2,46,46,true)
 if m.id=="charles_room" and not model.flags.get("charlesRecovered"):
  var potion=model.flags.get("potionTaken")
  art.button(foot,"Применить зелье" if potion else ("Взять зелье" if model.flags.get("charlesSpellHealed") else "✧ Исцеление"),heal_click, w-556,15,146,36,16)
 art.button(foot,"Рядом　E",popup_screen.bind("targets"),w-405,15,95,36,16)
 art.button(foot,"Сумка　I",inventory,w-266,15,86,36,16)
 art.button(foot,"Журнал",journal,w-176,15,80,36,16)
 art.button(foot,"Запись",popup_screen.bind("slots"),w-92,15,80,36,16).disabled=in_study()
 toolbelt.position=Vector2(270,h-55)
 toolbelt.size=Vector2(w-840,54)
 if model.flags.get("campaignStarted") and model.area.begins_with("E"):
  art.button(foot,"Дальше　›",go_to.bind("advance"),w-539,15,122,36,16)
 if not actionbar.get_child_count():quick_slots(foot)

func heal_click():
 if model.flags.get("charlesSpellHealed") and not model.flags.get("potionTaken"):return await go_to("table_potion")
 armed="potion" if model.flags.get("potionTaken") else "heal"
 bottom.text="Укажите Шарля"

func party():return model.roster()

func quick_slots(foot):
 var start=(size_px.x-540)*.45-175
 for order in range(3):
  var group=int(model.paths.state.get("rows",{}).get(model.who,[0,1,2])[order])
  var x=start+order*152
  art.caption(foot,["Тактика","Поддержка","Связь с Богом"][group],x,2,148,19,14,art.GOLD)
  for i in range(5):
   var b=art.button(foot,str(i+1),quick.bind(group,i),x+i*29,25,27,29,14)
   var k=model.paths.line(model.who)[group*5+i]
   b.tooltip_text="Умения · "+model.characters[model.who].name
   if k:
    var info=model.paths.abilities[k]
    b.text=""
    b.tooltip_text=info.name+" · "+info.get("effect","")
    pack_ui.icon(b,"assets/"+info.get("icon",""))
   b.modulate=Color(["e4c998","bab1f7","ffe1aa"][group])

func inventory():
 if dev:return super.inventory()
 desk.toggle("bag")

func show_bag(id):
 if dev:return super.show_bag(id)
 desk.show_panel("bag",id)

func profile(id):
 desk.show_panel("profile",id)

func open_skills(group,i):
 profile(model.who)
 desk.panels.profile.change_row(group)
 desk.panels.profile.change_slot(i)

func arm(k):
 if dev:return super.arm(k)
 if desk.both():desk.close_panel(desk.panels.profile)
 super.arm(k)

func make_pages(rows):
 pages=[[]]
 var length=0
 var re=RegEx.new()
 re.compile("(?s).{1,350}(?:\\s+|$)|\\S+")
 for r in rows:
  for match_part in re.search_all(r.text):
   var part=match_part.get_string()
   var n=part.to_utf16_buffer().size()/2
   if length and length+n>380:
    pages.append([])
    length=0
   var row=r.duplicate(true)
   row.text=part
   var shift=r.text.left(match_part.get_start()).to_utf16_buffer().size()/2
   for mute in row.get("plainTerms",[]):mute.at-=shift
   pages.back().append(row)
   length+=n+45

func dialogue(key):
 if dev or page!="play":return super.dialogue(key)
 art.wipe(readout)
 panel.get_child(0).show()
 if key=="#episode" and model.who!="celestina":lead("celestina")
 if not model.graph.has(key):
  current_dialog=""
  last_node=""
  panel.hide()
  super.dialogue(key)
  hud()
  if camera_auto:fit_camera()
  autosave()
  return
 current_dialog=key
 if key!=last_node:
  text_page=0
  reply_page=0
  historic=false
  archive.append_array(model.graph[key].lines.duplicate(true))
 last_node=key
 make_pages(model.graph[key].lines)
 reader()
 hud()
 if camera_auto:fit_camera()
 autosave()

func reader():
 var event=not episode_phase.is_empty()
 if not event and not model.graph.has(current_dialog):return
 art.wipe(readout)
 panel.clear()
 panel.get_child(0).hide()
 panel.show()
 readout.show()
 var w=round(size_px.x*.78)
 var h=round(size_px.y*.39)
 var x=round((size_px.x-w)/2)
 var y=round(size_px.y*.976-h)
 panel.position=Vector2(x,y)
 panel.size=Vector2(w,h)
 var p=art.frame(readout,x,y,w,h)
 var node=event_node if event else model.graph[current_dialog]
 var id=node.get("speaker","")
 if id=="pyrok":id="pyrokar"
 var c=model.characters.get(id,{})
 var aside=clampf(size_px.x*.17,220,260)
 var face=minf(175,round(size_px.y*.20))
 var top=round((h-face-68)*.5)
 var left=aside+40
 var width=w-left-21
 art.box(p,aside+19,16,1,h-32,art.EDGE,art.EDGE,0)
 if c and c.get("portrait"):
  var rim=art.box(p,11+(aside-face)*.5-3,top-3,face+6,face+6,"100f0e","745737")
  art.picture(rim,"res://"+c.portrait,4,4,face-2,face-2,true)
 else:art.caption(p,"✧",20,30,aside,face,54,art.GOLD)
 art.caption(p,c.get("name",node.get("title",id)),11,top+face+5,aside,32,21,art.GOLD)
 var role=art.caption(p,c.get("role",model.maps[model.area].title),15,top+face+35,aside-8,34,13,"b8aa96",true,true)
 role.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 art.button(p,"К реплике" if historic else "История",toggle_history,left,16,90 if historic else 72,26,15)
 text_page=clampi(text_page,0,pages.size()-1)
 if not historic and pages.size()>1:pager(p,left+79,text_page,pages.size(),true)
 var more=not historic and text_page<pages.size()-1
 var count=ceili(node.options.size()/2.0)
 reply_page=clampi(reply_page,0,maxi(count-1,0))
 if not more and count>1:pager(p,w-155,reply_page,count,false)
 var foot=h-(74 if not more and node.options.size()>1 else 60)
 art.box(p,left,51,width,1,"594327",art.EDGE,0)
 var feed=art.book(p,left+2,56,width-10,foot-63,17)
 feed.add_theme_font_override("normal_font",art.sans)
 feed.add_theme_constant_override("paragraph_separation",6)
 feed.selection_enabled=true
 var previous=""
 var feed_rows=archive if historic else pages[text_page]
 if not historic and text_page==0:
  var index=archive.size()-node.lines.size()-1
  if index>=0 and archive[index].get("kind")=="answer":feed_rows=[archive[index]]+feed_rows
 for row in feed_rows:
  var narrator=row.get("speaker")=="narrator"
  var speaker=display_speaker(row)
  var answered=row.get("kind")=="answer"
  if answered:
   feed.push_color(Color("967140"))
   feed.add_text("┃ ")
   feed.pop()
  if narrator or answered:
   feed.push_italics()
   feed.push_color(Color("d6b679" if answered else "c6b59b"))
  glossary.write(feed,row,speaker if not narrator and (speaker!=previous or row.has("speakerDisplay")) else "",true)
  if narrator or answered:
   feed.pop()
   feed.pop()
  if not narrator and speaker:previous=speaker
 if node.get("prompt"):
  feed.push_color(Color(art.GOLD))
  feed.add_text(node.prompt)
  feed.pop()
 if historic:feed.call_deferred("scroll_to_line",feed.get_line_count()-1)
 art.box(p,left,foot-3,width,1,"594327",art.EDGE,0)
 choices=[]
 if more:
  choices.append(art.button(p,"Читать дальше　›",flip.bind(true,1),left,foot+3,width,38,18,true))
  choices[0].alignment=HORIZONTAL_ALIGNMENT_LEFT
 else:
  for i in range(reply_page*2,mini(reply_page*2+2,node.options.size())):
   var o=node.options[i]
   var why="" if event else model.reason(o)
   var label=str(1+i%2)+".  "+o.label+("  ·  "+why if why else "")
   var b=art.button(p,label,notify_event.bind(i) if event else answer.bind(o),left,foot+i%2*29,width,29,17,true)
   b.alignment=HORIZONTAL_ALIGNMENT_LEFT
   b.add_theme_font_override("font",art.sans)
   b.add_theme_font_size_override("font_size",16)
   b.tooltip_text=label
   b.disabled=not why.is_empty()
   if model.seen.has(o.id):b.modulate=Color("abb3bb")
   choices.append(b)
func pager(p,x,value,count,passage):
 art.button(p,"‹",flip.bind(passage,-1),x,16,28,30).disabled=value==0
 art.caption(p,str(value+1)+" / "+str(count),x+29,16,57,30,14)
 art.button(p,"›",flip.bind(passage,1),x+87,16,28,30).disabled=value==count-1
func flip(passage,delta):
 if passage:
  historic=false
  text_page+=delta
 else:reply_page+=delta
 reader()
 autosave()
func toggle_history():
 historic=not historic
 reader()
 autosave()

func answer(o):
 if not dev and not study_form and not model.reason(o):
  archive.append({"kind":"answer","text":o.label,"speaker":model.who})
  last_node=""
 super.answer(o)

var event_node={}
var event_actions=[]
var page_restored=false
func episode_panel():
 if dev or page!="play":return super.episode_panel()
 art.wipe(readout)
 current_dialog=""
 last_node=""
 panel.get_child(0).show()
 panel.position=Vector2((size_px.x-1100)/2,size_px.y*.52)
 panel.size=Vector2(1100,size_px.y*.45)
 if episode_phase=="ending":
  super.episode_panel()
  ending_view()
  autosave()
  return
 event_actions=[]
 event_node={"speaker":"charles","lines":[],"options":[]}
 match episode_phase:
  "fork","exit":
   var fork=episode_phase=="fork"
   event_node.lines=[{"speaker":"narrator","text":Exchange.States.TEXT if fork else "Путь Шарля ведёт к выходу. Здесь заканчивается доступный текст этой линии. Битва за Санкр-Тор в сценарии пока не описана."}]
   event_node.options=Exchange.States.FORK.duplicate(true)
   event_actions=[start_chapter,show_exit,resume_inn]
   if not fork:
    event_node.options.remove_at(1)
    event_actions.remove_at(1)
  "choice":
   var ep=model.Branches.view(model,episodes[model.episode_index])
   event_node.speaker=ep.beats.back().speaker if ep.beats else "narrator"
   if ep.beats.any(func(r):return r.speaker=="zereks"):event_node.speaker="zereks"
   event_node.lines=ep.beats.duplicate(true)
   event_node.prompt=ep.choice.prompt
   study_order=study.ordered(ep.choice.options,model.episode_index) if in_study() and not ep.has("group") else ep.choice.options
   for o in study_order:
    event_node.options.append(o)
    event_actions.append(pick_branch.bind(o.id) if ep.has("group") else pick_episode.bind(o))
  "result":
   event_node.speaker="celestina"
   event_node.lines=[{"speaker":"narrator","text":model.previous}]
   if model.last_check and not in_study():event_node.lines.append({"speaker":"","text":model.check_text()})
   event_node.options=[{"label":"В бой" if episodes[model.episode_index].get("encounter") else "Продолжить","id":"next"}]
   event_actions=[advance_episode]
  "final":
   event_node.speaker="bronn"
   event_node.prompt="Зерекс в плену. Как поступить?"
   for o in model.read_data("finale"):
    event_node.options.append(o)
    event_actions.append(final_choice.bind(o))
  _:return
 if not page_restored:
  text_page=0
  reply_page=0
  historic=false
  if episode_phase in ["choice","final"]:archive=[]
  archive.append_array(event_node.lines.duplicate(true))
 page_restored=false
 make_pages(event_node.lines)
 reader()
 hud()
 fit_camera()
 autosave()

func ending_view():
 readout.show()
 panel.show()
 panel.get_child(0).hide()
 var w=760
 var h=size_px.y*.9
 panel.position=Vector2((size_px.x-w)/2,size_px.y*.05)
 panel.size=Vector2(w,h)
 art.picture(readout,"res://assets/environment/title.webp",0,0,size_px.x,size_px.y,true)
 art.box(readout,0,0,size_px.x,size_px.y,"060709bd",art.EDGE,0)
 var p=art.frame(readout,panel.position.x,panel.position.y,w,h)
 art.caption(p,"Г Л А В А    I     ·     К О Н Е Ц   П О Х О Д А",30,31,700,34,15,art.GOLD,true,true)
 art.caption(p,model.previous.get_slice("\n",0),25,66,710,50,32,art.GOLD)
 art.line(p,35,124,690)
 var feed=art.book(p,36,148,688,h-245,18)
 feed.add_theme_constant_override("line_separation",7)
 feed.add_theme_constant_override("paragraph_separation",8)
 var result=Exchange.ending(model,model.flags.get("finalChoice"))
 if result and result.id==model.flags.get("ending"):
  feed.add_text(result.decision+"\n")
  glossary.write(feed,{"text":result.body},"",true)
  if result.losses:feed.add_text("Потери · "+", ".join(result.losses)+"\n")
  feed.push_color(Color(art.GOLD))
  feed.push_paragraph(HORIZONTAL_ALIGNMENT_CENTER)
  feed.add_text("✦\n")
  feed.pop()
  feed.push_font_size(21)
  feed.add_text("Письмо Бронна\n")
  feed.pop()
  feed.pop()
  feed.add_text(result.letter)
 else:glossary.write(feed,{"text":model.previous.substr(model.previous.find("\n")+1)},"",true)
 if in_study():
  art.button(p,"Завершить исследование",post_study,150,h-74,265,42)
  art.button(p,"Прервать",discard_study,430,h-74,156,42)
 else:
  art.button(p,"В главное меню",title,170,h-76,136,42,16)
  art.button(p,"Заново с развилки",replay_chapter,313,h-76,154,42,16)
  art.button(p,"Сохранения",popup_screen.bind("slots"),474,h-76,116,42,16)
func post_study():
 art.wipe(readout)
 panel.get_child(0).show()
 panel.position=Vector2((size_px.x-1100)/2,size_px.y*.2)
 panel.size=Vector2(1100,380)
 super.post_study()
func pick_branch(id):
 var v=model.Branches.view(model,episodes[model.episode_index])
 if model.Branches.pick(model,v,id):
  episode_panel()
  autosave()

func advance_episode():
 if not dev and not in_study() and episode_phase=="result":
  var ep=episodes[model.episode_index]
  var picked=ep.choice.options.filter(func(o):return model.flags.get(o.id))
  if picked.size()!=1 or model.journey.size()>=10:return
  # Archive includes the actual answer to the "Continue" / "Battle" prompt.
  model.journey.append({"id":ep.id,"visit":model.visit,"trail":model.trail,
   "player":Formation.entry(model.tile,facing),"followers":step_trail,
   "answer":picked[0].id,"log":archive,"tags":model.tags,
   "resources":model.resources,"check":model.last_check}.duplicate(true))
  if model.pack_ops:
   model.journey.back().packOps=model.pack_ops
   model.pack_ops=[]
  model.trail=""
 super.advance_episode()

func next_episode():
 if dev or in_study() or model.episode_index<0 or model.episode_index+1>=episodes.size():return super.next_episode()
 art.wipe(readout)
 panel.hide()
 panel.get_child(0).show()
 current_dialog=""
 episode_phase=""
 event_node={}
 fight.battle={}
 model.episode_index=model.Branches.view(model,episodes[model.episode_index],true)
 model.enter(episodes[model.episode_index].id)
 render()
 autosave()

func notify_event(i):
 if i<event_actions.size():
  archive.append({"kind":"answer","text":event_node.options[i].label,"speaker":model.who})
  art.wipe(readout)
  panel.get_child(0).show()
  event_actions[i].call()


func data():
 var s=super.data()
 s.reader={"archive":archive.duplicate(true),"text":text_page,"reply":reply_page,"history":historic}
 s.facing=facing
 s.followers=step_trail.duplicate(true)
 return s

func autosave():
 if not dev and page=="play" and not in_study() and not busy and not study_form:
  if not Store.store(0,data()):bottom.text="Автозапись недоступна · выберите другой слот"

func apply_save(s,backup=false):
 if dev:return super.apply_save(s,backup)
 if busy or in_study() or not s is Dictionary:return
 var v=s.get("reader",{})
 if not v is Dictionary or not v.get("archive",[]) is Array:return
 for row in v.get("archive",[]):
  if not row is Dictionary or not row.get("text") is String:return
 var old=model
 var prior=page
 page="restoring"
 super.apply_save(s,backup)
 if old==model:
  page=prior
  return
 close_popup()
 art.wipe(front)
 art.wipe(readout)
 archive=v.get("archive",[]).duplicate(true)
 facing=int(s.get("facing",model.maps[model.area].spawn[2]))%4
 step_trail=s.get("followers",{}).duplicate(true) if s.get("followers") is Dictionary else {}
 trail_area=model.area
 model.heading=facing
 page="play"
 bar.show()
 panel.get_child(0).show()
 last_node=current_dialog if v else ""
 text_page=int(v.get("text",0))
 reply_page=int(v.get("reply",0))
 historic=v.get("history",false)
 render()
 if current_dialog:dialogue(current_dialog)
 elif episode_phase:
  page_restored=true
  episode_panel()
 else:panel.hide()
 fit_camera()

func read_slot(i,backup):
 var was=model
 var s=Store.load_slot(i,backup)
 if s:apply_save(s,backup)
 if model==was:
  save_status="Запись не прошла проверку"
  popup_screen("slots")
func write_slot(i):
 save_slot=i
 save_game()
 save_status=tip.text
 popup_screen("slots")

func exchange_dialog(reading):
 if dev:return super.exchange_dialog(reading)
 if not reading and not Exchange.encode(data()):
  save_status=Exchange.States.explain(data())
  popup_screen("slots")
  return
 close_popup()
 super.exchange_dialog(reading)

func close_popup():
 popup_key=""
 art.wipe(popup_layer)
func popup_screen(key):
 close_popup()
 popup_key=key
 var shade=art.box(popup_layer,0,0,size_px.x,size_px.y,"020406a6",art.EDGE,0)
 var height=minf(size_px.y-54,{"help":660,"pause":245,"slots":480,"targets":510,"journal":530}.get(key,490))
 if key=="combat":
  var b=fight.battle
  height=minf(size_px.y-68,159+40*max(1,b.log.size()))
  var card=art.frame(shade,(size_px.x-592)/2,(size_px.y-height)/2,592,height)
  art.caption(card,"Ход боя · %d"%b.turn,22,21,491,36,25,art.GOLD,false)
  art.button(card,"×",close_popup,531,20,36,36,21)
  art.box(card,22,69,548,1,"79592f",art.EDGE,0)
  var text=art.place(card,RichTextLabel.new(),22,92,546,height-108)
  text.add_theme_font_override("normal_font",art.sans)
  text.add_theme_color_override("default_color",Color(art.PAPER))
  text.add_theme_font_size_override("normal_font_size",16)
  text.text=fight.goal.goal+"\n\n"+"\n\n".join(b.log)
  return
 var p=art.frame(shade,(size_px.x-620)/2,(size_px.y-height)/2,620,height)
 var title_text={"help":"Управление","pause":"Меню","slots":"Записи","targets":"В этой локации","journal":"Журнал","elixirs":"Зелья · 1 ОД","unit":"Участник боя"}.get(key,key)
 art.caption(p,title_text,40,20,540,40,30,art.GOLD)
 art.button(p,"×",close_popup,558,16,40,36,23)
 var scroll=art.place(p,ScrollContainer.new(),29,73,562,height-94)
 var list=VBoxContainer.new()
 list.custom_minimum_size.x=530
 list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 scroll.add_child(list)
 if key=="slots":
  if save_status:
   var message=pack_ui.label(list,save_status)
   message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  for i in range(6):
   var data_slot=Store.load_slot(i)
   var row=pack_ui.row_box(list)
   var tag="Автозапись" if not i else "Слот "+str(i)
   var line=pack_ui.button(row,tag+" · "+(model.maps.get(data_slot.mapId,{}).get("title","?") if data_slot else "пусто"),read_slot.bind(i,false))
   line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
   line.disabled=not data_slot
   if i and page=="play":pack_ui.button(row,"Записать",write_slot.bind(i))
   if Store.load_slot(i,true):pack_ui.button(row,"Копия",read_slot.bind(i,true))
  pack_ui.button(list,"Импорт JSON из HTML 3.4",exchange_dialog.bind(true))
  if page=="play":pack_ui.button(list,"Экспорт в HTML 3.4",exchange_dialog.bind(false))
 elif key=="pause":
  var row=pack_ui.row_box(list)
  for a in [["Управление",popup_screen.bind("help")],["Записи",popup_screen.bind("slots")],["Журнал",journal],["Музыка · "+("вкл" if music_on else "выкл"),toggle_sound]]:
   if a[0]=="Записи" and in_study():continue
   pack_ui.button(row,a[0],a[1])
  var slider=HSlider.new()
  slider.value=volume.value
  slider.value_changed.connect(func(value):volume.value=value)
  list.add_child(slider)
  pack_ui.button(list,"Прервать тест" if in_study() else "В меню",discard_study if in_study() else title)
  pack_ui.button(list,"Продолжить",close_popup)
 elif key=="elixirs":
  for it in model.carried:
   var item=model.item_defs[it.id]
   if it.owner in ["shared","pyrokar"] and item.has("potion"):
    var btn=pack_ui.button(list,item.name,drink_in_battle.bind(it.uid))
    btn.tooltip_text=item.description
    var a=fight.selected()
    btn.disabled=not a or a.mana>=fight.rules.heroes[a.id].mana+a.gear.mana or (item.potion=="small" and fight.arcana(a).school>=3)
  if not list.get_child_count():pack_ui.label(list,"Подходящих зелий нет.")
 elif key=="targets":
  var seen={}
  var ordered=hits.duplicate()
  ordered.sort_custom(func(a,b):return model.tile.distance_squared_to(Vector2i(a[1].x,a[1].y))<model.tile.distance_squared_to(Vector2i(b[1].x,b[1].y)))
  for pair in ordered:
   var o=pair[1]
   if o.id=="table_potion" and model.flags.get("potionTaken") or o.id=="bed_charles" and model.flags.get("charlesRecovered"):continue
   if seen.has(o.id):continue
   seen[o.id]=true
   var text=o.get("label",o.id)
   if o.get("asset","").begins_with("@"):text=model.characters.get(o.asset.substr(1),{}).get("name",text)
   var b=pack_ui.button(list,text,go_to.bind(o.id))
   b.disabled=model.route(o,o.get("solid",true))==null
   b.tooltip_text=o.id
 else:
  var prose=RichTextLabel.new()
  prose.fit_content=true
  prose.custom_minimum_size.x=516
  prose.add_theme_font_size_override("normal_font_size",19)
  list.add_child(prose)
  if key=="unit":prose.text=unit_description
  elif key=="help":prose.text=FileAccess.get_file_as_string("res://ui/help.txt")
  else:
   for item in quest_pages():
    prose.push_color(Color(art.GOLD))
    prose.add_text(item[0]+"\n")
    prose.pop()
    prose.add_text(item[1]+"\n\n")
   prose.add_text("\n".join(model.journal))
   for row in archive:glossary.write(prose,row,display_speaker(row))
func journal():
 if dev:return super.journal()
 if desk.top:desk.hide_all();actionbar.show();resume_view()
 popup_screen("journal")

func go_to(id):
 close_popup()
 for pair in hits:
  if pair[1].id==id:
   await walk_to(pair[1])
   return

func _draw():
 super._draw()
 if not dev and page=="play":tactics.draw_ground()

func draw_fight():
 if dev or page!="play":return super.draw_fight()
 tactics.scene()

func draw_controls():
 if dev or page!="play":return super.draw_controls()
 tactics.commands()

func select_battle(xy,p):
 if dev:return super.select_battle(xy,p)
 var a=fight.selected()
 if not a or fight.battle.won or fight.battle.lost:return
 var t=fight.at(p)
 for u in fight.battle.units:
  if u.hp and (Model.iso(u.x,u.y)-Vector2(0,44)).distance_to(xy)<27:t=u
 var mode=fight.ability
 if t and not t.enemy and not fight.divine_available(a,mode):
  select_unit(t.id)
  return
 if mode=="dash" and t or not t and mode not in ["attack","dash"]:return
 var source=fight.point(a)
 var steps:Variant=fight.route(a,p) if not t else null
 if not t:mode="dash" if mode=="dash" else "move"
 var target=t if t else p
 var hp=t.hp if t else 0
 if not fight.act(a,mode,target):return
 render()
 if steps and a.hp:tactics.stride(a,source,steps)
 if t:tactics.strike(a,t,mode,hp)
 autosave()

func choose_command(kind):
 if dev:return super.choose_command(kind)
 if kind in ["guard","secure"]:
  if fight.act(fight.selected(),kind):
   render()
   autosave()
  return
 super.choose_command(kind)
 queue_redraw()

func select_unit(id):
 if dev:return super.select_unit(id)
 for u in fight.side(false):
  if u.id==id and u.ap:return super.select_unit(id)

func end_round():
 fight.ability="attack"
 super.end_round()
 autosave()

func drink_in_battle(id):
 close_popup()
 if fight.drink(fight.selected(),id):
  render()
  autosave()
 else:popup_screen("elixirs")

func walk_to(target):
 if busy:return
 if not dev and target.get("id")=="bed_charles" and not model.flags.get("charlesRecovered"):
  var required="potion" if model.flags.get("charlesSpellHealed") else "heal"
  if required!=armed or (required=="potion" and model.bag.get("healing_potion",0)<1):
   bottom.text="Сначала выберите исцеление." if required=="heal" else "Возьмите и примените зелье."
   return
 var area=model.area
 await super.walk_to(target)
 if not dev and not busy and page=="play":
  if area!=model.area:facing=int(model.maps[model.area].spawn[2])
  elif is_instance_valid(player) and current_dialog=="":facing=int(str(player.animation).right(1))
  autosave()

func _unhandled_input(e):
 if dev:return super._unhandled_input(e)
 if busy:return
 var key=e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
 if popup_key:
  if key==KEY_ESCAPE:close_popup()
  return
 if page!="play":
  if page=="intro" and key in [KEY_ENTER,KEY_SPACE]:awaken()
  elif page=="intro" and key==KEY_ESCAPE:
   if in_study():discard_study()
   else:title()
  return
 if study_form:
  if key==KEY_ESCAPE:discard_study()
  return
 if pack_ui.visible:
  if key in [KEY_B,KEY_I]:
   desk.toggle("profile" if key==KEY_B else "bag")
  elif key==KEY_ESCAPE:desk.close_panel(desk.top)
  return
 if stone_ui.visible:return super._unhandled_input(e)
 if e is InputEventMouseMotion and cutaways:occlusion_hover()
 if fight.battle and e is InputEventMouseMotion:
  tactics.point_at(get_global_mouse_position())
 if not fight.battle.is_empty() and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
  var point=get_global_mouse_position()
  for unit in fight.battle.units:
   if point.distance_to(Model.iso(unit.x,unit.y)-Vector2(0,42))<58:
    unit_description=unit.name+"\n\nОЗ %d / %d    ·    ОД %d    ·    Шаги %d\nАтака %d    ·    Защита %d\nМана %d    ·    Энергия %d    ·    Выносливость %d\n"%[unit.hp,unit.maxHp,unit.ap,unit.steps,unit.attack,unit.defense,unit.mana,unit.energy,unit.stamina]
    unit_description+=tactics.statuses(unit)+"\n"+tactics.forecast(fight.selected(),unit)
    popup_screen("unit")
    return
 if key==KEY_ESCAPE:
  if fight.battle and fight.ability!="attack":
   fight.ability="attack"
   draw_controls()
   queue_redraw()
  elif armed:armed=""
  else:popup_screen("pause")
  return
 if key==KEY_TAB:
  toggle_labels()
  return
 if key==KEY_PAGEUP:return zoom_by(1.2)
 if key==KEY_PAGEDOWN:return zoom_by(.83)
 if key==KEY_E and not fight.battle.is_empty():return popup_screen("combat")
 if key==KEY_J:return journal()
 if key==KEY_B:return profile(fight.battle.get("selected","") if fight.battle.get("selected") else model.who)
 if key==KEY_F5 and not in_study():return save_game()
 if key==KEY_F9 and not in_study():return load_game()
 if key==KEY_I:return inventory()
 if current_dialog or episode_phase in ["fork","exit","choice","result","final"]:
  if key in [KEY_SPACE,KEY_ENTER,KEY_1,KEY_2] and not historic and text_page+1<pages.size():flip(true,1)
  elif key==KEY_LEFT and not e.shift_pressed and reply_page>0:flip(false,-1)
  elif key==KEY_RIGHT and not e.shift_pressed and (reply_page+1)*2<(event_node if episode_phase else model.graph[current_dialog]).options.size():flip(false,1)
  elif key==KEY_LEFT and text_page>0:flip(true,-1)
  elif key==KEY_RIGHT and text_page+1<pages.size():flip(true,1)
  else:super._unhandled_input(e)
  return
 if not panel.visible and fight.battle.is_empty():
  if key==KEY_E:return popup_screen("targets")
  var dirs=[KEY_D,KEY_S,KEY_A,KEY_W]
  if key in dirs:
   var pt=model.tile+Model.steps[dirs.find(key)]
   if not model.blocked(pt):await walk_to({"x":pt.x,"y":pt.y,"solid":false})
   return
 super._unhandled_input(e)


var trail_area=""
var companions={}
var labels=[]
func give_kit():
 super.give_kit()
 pack_ui.redraw()
 autosave()

func quick(group,index):
 var k=model.paths.line(model.who)[group*5+index]
 if k and action_ready(model.who,k):
  armed=k
  bottom.text="Укажите цель · "+model.paths.abilities[k].name
 else:open_skills(group,index)

const Formation=preload("res://scripts/party.gd")
func sync_party():
 companions={}
 labels=[]
 if trail_area!=model.area or not fight.battle.is_empty():
  trail_area=model.area
  step_trail={}
  facing=int(model.maps[model.area].spawn[2])
 if not fight.battle.is_empty():return
 var used=[model.tile]
 var synced={}
 for id in party():
  if id==model.who:continue
  var old=step_trail.get(id,{})
  var pos=Vector2i(-1,-1)
  if old is Dictionary and Model.whole(old.get("x")) and Model.whole(old.get("y")):pos=Vector2i(old.x,old.y)
  if model.blocked(pos) or pos in used:
   old=Formation.place(model,id,used,facing)
   if not old:continue
   pos=Formation.cell(old)
  used.append(pos)
  var d=clampi(int(old.get("dir",facing)),0,3) if old is Dictionary else facing
  synced[id]={"x":pos.x,"y":pos.y,"dir":d}
  var a=actor(id,Model.iso(pos.x,pos.y),d)
  a.z_index=Model.depth(pos.x,pos.y)
  companions[id]=a
 step_trail=synced

var cutaways=[]
func refresh_occlusion(leader):
 cutaways.clear()
 var points=[leader]+route_members()
 if fight.battle:
  points=[]
  for u in fight.battle.units:
   if u.hp:points.append(Vector2i(u.x,u.y))
 for node in $Floor.get_children():
  if not node is Sprite2D or not node.has_meta("native_record"):continue
  var item=node.get_meta("native_record")
  if item.get("asset") not in ["#6","#0","#7","#8","#10","#14","wardrobe","bookshelf"]:continue
  node.modulate.a=1.0
  for pt in points:
   var offset=Model.iso(item.x-pt.x,item.y-pt.y)
   if absf(offset.x)<39 and offset.y>0 and offset.y<99:
    node.modulate.a=.33
    cutaways.append(node)
    break

func occlusion_hover():
 for node in cutaways:
  if not is_instance_valid(node) or not node.is_inside_tree():continue
  node.modulate.a=.85 if node.get_rect().has_point(node.get_local_mouse_position()) else .33

func route_members():
 return [] if dev else step_trail.values().map(Formation.cell)

func follow_step(pt,d):
 if dev:return true
 var next=Formation.step(model,step_trail,pt)
 if next==null:return false
 if model.area in Exchange.Episodes.IDS and not in_study():model.trail+=str(int(d))
 facing=d
 model.heading=d
 for id in next:
  var pos=Formation.cell(next[id])
  if pos==Formation.cell(step_trail[id]) or not companions.has(id):continue
  var sp=companions[id]
  sp.z_index=Model.depth(pos.x,pos.y)
  sp.play("walk"+str(next[id].dir))
  var tween=sp.create_tween()
  tween.tween_property(sp,"position",Model.iso(pos.x,pos.y),.18)
  tween.tween_callback(sp.play.bind("idle"+str(next[id].dir)))
 step_trail=next
 refresh_occlusion(pt)
 return true

func lead(id):
 if not step_trail.has(id) or busy or current_dialog or not fight.battle.is_empty():return
 if model.area in Exchange.Episodes.IDS and not in_study():model.trail+=Exchange.Episodes.LEADS[party().find(id)]
 var v=step_trail[id]
 step_trail[model.who]={"x":model.tile.x,"y":model.tile.y,"dir":facing}
 step_trail.erase(id)
 model.tile=Vector2i(v.x,v.y)
 model.who=id
 facing=int(v.dir)
 model.heading=facing
 render()
 autosave()

func toggle_labels():
 if labels:
  for label in labels:
   if is_instance_valid(label):label.queue_free()
  labels.clear()
  return
 for pair in hits:
  var o=pair[1]
  var text=o.get("label",o.id)
  var tag=art.caption($Floor,text,pair[0].x-105,pair[0].y-68,210,26,17,art.GOLD)
  tag.z_index=3999
  tag.add_theme_stylebox_override("normal",art.style("151110de"))
  labels.append(tag)

func sprite(path,xy,width,dep,flipped=false,angle=0,record={}):
 var object=super.sprite(path,xy,width,dep,flipped,angle,record)
 if not object or dev or not record.get("asset") in ["wall_sconce","floor_candlestick","#9"]:return object
 var fire=Gradient.new()
 var fixture=record.asset=="wall_sconce"
 fire.colors=PackedColorArray([Color("ffcc76c0"),Color("ffad5040"),Color("ff883900")]) if fixture else PackedColorArray([Color("fec46a55"),Color("ffb45133"),Color("ff883900")])
 fire.offsets=PackedFloat32Array([0,.23,1])
 var light=GradientTexture2D.new()
 light.fill=GradientTexture2D.FILL_RADIAL
 light.fill_from=Vector2(.5,.5)
 light.fill_to=Vector2(1,.5)
 light.gradient=fire
 light.width=140
 light.height=140
 var glow=Sprite2D.new()
 glow.texture=light
 glow.material=CanvasItemMaterial.new()
 glow.material.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
 var wall=record.asset=="wall_sconce"
 var delta=Vector2((.307-.751)*width*(1 if record.get("side")=="r" else -1),-.4*width*192/135) if wall else Vector2(0,-object.texture.get_height()*object.scale.y*.87)
 if not fixture:
  glow.scale=Vector2(230,211)/140.0
  glow.material.blend_mode=CanvasItemMaterial.BLEND_MODE_MIX
 if record.asset=="floor_candlestick":
  var wick=Sprite2D.new()
  wick.texture=load("res://assets/vfx/candle-flame.png")
  wick.hframes=8
  wick.vframes=2
  wick.scale=Vector2(1.25,1.25)
  wick.position=xy+Vector2(0,-object.texture.get_height()*object.scale.y+7.5)
  wick.z_index=dep+2
  $Floor.add_child(wick)
  var flicker=wick.create_tween().set_loops()
  flicker.tween_method(func(i):wick.frame=mini(7,int(i)),0.0,8.0,.74)
 glow.position=xy+delta
 glow.z_index=dep+1
 $Floor.add_child(glow)
 var pulse=glow.create_tween().set_loops()
 pulse.tween_property(glow,"modulate:a",.66,2.4)
 pulse.tween_property(glow,"modulate:a",1.0,2.4)
 return object

var unit_description=""
func quest_pages():
 var f=model.flags
 var defs=model.read_data("quests")
 var items=[]
 if f.get("prologue2Complete"):
  var missing=[]
  for id in ["katarina","tan","bronn","pyrokar","xand"]:
   if not f.get("talked"+id.capitalize()):missing.append(model.characters[id].name)
  if not missing:items.append(["Спуститься в катакомбы","Поход начался" if f.get("campaignStarted") else "Нажмите «В катакомбы» на нижней панели" if model.area=="hall_1f" else "Вернитесь в зал таверны"])
  items.append(["Собрать отряд в Приюте","Поговорите с героями · "+", ".join(missing) if missing else "Все пять встреч состоялись."])
 if f.get("beerStarted"):
  for key in ["raid","herrick"]:
   var b=defs.beer_for_hird.branches[key]
   var step=0
   if key=="raid":
    step=0 if not f.get("letterPending") and not f.get("letterReceived") else 1 if not f.get("letterReceived") else 2 if not f.get("kegsSwapped") else 3
   else:step=0 if not f.get("kegsInspected") else 1 if not f.get("ingredients") else 2 if not f.get("coldCellarReady") else 3
   var detail=b.steps[step]+(" в Приюте" if key=="raid" and step==1 else "")
   if f.get("beer"+key.capitalize()+"Complete"):detail="Ветвь завершена"
   elif f.get("beerTurnedIn"):detail="Снабжение завершено другим способом"
   elif not f.get(key+"Route"):detail="Узнать у Тардина"
   elif key=="raid" and not f.get("raidAccepted"):detail="Расспросите Грудо в зале таверны"
   items.append([defs.beer_for_hird.title+" · "+b.title,detail])
  if f.get("beerRaidComplete") or f.get("beerHerrickComplete"):items.append(["Передать припасы Тану","Хирд снабжён" if f.get("beerTurnedIn") else "У прилавка Геррика"])
 if f.get("oldMenStarted"):items.append([defs.old_men.title,defs.old_men.description+" "+("Лавка найдена. Продолжение переговоров отсутствует в сценарии." if f.get("visitedMinzen") else "Найдите Минзена на первом этаже.")])
 for d in defs.values():
  var r=d.get("journalRule")
  if r and r.get("episode"):
   var rec=model.quests.get(d.id)
   if not rec:continue
   var lines=[d.description]
   for i in r.steps.size():
    var t=r.steps[i]
    lines.append(("✓ " if i in rec.steps else "○ ")+t.text+(" · дополнительно" if t.get("optional") else ""))
   if rec.result:lines.append("Завершено" if rec.result=="win" else "Провалено")
   items.append([("Главное" if r.category=="main" else "Дополнительно")+" · "+d.title," · ".join(lines)])
   continue
  if not r or not model.Branches.test(r.start,f):continue
  var done=model.Branches.test(r.finish,f)
  var steps=[d.description]
  for t in r.steps:
   var completed=model.Branches.test(t.when,f)
   if not t.optional and not completed:done=false
   steps.append(("✓ " if completed else "○ ")+t.text+(" · дополнительно" if t.optional else ""))
  if done:steps.append("Завершено")
  items.append([d.title," · ".join(steps)])
 for e in model.chapter_data("episodes").episodes:
  if e.id==model.area and e.get("items"):
   var names=[]
   for id in e.items:names.append(("✓ " if model.bag.get(id,0)>0 else "○ ")+model.item_defs[id].name)
   items.append(["Предметы эпизода"," · ".join(names)])
 return items
