extends RefCounted
const Fight=preload("res://scripts/combat.gd")
const Model=preload("res://scripts/model.gd")
const FORK=[{"id":"chapter","label":"Селестина · В катакомбы","to":"!chapter","why":""},{"id":"charles","label":"Шарль · К выходу","to":"!charles","why":""},{"id":"return","label":"Вернуться в Приют","to":"!return","why":""}]
const TEXT="Шарль — путь к выходу и битва за Санкр-Тор. Селестина — зачистка катакомб и преследование Зерекса."
const PATROL="patrol_road_battle"
static func explain(n):
 if not n is Dictionary or not n.get("flags") is Dictionary:return "Запись повреждена или не содержит данных состояния и флагов."
 if n.get("mode")!="play":return "Исследование не переносится в игровые слоты."
 if n.get("training"):return "Тренировка требует отдельного снимка возврата."
 if n.get("battle"):
  if last_problem:return last_problem
  if n.has("progress") and not n.get("htmlSource") and n.battle.get("id")!=PATROL:return "Для этого боя главы I требуется исходная запись HTML."
  return "Изменения не удаётся безопасно сопоставить с исходной битвой. Сохраните родной слот."
 if n.get("beforeCampaign") or n.get("flags",{}).get("campaignStarted"):return "Переходы главы I требуют совместимой точки возврата."
 if n.get("history"):return "Историю завершённых битв сохраните в родном слоте."
 return "Неизвестный формат, этап или несогласованные поля. Нужен JSON Stage 3.4 с исходными ID и структурой."
const Link=preload("res://scripts/combat_link.gd")
static var last_problem=""
static func copy_equal(a,b):return Link.equal(a,b)

static func hydrate(s,m,snap):
 snap.followers=s.get("followers",{}).duplicate(true) if s.get("followers") is Dictionary else {}
 snap.player={"x":s.player.x,"y":s.player.y}
 snap.facing=s.player.get("dir",0)
 if not Model.whole(snap.facing) or snap.facing<0 or snap.facing>3:return false
 if s.get("battle"):
  var link=Link.new()
  var ok=link.restore(s,m,snap)
  last_problem=link.reason if not ok else ""
  return ok
 if s.phase!="world":return false
 var t=s.get("talk")
 if t==null:return s.mapId!="fork" and s.mapId!=PATROL
 if not t is Dictionary or not t.get("options") is Array or not Model.whole(t.get("from")) or t.from<0 or t.from>s.log.size():return false
 for row in s.log:
  if not row is Dictionary or not row.get("text") is String:return false
 for k in ["page","textPage"]:
  if not Model.whole(t.get(k,0)) or t.get(k,0)<0:return false
 var fork=s.mapId=="fork" and t.get("key")=="fork"
 if not fork and (s.mapId in [PATROL,"fork"] or not m.graph.has(t.get("key"))):return false
 var node={"options":FORK,"speaker":"charles","lines":[{"speaker":"narrator","text":TEXT}]} if fork else m.graph[t.key]
 if node.speaker!=t.get("speaker") or node.options.size()!=t.options.size() or s.log.size()-t.from!=node.lines.size():return false
 for i in range(node.lines.size()):
  var row=s.log[int(t.from)+i]
  if row.text!=node.lines[i].text or row.get("speaker")!=node.lines[i].get("speaker"):return false
 for i in range(node.options.size()):
  if not t.options[i] is Dictionary:return false
  for k in ["id","to","label"]:
   if node.options[i].get(k)!=t.options[i].get(k):return false
 snap.talk="" if fork else t.key
 snap.phase="fork" if fork else ""
 snap.reader={"archive":s.log,"text":t.get("textPage",0),"reply":t.get("page",0),"history":t.get("history",false)}
 return true

static func project(s,m,n,original):
 if n.get("history") or n.get("training") or n.get("beforeCampaign"):return false
 if n.get("battle"):return false
 if n.get("phase","") not in ["","fork"]:return false
 if s.mapId==PATROL:return false
 if n.has("facing"):s.player.dir=n.facing
 if n.has("followers"):s.followers=n.followers
 var key=n.get("talk","")
 var fork=n.get("phase")=="fork" and s.mapId=="fork"
 if not key and not fork:return s.mapId!="fork"
 if not n.get("reader") is Dictionary:return false
 if not fork and not m.graph.has(key):return false
 var reader=n.reader
 var node={"options":FORK,"speaker":"charles","lines":[{"speaker":"narrator","text":TEXT}]} if fork else m.graph[key]
 var prior=original.get("talk")
 if prior and prior.key==("fork" if fork else key):
  s.talk=prior.duplicate(true)
 else:
  s.talk={"key":"fork" if fork else key,"speaker":node.speaker,"options":node.options.duplicate(true),"prompt":""}
  s.log=reader.get("archive",[]).duplicate(true)
  if fork or s.log.size()<node.lines.size():s.log=node.lines.duplicate(true)
  s.talk.from=s.log.size()-node.lines.size()
  for o in s.talk.options:
   o.why="" if fork else m.reason(o)
   if not fork:o.read=m.seen.has(o.id) and o.get("optional",false)
 s.talk.page=reader.get("reply",0)
 s.talk.textPage=reader.get("text",0)
 s.talk.history=reader.get("history",false)
 return true
