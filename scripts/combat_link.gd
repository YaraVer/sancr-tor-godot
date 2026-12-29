extends RefCounted
# Stage 3.4 does not store movement destinations, target IDs or end markers in
# the human-readable log. Re-run actual actions on an isolated model. Never apply
# a guessed change to the user's snapshot. Search has strict resource limits.
const Fight=preload("res://scripts/combat.gd")
const Model=preload("res://scripts/model.gd")
const FIELDS=["id","name","x","y","dir","enemy","hp","maxHp","ap","steps","defense","attack","guarding","reaction","state","cool"]
const ARENAS={"patrol_road_battle":"patrol_road","cauldron_hall":"E5","reagent_hall":"E10"}
var trace=[]
var record
var expected
const TAPE="sancrActionTrace"
const MAX_COMMANDS=1024
var budget=1800
var reason=""
var removed={}

static func equal(a,b):
 if a is Dictionary:
  if not b is Dictionary or b.size()!=a.size():return false
  for k in a:
   if not b.has(k) or not equal(a[k],b[k]):return false
  return true
 if a is Array:
  if not b is Array or b.size()!=a.size():return false
  for i in range(a.size()):
   if not equal(a[i],b[i]):return false
  return true
 return (typeof(a)==typeof(b) or (a is float or a is int) and (b is float or b is int)) and a==b

static func statuses(u,old):
 var result={}
 for key in u.status:
  var entry=old.get(key,{}).duplicate(true)
  entry.merge({"id":key,"source":u.sources.get(key,""),"turns":u.status[key],"value":u.modifiers.get(key,0)},true)
  result[key]=entry
 return result

func reject(msg):
 reason=msg
 return false

func matches(f):
 var b=f.battle
 var w=record.battle
 if not equal(b.log,w.log) or b.seed!=w.seed or b.won!=w.get("won",false) or b.lost!=(record.phase=="defeat") or b.secured!=w.secured:return false
 if not equal(f.model.bag,expected.inventory) or not equal(f.model.carried,expected.pack.items):return reject("Расход зелий не совпадает с рюкзаком.")
 if not equal(f.model.progress,expected.progress):return reject("Расход ресурсов, опыт или навыки не совпадают с повтором боя.")
 var receipts=w.retry.receipts.duplicate(true)
 receipts.merge(b.claims,true)
 if not equal(receipts,record.receipts):return reject("Метки применённых эффектов расходятся с журналом.")
 var live=[]
 for i in range(w.units.size()):
  var a=w.units[i]
  var u=b.units[i]
  for k in FIELDS:
   if not equal(a.get(k),u.get(k)):return reject("Бой · "+u.id+" · поле "+k+" расходится с повтором.")
  if a.get("spent")!=(u.ap==0) or a.get("pending",0)!=u.pending:return reject("Бой · "+u.id+" · не совпадают затраты или отложенное восстановление.")
  if not equal(a.status,statuses(u,a.status)):return reject("Не совпадают эффекты бойца "+u.id+".")
  if not u.enemy and u.hp and u.id not in record.party:return reject("Пропущен живой участник отряда.")
  if not u.enemy and u.ap and u.hp:live.append(u.id)
 if w.get("selected")!=null:
  if b.won or b.lost or w.selected not in live:return reject("Выбран недоступный боец.")
 elif live and not b.won and not b.lost:return reject("Отсутствует активный боец.")
 b.selected=w.selected if w.get("selected") else ""
 return true

