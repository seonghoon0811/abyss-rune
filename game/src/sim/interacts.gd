class_name Interacts
extends RefCounted
## 탐험 상호작용(g1.3.126, 6단계 월드 설계안 v2 7장 · 성훈 님 12-21 「보물상자만 냅다 박아두지 말고 궤짝·부서진 더미에서
## 줍거나, 룬비석을 건드리는 등 여러 상호작용·획득·연계가 되는 오브젝트로」).
## 예전 = 보상 표식(정예 상자·룬 제단·네임드·보스)마다 같은 보물상자 모델 하나. 이제:
##  - 손으로 하는 것(G 또는 좌클릭): 보물 그릇(cache, 곳마다 모양이 다름) · 주검·짐 뒤지기(remains) · 꺼진 룬 비석 탁본(stele) · 룬 제단(altar)
##  - 때려서 부수는 것(평타·스킬): 무너질 잔해(rubble → 묻혀 있던 그릇이 드러남) · 사슬 우리(cage → 갇힌 사람이 풀려 야영지로)
##  - 연계: 비석 탁본 수만큼 그 지도 룬 제단 축복이 세짐 · 잔해 밑 숨은 그릇 · 우리에서 풀린 사람이 야영지에 나타남
##  - 지키는 무리가 곁에 살아 있는 그릇은 열리지 않는다(정예·보스 보상)
##  - 사람(npc, NPC 상호작용 기준서 v1): 지도 사람(props m=npc)에 talk 키가 있으면 같은 입력으로 다가가 말을 건다(World.start_talk)
## 항목은 지도 데이터만으로 정해진다(items_of) → 화면(InteractView)과 규칙이 같은 목록을 본다. 상태(열림·부서짐)는 판 안에서 유지.

##  - 문(door, g1.3.178): 반대쪽에서 빗장을 여는 지름길 문·조건 문. 큰 등불(beacon): 밝히면 조건(flag)이 켜진다
const HAND := ["cache", "remains", "stele", "altar", "door", "beacon", "herb", "cover", "bell", "horn"]   # bell 묘소의 종 · horn 교대 나팔: 몇 번이고 쓴다
const BREAK := ["rubble", "cage", "post"]   # post 사람을 묶어 둔 사슬 말뚝(장부의 방)
## 보상 표식 → 그릇 모양(곳·세력마다 다름, v2 7-1 15번)
const CACHE_BY_FACTION := {"raiders": "raider_crate", "levy": "raider_crate", "miners": "ore_cart", "vault": "rune_case", "rift": "crystal_pack"}
const CACHE_BY_THEME := {"crypt": "coffin", "tomb": "coffin", "shrine": "traveler_pack", "minster": "traveler_pack", "mine": "ore_cart", "vault": "rune_case", "rift": "crystal_pack"}
const CACHE_NAMES := {
	"raider_crate": "약탈 궤짝", "cart_pile": "부서진 수레 짐", "traveler_pack": "순례자의 짐 꾸러미", "coffin": "덮개가 밀린 석관",
	"ore_cart": "버려진 광차", "rune_case": "룬 공구함", "crystal_pack": "결정에 먹힌 짐", "cellar": "무너진 창고 더미",
}
const ALTAR_LOOK := {"crypt": "altar_crypt", "vault": "altar_vault", "rift": "altar_rift"}

var items: Array[Dictionary] = []    ## 지금 지도의 항목(items_of + 상태)
var done: Dictionary = {}            ## "지도id/항목id" → true(열었음·부서짐·탁본함·축복 받음)
var hits: Dictionary = {}            ## "지도id/항목id" → 맞은 횟수(부수는 것)
var want := -1                       ## 다가가는 중인 항목 번호(-1 = 없음)
var use_i := -1                      ## 손 쓰는 중인 항목 번호
var use_t := -1.0                    ## 손 쓴 시간(-1 = 아님)
var _map_id := ""
var _last_pos := Vector2.INF


