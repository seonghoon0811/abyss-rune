class_name Quests
extends RefCounted
## 메인 이야기 진행(g1.3.275, 시트 09 퀘스트·대사, 기획서 21 첫 30분). 화면을 모른다. 숫자·글 = data/quests.json.
##  - 퀘스트는 order 차례로 하나씩 이어진다. 남는 것 하나, 끝난 자리에서 끝(받으러·갚으러 다니지 않는다).
##  - 할 일은 늘 한 줄(todo)과 자리 하나(target_pos). 화면은 이 둘만 보여 준다.
##  - 장면(scenes): 다가가면 걸으며 듣는 말이 한 줄씩 나온다. 게임은 멈추지 않는다. 싸우는 동안과 말 걸기 창이 떠 있는 동안은
##    다음 줄을 미루고, 멀어지면 하던 줄까지만 하고 접는다. 안 듣고 지나가도 할 일은 그대로 이어진다.
##  - 빛길(소식 light_trail): 할 일이 바뀐 자리에서 다음 자리 쪽으로 바닥의 룬 홈을 따라 빛이 흐른다. 오래 맴돌면 한 번 더.
## 단계가 끝나면 조건 「퀘스트.단계」(q_m01.1), 다 끝나면 「퀘스트」(q_m01)가 켜진다 — 지도의 사람·대화 조건이 이것을 본다.

const KINDS := ["light", "flag", "scene", "happened", "reach", "read"]   ## happened = 되찾은 구역·부순 우리(World.happened) · reach = 그 지도에 발을 들임 · read = 남은 기록을 읽음
const START_WAIT := 1.2        ## 지도에 들어선 뒤 첫 말까지(초)

var w: World
var cfg: Dictionary = {}
var cur: String = ""           ## 지금 퀘스트("" = 이어질 것이 없음)
var step: int = 0
var done: Dictionary = {}
var said: Dictionary = {}      ## 끝난(또는 지나친) 장면
var scene: String = ""         ## 지금 나오는 장면
var line_i: int = -1
var _lines: Array = []   ## 지금 장면의 말(조건에 맞는 것만)
var _rest := 0.0          ## 한 퀘스트의 이야기가 끝나고 다음 퀘스트 이야기가 이어지기까지 쉬는 틈(초)
var _last_quest := ""
const QUEST_REST := 7.0
const CLASS_SCENE := "class"    ## 퀘스트에 딸리지 않은, 직업마다 하나뿐인 장면(need에 class:직업)
var _line_t: float = 0.0       ## 지금 줄이 끝날 때까지
var _gap: float = 0.0
var _map_t: float = 0.0        ## 이 지도에 들어선 뒤 지난 시간
var _map_id: String = ""
var _best: float = INF         ## 할 일 자리까지 가장 가까이 간 거리
var _lost_t: float = 0.0
var _trail_in: float = -1.0    ## 이만큼 뒤에 빛길을 흘린다(-1 = 없음)


func _init(world: World) -> void:
	w = world
	cfg = w.data.quests
	_next()


# ------------------------------------------------------------------ 지금 할 일

func step_now() -> Dictionary:
	return {} if cur == "" else (cfg["quests"][cur]["steps"] as Array)[step]


## 아직 듣지 않은 첫 부탁 {who, scene, text}(들었거나 첫 단계를 이미 했으면 빈 사전).
func offer() -> Dictionary:
	if cur == "" or step > 0 or _tale():
		return {}
	var o: Dictionary = (cfg["quests"][cur] as Dictionary).get("offer", {})
	if o.is_empty() or said.has(str(o["scene"])):
		return {}
	# 바깥에 다녀와야 이어지는 이야기(등불을 끌지 물어본 답): 야영지를 나서기 전에는 말 없는 사람 대신 바깥을 가리킨다(g1.3.809)
	if o.has("wait") and w.in_camp() and not w.places.was_out and not NpcTalk.need_ok(str(cfg["scenes"][str(o["scene"])]["need"]), w, ""):
		return {"who": str(o["wait"]["to"]), "scene": str(o["scene"]), "text": str(o["wait"]["text"])}
	return o


## 화면 한 줄(할 일이 없으면 빈 글).
func todo() -> String:
	if _tale():
		return w.tale.todo()
	var o := offer()
	return str(step_now().get("text", "")) if o.is_empty() else str(o["text"])