func choices(f,line,i):
 var options=[]
 var w=record.battle
 for j in range(w.units.size()):
  var a=f.battle.units[j]
  if a.enemy or not a.hp or not a.ap:continue
  if a.id=="pyrokar":
   for item in f.model.carried:
    if removed.has(item.uid) and line.begins_with(a.name+" · "+f.model.item_defs[item.id].name):options.append([j,"drink",item.uid])
  if line==a.name+" · прикрытие":options.append([j,"guard",null])
  if line=="Реагенты обезврежены.":options.append([j,"secure",null])
  if line==a.name+" · перемещение" or line.begins_with("Ответ · "):
   var target=w.units[j]
   var last=Vector2i(target.x,target.y)
   var cells=[last]
   if a.name+" · перемещение" in trace.slice(i+1) or line.begins_with("Ответ · "):
    var radius=int(a.steps)*(2 if a.ap>=2 and "dash" in f.model.paths.line(a.id) else 1)
    for x in range(-radius,radius+1):
     for y in range(-radius,radius+1):
      var p=f.point(a)+Vector2i(x,y)
      if p!=last and abs(x)+abs(y)<=radius and f.at(p).is_empty() and not f.model.blocked(p):cells.append(p)
   # Prioritize reachable tactical destinations. Only the exact full-state
   # comparison can accept a path, regardless of ordering.
   if cells.size()>1:
    var routes=[]
    for target_unit in f.side(true):
     var path:Variant=f.route(a,f.point(target_unit),true)
     if path:routes.append([path,target_unit.hp])
    routes.sort_custom(func(u,v):return u[0].size()<v[0].size() if u[0].size()!=v[0].size() else u[1]<v[1])
    var aim=f.goal.get("reach")
    if aim and not f.battle.secured:
     var route:Variant=f.route(a,Vector2i(aim[0],aim[1]),true)
     if route:routes.push_front([route,0])
    var best=[]
    for r in routes:
     if a.steps<=0:break
     var pt=r[0][mini(int(a.steps),r[0].size())-1]
     if cells.has(pt):
      cells.erase(pt)
      best.append(pt)
    cells=best+cells
   for p in cells:
    options.append([j,"move",p])
    if a.ap>=2 and "dash" in f.model.paths.line(a.id):options.append([j,"dash",p])
  for k in range(w.units.size()):
   var t=f.battle.units[k]
   for mode in ["attack","heavy","fire","shelter","valor","mend","cleanse","ancestors"]:
    if mode!="attack" and not mode in f.model.paths.line(a.id):continue
    var prefix={"attack":"","heavy":"Сильный удар · ","fire":"Огонь · "}.get(mode)
    var desc=prefix+a.name if prefix!=null else a.name+" · "+f.abilities[mode].name
    if line.begins_with(desc+" → "+t.name) or (mode=="fire" and line.begins_with("Огонь не сформирован")):
     options.append([j,mode,k])
 if f.battle.turn<w.turn or record.phase=="defeat":options.append([-1,"end",null])
 return options

func search(f):
 var b=f.battle
 var w=record.battle
 var i=f.note_count
 if b.turn>w.turn or b.seq>w.seq or i>trace.size():return false
 for x in range(b.log.size()):
  if b.log[x]!=trace[i-1-x]:return false
 if b.seq==w.seq and b.turn==w.turn:return matches(f)
 if i==trace.size() or b.lost or b.won:return false
 var plans=choices(f,trace[i],i)
 var before=b.duplicate(true)
 var stats=f.model.progress.duplicate(true)
 var bag=f.model.bag.duplicate(true)
 var carried=f.model.carried.duplicate(true)
 for action in plans:
  budget-=1
  if budget<0:return reject("Слишком много вариантов хода. Нужен более ранний снимок.")
  var ok=true
  if action[0]<0:f.end_turn()
  else:
   var a=f.battle.units[action[0]]
   var t=action[2]
   if t is int:t=f.battle.units[t]
   f.battle.selected=a.id
   ok=f.drink(a,t) if action[1]=="drink" else f.act(a,action[1],t)
  if ok and f.battle.seq>before.seq and search(f):return true
  f.note_count=i
  f.battle=before.duplicate(true)
  f.model.progress=stats.duplicate(true)
  f.model.carried=carried.duplicate(true)
  f.model.bag=bag.duplicate(true)
 return false