## 지도 하나의 상호작용 목록. 표식 type "interact"(build_maps·DungeonGen) + 보상 표식(정예 상자·보스 → 그릇, 룬 제단 → 제단).
static func items_of(map: MapDef) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mk in map.markers:
		var t := str(mk.get("type", ""))
		var at := MapDef.marker_pos(mk)
		if t == "interact":
			var it := {"id": str(mk["id"]), "what": str(mk.get("what", "cache")), "look": str(mk.get("look", "")),
				"name": str(mk.get("name", "")), "pos": at, "yaw": float(mk.get("yaw", 45.0)),
				"title": str(mk.get("title", "")), "text": str(mk.get("text", "")),
				"hidden_by": str(mk.get("hidden_by", "")), "guard": bool(mk.get("guard", false)),
				"grade": str(mk.get("grade", "small")), "flag": str(mk.get("flag", "")), "need": str(mk.get("need", "")),
				"say": str(mk.get("say", "")), "verb": str(mk.get("verb", "")), "lit": str(mk.get("lit", "")), "group": str(mk.get("group", "")), "after": str(mk.get("after", "")),
				"until": str(mk.get("until", "")), "vigil": str(mk.get("vigil", "")), "away": mk.has("after") or mk.has("group"),
				"wide": float(mk.get("wide", 0.0)), "sound": str(mk.get("sound", "")), "dazzle": mk.get("dazzle", [])}   # 몸이 큰 것(거대 화로): 가장자리에서 손이 닿는다
			if mk.has("block"):
				it["block"] = float(mk["block"])   # 종류마다 정한 막힘(beacon = 거대 화로 크기) 대신 이만큼(도관 앞 불판·아이들 방의 등)
			if mk.has("site"):
				it["site"] = int(mk["site"])   # 옮겨 다니는 무리가 그 자리에 있을 때만 있는 것(제자리)
			if it["what"] == "cache" and str(it["look"]) == "":
				it["look"] = _cache_look(map, at)
			if it["what"] == "cache" and str(it["name"]) == "":
				it["name"] = str(CACHE_NAMES.get(it["look"], "짐"))
			out.append(it)
		elif t == "reward":
			var kind := str(mk.get("reward", ""))
			var rid := str(mk["id"])
			match kind:
				"elite_chest", "boss":
					var look := str(mk.get("look", "")) if str(mk.get("look", "")) != "" else _cache_look(map, at)
					var nm := str(mk.get("cache_name", CACHE_NAMES.get(look, "짐")))
					out.append({"id": rid, "what": "cache", "look": look, "name": nm, "pos": at + Vector2(-1.6, -1.6),
						"yaw": 45.0, "title": "", "text": "", "hidden_by": "", "guard": true,
						"grade": "boss" if kind == "boss" else "elite"})
					if kind == "boss" and mk.has("need") and mk.has("flag"):   # 이야기를 마쳐야 서는 보스: 그릇이 싸움 자리 한가운데를 막지 않게 쓰러뜨린 뒤에야 보인다(g1.3.705)
						(out[-1] as Dictionary).merge({"after": str(mk["flag"]), "until": "", "group": "", "away": true})
				"rune_altar":
					out.append({"id": rid, "what": "altar", "look": str(ALTAR_LOOK.get(map.theme, "altar_field")),
						"name": "룬 제단", "pos": MapShape._vec(mk.get("thing_at", mk["at"]), "", PackedStringArray()), "yaw": 45.0, "title": "", "text": "", "hidden_by": "", "guard": false,
						"grade": ""})
				# "named": 이름 있는 적 무리만(상자 없음 — 쓰러뜨리면 경험치·말)
	for dr in map.doors:
		out.append({"id": str(dr["id"]), "what": "door", "look": str(dr["kind"]), "name": str(dr.get("name", "문")),
			"pos": MapDef.marker_pos(dr), "yaw": float(dr.get("yaw", 0.0)), "w": float(dr.get("w", 4.0)), "title": "", "text": "",
			"hidden_by": "", "guard": false, "grade": ""})
	# 말 걸 수 있는 사람(talk 키). 아직 안 온 사람(after)·떠난 사람(until)은 away로 막는다(refresh_people).
	for pr in map.props:
		if str(pr.get("m", "")) != "npc" or str(pr.get("talk", "")) == "":
			continue
		var talk := str(pr["talk"])
		out.append({"id": "npc:" + talk, "what": "npc", "talk": talk, "look": "", "name": str(pr.get("name", "")),
			"pos": MapShape._vec(pr.get("talk_at", pr["at"]), "", PackedStringArray()), "yaw": 0.0, "title": "", "text": "", "hidden_by": "",
			"guard": false, "grade": "", "after": str(pr.get("talk_on", pr.get("after", ""))), "until": str(pr.get("talk_off", pr.get("until", ""))),
			"size": float(pr.get("size", 1.0)), "low": bool(pr.get("low", false)) or str(pr.get("anim", "")).begins_with("sit") or str(pr.get("anim", "")).begins_with("kneel"),
			"away": pr.has("after") or pr.has("group"), "group": str(pr.get("group", ""))})
		if pr.has("walks") and not pr.has("talk_at"):
			out[-1]["legs"] = pr["walks"]
	return out


