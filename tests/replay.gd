extends SceneTree
const Model=preload("res://scripts/model.gd")
const Combat=preload("res://scripts/combat.gd")
func _initialize():
 var inputs=JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
 for sample in inputs:
  var m=Model.new()
  m.flags.katarinaJoined=true
  m.flags.kegsSwapped=true
  m.grant("beer_keg",2)
  var fight=Combat.new(m)
  fight.start(sample.id)
  var b=fight.battle
  for cmd in sample.commands:
   if cmd[0]=="end":fight.end_turn()
   elif cmd[0]!="start":
    var a=b.units.filter(func(o):return o.id==cmd[0])[0]
    var t=cmd[2]
    if t is String:t=b.units.filter(func(o):return o.id==cmd[2])[0]
    elif t is Array:t=Vector2i(t[0],t[1])
    if not fight.act(a,cmd[1],t):
     print("Rejected ",cmd)
     quit(2)
     return
   var rows=[]
   for u in b.units:rows.append([u.id,u.x,u.y,u.dir,u.hp,u.ap,u.steps,u.reaction,u.guarding,u.mana,u.status])
   print("STATE ",JSON.stringify({"command":cmd,"turn":b.turn,"seed":b.seed,"seq":b.seq,"won":b.won,"lost":b.lost,"secured":b.secured,"units":rows}))
 quit()

