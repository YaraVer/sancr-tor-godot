extends RefCounted
var pss
var book
var record
var offset=0
func _init(m):
 book=m.read_data("codebook")
 pss=m.read_data("pss10")
 offset=randi_range(0,5)
 record={"build":"3.4","protocol":"pre-prologue","consent":"test-1","codebook":book.version,"answers":[],"A":[],"B":[],"availability":[]}
func ordered(options,index):
 var a=options.duplicate()
 var n=(offset+index)%6
 if n%2:a.reverse()
 return a.slice(n%3)+a.slice(0,n%3)
func observe(m,event,opts,o):
 var base={"event":event,"id":o.id,"position":opts.find(o)+1,"order":[],"available":[]}
 var code=o.get("code","")
 var ep=book.episodes.has(event)
 if not base.position:return
 for v in opts:
  base.order.append(v.id)
  if ep or m.reason(v)=="":
   base.available.append(v.id)
   if v.get("optional") and v.id not in record.availability:record.availability.append(v.id)
 if ep:
  var keys=book.episodes[event]
  var index=m.read_data("episodes").episodes[m.episode_index].choice.options.map(func(a):return a.id).find(o.id)
  base.code=keys[index]
  base.offered=[]
  for k in keys:
   if k not in base.offered:base.offered.append(k)
  record.A.append(base)
  return
 if event=="xand" and m.flags.get("pyrokarSpoken"):code="honesty_yes" if o.id=="147" else "honesty_no"
 if event=="patrol":
  var tags={"patrol_fake":"PS","patrol_market":"PS","patrol_sleep":"SS","patrol_fight":"CF"}
  var a=base.duplicate(true)
  a.code=tags.get(o.id)
  a.offered=[]
  for k in base.available:
   if tags.has(k) and tags[k] not in a.offered:a.offered.append(tags[k])
  record.A.append(a)
  code={"patrol_fake":"influence_dialogue","patrol_market":"influence_dialogue","patrol_fight":"influence_force","patrol_sleep":"trust_companion","patrol_bribe":"influence_payment"}.get(o.id)
 if code and not record.B.any(func(b):return b.id==o.id and b.code==code):
  base.code=code
  record.B.append(base)
func results(first,scale):
 if first not in ["Да","Нет"] or scale not in range(1,6) or record.answers.size()!=10:return {}
 var score={"coping":0,"distress":0}
 for i in range(10):
  var n=record.answers[i]
  if n not in range(5):return {}
  score["coping" if pss.items[i].reverse else "distress"]+=n
 score.total=score.distress+16-score.coping
 for i in range(1,11):
  if record.A.filter(func(a):return a.event=="E"+str(i)).size()!=1:return {}
 var out=record.duplicate(true)
 out.control={"first":first,"self":scale}
 out.score=score
 out.counts={}
 for k in book.layers.A.categories:
  var n=record.A.filter(func(a):return a.code==k).size()
  var m=record.A.filter(func(a):return k in a.offered).size()
  out.counts[k]={"n":n,"m":m,"p":float(n)/m if m else null}
 return out
func write(first,scale,confirmed):
 if not confirmed:return ""
 var data=results(first,scale)
 if not data:return ""
 var path="user://sancr-tor-test-"+Crypto.new().generate_random_bytes(8).hex_encode()+".json"
 if FileAccess.file_exists(path):return ""
 var f=FileAccess.open(path,FileAccess.WRITE)
 if not f:return ""
 var text=JSON.stringify(data,"\t",false,true)
 f.store_string(text)
 f.close()
 if FileAccess.get_file_as_string(path)!=text:return ""
 return ProjectSettings.globalize_path(path)