## 할 일이 있는 자리. 들판의 다른 장이나 다른 지도에 있으면 그리로 가는 길 끝·출입구. 길이 없거나 할 일이 없으면 Vector2.INF.
func target_pos() -> Vector2:
	if _tale():
		return w.tale.target_pos()
	var st := step_now()
	if st.is_empty():
		return Vector2.INF
	var o := offer()
	var id := aim_of(st) if o.is_empty() else str(o["who"])
	var to := str(st["map"]) if o.is_empty() else str((cfg["scenes"][str(o["scene"])] as Dictionary)["map"])
	return spot(id) if to == w.map.id else _way_out(to, id)


## 할 일이 다른 지도에 있을 때 지금 지도에서 향할 자리. 들판 아홉 장은 걸어서 이어진 한 땅으로 보고(FieldWalk),
## 던전은 출입구를 따라 퀘스트의 maps에 적힌 지도 사이에서만 찾는다(g1.3.301).
func _way_out(to_map: String, id: String) -> Vector2:
	var f := GameData.field()
	var maps: Array = (cfg["quests"][cur] as Dictionary).get("maps", [])
	if not f.has(w.map.id):
		return _find_way(w.map.id, to_map, maps)
	if f.has(to_map):
		var at: Array = (f[to_map]["ids"] as Dictionary).get(id, f[to_map]["spawn"])   # 사람은 표에 없다: 그 장의 시작점(1막은 모두 야영지) 쪽으로
		return FieldWalk.toward(w.map.id, w.player.pos, to_map, Vector2(float(at[0]), float(at[1])))
	for sheet: String in f:
		for ex: Dictionary in f[sheet]["exits"]:
			var to := str(ex["to"])
			if to == to_map or (maps.has(to) and _find_way(to, to_map, maps) != Vector2.INF):
				return FieldWalk.toward(w.map.id, w.player.pos, sheet, Vector2(float(ex["at"][0]), float(ex["at"][1])))
	return Vector2.INF


func _find_way(from: String, to_map: String, maps: Array) -> Vector2:
	if not maps.has(from):
		return Vector2.INF
	var f := GameData.field()
	var seen := {from: Vector2.INF}   # 지도 → 처음 나간 출입구
	var queue: Array[String] = [from]
	while not queue.is_empty():
		var at: String = queue.pop_front()
		for mk in w.data.map(at).markers_of("exit"):
			var to := str(mk.get("to", ""))
			if seen.has(to) or not maps.has(to) or bool(mk.get("drop", false)):
				continue
			seen[to] = MapDef.marker_pos(mk) if at == from else seen[at]
			if to == to_map or (f.has(to) and f.has(to_map)):
				return seen[to]
			if not f.has(to):
				queue.append(to)
	return Vector2.INF


## 표식 id 또는 사람 talk 키의 자리(지금 지도). 없으면 Vector2.INF. 자리를 옮겨 다니는 상단·떠돌이는 지금 선 자리.
func spot(id: String) -> Vector2:
	var at := place_of(w.map, id)
	if w.map.named(id).has("walks"):
		var i := w.inter.index_of("npc:" + id)
		if i >= 0:
			at = w.inter.items[i]["pos"]
	var gid := str(w.map.named(id).get("group", ""))
	return at if gid == "" or w.places.site_of(gid) < 0 else at + w.places.shift_of(gid)


static func place_of(m: MapDef, id: String) -> Vector2:
	var it := m.named(id)
	if it.is_empty():
		return Vector2.INF
	return MapDef.marker_pos(it) if not it.has("talk_at") else Vector2(float(it["talk_at"][0]), float(it["talk_at"][1]))


## 세라가 이야기 속에서 첫 룬을 건네기로 되어 있나(전령을 찾은 뒤 불가에서) — 그 전에 따로 주지 않는다(World._tick_growth).
func holds_gift() -> bool:
	return cur != "" and step >= 1 and bool((cfg["quests"][cur] as Dictionary).get("gift", false))


# ------------------------------------------------------------------ 머리 위 표시(느낌표·물음표)