func restore(s,m,snap):
 var w=s.battle
 if not w is Dictionary or s.mapId not in ARENAS or s.get("talk") or w.get("id")!=s.mapId or s.phase not in ["battle","defeat"] or w.get("engine")!=34 or w.get("training"):return reject("Ожидается обычный бой Stage 3.4 без открытого диалога.")
 if not w.get("action") is String:return reject("Неверный формат выбранного действия.")
 if not w.get("retry") is Dictionary or not w.get("units") is Array or not w.get("log") is Array or not w.get("secured") is bool:return reject("В бою отсутствуют обязательные поля.")
 for k in ["turn","seq","seed"]:
  if not Model.whole(w.get(k)) or w[k]<0:return reject("Некорректное поле боя "+k+".")
 if w.turn<1 or w.turn>MAX_COMMANDS+1 or w.log.size()>48 or w.seq>MAX_COMMANDS*32:return reject("Длина журнала боя выходит за поддерживаемые пределы.")
 if not w.has(TAPE) and (w.seq>w.log.size() or w.turn>49):return reject("HTML хранит только 48 последних строк. Для проверки нужен более ранний снимок с полным журналом команд.")
 for line in w.log:
  if not line is String or line.length()>512:return reject("Повреждена строка журнала боя.")
 var retry=w.retry
 if retry.get("visit")!=s.visit-1 or not retry.get("characters") is Dictionary or not retry.get("receipts") is Dictionary:return reject("Не совпадает точка повтора боя.")
 var checkpoint=m.snapshot()
 if not retry.get("pack") is Dictionary or not retry.get("inventory") is Dictionary:return false
 if not equal(s.pack,retry.pack) or not equal(s.inventory,retry.inventory):
  var pack=retry.pack.duplicate(true)
  if not pack.get("items") is Array or pack.items.size()>3000 or pack.get("next")!=s.pack.next or s.get("preferredItem")!="":return reject("Не совпадает рюкзак в начале и в конце боя.")
  var ids={}
  for it in s.pack.items:ids[it.uid]=true
  for it in pack.items:
   if not it is Dictionary or not it.get("uid") is String or not m.item_defs.has(it.get("id")):return false
   if not ids.has(it.uid):
    if not m.item_defs[it.id].has("potion"):return reject("В бою исчез предмет, который нельзя выпить.")
    removed[it.uid]=true
   if m.item_defs[it.id].has("hands"):it.hands=m.item_defs[it.id].hands
  if not removed:return reject("В бою изменено снаряжение без допустимого действия.")
  checkpoint.inventory=retry.inventory.duplicate(true)
  checkpoint.pack.items=pack.items
 checkpoint.mapId=ARENAS[s.mapId]
 checkpoint.visit=retry.visit
 var spawn=m.maps[checkpoint.mapId].spawn
 checkpoint.player={"x":spawn[0],"y":spawn[1]}
 for id in checkpoint.progress:
  var ch=retry.characters.get(id)
  if not ch is Dictionary or not ch.get("progress") is Dictionary:return reject("Нет исходного прогресса "+id+".")
  var g=ch.progress
  var p=checkpoint.progress[id]
  for k in ["hp","mana","stamina","exhaustion","skills","practice","level","xp"]:
   if not g.has(k):return reject("Нет исходного "+id+"."+k)
   p[k]=g[k]
  if p.has("priest"):p.priest=g.get("priest")
  p.uses=g.get("uses",{})
  for field in ["skills","practice","uses"]:
   if not p[field] is Dictionary:return false
   for value in p[field].values():
    if not Model.whole(value) or value<0 or value>1000000:return false
  if g.get("school"):
   if not g.school is Dictionary or not g.get("spells") is Dictionary or not g.spells.get("fire") is Dictionary:return false
   p.school=g.school.get("xp")
   p.spell=g.spells.fire.get("xp")
   p.boost=g.spells.fire.get("boost")
 if not m.restore(checkpoint.duplicate(true)):return reject("Точка повтора не прошла проверку.")
 var f=Fight.new(m)
 f.start(s.mapId)
 var b=f.battle
 # Party.sync runs on HTML restore. It removes fallen actors from the HUD
 # but not from battle.units or characters. Membership can lag during a turn.
 var roster=f.side(false).map(func(a):return a.id)
 if w.units.size()!=b.units.size() or s.activeCharacter not in roster or s.party!=roster.filter(func(id):return id in s.party):return reject("Расстановка не соответствует отряду.")
 for i in range(w.units.size()):
  var u=w.units[i]
  if not u is Dictionary or not u.get("status") is Dictionary or u.get("id")!=b.units[i].id:return reject("Изменён состав или порядок участников.")
  for v in u.status.values():
   if not v is Dictionary:return false
  for k in ["x","y"]:
   if not Model.whole(u.get(k)) or u[k]<0 or u[k]>=4096:return false
 if w.get("message")!=("Победа · продолжите путь" if w.get("won") else (w.log[0] if w.log else f.goal.goal)):return reject("Итоговое сообщение не соответствует журналу.")
 record=s
 expected=snap
 if w.has(TAPE):
  if not resume_tape(f,w[TAPE]):return reject("Журнал команд и состояние боя расходятся. Исходный слот сохранён.")
 else:
  trace=w.log.duplicate()
  trace.reverse()
 if not w.has(TAPE) and not search(f):
  if not reason:reason="Команды, позиции и журнал не воспроизводятся по правилам Stage 3.4."
  return false
 if w.action:
  if not f.can_prepare(w.action):return reject("Для выбранного бойца недоступно действие «"+w.action+"». Проверьте назначение, ОД и ресурсы.")
  f.battle.pendingCommand=w.action
 snap.battle=f.battle
 return true