static func _cache_look(map: MapDef, at: Vector2) -> String:
	if CACHE_BY_THEME.has(map.theme):
		return str(CACHE_BY_THEME[map.theme])
	var z := map.zone_at(at)
	var fac := str(z.get("faction", map.faction)) if not z.is_empty() else map.faction
	if CACHE_BY_FACTION.has(fac):
		return str(CACHE_BY_FACTION[fac])
	return "cart_pile"


## 손으로 하는 것인가(부수는 것이 아니라).
static func is_hand(it: Dictionary) -> bool:
	return str(it["what"]) in HAND


func load_map(w: World) -> void:
	_map_id = w.map.id
	_block_r = w.data.section("interact").get("block_r", {})
	items = items_of(w.map)
	refresh_people(w)
	for it in items:
		if str(it["what"]) == "door" and w.door_open(w.door_by_id(str(it["id"]))):
			done[key_of(it)] = true   # 저장에서 되살린 연 문
		elif str(it.get("flag", "")) != "" and w.flags.has(str(it["flag"])):
			done[key_of(it)] = true   # 이미 가져간 물건·밝힌 불(조건은 저장에 남는다 — 다시 켤 때 또 집히지 않게)
	for it in items:
		_bar(w, it)
	want = -1
	use_i = -1
	use_t = -1.0


## 지금 그 자리에 있나(되찾은 뒤 오는 사람, 우리를 부수면 떠나는 사람, 자리를 옮기는 무리 — MapView.apply_holds와 같은 셈).
func refresh_people(w: World) -> void:
	for it in items:
		if not it.has("group"):
			continue
		var away := not w.shown(it)
		if str(it["group"]) != "" and not away and not it.has("site"):
			if not it.has("pos0"):
				it["pos0"] = it["pos"]
			it["pos"] = (it["pos0"] as Vector2) + w.places.shift_of(str(it["group"]))
		it["away"] = away
		if it.has("legs"):   # 이야기 따라 걸어간 사람: 말 거는 자리와 머리 위 표시도 걸어간 끝으로
			if not it.has("pos0"):
				it["pos0"] = it["pos"]
			it["pos"] = it["pos0"]
			for leg: Dictionary in it["legs"]:
				if not bool(leg.get("gone", false)) and w.happened(str(leg["on"])):
					var end: Array = (leg["path"] as Array)[-1]
					it["pos"] = Vector2(float(end[0]), float(end[1]))
		if it.has("talk"):
			it["name"] = w.quests.called(str(it["talk"]), str(it["name"]))


func key_of(it: Dictionary) -> String:
	return _map_id + "/" + str(it["id"])


func is_done(it: Dictionary) -> bool:
	return done.has(key_of(it))