## 지금 지도에서 표시가 뜨는 사람들 {who, pos, kind: new|ready|doing, main}. 이야기만 하는 사람은 없다.
##  new = 새 이야기·부탁이 있음(밝은 느낌표) · ready = 마칠 수 있음(밝은 물음표) · doing = 하는 중(흐린 물음표)
func marks() -> Array[Dictionary]:
	if _tale():
		return []
	var kinds := {}   # 사람 → [kind, main]
	for f: Dictionary in cfg.get("favors", []):
		var at := favor_state(f)
		if at == "":
			continue
		var who := str(f["giver"]) if at == "new" else str(f["end"])
		if not kinds.has(who) or MARK_RANK[at] > MARK_RANK[kinds[who][0]]:   # 한 사람에게 둘이면 더 급한 것
			kinds[who] = [at, false]
	if cur != "":
		var o := offer()
		var end := str((cfg["quests"][cur] as Dictionary).get("end", ""))
		if not o.is_empty():
			kinds[str(o["who"])] = ["new", true]
		elif end != "":
			var st := step_now()
			kinds[end] = ["ready" if str(st["kind"]) == "scene" and str(st["target"]) == end else "doing", true]
	var out: Array[Dictionary] = []
	for it in w.inter.items:
		if str(it["what"]) == "npc" and kinds.has(str(it["talk"])) and not bool(it.get("away", false)):
			var k: Array = kinds[str(it["talk"])]
			out.append({"who": str(it["talk"]), "pos": it["pos"], "kind": k[0], "main": k[1]})
	return out


## 지도에 그릴 것(표시·할 일 자리·부탁 자리)을 MARK_SEC마다만 다시 셈한다 — 작은 지도가 매 장 물어 매 장 1~3ms가 들었다(g1.3.423).
const MARK_SEC := 0.2
var _shown := {}
var _shown_at := -1.0

func shown() -> Dictionary:
	if _shown.is_empty() or _shown["map"] != w.map.id or w.time < _shown_at or w.time - _shown_at >= MARK_SEC:
		_shown_at = w.time
		_shown = {"map": w.map.id, "goal": target_pos(), "marks": marks(), "favors": favor_spots()}
	return _shown


# ------------------------------------------------------------------ 부탁(메인과 나란히)

const MARK_RANK := {"doing": 0, "new": 1, "ready": 2}

## 부탁 하나가 어디까지 왔나: "" 아직 없거나 끝남 · new 아직 안 맡음 · doing 하는 중 · ready 돌아가면 끝.
func favor_state(f: Dictionary) -> String:
	if w.flags.has(str(f["flag"])) or not NpcTalk.need_ok(str(f.get("need", "")), w, ""):
		return ""
	if f.has("ready"):   # 떠돌이의 일: 단계 없이 조건 하나
		if str(f["ready"]) != "" and NpcTalk.need_ok(str(f["ready"]), w, ""):
			return "ready"
		return "doing" if w.talk_met.has(str(f["giver"])) else "new"
	var left := 0
	for st: Dictionary in f["steps"]:
		left += 0 if NpcTalk.need_ok(str(st["done"]), w, "") else 1
	if left == 0:
		return "ready"
	var open := w.happened(str(f["open"])) if f.has("open") else w.talk_met.has(str(f["giver"]))
	return "doing" if open or left < (f["steps"] as Array).size() else "new"


## 맡은 부탁 [{title, text, ready}](짐 창 「기록」). text = 지금 할 일 한 줄.
func favor_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: Dictionary in cfg.get("favors", []):
		var at := favor_state(f) if f.has("title") else ""
		if at in ["doing", "ready"]:
			out.append({"title": str(f["title"]), "text": _favor_step(f)["text"], "ready": at == "ready"})
	return out


## 맡은 부탁의 할 일 가운데 지금 지도에 있는 자리(지도 표시). 사람에게 돌아가는 일은 머리 위 표시가 맡는다.
func favor_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for f: Dictionary in cfg.get("favors", []):
		if not f.has("title") or favor_state(f) != "doing":
			continue
		var st := _favor_step(f)
		if str(st["map"]) == w.map.id:
			out.append(spot(aim_of(st)))
	return out


## 할 일이 가리킬 자리 이름. 여러 개를 다 해야 하는 일(열쇠 "a&b&c")은 아직 안 한 것 가운데 첫째 — 이미 부순 돌을 계속 가리키지 않게.
func aim_of(st: Dictionary) -> String:
	var key := str(st.get("key", str(st.get("done", "")).replace("flag:", "")))   # 부탁의 할 일은 done에 "flag:a&flag:b"로 적는다
	if key.contains("&") and str(st["map"]) == w.map.id:
		for k: String in key.split("&"):
			if not w.flags.has(k) and not w.map.named(k).is_empty():
				return _opener(k)
	return _opener(str(st["target"])) if str(st["map"]) == w.map.id else str(st["target"])


