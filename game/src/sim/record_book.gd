class_name RecordBook
extends RefCounted
## 기록 창에 담을 것(g1.3.456, 성훈 님 12-23 「내가 진행한 스토리 혹은 기록(잃어버린/감춰져버린 역사)」). 화면을 모른다.
## 글 = data/records.json(원본: 시트 09 「기록」), 찾은 글은 지도에서 모은 것(tools/records_build.py).
##  - 일지 journal: 방랑자가 쓴 글. 맡았을 때 한 토막, 끝나면 한 토막이 더 붙는다. 지금 하는 일이 맨 위.
##  - 조각 pieces: 「그날의 조각」 여덟. 메인에서 찾은 것(Quests.frags)에 곁증거 한 줄이 붙는다.
##  - 찾은 글 places: 곳마다 묶고 몇 개 가운데 몇 개인지 센다. 한 글도 못 찾은 곳과 못 찾은 글의 제목은 알리지 않는다.
##  - 만난 사람 people: 말을 걸어 본 사람의 이름과 한 줄.

const KINDS := ["record", "stele", "remains"]   ## 읽고 나면 남는 글의 종류(표식)


## 지나온 길 [{id, title, text, now}]. text = 맡았을 때 글, 끝났으면 빈 줄 뒤에 끝낸 뒤 글.
static func journal(w: World) -> Array[Dictionary]:
	var now: Array[Dictionary] = []
	var past: Array[Dictionary] = []
	var states := {}
	for f: Dictionary in w.data.quests.get("favors", []):
		states[str(f["flag"])] = w.quests.favor_state(f)
	for e: Dictionary in w.data.records.get("journal", []):
		var id := str(e["id"])
		var over := w.flags.has(str(e.get("done", id)))
		var on := over or str(states.get(id, "")) in ["doing", "ready"]
		if id == w.quests.cur:
			on = over or (w.quests.offer().is_empty() and not Prologue.active(w))
		elif e.has("open"):
			on = on or w.flags.has(str(e["open"]))
		if not on:
			continue
		var row := {"id": id, "title": str(e["title"]), "text": str(e["take"]) + ("\n\n" + str(e["end"]) if over else ""), "now": not over}
		(past if over else now).append(row)
	past.reverse()
	now.append_array(past)
	return now


## 그날의 조각 [{title, text, got, side}](아직 안 열렸으면 빈 목록). side = 찾은 곁증거 한 줄("" = 아직).
static func pieces(w: World) -> Array[Dictionary]:
	var out := w.quests.frags()
	var sides: Array = w.data.records.get("sides", [])
	for i in out.size():
		var s: Dictionary = sides[i] if i < sides.size() else {}
		out[i]["side"] = str(s["text"]) if out[i]["got"] and s.has("key") and w.texts_read.has(str(s["key"])) else ""
	return out


## 곳마다 묶은 찾은 글 [{name, got, total, texts: [{key, title, text}]}]. 한 글이라도 찾은 곳만.
static func places(w: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: Dictionary in w.data.records.get("places", []):
		var row := {"name": str(g["name"]), "got": 0, "total": 0, "texts": [] as Array[Dictionary]}
		for key: String in w.data.records["texts"]:
			if not key.get_slice("/", 0) in (g["maps"] as Array):
				continue
			row["total"] += 1
			if w.texts_read.has(key):
				row["got"] += 1
				(row["texts"] as Array[Dictionary]).append(find(w.data, key))
		if row["got"] > 0:
			out.append(row)
	return out


## 찾은 글을 새로 읽은 것부터.
static func newest(w: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in w.texts_read:
		var t := find(w.data, key)
		if not t.is_empty():
			out.append(t)
	out.reverse()
	return out


## 글 하나 {key, title, text, place}(없는 글이면 빈 사전 — 지도를 고쳐 사라진 옛 글).
static func find(data: GameData, key: String) -> Dictionary:
	var t: Array = (data.records.get("texts", {}) as Dictionary).get(key, [])
	if t.is_empty():
		return {}
	var place := ""
	for g: Dictionary in data.records["places"]:
		if key.get_slice("/", 0) in (g["maps"] as Array):
			place = str(g["name"])
	return {"key": key, "title": str(t[0]), "text": str(t[1]), "place": place}


## 만난 사람 [{id, name, title}], 만난 차례.
static func people(w: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all: Dictionary = w.data.npcs
	for who: String in w.talk_met:
		if all.has(who):
			out.append({"id": who, "name": str(all[who]["name"]), "title": str(all[who].get("title", ""))})
	return out


## 기록 창에 보일 것이 하나라도 있나.
static func has_any(w: World) -> bool:
	return not w.texts_read.is_empty() or not journal(w).is_empty()


static func check(book: Dictionary, quests: Dictionary) -> PackedStringArray:
	var bad: PackedStringArray = []
	var ids := {}
	for e: Dictionary in book.get("journal", []):
		ids[str(e.get("id", ""))] = true
		for k: String in ["title", "take", "end"]:
			if str(e.get(k, "")) == "" or str(e.get(k, "")).length() > int(book.get("text_max", 130)):
				bad.append("records.journal %s.%s: 1~%d자" % [e.get("id", "?"), k, int(book.get("text_max", 130))])
	for id: Variant in quests.get("order", []):
		if not ids.has(str(id)):
			bad.append("records.journal: 메인 '%s'의 일지가 없음" % id)
	for f: Dictionary in quests.get("favors", []):
		if f.has("title") and not ids.has(str(f["flag"])):
			bad.append("records.journal: 부탁 '%s'의 일지가 없음" % f["flag"])
	for s: Dictionary in book.get("sides", []):
		if s.has("key") and not (book.get("texts", {}) as Dictionary).has(str(s["key"])):
			bad.append("records.sides: 없는 글 '%s'" % s["key"])
	return bad
