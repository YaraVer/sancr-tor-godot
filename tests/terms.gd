extends SceneTree
func _initialize():call_deferred("check")
func check():
 var w=load("res://scenes/World.tscn").instantiate()
 root.add_child(w)
 await process_frame
 var row=w.model.graph.awake.lines[1].duplicate(true)
 assert(w.glossary.ranges({"text":"Хирдмены и Последний приют"}).size()==2)
 var match_line=w.glossary.ranges(row)
 assert(match_line.size()==1 and match_line[0][2]==6 and match_line[0][3]=="Мелиоксу")
 assert(match_line[0][4].contains("Покровитель"))
 var original=row.text
 row.plainTerms=[{"at":6,"word":"Мелиоксу"}]
 row.speakerDisplay=""
 assert(w.display_speaker(row)=="" and w.glossary.ranges(row).is_empty())
 var feed=w.panel.prose("")
 w.glossary.write(feed,row,w.display_speaker(row))
 assert(feed.get_parsed_text().strip_edges()==original)
 row.text="🌙 Мелиоксу и Мелиоксу [b]"
 row.plainTerms=[{"at":3,"word":"Мелиоксу"}]
 var spans=w.glossary.ranges(row)
 assert(spans.size()==1 and spans[0][2]==14)
 w.glossary.write(feed,row,"")
 assert(feed.get_parsed_text().ends_with(row.text+"\n"))
 var results={}
 for k in w.model.graph:
  var lines=w.model.graph[k].lines
  for i in range(lines.size()):results[k+"/"+str(i)]=w.glossary.ranges(lines[i])
 for j in range(w.episodes.size()):
  var beats=w.episodes[j].beats
  for i in range(beats.size()):results["ep/"+str(j)+"/"+str(i)]=w.glossary.ranges(beats[i])
 print("TERMS ",JSON.stringify(results))
 print("ST_TERMS_OK ",results.size()," rows, caption, repeated word, literal brackets and UTF-16")
 w.queue_free()
 await process_frame
 quit()