## 보이고 쓸 수 있는가: 잔해 밑 그릇은 잔해를 부순 뒤에야 드러난다.
func is_open_to_use(it: Dictionary) -> bool:
	if bool(it.get("away", false)):
		return false
	if is_done(it) or bool(it.get("cool", false)):   # cool = 방금 친 종은 잠잠해질 때까지 못 친다
		return false
	var hb := str(it["hidden_by"])
	return hb == "" or done.has(_map_id + "/" + hb)


func index_of(id: String) -> int:
	for i in items.size():
		if str(items[i]["id"]) == id:
			return i
	return -1


## 한 칸 전: 플레이어 명령을 보고 다가가기·손 쓰기를 정한다. 돌려줌 = 플레이어에게 넘길 명령(손 쓰는 중이면 빈 명령).
func pre_tick(w: World, cmd: PlayerCmd) -> PlayerCmd:
	var cfg := w.data.section("interact")
	var p := w.player
	# 좌클릭으로 상호작용을 집었다(커서 아래 적이 없을 때만 — main이 그렇게 채움)
	var asked := -1
	if cmd.attack_pressed and cmd.use_id >= 0 and cmd.target_id < 0:
		asked = cmd.use_id
	elif cmd.pressed(&"interact"):
		asked = cmd.use_id if cmd.use_id >= 0 else _key_pick(w, float(cfg.get("key_r", 3.5)))
		if asked < 0 and not w.kindle.bank(w):
			w.events.push(&"interact_none", {})
	if asked >= 0 and asked == use_i:
		return _tick_use(w, cfg)   # 손을 쓰는 중에 같은 것을 또 누름: 처음부터 다시 하지 않고 이어 간다(빨리 여러 번 누르면 끝내 안 열렸다)
	if asked >= 0 and asked < items.size() and is_open_to_use(items[asked]):
		_request(w, asked)
		var c := cmd.copy()
		c.attack_pressed = false
		c.attack_held = false
		c.presses.erase(&"interact")
		return c if use_i < 0 else PlayerCmd.new()
	# 다른 입력이 오면 그만둔다
	var other := cmd.move_pressed or cmd.attack_pressed or cmd.pressed(&"dash") or cmd.pressed(&"recall")
	for k: StringName in Player.SKILL_KEYS:
		if cmd.pressed(k):
			other = true
	if other or p.act == Player.Act.DOWN:
		w.end_talk("input")
		if use_i >= 0:
			w.events.push(&"interact_cancel", {"id": str(items[use_i]["id"])})
		want = -1
		use_i = -1
		use_t = -1.0
		p.use_anim = ""
		return cmd
	if use_i >= 0:
		return _tick_use(w, cfg)
	if want >= 0:
		return _tick_approach(w, cmd, cfg)
	return cmd


## 다가가기 시작. 이미 손이 닿으면 바로 손을 쓰거나(손으로 하는 것) 그쪽으로 벤다(부수는 것).
func _request(w: World, i: int) -> void:
	var p := w.player
	want = i
	use_i = -1
	use_t = -1.0
	p.attack_target = -1
	var it := items[i]
	var goal := w.nav.nearest_walkable(it["pos"] as Vector2, 3.0)
	if str(it["what"]) in ["npc", "door"] or float(it.get("wide", 0.0)) > 0.0:   # 몸이 큰 것(거대 화로·줄 감개)도 내 쪽 가장자리로
		# 사람은 내 쪽 앞에 선다(사람 칸은 막혀 있어 가장 가까운 걷는 곳이 천막 뒤로 잡히곤 함)
		var to_me := p.pos - (it["pos"] as Vector2)
		var front := (it["pos"] as Vector2) + (to_me.normalized() if to_me.length_squared() > 1e-4 else Vector2.RIGHT) * (1.3 + float(it.get("wide", 0.0)))
		var g2 := w.nav.nearest_walkable(front, 1.5)
		if g2 != Vector2.INF:
			goal = g2
	if goal == Vector2.INF:
		goal = it["pos"]
	if p.pos.distance_to(it["pos"]) > _reach(w, it):
		p.set_path(w.nav.find_path(p.pos, goal))