# A v3 save accepts additional battle fields. The ordinary HTML writer keeps
# them until the battle ends. Commands are inputs only. The live model must
# reproduce all costs, rolls, ticks, opponents and claims from retry.
func apply_commands(f,tape):
 if not tape is Dictionary or tape.get("version")!=1 or not tape.get("commands") is Array:return false
 if not tape.commands or tape.commands.size()>MAX_COMMANDS:return false
 for cmd in tape.commands:
  if not cmd is Array or f.battle.won or f.battle.lost:return false
  if cmd==["end"]:
   f.end_turn()
   continue
  if cmd.size()!=3 or not cmd[0] is String or not cmd[1] is String:return false
  var users=f.side(false).filter(func(u):return u.id==cmd[0])
  if users.size()!=1 or not users[0].ap:return false
  var a=users[0]
  f.battle.selected=a.id
  var kind=cmd[1]
  var t=cmd[2]
  if kind=="drink":
   if not t is String or not f.drink(a,t):return false
   continue
  if kind not in ["move","attack","guard","secure"] and not f.can_prepare(kind):return false
  if kind in ["move","dash"]:
   if not t is Array or t.size()!=2 or not Model.whole(t[0]) or not Model.whole(t[1]):return false
   if t[0]<0 or t[1]<0 or t[0]>=f.model.maps[f.battle.id].w or t[1]>=f.model.maps[f.battle.id].h:return false
   t=Vector2i(t[0],t[1])
  elif kind in ["guard","secure"]:
   if t!=null:return false
  else:
   if not t is String:return false
   var targets=f.battle.units.filter(func(u):return u.id==t)
   if targets.size()!=1:return false
   t=targets[0]
  if not f.act(a,kind,t):return false
 return true

