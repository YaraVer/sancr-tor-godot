extends RefCounted

# Offsets in plainTerms count UTF-16 code units, not Godot code points.
var terms={}
var pattern=RegEx.new()
func _init():
 var path="res://compat/glossary.json"
 if not FileAccess.file_exists(path):return
 var info=JSON.parse_string(FileAccess.get_file_as_string(path))
 if not info or pattern.compile(info.pattern)!=OK:return
 terms=info.terms

func ranges(row):
 var result=[]
 if terms.is_empty():return result
 var content=str(row.text)
 for hit in pattern.search_all(content):
  var start=hit.get_start()
  var word=hit.get_string()
  var offset=content.left(start).to_utf16_buffer().size()>>1
  var plain=false
  for muted in row.get("plainTerms",[]):
   if muted.get("at")==offset and muted.get("word")==word:
    plain=true
    break
  if plain:continue
  var definition=terms.get(hit.get_string(1).to_lower(),"")
  result.append([start,hit.get_end(),offset,word,definition])
 return result

func write(label,row,speaker,compact=false):
 if not compact:label.add_text("\n")
 if not speaker.is_empty():
  label.push_color(Color("ebca86"))
  label.add_text(speaker+"   ")
  label.pop()
 var cursor=0
 var content=str(row.text)
 for span in ranges(row):
  label.add_text(content.substr(cursor,span[0]-cursor))
  label.push_hint(span[4])
  label.push_color(Color("98d6ca"))
  label.push_underline()
  label.add_text(span[3])
  label.pop()
  label.pop()
  label.pop()
  cursor=span[1]
 label.add_text(content.substr(cursor)+"\n")