func _reach(w: World, it: Dictionary) -> float:
	var cfg := w.data.section("interact")
	return float(cfg.get("reach", 1.9)) + float(it.get("wide", 0.0)) + float(it.get("block", cfg.get("block_r", {}).get(str(it["what"]), 0.0)))


func _tick_approach(w: World, cmd: PlayerCmd, _cfg: Dictionary) -> PlayerCmd:
	var p := w.player
	var it := items[want]
	if not is_open_to_use(it):
		want = -1
		return cmd
	if p.pos.distance_to(it["pos"]) > _reach(w, it):
		if p.path.is_empty() and p.act == Player.Act.FREE:
			want = -1   # 갈 길이 없다
			return cmd
		var walk := cmd.copy()
		walk.attack_held = false   # 누른 채로 있어도 가는 길에 허공을 베지 않게
		return walk
	# 닿았다
	var i := want
	want = -1
	p.stop()
	if str(it["what"]) == "vault":   # 룬 금고 상자(12-23 성훈 님: 금고는 대장장이가 아니라 따로) — 말 걸기 창의 보관함 모드로 연다
		p.face_to(it["pos"])
		w.start_talk("vault", it["pos"])
		return cmd
	if str(it["what"]) == "npc":
		p.face_to(it["pos"])
		if w.talking != str(it["talk"]) and w.quests.hear(str(it["talk"])):
			return cmd   # 느낌표·물음표가 뜬 사람: 창보다 할 말이 먼저(g1.3.275)
		w.start_talk(str(it["talk"]), it["pos"])
		return cmd
	var why := ""
	if str(it["what"]) == "door":
		why = w.door_blocked_by(w.door_by_id(str(it["id"])), p.pos)
	elif str(it["what"]) == "horn":
		why = w.watch.blocked(w, str(it["id"]))
	elif str(it.get("need", "")) != "" and not w.flags.has(str(it["need"])):
		why = str(it["say"]) if str(it["say"]) != "" else "아직 쓸 수 없다"
	if why != "":
		w.events.push(&"locked", {"id": str(it["id"]), "text": why})
		return cmd
	if is_hand(it):
		var guard := _guarded(w, it)
		if guard > 0:
			w.events.push(&"interact_guarded", {"id": str(it["id"]), "name": str(it["name"]), "left": guard})
			return cmd
		use_i = i
		use_t = 0.0
		p.face_to(it["pos"])
		p.use_anim = "chest_open" if str(it["what"]) in ["cache", "remains"] else "consume"
		w.events.push(&"interact_start", {"id": str(it["id"]), "what": str(it["what"]), "name": str(it["name"]),
			"time": use_time(w, it)})
		return PlayerCmd.new()
	# 부수는 것(g1.3.166, 성훈 님 지적 3번 「G를 누르면 평타가 나감」): G·좌클릭으로 집으면 칼을 휘두르지 않고
	# 손으로 치우거나 우리 빗장을 비틀어 연다(시간이 걸리고, 움직이면 끊김). 평타·스킬로 때려 부수는 길도 그대로.
	use_i = i
	use_t = 0.0
	p.face_to(it["pos"])
	p.use_anim = "chest_open"
	w.events.push(&"interact_start", {"id": str(it["id"]), "what": str(it["what"]), "name": str(it["name"]),
		"time": use_time(w, it)})
	return PlayerCmd.new()


func use_time(w: World, it: Dictionary) -> float:
	var times: Dictionary = w.data.section("interact").get("time", {})
	return float(times.get(str(it["what"]), 0.8))


func _tick_use(w: World, _cfg: Dictionary) -> PlayerCmd:
	var it := items[use_i]
	use_t += w.dt
	if use_t >= use_time(w, it):
		var i := use_i
		use_i = -1
		use_t = -1.0
		w.player.use_anim = ""
		if is_hand(items[i]):
			_finish(w, i)
		else:
			_break(w, items[i])
	return PlayerCmd.new()