## 아직 손댈 수 없는 것(지키는 무리를 물리쳐야 나오는 빗장·글판)이면, 그것을 여는 쪽을 가리킨다(g1.3.790: 우리 앞에 서도 누를 것이 없는데 무리는 열다섯 걸음 밖에 있었다).
func _opener(id: String) -> String:
	for i in 4:
		if w.map.named(id).has("m"):   # 사람은 자리마다 서는 때가 달라 그대로 가리킨다
			break
		var next := ""
		for k: String in (str(w.map.named(id).get("after", "")) + "&" + str(w.map.named(id).get("need", ""))).split("&", false):   # need = 앞 무리를 막아야 나오는 다음 무리
			if k.begins_with("!") or w.flags.has(k) or k == id:
				continue
			var sc: Dictionary = cfg["scenes"].get(k, {})
			if str(sc.get("map", "")) == w.map.id and NpcTalk.need_ok(str(sc["need"]), w, ""):
				return str(sc["at"])   # 이야기를 들어야 손댈 수 있는 것(줄, 솥)은 말할 사람 쪽(g1.3.808)
			if not w.map.named(k).is_empty():
				next = k
				break
		if next == "":
			break
		id = next
	return id


func _favor_step(f: Dictionary) -> Dictionary:
	for st: Dictionary in f["steps"]:
		if not NpcTalk.need_ok(str(st["done"]), w, ""):
			return st
	return {"text": f["last"], "map": f["map"], "target": f["end"]}


## 야영지에 다녀왔다: 끝난 부탁·메인과 풀어 준 일(settlements solved)마다 later:<조건>을 켠다 → 뒷이야기가 그 자리에서 바로 이어지지 않고 다음에 들렀을 때 나온다.
func on_outing() -> void:
	var over: Array = (w.data.settlements.get("solved", {}) as Dictionary).keys() + (cfg.get("quests", {}) as Dictionary).keys()
	for f: Dictionary in cfg.get("favors", []):
		if f.has("title"):
			over.append(str(f["flag"]))
	for id: String in over:
		if (w.flags.has(id) or done.has(id)) and not w.flags.has("later:" + id):
			w.set_flag("later:" + id)


## 표시가 뜬 사람에게 말을 걸었다(좌클릭·G): 그 사람이 할 말이 있으면 창 대신 그 말을 한다. 하던 말이면 다음 줄로 넘긴다.
func hear(who: String) -> bool:
	if cfg.is_empty():
		return false
	if scene != "":
		if str(cfg["scenes"][scene]["at"]) != who:
			return false
		_line_t = minf(_line_t, w.dt * 0.5)
		return true
	for id: String in cfg["scenes"]:
		var sc: Dictionary = cfg["scenes"][id]
		if str(sc["at"]) == who and not said.has(id) and str(sc["map"]) == w.map.id and NpcTalk.need_ok(str(sc["need"]), w, ""):
			_begin(id)
			return true
	return false


# ------------------------------------------------------------------ 한 칸

func tick() -> void:
	if cfg.is_empty():
		return   # 이야기 자료 없는 판(시험용 작은 자료)
	if _map_id != w.map.id:
		_map_id = w.map.id
		_map_t = 0.0
		_stop_scene()
		_reset_lost()
	_map_t += w.dt
	if _tale():
		if w.tale.lit:   # 등이 꺼진 뒤에는 바닥에 빛길도 흐르지 않는다
			_tick_trail()
		return
	while cur != "" and _is_done(step_now()):
		_finish_step()
	_tick_scene()
	_tick_trail()


func _is_done(st: Dictionary) -> bool:
	match str(st["kind"]):
		"light":
			return w.is_lamp_lit(str(st["target"]), str(st["map"]))
		"flag":
			return w.flags.has(str(st["flag"]))
		"scene":
			if _missed(str(st["scene"])):   # 만날 사람보다 앞일을 먼저 끝냈다: 다시는 안 나올 말을 기다리지 않는다(g1.3.809)
				_close(str(st["scene"]))
			return said.has(str(st["scene"]))
		"happened":
			return w.happened(str(st["key"]), str(st["map"]))
		"reach":
			return w.visited.has(str(st["map"]))
		"read":
			return w.records_read.has(str(st["map"]) + "/" + str(st["target"]))
	return false


## 이제는 나올 수 없는 장면인가: 조건의 "!flag:X"가 이미 켜졌다(한 번 켜진 조건은 꺼지지 않는다).
func _missed(id: String) -> bool:
	if said.has(id) or scene == id:
		return false
	for part: String in str(cfg["scenes"][id]["need"]).split("&", false):
		if part.begins_with("!flag:") and w.happened(part.substr(6)):
			return true
	return false