func resume_tape(f,tape):
 if not apply_commands(f,tape):return false
 var b=f.battle
 var w=record.battle
 for k in ["seq","turn","seed"]:
  if not equal(tape.get(k),b[k]):return false
 if not equal(tape.commands,b.commands) or b.seq>w.seq or b.turn>w.turn:return false
 if b.seq==w.seq and b.turn==w.turn:return matches(f)
 # HTML may have continued after export. Try only overlaps that match every
 # visible line of the verified prefix. Limit recursion to the visible suffix.
 var tail=w.log.duplicate()
 tail.reverse()
 var prefix=b.log.duplicate()
 prefix.reverse()
 var original=f.model.snapshot()
 var before=b.duplicate(true)
 for count in range(mini(tail.size(),prefix.size()),-1,-1):
  if count==tail.size() or tail.size()-count<w.seq-b.seq:continue
  if not equal(prefix.slice(prefix.size()-count),tail.slice(0,count)):continue
  if count<prefix.size() and tail.size()<48:continue
  trace=prefix+tail.slice(count)
  f.note_count=prefix.size()
  if search(f):return true
  f.battle=before.duplicate(true)
  if budget<0 or not f.model.restore(original.duplicate(true)):return false
 return false

static func project(s,n):
 var b=n.battle
 var w=s.battle
 if b.id!=w.id or b.training or b.units.size()!=w.units.size() or b.seq<w.seq or b.turn<w.turn:return false
 if not b.has("claims"):return false
 # Small unambiguous records retain the unmodified Stage 3.4 layout.
 if w.has(TAPE) or b.log.size()>=36 or b.seq>=32:
  if not b.get("commands") is Array or b.commands.size()>MAX_COMMANDS:return false
  if b.commands:
   var tape=w.get(TAPE,{}).duplicate(true)
   tape.merge({"version":1,"commands":b.commands,"seq":b.seq,"turn":b.turn,"seed":b.seed},true)
   w[TAPE]=tape
 for i in range(b.units.size()):
  var u=b.units[i]
  var a=w.units[i]
  if u.id!=a.id:return false
  for k in FIELDS:a[k]=u[k]
  a.status=statuses(u,a.status)
  a.spent=u.ap==0
  if not u.enemy and (b.turn>1 or u.pending or a.has("pending")):a.pending=u.pending
 for k in ["turn","seq","seed","secured","log"]:w[k]=b[k]
 if b.won:w.won=true
 w.selected=b.selected if b.selected else null
 w.action=b.get("pendingCommand","")
 if b.log:w.message=b.log[0]
 if b.won:w.message="Победа · продолжите путь"
 s.phase="defeat" if b.lost else "battle"
 if not equal(s.inventory,n.inventory):
  var kept={}
  for it in n.pack.items:kept[it.uid]=true
  s.pack.items=s.pack.items.filter(func(it):return kept.has(it.uid))
  s.inventory=n.inventory.duplicate(true)
  s.preferredItem=""
 s.receipts.merge(b.claims,true)
 for id in n.progress:
  var p=n.progress[id]
  var g=s.characters[id].progress
  for k in ["hp","mana","stamina","exhaustion","skills","practice","priest","uses"]:
   if p.has(k) and (k!="uses" or p.uses or g.has(k)):g[k]=p[k]
  if g.get("school"):
   g.school.xp=p.school
   g.spells.fire.xp=p.spell
 s.rpg.merge(n.rpg,true)
 return true

# A restart is a separate user operation, never inferred from a lower sequence.
static func reset_snapshot(s,b):
 var old=s.battle
 if s.phase!="defeat" or not b.get("restarted") or b.id!=old.id or not s.get("positions") is Dictionary:return false
 var retry=old.retry
 for k in ["characters","inventory","pack","receipts","preferredItem"]:s[k]=retry[k].duplicate(true) if retry[k] is Dictionary else retry[k]
 s.positions[b.id]=s.player.duplicate(true)
 s.party=old.units.filter(func(u):return not u.enemy).map(func(u):return u.id)
 old.erase(TAPE)
 old.seq=0
 old.turn=1
 old.message=Model.new().read_data("tactics").objectives[b.id].goal
 for a in old.units:a.erase("pending")
 return true
