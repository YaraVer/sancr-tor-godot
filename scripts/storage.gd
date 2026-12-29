extends RefCounted
const base="user://saves/"
static func path(slot):return base+"sancr-"+str(int(slot))+".json"
static func load_slot(slot,backup=false):
 var file=path(slot)+(".bak" if backup else "")
 if not FileAccess.file_exists(file):return null
 var payload=JSON.parse_string(FileAccess.get_file_as_string(file))
 if typeof(payload)!=TYPE_DICTIONARY or payload.get("version")!=3 or payload.get("format")!="godot-1":return null
 var state=payload.get("state")
 if not state is Dictionary or state.get("mode")!="play":return null
 return state
static func store(slot,data):
 var folder=DirAccess.open("user://")
 if folder.make_dir_recursive("saves")!=OK:return false
 var dest=path(slot)
 if data.get("mode")!="play":return false
 # An unreadable or foreign slot is never silently replaced.
 if FileAccess.file_exists(dest) and load_slot(slot)==null:return false
 var tmp=dest+".tmp"
 var f=FileAccess.open(tmp,FileAccess.WRITE)
 if not f:return false
 f.store_string(JSON.stringify({"version":3,"format":"godot-1","state":data},"",false,true))
 f.flush()
 var err=f.get_error()
 f.close()
 if err!=OK or not JSON.parse_string(FileAccess.get_file_as_string(tmp)):return false
 var bak=dest+".bak"
 if FileAccess.file_exists(bak) and FileAccess.file_exists(dest) and folder.remove(bak)!=OK:return false
 if FileAccess.file_exists(dest) and folder.rename(dest,bak)!=OK:return false
 if folder.rename(tmp,dest)!=OK:
  if FileAccess.file_exists(bak):folder.rename(bak,dest)
  return false
 return true