## 「그날의 조각」 여덟 칸(q_m04 뒤 기록 창에 보임): [{title, text, got}]. 아직 안 열렸으면 빈 목록.
func frags() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f: Dictionary = cfg.get("frags", {})
	if f.is_empty() or not w.flags.has(str(f["open"])):
		return out
	for i in int(f["count"]):
		var have: Array = f["list"]
		var fr: Dictionary = have[i] if i < have.size() else {}
		var got := not fr.is_empty() and w.flags.has(str(fr["flag"]))
		out.append({"title": str(fr["title"]) if got else "빈칸", "text": str(fr["text"]) if got else str(f["blank"]), "got": got})
	return out


func _finish_step() -> void:
	var id := cur
	var st := step_now()
	step += 1
	w.set_flag("%s.%d" % [id, step])
	if bool(st.get("pay", false)):
		_pay(id)
	if step >= (cfg["quests"][id]["steps"] as Array).size():
		done[id] = true
		w.set_flag(id)
		w.events.push(&"quest_done", {"id": id, "title": str(cfg["quests"][id]["title"])})
		_next()
	else:
		w.events.push(&"quest_step", {"id": id, "step": step, "text": todo()})
	_reset_lost()
	_trail_in = 0.8


func _next() -> void:
	cur = ""
	step = 0
	for id: String in cfg.get("order", []):
		if not done.has(id):
			cur = id
			return


func _pay(id: String) -> void:
	var q: Dictionary = cfg["quests"][id]
	var sh := int(q.get("shards", 0))
	w.player.growth.add_shards(sh)
	w.events.push(&"quest_paid", {"id": id, "title": str(q["title"]), "xp": int(q.get("xp", 0)), "shards": sh, "pos": w.player.pos})
	if bool(q.get("gift", false)):
		w.sera_gift()
	if int(q.get("arms", 0)) > 0:
		w.loot.give_weapon(w, int(q["arms"]))
	w.gain_xp(float(q.get("xp", 0.0)))


# ------------------------------------------------------------------ 걸으며 듣는 말

## 둘레가 조용한가: 나를 쫓거나 때리는 적이 quiet_r 안에 없음.
func quiet() -> bool:
	var r := float(cfg["line"]["quiet_r"])
	for e in w.active:
		if e.alive and not e.state in [Enemy.State.IDLE, Enemy.State.RETURN, Enemy.State.DEAD] \
				and e.pos.distance_squared_to(w.player.pos) < r * r:
			return false
	return w.player.act != Player.Act.DOWN


func _tick_scene() -> void:
	if scene == "":
		_rest = maxf(0.0, _rest - w.dt)
		if _map_t >= START_WAIT and w.talking == "" and quiet():
			_try_start()
		return
	var sc: Dictionary = cfg["scenes"][scene]
	if _line_t > 0.0:
		_line_t -= w.dt
		if _line_t <= 0.0:
			w.events.push(&"quest_line_end", {"scene": scene})
			_gap = float(cfg["line"]["gap"])
		return
	_gap -= w.dt
	var lines := _lines
	var far := w.player.pos.distance_to(spot(str(sc["at"]))) > float(sc["fold"])
	if line_i + 1 >= lines.size() or far or not NpcTalk.need_ok(str(sc["need"]), w, ""):
		_end_scene()
		return
	if _gap > 0.0 or w.talking != "" or not quiet():
		return
	line_i += 1
	_say(lines[line_i])


func _try_start() -> void:
	for id: String in cfg["scenes"]:
		var sc: Dictionary = cfg["scenes"][id]
		if said.has(id) or str(sc["map"]) != w.map.id:
			continue
		# 거리부터 잰다(g1.3.423): 이 자리는 매 칸 도는데, 조건 읽기(need_ok)를 장면마다 다 하던 것이 한 칸의 절반이었다
		var d := w.player.pos.distance_to(spot(str(sc["at"])))
		if d > float(sc["r"]) and not (sc.has("drop") and d > float(sc["drop"])):
			continue
		if not NpcTalk.need_ok(str(sc["need"]), w, ""):
			continue
		if _rest > 0.0 and str(sc["quest"]) != _last_quest:
			continue
		if not (cfg["quests"] as Dictionary).has(str(sc["quest"])) and _absent(str(sc["at"])):
			continue   # 부탁은 언제든 이어지므로 그 사람이 자리를 비웠을 수 있다
		if d <= float(sc["r"]):
			_begin(id)
			return
		if sc.has("drop") and d > float(sc["drop"]):
			_close(id)   # 못 듣고 떠났다 → 뒤에 이어질 일(사람들이 야영지로 감)이 막히지 않게