## 그릇 곁(guard_r)에 살아 있는 적 수 — 지키는 무리를 쓰러뜨리기 전엔 열리지 않는다(guard 표식).
func _guarded(w: World, it: Dictionary) -> int:
	if not bool(it.get("guard", false)):
		return 0
	var r := float(w.data.section("interact").get("guard_r", 10.0))
	var n := 0
	for e in w.enemies:
		if e.alive and e.pos.distance_to(it["pos"]) <= r:
			n += 1
	return n


## 손 쓰기를 마쳤다 → 보상·소식.
func _finish(w: World, i: int) -> void:
	var it := items[i]
	var cfg := w.data.section("interact")
	var what := str(it["what"])
	if str(it.get("vigil", "")) != "":
		w.places.start_vigil(str(it["vigil"]), it["pos"])   # 불을 붙였다 → 살아날 때까지 지킨다(끝까지 지켜야 조건이 켜짐)
		return
	if what == "bell":   # 몇 번이고 칠 수 있다
		w.bells.strike(w, str(it["id"]))
		return
	if what == "horn":
		w.watch.blow(w, str(it["id"]), it["pos"])
		return
	done[key_of(it)] = true
	var rw: Dictionary = (cfg.get("reward", {}) as Dictionary).get(what, {})
	if what == "cache":
		rw = (cfg.get("reward", {}) as Dictionary).get("cache_" + str(it.get("grade", "small")), rw)
	if what == "door":
		w.open_door(str(it["id"]))
		return
	w.set_flag(str(it.get("flag", "")))
	if what in RecordBook.KINDS and str(it["text"]) != "":
		w.texts_read[key_of(it)] = true
	var ev := {"id": str(it["id"]), "what": what, "lit": str(it.get("lit", "")), "look": str(it["look"]), "name": str(it["name"]), "pos": it["pos"],
		"title": str(it["title"]), "text": str(it["text"]), "place": w.map.name, "sound": str(it.get("sound", ""))}
	var dz: Array = it.get("dazzle", [])
	if not dz.is_empty():   # 꺼진 룬 창에 불이 들어왔다: [반지름, 초] 안의 적이 눈이 부셔 멈춘다
		for e in w.enemies:
			if e.alive and e.pos.distance_to(it["pos"]) <= float(dz[0]) and e.manner == null:
				e.daze("window", float(dz[1]))
	var gain := float(rw.get("xp", 0.0))
	var fl := int(rw.get("flask", 0))
	if fl > 0:
		var lit := w.player.add_light(fl * w.player.light_sip)
		ev["flask"] = 1 if lit > 0.0 else 0
		if lit > 0.0:
			w.events.push(&"light_gain", {"pos": it["pos"], "amount": lit, "rank": "named"})
	if float(rw.get("rune", 0.0)) > 0.0:
		w.player.add_rune(float(rw["rune"]))
	if what == "stele":
		ev["rubbings"] = rubbings(w.map.id)
		ev["altars"] = _altars_left(w)
	if what == "altar":
		var ab: Dictionary = cfg.get("altar", {})
		var n := rubbings(w.map.id)
		var amount := minf(float(ab.get("dmg", 0.1)) + float(ab.get("per_stele", 0.05)) * n, float(ab.get("max", 0.3)))
		w.player.buff_t = maxf(w.player.buff_t, float(ab.get("time", 60.0)))
		w.player.buff_dmg = maxf(w.player.buff_dmg if w.player.buff_t > 0.0 else 0.0, amount)
		ev["buff"] = amount
		ev["buff_time"] = float(ab.get("time", 60.0))
		ev["rubbings"] = n
	_give_xp(w, gain, ev)
	w.events.push(&"interact_done", ev)
	if what == "stele" or what == "altar":   # 정해진 비석·제단에 새겨진 룬 글자(g1.3.180, runes.json letters.*.get)
		w.letter_found(what, {"id": str(it["id"])})
	if what == "cache":   # 그릇 = 장비 확정(장비 기준서 v1 7장)
		w.loot.drop_cache(w, "cache_" + str(it.get("grade", "small")), it["pos"])


