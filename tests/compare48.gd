extends SceneTree
var m=preload("res://scripts/model.gd").new()
var snapshots=[]
var item_id="Key002-Pdvl"
func capture():
 m.use("room_door")
 snapshots.append([m.area,m.tile.x,m.tile.y,m.heading,m.bag.get(item_id,0),m.flags.get("entered_corridor_2f",false)])
func _initialize():
 var door=m.doors.charles_room.room_door
 m.flags.prologue1Complete=true
 capture()
 m.enter("charles_room")
 door.closed=true
 door.spawn=[1,1,3]
 door.lock={"item":item_id,"keep":false,"consume":true,"stateId":"trial48","text":"key"}
 m.grant(item_id)
 capture()
 door.closed=false
 capture()
 m.enter("charles_room")
 capture()
 door.lock.keep=true
 m.grant(item_id)
 capture()
 m.enter("charles_room")
 capture()
 var bed=m.maps.charles_room.objects.filter(func(x):return x.get("id")=="bed_charles")[0]
 print("SYNC48 ",JSON.stringify([m.maps.charles_room.title,bed.width,m.graph.awake.lines[0].text,snapshots]))
 quit()