func _absent(who: String) -> bool:
	var found := false
	for it: Dictionary in w.inter.items:   # 때마다 다른 자리에 서는 사람은 여럿으로 적혀 있다: 하나라도 와 있으면 있는 것
		if str(it["id"]) == "npc:" + who:
			if not bool(it.get("away", false)):
				return false
			found = true
	return found


func _begin(id: String) -> void:
	_lines = lines_of(id)
	if _lines.is_empty():
		_close(id)
		return
	scene = id
	line_i = 0
	_say(_lines[0])


## 그 장면에서 지금 할 말(셋째 칸 = 조건: 아직 야영지에 없는 사람의 말은 뺀다).
func lines_of(id: String) -> Array:
	return (cfg["scenes"][id]["lines"] as Array).filter(func(ln: Array) -> bool:
		return ln.size() < 3 or NpcTalk.need_ok(str(ln[2]), w, ""))


## 프롤로그의 이야기가 도는 동안은 메인 이야기가 비켜 선다(g1.3.366).
func _tale() -> bool:
	return w.tale != null and w.tale.running()


## 말 한 줄이 떠 있는 시간(초): 글자 수대로.
func line_time(text: String) -> float:
	var c: Dictionary = cfg["line"]
	return clampf(float(c["base"]) + float(c["per_char"]) * float(text.length()), float(c["min"]), float(c["max"]))


func _say(ln: Array) -> void:
	_line_t = line_time(str(ln[1]))
	w.events.push(&"quest_line", {"scene": scene, "who": str(ln[0]), "name": name_of(str(ln[0])), "text": str(ln[1]), "time": _line_t})


func name_of(who: String) -> String:
	return called(who, str((cfg["names"] as Dictionary).get(who, "")))


## 이야기를 지나며 이름을 얻은 사람(quests.json renamed: {사람: {on 조건, name}}). 아직이면 was 그대로.
func called(who: String, was: String) -> String:
	var r: Dictionary = (cfg.get("renamed", {}) as Dictionary).get(who, {})
	return str(r["name"]) if not r.is_empty() and w.flags.has(str(r["on"])) else was


func _end_scene() -> void:
	var id := scene
	_stop_scene()
	_close(id)
	_rest = QUEST_REST
	_last_quest = str(cfg["scenes"][id]["quest"])
	if bool((cfg["scenes"][id] as Dictionary).get("trail", false)):
		_trail_in = 0.1


func _stop_scene() -> void:
	if scene != "" and _line_t > 0.0:
		w.events.push(&"quest_line_end", {"scene": scene})
	scene = ""
	line_i = -1
	_line_t = 0.0
	_gap = 0.0


func _close(id: String) -> void:
	said[id] = true
	w.set_flag(str((cfg["scenes"][id] as Dictionary).get("set", "")))


# ------------------------------------------------------------------ 빛길

func _reset_lost() -> void:
	_best = INF
	_lost_t = 0.0


func _tick_trail() -> void:
	var to := target_pos()
	if to == Vector2.INF:
		return
	if _trail_in >= 0.0:
		_trail_in -= w.dt
		if _trail_in < 0.0 and scene != "":
			_trail_in = 0.3   # 말이 끝난 뒤에 흐른다
		elif _trail_in < 0.0:
			_flow(to)
		return
	if scene != "" or w.talking != "" or not quiet():
		return
	var c: Dictionary = cfg["trail"]
	var d := w.player.pos.distance_to(to)
	if d < _best - float(c["lost_step"]):
		_best = d
		_lost_t = 0.0
		return
	_lost_t += w.dt
	if _lost_t >= float(c["lost_s"]):
		_lost_t = float(c["lost_s"]) - float(c["again_s"])
		_flow(to)


## 가까운 켜진 등불(없으면 내 발밑)에서 할 일 자리 쪽으로 length m.
func _flow(to: Vector2) -> void:
	var p := w.player.pos
	var from := p
	for mk in w.map.markers_of("lamp"):
		if w.is_lamp_lit(str(mk["id"])) and MapDef.marker_pos(mk).distance_to(p) < 9.0:
			from = w.nav.nearest_walkable(MapDef.marker_pos(mk), 2.0)
	if from == Vector2.INF or from.distance_to(to) < 6.0:
		return
	var goal := w.nav.nearest_walkable(to, 3.0)
	if goal == Vector2.INF:
		return
	var path := cut_path(from, w.nav.find_path(from, goal, float(cfg["trail"]["length"]) + 20.0), float(cfg["trail"]["length"]))
	if path.size() >= 2:
		w.events.push(&"light_trail", {"path": path, "time": float(cfg["trail"]["time"])})