func _give_xp(w: World, gain: float, ev: Dictionary) -> void:
	if gain <= 0.0:
		return
	ev["xp"] = gain
	w.gain_xp(gain)   # 성장 v2: 레벨이 오르면 World가 level_up 사건(단련 점·열린 칸)을 낸다


## 이 지도에서 뜬 탁본 수(룬 제단 축복이 이만큼 세짐 — 연계).
func rubbings(map_id: String) -> int:
	var n := 0
	for k: String in done:
		if k.begins_with(map_id + "/"):
			var id := k.substr(map_id.length() + 1)
			var i := index_of(id) if map_id == _map_id else -1
			if i >= 0 and str(items[i]["what"]) == "stele":
				n += 1
	return n


func _altars_left(w: World) -> int:
	var n := 0
	for it in items:
		if str(it["what"]) == "altar" and not done.has(w.map.id + "/" + str(it["id"])):
			n += 1
	return n


## G 키가 고르는 것: 가장 가까운 것. 다만 그게 사람이고 지금 할 일의 물건도 손 닿는 데 있으면 할 일이 먼저다
## (감개 곁에 선 테반에게 말이 걸려 줄을 못 감던 것).
func _key_pick(w: World, r: float) -> int:
	var i := nearest(w.player.pos, r)
	if i < 0 or str(items[i]["what"]) != "npc":
		return i
	var spots := w.quests.favor_spots()
	spots.append(w.quests.target_pos())
	for k in items.size():
		var at: Vector2 = items[k]["pos"]
		if str(items[k]["what"]) == "npc" or not is_open_to_use(items[k]) or w.player.pos.distance_to(at) - _edge(items[k]) > r:
			continue
		for q: Vector2 in spots:
			if q.distance_to(at) < 0.6:
				return k
	return i


## 플레이어 둘레 r 안에서 쓸 수 있는 가장 가까운 항목(G 키).
var _block_r: Dictionary = {}


func _edge(it: Dictionary) -> float:
	return float(it.get("block", _block_r.get(str(it["what"]), 0.0))) + float(it.get("wide", 0.0))


func nearest(p: Vector2, r: float) -> int:
	var best := -1
	var bd := r
	for i in items.size():
		var it := items[i]
		if not is_open_to_use(it):
			continue
		# 가운데가 아니라 몸 가장자리까지(큰 지붕 더미 앞에 붙어 서도 가운데는 3.5m 넘게 멀었다 — 지적 7번)
		var d := p.distance_to(it["pos"]) - _edge(it)
		if d <= bd:
			bd = d
			best = i
	return best


## 부수기 전의 잔해·우리는 길 찾기에서도 막힌 자리다(12-24). 밀어내기만 하면 길이 그 속으로 나서, 옆 물건과의 틈에 끼어 제자리걸음했다(수도원 부엌, 적 잡는 봇이 찾음).
func _bar(w: World, it: Dictionary) -> void:
	if str(it["what"]) in BREAK:
		w.nav.set_gate("bar_" + str(it["id"]), MapShape.make_circle(it["pos"], float(_block_r.get(str(it["what"]), 0.8)) + BAR_MORE, "prop", 1.0), not is_done(it))


const BAR_MORE := 0.12   ## 길이 밀어내는 테두리를 스치지 않을 만큼 더


