extends RefCounted

static func test(rows,flags):
 if not rows:return true
 for row in rows:
  var ok=true
  for k in row:
   if bool(flags.get(k.trim_prefix("!"),false))==k.begins_with("!"):ok=false
  if ok:return true
 return false

static func view(m,ep,advance=false):
 var extra=[]
 var next=m.episode_index+1
 var data=m.chapter_data("episodes")
 for g in data.get("branching",{}).get("groups",[]):
  var picks=m.branches.get(g.id,[])
  var closed="skip_topic" in picks
  var out=[]
  for key in picks:
   for o in g.options:
    if key!=o.id:continue
    if not o.get("optional"):closed=true
    var later=o.get("later")
    if later and later.episode==ep.id and test(later.get("when"),m.flags):extra.append({"speaker":"narrator","text":later.text})
    if o.get("outcome"):out.append({"speaker":"narrator","text":o.outcome})
    for l in o.get("reply",[]):out.append({"speaker":l.speaker,"text":l.text})
    if g.episode==ep.id and o.get("target") and test(o.get("jumpIf"),m.flags):
     for i in data.episodes.size():
      if data.episodes[i].id==o.target:next=i
  var parents=false
  var linked=false
  for parent in data.branching.groups:
   for option in parent.options:
    if option.get("next")==g.id:
     parents=true
     if option.id in m.branches.get(parent.id,[]):linked=true
  if parents and not linked:continue
  if advance or g.episode!=ep.id or (not picks and not test(g.get("when"),m.flags)):continue
  if not g.options:
   extra.append_array(g.lines)
   continue
  if not closed:
   var choices=g.options.filter(func(x):return x.id not in picks and test(x.get("when"),m.flags))
   if choices:
    if choices.all(func(x):return x.get("optional",false)):choices.append({"id":"skip_topic","label":"Продолжить"})
    var v=ep.duplicate()
    v.group=g.id
    v.beats=extra+g.lines+out
    v.choice={"prompt":g.title,"options":choices}
    return v
  extra.append_array(out)
 if advance:return next
 if not extra:return ep
 var result=ep.duplicate()
 result.beats=extra+ep.beats
 return result

static func pick(m,v,id):
 if not v.has("group"):return false
 for o in v.choice.options:
  if o.id!=id:continue
  if not m.branches.has(v.group):m.branches[v.group]=[]
  if id in m.branches[v.group]:return false
  m.branches[v.group].append(id)
  for k in o.get("flags",[]):m.flags[k]=true
  for l in o.get("reply",[]):
   for k in l.get("flags",[]):m.flags[k]=true
  m.quest_step("dia_npc_name",v.group,id)
  for k in o.get("effects",{}):
   var value=m.resources.get(k,0)+o.effects[k]
   m.resources[k]=clampi(value,0,10) if k in ["unity","faith","frost"] else value
  for g in m.chapter_data("episodes").branching.groups:
   if g.id!=v.group or not g.get("checkpoint") or id=="skip_topic" or o.get("optional"):continue
   var key="@"+v.group
   if m.branches.has(key):continue
   var record=[id]
   for f in g.checkpoint.flags:record.append(bool(m.flags.get(f,false)))
   for f in g.checkpoint.resources:record.append(m.resources.get(f,0))
   m.branches[key]=record
  return true
 return false

static func restore_steps(m,ep,records):
 var v=view(m,ep)
 while v.has("group"):
  var row=records.get(v.group,[])
  if not row is Array:return {}
  var pos=m.branches.get(v.group,[]).size()
  if pos>=row.size():break
  if not pick(m,v,row[pos]):return {}
  v=view(m,ep)
 return v