static func cut_path(from: Vector2, path: PackedVector2Array, length: float) -> PackedVector2Array:
	var out := PackedVector2Array([from])
	var left := length
	for q in path:
		var a := out[out.size() - 1]
		var d := a.distance_to(q)
		if d < 0.01:
			continue
		if d >= left:
			out.append(a.lerp(q, left / d))
			break
		out.append(q)
		left -= d
	return out


# ------------------------------------------------------------------ 저장

func save_state() -> Dictionary:
	return {"done": done.keys(), "cur": cur, "step": step, "said": said.keys()}


func load_state(d: Dictionary) -> void:
	for k: Variant in d.get("done", []):
		done[str(k)] = true
	for k: Variant in d.get("said", []):
		said[str(k)] = true
	if d.is_empty():
		_catch_up()
	else:
		_skip_new(d)
	_next()
	if cur != "" and cur == str(d.get("cur", "")):
		step = clampi(int(d.get("step", 0)), 0, (cfg["quests"][cur]["steps"] as Array).size() - 1)
	if step == 0:
		return
	_trail_in = 1.5


## 그 사이에 새로 끼워 넣은 퀘스트(g1.3.353 q_m02b): 뒤의 이야기를 이미 시작한 저장은 되돌려 보내지 않는다. 말도 보상도 없이 지나간 것으로
## 치고, 장면이 켜는 조건은 켜지 않는다(못 만난 사람이 갑자기 가 있지 않게).
func _skip_new(d: Dictionary) -> void:
	var later := false
	var ids: Array = (cfg.get("order", []) as Array).duplicate()
	ids.reverse()
	for id: String in ids:
		if done.has(id):
			later = true
		elif later:
			_mark_done(id, false)
		elif id == str(d.get("cur", "")):
			var o: Dictionary = (cfg["quests"][id] as Dictionary).get("offer", {})
			later = int(d.get("step", 0)) > 0 or said.has(str(o.get("scene", "")))


func _mark_done(id: String, with_sets: bool) -> void:
	done[id] = true
	w.flags[id] = true
	for i in (cfg["quests"][id]["steps"] as Array).size():
		w.flags["%s.%d" % [id, i + 1]] = true
	for sid: String in cfg["scenes"]:
		var sc: Dictionary = cfg["scenes"][sid]
		if str(sc["quest"]) == id:
			said[sid] = true
			if with_sets and sc.has("set"):
				w.flags[str(sc["set"])] = true


## 이야기가 없던 판의 저장: 이미 해 버린 퀘스트는 말도 보상도 없이 끝난 것으로 친다.
func _catch_up() -> void:
	for id: String in cfg.get("order", []):
		var steps: Array = cfg["quests"][id]["steps"]
		for st: Dictionary in steps:
			if str(st["kind"]) != "scene" and not _is_done(st):
				return
		_mark_done(id, true)


# ------------------------------------------------------------------ 데이터 검사(GameData가 부름)

