class_name NpcTalk
extends RefCounted
## 야영지 사람과 말 걸기(NPC 상호작용 기준서 v1 · data/npcs.json). 규칙 쪽 — 화면을 모른다.
## 누구와 말하는지(World.talking)·처음 만났는지(World.talk_met)·읽은 화제(World.talk_seen)는 판 안에서 유지하고,
## 어떤 인사말·화제를 보일지는 세계 상태(거점 해방·가 본 지도·읽은 기록·밝힌 등불)로 정한다.
##
## 참고작: POE2(화면 왼쪽 창 — 인사말 + 화제 목록, 새 화제 표시) · 디아블로4(걸어가 클릭, 안 멈춤, 걸어가면 닫힘) ·
## 로스트아크(G 키, 머리 위 이름표). 바이블 3-5 「야영지는 걸어 다니는 메뉴」, 몬스터 설정 4-3 「긴 분기 대화 금지」 →
## 화제를 고르면 그 답 한 덩이(분기 없음).

const NEEDS := ["first", "again", "freed", "visited", "records", "read", "lit", "flag", "met", "class"]   ## read:지도/기록 = 그 기록을 읽음
const CLASSES := ["berserker", "hunter", "mage"]   ## 파수꾼·길잡이·점등사
const SERVICES := ["offer", "oath", "shop", "records", "home", "forge", "stash", "rune"]   ## 시설 단추 종류(기준서 3장)
## 시설마다 그 사람이 해야 하는 말(npcs.json people.*.lines, {이름} 자리는 TalkWindow가 채움 — g1.3.176).
const SERVICE_LINES := {
	"offer": ["offer_intro", "offer_done", "offer_up", "offer_short", "offer_full"],
	"oath": ["oath_intro", "oath_full", "oath_on", "oath_off"],
	"home": ["home_set", "home_on"],
	"shop": ["shop_intro", "shop_wait", "shop_empty", "shop_item", "shop_short", "shop_bought"],
	"forge": ["forge_intro", "pour_done", "awaken_done", "pour_full", "craft_short", "fuse_done", "salvage_done"],
	"stash": ["stash_intro"],
	"rune": ["rune_intro", "reread_pick", "reread_done", "reread_keep", "rune_short", "rune_cant"],
}
const TEXT_MAX := 260                                   ## 화제 답 한 덩이 글자 수 상한(창 높이)


## 조건이 맞나. need = "" | first | again | freed:구역 | visited:지도 | records:N | lit:N | flag:조건 | met:N(다른 자리에서 만난 횟수) | class:직업.
## 앞에 !를 붙이면 반대, &로 이으면 모두(g1.3.201 거점의 부탁).
static func need_ok(need: String, w: World, who: String) -> bool:
	if need == "":
		return true
	if need.contains("&"):
		for part in need.split("&"):
			if not need_ok(part, w, who):
				return false
		return true
	if need.begins_with("!"):
		return not need_ok(need.substr(1), w, who)
	var kind := need.get_slice(":", 0)
	var arg := need.substr(kind.length() + 1)
	match kind:
		"first":
			return not w.talk_met.has(who)
		"again":
			return w.talk_met.has(who)
		"freed":
			return w.freed_somewhere(arg)
		"visited":
			return w.visited.has(arg)
		"flag":
			return w.happened(arg)
		"met":
			return w.places.meets_of(who) >= arg.to_int()
		"records":
			return w.records_read.size() >= arg.to_int()
		"read":
			return w.records_read.has(arg)
		"lit":
			return w.lit_lamps.size() >= arg.to_int()
		"class":
			return w.player.class_id == arg
	return false


## 인사말: 조건이 맞는 첫 줄(조건 없는 줄이 마지막에 있어야 한다 — check가 본다).
static func greet(person: Dictionary, w: World, who: String) -> String:
	for g: Dictionary in person.get("greet", []):
		if need_ok(str(g.get("need", "")), w, who):
			return str(g["text"])
	return ""


## 지금 열린 화제(조건 맞는 것만, 데이터 순서). 각 항목에 seen(읽었나)을 붙여 돌려준다.
static func topics(person: Dictionary, w: World, who: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Dictionary in person.get("topics", []):
		if need_ok(str(t.get("need", "")), w, who):
			var c := t.duplicate()
			c["seen"] = w.talk_seen.has(who + "/" + str(t["id"]))
			out.append(c)
	return out


## 아직 안 읽은 열린 화제 수(머리 위 새 화제 표시).
static func unseen(person: Dictionary, w: World, who: String) -> int:
	var n := 0
	for t in topics(person, w, who):
		if not bool(t["seen"]):
			n += 1
	return n


## 데이터 검사(GameData가 부름). 문제 목록.
static func check(people: Dictionary) -> PackedStringArray:
	var bad: PackedStringArray = []
	for who: Variant in people:
		var p: Dictionary = people[who]
		var w := "npcs.people.%s" % who
		if str(p.get("name", "")) == "":
			bad.append(w + ": name 필요")
		var greets: Array = p.get("greet", [])
		if greets.is_empty() or str((greets.back() as Dictionary).get("need", "")) != "":
			bad.append(w + ".greet: 마지막 줄은 조건 없는 인사말이어야 함")
		for g: Dictionary in greets:
			bad.append_array(_check_need(str(g.get("need", "")), w + ".greet"))
		var ids := {}
		for t: Dictionary in p.get("topics", []):
			var tid := str(t.get("id", ""))
			if tid == "" or ids.has(tid):
				bad.append(w + ".topics: id 없음·겹침 '%s'" % tid)
			ids[tid] = true
			if str(t.get("title", "")) == "" or str(t.get("text", "")) == "":
				bad.append(w + ".topics.%s: title·text 필요" % tid)
			if str(t.get("text", "")).length() > TEXT_MAX:
				bad.append(w + ".topics.%s: 글이 %d자 넘음(%d)" % [tid, TEXT_MAX, str(t["text"]).length()])
			bad.append_array(_check_need(str(t.get("need", "")), w + ".topics." + tid))
		var lines: Dictionary = p.get("lines", {})
		for s: Variant in p.get("services", []):
			if not str(s) in SERVICES:
				bad.append(w + ".services: 모르는 시설 '%s'" % s)
			for k: String in SERVICE_LINES.get(str(s), []):
				if str(lines.get(k, "")) == "":
					bad.append(w + ".lines: 시설 '%s'에 '%s' 말 필요" % [s, k])
		for k: Variant in lines:
			if str(lines[k]).length() > TEXT_MAX:
				bad.append(w + ".lines.%s: 글이 %d자 넘음" % [k, TEXT_MAX])
	return bad


static func _check_need(need: String, w: String) -> PackedStringArray:
	if need == "":
		return []
	if need.contains("&"):
		var all: PackedStringArray = []
		for part in need.split("&"):
			all.append_array(_check_need(part, w))
		return all
	if need.begins_with("!"):
		return _check_need(need.substr(1), w)
	var kind := need.get_slice(":", 0)
	if not kind in NEEDS:
		return [w + ": 모르는 조건 '%s'" % need]
	if kind in ["freed", "visited", "records", "read", "lit", "flag", "met"] and need.substr(kind.length() + 1) == "":
		return [w + ": 조건 값 없음 '%s'" % need]
	if kind == "class" and not need.substr(6) in CLASSES:
		return [w + ": 없는 직업 '%s'" % need]
	return []