## 한 칸 뒤: 부수는 것·그릇에 몸이 파고들지 않게 밀어낸다.
func post_tick(w: World) -> void:
	refresh_people(w)
	if w.talking != "":
		var far := float(w.data.section("interact").get("talk_far", 6.0))
		if w.player.pos.distance_squared_to(w.talk_pos) > far * far:
			w.end_talk("far")
	var br: Dictionary = w.data.section("interact").get("block_r", {})
	var p := w.player
	for it in items:
		var r := float(it.get("block", br.get(str(it["what"]), 0.0)))
		if r <= 0.0 or bool(it.get("away", false)) or (str(it["what"]) in BREAK and is_done(it)) or not is_open_to_use(it) and str(it["hidden_by"]) != "":
			continue   # away = 아직 오지 않은(떠난) 사람. 안 보이는데 몸만 막아 야영지에서 제자리에 섰다
		var d := p.pos - (it["pos"] as Vector2)
		var need := r + p.radius
		if d.length_squared() < need * need and d.length_squared() > 1e-6:
			var n := d.normalized()
			var np := (it["pos"] as Vector2) + n * need
			# 길 찾기는 사람·비석을 모른다: 정면으로 닿으면 밀리기만 해 제자리걸음이라, 가던 쪽으로 둘레를 따라 비켜 돈다
			if p.has_target:
				var turn := (need - d.length()) / need * (1.0 if n.cross(p.path[0] - (it["pos"] as Vector2)) >= 0.0 else -1.0)
				var side := (it["pos"] as Vector2) + n.rotated(turn) * need
				if w.nav.walkable(side):
					np = side
			if w.nav.walkable(np):
				p.pos = np


## 평타·스킬 판정이 부수는 것에 닿았나. shape = "cone"(origin·dir·reach·half) 또는 "seg"(a·b·reach).
func strike(w: World, shape: String, origin: Vector2, dir: Vector2, a: Vector2, b: Vector2, reach: float, half: float, power: int) -> void:
	var cfg := w.data.section("interact")
	var need: Dictionary = cfg.get("break_hits", {})
	var br: Dictionary = cfg.get("block_r", {})
	for it in items:
		var what := str(it["what"])
		if not (what in BREAK) or is_done(it):
			continue
		var pos: Vector2 = it["pos"]
		var rr := float(br.get(what, 0.8))
		var touched := false
		if shape == "cone":
			var d := pos - origin
			if d.length() - rr <= reach and (d.length_squared() < 0.04 or absf(angle_difference(dir.angle(), d.angle())) <= half + atan2(rr, maxf(d.length(), 0.01))):
				touched = true
		else:
			var q := Geometry2D.get_closest_point_to_segment(pos, a, b)
			touched = pos.distance_to(q) - rr <= reach
		if not touched:
			continue
		var k := key_of(it)
		hits[k] = int(hits.get(k, 0)) + power
		var total := int(need.get(what, 3))
		w.events.push(&"interact_hit", {"id": str(it["id"]), "what": what, "pos": pos, "left": maxi(total - int(hits[k]), 0)})
		if int(hits[k]) >= total:
			_break(w, it)


func _break(w: World, it: Dictionary) -> void:
	var cfg := w.data.section("interact")
	var what := str(it["what"])
	done[key_of(it)] = true
	_bar(w, it)
	var ev := {"id": str(it["id"]), "what": what, "look": str(it["look"]), "name": str(it["name"]), "pos": it["pos"],
		"title": str(it["title"]), "text": str(it["text"]), "place": w.map.name}
	if what == "cage":
		# 갇힌 사람이 풀려 야영지로 간다 → 거점 해방과 같은 자리(freed)에 적어 야영지 사람이 나타난다(map_view after)
		w.freed[w.map.id + "/" + str(it["id"])] = true
	var reveals: Array[String] = []
	for o in items:
		if str(o["hidden_by"]) == str(it["id"]):
			reveals.append(str(o["id"]))
	ev["reveals"] = reveals
	var rw: Dictionary = (cfg.get("reward", {}) as Dictionary).get(what, {})
	_give_xp(w, float(rw.get("xp", 0.0)), ev)
	w.events.push(&"interact_broken", ev)
	if what == "post":
		w.recount_wards()
	w.set_flag(str(it.get("flag", "")))   # 부순 자리에 걸린 조건(무너진 셋째 갱도 어귀)
	w._apply_gates()   # 우리는 조건 없이 freed에만 남기도 한다


## 저장·되돌리기 없는 시험용: 바로 마친 것으로.
func finish_for_test(w: World, id: String) -> void:
	var i := index_of(id)
	if i >= 0:
		if is_hand(items[i]):
			_finish(w, i)
		else:
			_break(w, items[i])