## places = 할 일·사람의 자리가 정말 그 지도에 있는지까지 본다. 지도를 65장 열어야 해서(메모리 0.5GB) 시험(test_quests)만 켠다.
## 켤 때마다 다 열던 탓에 게임이 켜질 때 읽는 자료가 218MB → 697MB로 불었다(g1.3.698).
static func check(cfg: Dictionary, data: GameData, places := false) -> PackedStringArray:
	var bad: PackedStringArray = []
	var quests: Dictionary = cfg.get("quests", {})
	var scenes: Dictionary = cfg.get("scenes", {})
	for id: Variant in cfg.get("order", []):
		if not quests.has(id):
			bad.append("quests.order: 없는 퀘스트 '%s'" % id)
	for id: String in quests:
		var steps: Array = quests[id].get("steps", [])
		var pays := 0
		if steps.is_empty():
			bad.append("quests.%s: 단계 없음" % id)
		for st: Dictionary in steps:
			var at := "quests.%s '%s'" % [id, st.get("text", "")]
			pays += 1 if bool(st.get("pay", false)) else 0
			if not str(st.get("kind", "")) in KINDS:
				bad.append(at + ": 모르는 단계 종류")
			if str(st.get("text", "")) == "" or str(st["text"]).length() > int(cfg.get("todo_max", 18)):
				bad.append(at + ": 할 일은 1~%d자" % int(cfg.get("todo_max", 18)))
			if str(st.get("kind", "")) == "scene" and not scenes.has(str(st.get("scene", ""))):
				bad.append(at + ": 없는 장면")
			if str(st.get("kind", "")) == "flag" and str(st.get("flag", "")) == "":
				bad.append(at + ": 조건 필요")
			if str(st.get("kind", "")) == "happened" and str(st.get("key", "")) == "":
				bad.append(at + ": 일(key) 필요")
			if not _on_map(data, places, str(st.get("map", "")), str(st.get("target", ""))):
				bad.append(at + ": 지도에 없는 자리 '%s'" % st.get("target", ""))
		var o: Dictionary = quests[id].get("offer", {})
		var sc_o: Dictionary = scenes.get(str(o.get("scene", "")), {})   # who = 사람, 또는 그 장면 지도의 표식(사람 없이 혼자 시작하는 이야기)
		if not o.is_empty() and (sc_o.is_empty() or not (data.npcs.has(str(o.get("who", ""))) or _on_map(data, places, str(sc_o.get("map", "")), str(o.get("who", ""))))):
			bad.append("quests.%s.offer: 없는 사람·장면" % id)
		if pays != 1:
			bad.append("quests.%s: 보상 자리(pay)는 하나" % id)
	var favors := {}
	for f: Dictionary in cfg.get("favors", []):
		var fat := "quests.favors.%s" % f.get("flag", "")
		favors[str(f.get("flag", ""))] = true
		bad.append_array(NpcTalk._check_need(str(f.get("need", "")), fat))
		if f.has("title"):
			if not _on_map(data, places, str(f.get("map", "")), str(f.get("end", ""))):
				bad.append(fat + ": 끝나는 사람이 그 지도에 없음")
			for st: Dictionary in (f["steps"] as Array) + [{"text": f.get("last", ""), "map": f["map"], "target": f["end"]}]:
				bad.append_array(NpcTalk._check_need(str(st.get("done", "")), fat))
				if str(st["text"]) == "" or str(st["text"]).length() > int(cfg.get("todo_max", 18)):
					bad.append(fat + " '%s': 할 일은 1~%d자" % [st["text"], int(cfg.get("todo_max", 18))])
				if not _on_map(data, places, str(st["map"]), str(st["target"])):
					bad.append(fat + " '%s': 지도에 없는 자리" % st["text"])
		if not data.npcs.has(str(f.get("giver", ""))) or not data.npcs.has(str(f.get("end", ""))):
			bad.append("quests.favors.%s: 없는 사람" % f.get("flag", ""))
		bad.append_array(NpcTalk._check_need(str(f.get("ready", "")), "quests.favors.%s" % f.get("flag", "")))
	for sid: String in scenes:
		var sc: Dictionary = scenes[sid]
		var at := "quests.scenes.%s" % sid
		if str(sc.get("quest", "")) == CLASS_SCENE:
			if not "class:" in str(sc.get("need", "")):
				bad.append(at + ": 직업 장면에는 class: 조건 필요")
		elif not quests.has(str(sc.get("quest", ""))) and not favors.has(str(sc.get("quest", ""))):
			bad.append(at + ": 퀘스트 필요")
		bad.append_array(NpcTalk._check_need(str(sc.get("need", "")), at))
		if not _on_map(data, places, str(sc.get("map", "")), str(sc.get("at", ""))):
			bad.append(at + ": 지도에 없는 자리 '%s'" % sc.get("at", ""))
		if float(sc.get("fold", 0.0)) <= float(sc.get("r", 0.0)):
			bad.append(at + ": fold는 r보다 커야 함")
		for ln: Array in sc.get("lines", []):
			if ln.size() == 3:
				bad.append_array(NpcTalk._check_need(str(ln[2]), at))
			if not ln.size() in [2, 3] or (str(ln[0]) != "-" and not (cfg.get("names", {}) as Dictionary).has(str(ln[0]))):
				bad.append(at + ": 말하는 사람 이름 없음 '%s'" % str(ln))
			elif str(ln[1]).length() > int(cfg.get("text_max", 130)):
				bad.append(at + ": 말이 너무 김(%d자)" % str(ln[1]).length())
	return bad


static func _on_map(data: GameData, places: bool, map_id: String, id: String) -> bool:
	return FileAccess.file_exists(GameData.MAP_DIR.path_join(map_id + ".json")) and (not places or place_of(data.map(map_id), id) != Vector2.INF)
