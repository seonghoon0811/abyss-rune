class_name PrologueTale
extends RefCounted
## 프롤로그 「수레와 사람들」(g1.3.463, 성훈 님 12-23 「수레랑 사람들 찾고 데려오는걸로 시작하자」). 화면을 모른다. 말·자리 = data/prologue.json.
##  - 서쪽 장(Prologue.ON이 켜진 동안): 값을 정하고 길동무 넷과 나서서, 끌려간 사람 셋과 수레를 되찾아 야영지까지 데려온다. 게임은 멈추지 않는다.
##    수레를 지키는 병사를 다 쓰러뜨리기 전에는(HELD) 다음 장으로 넘어가지 않는다.
##    먼저 달려가면 앞 장면을 접고(말은 건너뛰고 일어난 일만 남김) 다음 장면으로 간다.
##  - 야영지 장: 서쪽 문 앞에서 쓰러지고(WAKE) 세라의 불가에서 깨어난다. 쓰러져 있는 몇 초만 조작이 멈추고, 누르면 다음 말로 넘어간다.
##    걸어오는 도중이나 쓰러진 사이에 껐다 켜면 불가에서 깨어나는 데부터 잇는다.
##  - 끝난 장면은 조건 「pro:<장면>」으로 남는다. 프롤로그를 안 겪은 저장에는 아무 조건도 없어 이 규칙이 돌지 않는다.

const WAKE := "pro_wake"        ## 야영지 장에 닿았고 아직 불가에서 깨어나지 않음(Prologue.finish가 켬)
const GATE_R := 4.0
const FAR := 30.0               ## 길동무가 이보다 처지면 곁으로 옮긴다(m)
const REST_R := 14.0            ## 이 안에서 시작하면 길동무는 불가에 앉고 선 채 기다린다
const REST_GO := 3.0             ## 내가 이만큼 걸어 나가야 하나씩 일어나 따라온다(m, 0.5초 간격)
const HOLD_BACK := 5.0          ## 싸우는 동안 가장 가까운 적과 두는 거리
const STAY := 5.0               ## 내가 멈춰 서 있으면 길동무는 이 안에서 제 선 데 멈춘다(m)
const WALK := 1.9               ## 모일 때 걸음(m/s). 뛰는 것은 내가 뛰어갈 때뿐
const HITCH := 2.7             ## 수레 채: 끄는 사람과 수레 가운데 사이(m)
const TOW := 4.8               ## 수레 끄는 사람의 걸음(m/s). 10m 넘게 처지면 더 빨리
const HELD := "pro:cart"       ## 수레를 되찾았다
const MARCH_BEFORE := 15.0      ## 지나가는 군대: 화면 가운데에서 이만큼 앞에서 들어와
const TROD_ASIDE := 2.4         ## 밟힌 흙길(폭 8m) 안에서 옆으로 비켜 걷는 끝
const MARCH_AFTER := 34.0       ## 이만큼 지나가서 사라진다
const GAIN := 3.2               ## 걸음이 빨라지는 정도(m/s²): 걷다가 뛴다
const APART := 1.6             ## 길동무끼리·나와 벌리는 거리(m)

var w: World
var cfg: Dictionary = {}
var crew: Dictionary = {}       ## 사람 → {pos, face, act: follow|rest|sit|stand|tied|cart|walk|leave, path, light}
var lit := true                 ## 그란의 등이 켜져 있나
var tossed := false             ## 그 등을 받아 들었나(이때부터 허리에 보인다)
var black := false              ## 화면을 까맣게 닫나
var held := false               ## 쓰러져 조작이 멈춘 동안
var beat := ""                  ## 지금 장면("" = 없음)
var line := false               ## 지금 말이 나오고 있나

var cart: Dictionary = {}       ## 수레 {pos, face, tow: 끄는 사람(""= 서 있음), v}
var guards: Array[Enemy] = []   ## 수레를 지키는 병사들

var _map := ""
var _steps: Array = []
var _i := 0
var _t := 0.0
var _gap := 0.0
var _heading := Vector2.RIGHT
var _on := false
var _from := Vector2.ZERO       ## 프롤로그를 시작한 자리
var _pace := 0.0                ## 내가 요즘 얼마나 빨리 가고 있나(m/s, 1초쯤 고른 값)
var _halt := 0.0                ## 내가 멈춰 선 지(초)
var _spots: Dictionary = {}     ## 사람 → 지금 맡은 뒤쪽 자리의 임자(cast의 slot)
var _pick_t := 0.0


func _init(world: World) -> void:
	w = world
	cfg = w.data.prologue


## 프롤로그의 이야기가 도는 중인가(메인 이야기·할 일·느낌표가 비켜 선다).
func running() -> bool:
	return not cfg.is_empty() and (Prologue.active(w) or w.flags.has(WAKE))


func todo() -> String:
	if w.flags.has(WAKE):
		return "야영지 서쪽 문까지 가기" if beat == "" else ""
	var out := ""
	for b: Dictionary in cfg["beats"]:
		if _reached(b) or (str(b["id"]) == "hill" and w.flags.has(HELD)):
			out = str(b["todo"])
	return out


## 할 일 자리: 다음 사건 자리. 언덕을 넘으면 야영지 쪽 길 끝.
func target_pos() -> Vector2:
	if w.flags.has(WAKE):
		return w.quests.spot("pro_gate") if beat == "" else Vector2.INF
	if beat == "cart" and not w.flags.has(HELD):
		return w.quests.spot("pro_cart")
	for mk in w.map.markers_of("spot"):
		if MapDef.marker_pos(mk).x > w.player.pos.x + 4.0 and bool(mk.get("revive", false)):
			return MapDef.marker_pos(mk)
	for mk in w.map.markers_of("walk"):
		return MapDef.marker_pos(mk)
	return Vector2.INF


## 화면이 야영지 문지기를 감춰야 하나(같은 사람이 불가에 와 있다).
func stands_in(who: String) -> bool:
	return crew.has(who)


## 길동무를 제자리에 세우기만 한다(놀기가 시작되기 전, 캐릭터 고르는 화면에서 넘어오는 동안 보이게).
func gather() -> void:
	if running() and not _on:
		_start()


func tick(cmd: PlayerCmd) -> void:
	if not running():
		if _on:
			_clear()
		return
	if not _on:
		_start()
	if _map != w.map.id:
		_map = w.map.id
		_regroup()
	if w.flags.has(WAKE):
		if not beat in ["", "gate", "wake"]:   # 언덕에서 하던 말을 마저 못 하고 넘어왔다
			_hush()
			beat = ""
		if beat == "" and w.map.id == w.data.str_of("world.start_map") and w.player.act != Player.Act.DOWN \
				and w.player.pos.distance_to(w.quests.spot("pro_gate")) < GATE_R:
			_play("gate", cfg["gate"])
	elif w.map.id == Prologue.MAP:
		_next_beat()
	if held and line and (cmd.attack_pressed or cmd.move_pressed):
		_t = minf(_t, w.dt)
	_run()
	_lead()
	for who: String in crew.keys():
		_move(who, crew[who])
	_haul()


# ------------------------------------------------------------------ 장면 잇기

func _start() -> void:
	_on = true
	crew.clear()
	lit = true
	tossed = false
	_spots.clear()
	_pace = 0.0
	cart = {}
	guards.clear()
	_map = w.map.id
	if w.flags.has(WAKE):   # 껐다 켠 저장: 불가에서 깨어나는 데부터
		_play("wake", cfg["wake"])
		return
	for who: String in cfg["cast"]:
		var c: Dictionary = cfg["cast"][who]
		if c.has("slot"):
			var at := Vector2(c["at"][0], c["at"][1])
			var fire := Quests.place_of(w.map, "hearth")
			crew[who] = _person(at, "follow")
			crew[who]["face"] = ((w.player.pos if fire == Vector2.INF else fire) - at).angle()
			if w.player.pos.distance_to(at) < REST_R:
				crew[who]["act"] = str(c["rest"])
				crew[who]["wait"] = 0.5 * crew.size() - 0.4
	_from = w.player.pos
	var back := false
	for b: Dictionary in cfg["beats"]:   # 이어 하는 저장: 지나온 장면에서 일어난 일은 이미 일어난 일
		if w.flags.has("pro:" + str(b["id"])):
			back = true
			_steps = b["steps"]
			_i = 0
			_fold()
	for who: String in crew.keys():
		if back:   # 풀려난 사람은 뒤쪽 자리가 없고 수레 곁에 붙는다
			crew[who]["pos"] = _beside(who) if (cfg["cast"][who] as Dictionary).has("slot") else w.player.pos
			if crew[who].has("wait"):
				_get_up(crew[who])
	if back:
		_regroup()


func _person(at: Vector2, act: String) -> Dictionary:
	return {"pos": at, "face": 0.0, "act": act, "path": PackedVector2Array(), "speed": 0.0, "v": 0.0, "want": 0.0, "think": 0.0, "light": false}


func _clear() -> void:
	_on = false
	crew.clear()
	cart = {}
	guards.clear()
	beat = ""
	black = false
	held = false
	lit = true
	tossed = false


func _reached(b: Dictionary) -> bool:
	return w.player.pos.x >= float(b["x"]) or w.flags.has("pro:" + str(b["id"]))


func _next_beat() -> void:
	for b: Dictionary in cfg["beats"]:
		var id := str(b["id"])
		if w.flags.has("pro:" + id) or beat == id:
			continue
		if w.player.pos.x < float(b["x"]) or w.player.act == Player.Act.DOWN:
			return
		if beat != "":
			if w.player.pos.x < float(b["x"]) + float(b["past"]):
				return
			_fold()
			_finish_beat()
		_play(id, b["steps"])
		return


func _play(id: String, steps: Array) -> void:
	beat = id
	_steps = steps
	_i = 0
	_t = 0.0
	_gap = 0.0


## 남은 말은 건너뛰고 일어난 일만 남긴다.
func _fold() -> void:
	_hush()
	while _i < _steps.size():
		var s: Dictionary = _steps[_i]
		_i += 1
		if s.has("do") and _mine(s):
			_do(s, true)


## need가 붙은 걸음은 조건이 맞을 때만(직업마다 다른 말 = class:직업).
func _mine(s: Dictionary) -> bool:
	return NpcTalk.need_ok(str(s.get("need", "")), w, "")


func _finish_beat() -> void:
	var id := beat
	beat = ""
	match id:
		"gate":
			_play("wake", cfg["wake"])
		"wake":
			w.flags.erase(WAKE)
			w.set_flag("pro_woke")
			w.events.push(&"quest_step", {"id": "q_m01", "step": 0, "text": w.quests.todo()})
		_:
			w.set_flag("pro:" + id)


func _hush() -> void:
	if line:
		w.events.push(&"quest_line_end", {"scene": "pro:" + beat})
	line = false
	_t = 0.0


func _run() -> void:
	if beat == "":
		return
	if _t > 0.0:
		_t -= w.dt
		if _t > 0.0:
			return
		if line:
			_hush()
			_gap = float(w.quests.cfg["line"]["gap"])
	if _gap > 0.0:
		_gap -= w.dt
		return
	while _i < _steps.size():
		var s: Dictionary = _steps[_i]
		if not _mine(s):
			_i += 1
			continue
		if s.has("quiet"):
			if not w.quests.quiet():
				return
		elif s.has("clear"):   # 지키던 병사가 다 쓰러질 때까지
			if guards.any(func(e: Enemy) -> bool: return e.alive):
				return
		elif s.has("do"):
			_do(s, false)
		elif s.has("wait"):
			_t = float(s["wait"])
			_i += 1
			return
		elif s.has("say"):
			_say(s["say"])
			_i += 1
			return
		_i += 1
	_finish_beat()


func _say(ln: Array) -> void:
	line = true
	_t = w.quests.line_time(str(ln[1]))
	w.events.push(&"quest_line", {"scene": "pro:" + beat, "who": str(ln[0]), "name": name_of(str(ln[0])), "text": str(ln[1]), "time": _t})


func name_of(who: String) -> String:
	var c: Dictionary = (cfg["cast"] as Dictionary).get(who, {})
	return str(c.get("name", (cfg["names"] as Dictionary).get(who, "")))


# ------------------------------------------------------------------ 일어나는 일

func _do(s: Dictionary, folded: bool) -> void:
	var who := str(s.get("who", ""))
	var p: Dictionary = crew.get(who, {})
	p.erase("wait")   # 이야기가 부르면 쉬던 것은 끝
	match str(s["do"]):
		"rocks":
			_cue("rocks", w.player.pos + Vector2(-9, 0), folded)
		"lamp_out":
			lit = false
			_cue("lamp_out", _at("gran"), folded)
		"lamp_on":
			lit = true
			_cue("lamp_on", _at("gran"), folded)
		"march":   # 등을 끈 사이 군대가 네 줄로 지나간다(화면만의 일)
			if not folded:
				w.events.push(&"pro_cue", {"what": "march", "pos": w.player.pos, "who": "", "way": march_way(w.nav, w.player.pos, w.map.floods)})
		"guards":   # 빼앗긴 수레: 묶인 사람 셋과 지키는 병사
			var c: Dictionary = cfg["cart"]
			cart = {"pos": Vector2(c["at"][0], c["at"][1]), "face": deg_to_rad(float(c["face"])), "tow": "", "v": 0.0}
			for one: String in cfg["cast"]:
				var d: Dictionary = cfg["cast"][one]
				if d.has("tied"):
					crew[one] = _person(Vector2(d["tied"][0], d["tied"][1]), "tied")
					crew[one]["face"] = deg_to_rad(float(d["tied"][2]))
			if not folded and w.spawn_enabled:
				for q: Array in c["guards"]:
					var e := w.add_enemy(str(q[0]), w.nav.nearest_walkable(Vector2(q[1], q[2]), 4.0))
					e.faction = "levy"
					e.facing = deg_to_rad(float(q[3]))
					guards.append(e)
				w.troops.stand(guards, w)
		"rouse":   # 말이 끝나면 정말로 일어난다(지키는 병사, 역참의 망자)
			if not folded:
				for e in w.enemies:
					if e.alive and e.state == Enemy.State.IDLE and e.pos.distance_to(w.player.pos) < float(s["r"]):
						e.leash = maxf(e.leash, 60.0)
						e.wake()
		"prick":   # 쓰러진 병사가 팔에 꽂은 유리 대롱: 몸의 룬이 빠져나간다
			if not folded:
				w.player.hp = minf(w.player.hp, w.player.hp_max * float(s["left"]))
			_cue("prick", w.player.pos, folded, "hero")
		"pluck":
			_cue("pluck", w.player.pos, folded, "hero")
		"free":
			for one: String in crew:
				if str(crew[one]["act"]) == "tied":
					crew[one]["act"] = "stand"
		"tow":   # 홀렌이 채를 잡고, 풀려난 사람들은 수레를 짚고 걷는다
			cart["tow"] = who
			for one: String in crew:
				if (cfg["cast"][one] as Dictionary).has("cart"):
					crew[one]["act"] = "cart"
		"toss":   # 앞에 서는 사람이 등을 든다
			tossed = true
		"pay":
			if not folded:
				w.player.growth.add_shards(int(s["n"]))
				w.events.push(&"shards_gained", {"n": int(s["n"]), "pos": w.player.pos, "source": "quest"})
		"drop":
			held = true
			w.player.stop()
			w.player.act = Player.Act.DOWN
			w.player.down_t = 0.0
			w.events.push(&"pro_cue", {"what": "drop", "pos": w.player.pos, "who": "hero"})
		"come":
			crew[who] = _person(Vector2(s["from"][0], s["from"][1]), "walk")
			crew[who]["path"] = _road(crew[who]["pos"], w.player.pos - Vector2(-1.5, 0.4))
		"black":
			black = true
		"wake":
			_wake(Vector2(s["at"][0], s["at"][1]))
		"go":
			if not p.is_empty():
				p["act"] = "leave"
				p["path"] = _road(p["pos"], Vector2(s["to"][0], s["to"][1]))


func _wake(at: Vector2) -> void:
	black = false
	held = false
	lit = true
	crew.clear()
	cart = {}
	w.player.revive_at(w.nav.nearest_walkable(at, 5.0))
	w.player.face_to(w.quests.spot("sera"))
	var k: Array = cfg["keeper_at"]
	crew["gatekeeper"] = _person(w.nav.nearest_walkable(Vector2(k[0], k[1]), 4.0), "stand")
	for one: String in cfg["wake_at"]:   # 셈하러 불가에 와 있는 사람들
		var q: Array = cfg["wake_at"][one]
		crew[one] = _person(w.nav.nearest_walkable(Vector2(q[0], q[1]), 4.0), "stand")
	w.events.push(&"pro_cue", {"what": "wake", "pos": w.player.pos, "who": "hero"})


## 지도에 줄지어 밟고 간 흙길(floods의 trod)이 알맞게 떨어져 있으면 그 길을 걷는다. 내가 길에 다가서 있으면 2.4m까지 저쪽으로 비켜 걷는다.
static func trod_way(floods: Array[Dictionary], from: Vector2) -> Array[Vector2]:
	for fl in floods:
		if str(fl.get("kind", "")) != "trod" or not fl.has("line"):
			continue
		var a := Vector2(fl["line"][0], fl["line"][1])
		var dir := Vector2.from_angle(deg_to_rad(float(fl["deg"])))
		var off := (from - a).dot(dir.orthogonal())   # 길에서 내가 선 쪽으로
		var far := absf(off)
		if far + TROD_ASIDE < 7.0 or far > 12.0:
			continue
		var aside := -signf(off) * clampf(8.0 - far, 0.0, TROD_ASIDE)
		return [a + dir * ((from - a).dot(dir) - MARCH_BEFORE) + dir.orthogonal() * aside, dir]
	return []


## 걸을 길을 고른다: 밟힌 흙길이 없으면 막힌 데가 가장 적고 방랑자에게서 8~11m 떨어져 화면을 가로지르는 곧은 길. [시작, 방향]
static func march_way(nav: NavGrid, from: Vector2, floods: Array[Dictionary] = []) -> Array[Vector2]:
	var trod := trod_way(floods, from)
	if not trod.is_empty():
		return trod
	var up := Vector2(-1, -1).normalized()
	var best: Array[Vector2] = []
	var low := INF
	for off: float in [9.0, 8.5, 9.5, 8.0, 10.0, 10.5, 11.0]:
		for turn: float in [0.0, 0.06, -0.06, 0.12, -0.12, 0.18, -0.18, 0.25, -0.25, 0.32, -0.32, 0.4, -0.4, 0.55, -0.55, 0.7, -0.7]:
			for flip: float in [1.0, -1.0]:
				var dir := Vector2(-1, 1).normalized().rotated(turn) * flip
				var start := from + up * off - dir * MARCH_BEFORE
				var cost := absf(turn) * 2.0 + absf(off - 9.0) + (0.0 if flip > 0.0 else 0.5)
				var s := 0.0
				while s < MARCH_BEFORE + MARCH_AFTER:
					for side: float in [-1.5, 0.0, 1.5]:
						if not nav.walkable(start + dir * s + dir.orthogonal() * side):
							cost += 4.0 if absf(s - MARCH_BEFORE) < 12.0 else 0.2   # 화면 안에서 막히는 것이 더 나쁘다
					s += 0.5
				if cost < low:
					low = cost
					best = [start, dir]
	return best


func _cue(what: String, at: Vector2, folded: bool, who := "") -> void:
	if not folded:
		w.events.push(&"pro_cue", {"what": what, "pos": at, "who": who})


func _at(who: String) -> Vector2:
	return crew[who]["pos"] if crew.has(who) else w.player.pos


func _road(from: Vector2, to: Vector2) -> PackedVector2Array:
	var goal := w.nav.nearest_walkable(to, 4.0)
	return PackedVector2Array() if goal == Vector2.INF else w.nav.find_path(from, goal)


# ------------------------------------------------------------------ 수레

## 장이 바뀌거나 이어 할 때: 산 사람은 내 둘레로, 수레는 그 뒤로.
func _regroup() -> void:
	if not cart.is_empty() and str(cart["tow"]) != "":
		var to := w.nav.nearest_walkable(w.player.pos - _heading * 7.0, 6.0)
		cart["pos"] = to if to != Vector2.INF else w.player.pos
		cart["face"] = _heading.angle()
	for who: String in crew:
		var p: Dictionary = crew[who]
		p["path"] = PackedVector2Array()
		if str(p["act"]) == "follow":
			p["pos"] = _beside(who)
	_haul()


## 채를 잡은 사람이 끄는 대로 따라가고, 짚고 걷는 사람들은 수레 둘레 제자리에 붙는다.
func _haul() -> void:
	if cart.is_empty():
		return
	var at: Vector2 = cart["pos"]
	cart["v"] = 0.0
	if str(cart["tow"]) != "" and crew.has(cart["tow"]):
		var off := Vector2(crew[cart["tow"]]["pos"]) - at
		if off.length() > HITCH:
			var to := Vector2(crew[cart["tow"]]["pos"]) - off.normalized() * HITCH
			cart["v"] = minf(to.distance_to(at) / w.dt, 8.0)
			cart["pos"] = to
		cart["face"] = lerp_angle(float(cart["face"]), off.angle(), 1.0 - exp(-w.dt * 4.0))
	var fwd := Vector2.from_angle(float(cart["face"]))
	for who: String in crew:
		var p: Dictionary = crew[who]
		if str(p["act"]) == "cart":
			var c: Array = cfg["cast"][who]["cart"]
			var to := Vector2(cart["pos"]) + fwd * float(c[0]) + fwd.orthogonal() * float(c[1])
			var gap := to - Vector2(p["pos"])
			# 풀려난 자리에서 수레까지는 걸어오고, 붙은 뒤에는 수레와 함께 간다
			var v := maxf(float(cart["v"]) + 0.8, WALK) if gap.length() < 12.0 else 60.0
			p["pos"] = Vector2(p["pos"]).move_toward(to, v * w.dt)
			p["speed"] = float(cart["v"]) if gap.length() < 0.3 else minf(v, 5.0)
			p["face"] = lerp_angle(float(p["face"]), gap.angle() if gap.length() > 0.6 else float(cart["face"]), 0.15)


func _towing(who: String) -> bool:
	return not cart.is_empty() and str(cart["tow"]) == who


# ------------------------------------------------------------------ 걷기

## 내가 가는 쪽과 빠르기를 고르고, 뒤쪽 자리를 지금 선 데서 가까운 사람끼리 나눈다.
func _lead() -> void:
	_pace = lerpf(_pace, w.player.vel.length(), 1.0 - exp(-w.dt * 1.6))
	_halt = 0.0 if w.player.vel.length() > 1.0 else _halt + w.dt
	if _halt == 0.0:
		_heading = Vector2.from_angle(lerp_angle(_heading.angle(), w.player.vel.angle(), 1.0 - exp(-w.dt * 1.2)))
	_pick_t -= w.dt
	if _pick_t <= 0.0:
		_pick_t = 0.5
		_share()


## 걷는 거리의 합이 가장 짧게 나눈다: 그러면 서로 가로지르지 않는다. 조금 나은 정도로는 안 바꾼다.
func _share() -> void:
	var men: Array[String] = []
	for who: String in crew:
		if str(crew[who]["act"]) == "follow" and not _towing(who):
			men.append(who)
	var all: Array[String] = []
	for who: String in cfg["cast"]:
		if (cfg["cast"][who] as Dictionary).has("slot") and not _towing(who):
			all.append(who)
	var best := _split(men, all)
	var now := 0.0
	for who in men:
		now += _slot(_spots[who]).distance_to(crew[who]["pos"]) if _spots.has(who) else INF
	if float(best[0]) < now * 0.8 - 0.5:
		_spots = best[1]


func _split(men: Array[String], free: Array[String]) -> Array:
	if men.is_empty():
		return [0.0, {}]
	var best := [INF, {}]
	for one in free:
		var rest: Array[String] = free.duplicate()
		rest.erase(one)
		var got := _split(men.slice(1), rest)
		var sum := float(got[0]) + _slot(one).distance_to(crew[men[0]]["pos"])
		if sum < float(best[0]):
			best = [sum, got[1]]
			best[1][men[0]] = one
	return best


func _slot(owner: String) -> Vector2:
	var s: Array = cfg["cart"]["tow_slot"] if _towing(owner) else cfg["cast"][owner]["slot"]
	return w.player.pos + _heading * float(s[0]) + _heading.orthogonal() * float(s[1])


## 내 뒤쪽 자리(slot = 뒤로, 옆으로). 막힌 곳이면 가까운 걷는 땅.
func _beside(who: String) -> Vector2:
	var to := _slot(who if _towing(who) else str(_spots.get(who, who)))
	var near: Enemy = null
	for e in w.active:
		if e.targetable() and (near == null or e.pos.distance_squared_to(to) < near.pos.distance_squared_to(to)):
			near = e
	if near != null and near.pos.distance_to(to) < HOLD_BACK and not w.quests.quiet():
		to = near.pos + (to - near.pos).normalized() * HOLD_BACK
	var ok := w.nav.nearest_walkable(to, 4.0)
	return ok if ok != Vector2.INF else w.player.pos


## 불가에서 쉬던 길동무가 일어나 따라나선다.
func _get_up(p: Dictionary) -> void:
	p.erase("wait")
	p["act"] = "follow"


## 어디로 얼마나 빨리 따라가나. 내가 가면 뒤쪽 자리로, 내가 서 있으면 저마다 선 쪽에서 걸어와 제자리에 멈춘다.
func _follow(who: String, p: Dictionary) -> void:
	var at: Vector2 = p["pos"]
	var off := at - w.player.pos
	var going := _pace > 1.5 and _halt < 0.3
	var ahead := off.dot(_heading)
	p["think"] = float(p["think"]) - w.dt
	if float(p["think"]) <= 0.0:
		p["think"] = 0.25
		var goal := _beside(who)
		if goal.distance_to(at) > FAR:
			p["pos"] = goal
			p["path"] = PackedVector2Array()
			p["want"] = 0.0
			return
		var held_back := not w.quests.quiet()   # 싸우는 동안은 내 잔걸음을 따라다니지 않는다
		if going and ahead > 0.8 and off.length() < 9.0:   # 내 앞에 있으면 내가 지나갈 때까지 기다린다
			p["want"] = 0.0
			var side := off.dot(_heading.orthogonal())
			if absf(side) < 1.1 and off.length() < 4.5:   # 가는 길 위라면 한 걸음 비킨다
				goal = w.nav.nearest_walkable(at + _heading.orthogonal() * (1.4 if side >= 0.0 else -1.4), 2.0)
				if goal != Vector2.INF:
					p["path"] = PackedVector2Array([goal])
					p["want"] = WALK
		elif going and not (held_back and off.length() < 7.0):
			var left := goal.distance_to(at)
			goal = w.nav.nearest_walkable(goal + w.player.vel * 0.5, 4.0)
			p["want"] = clampf(_pace + (left - 0.4) * 0.6, 0.0, float(cfg["speed"]))
			_head_for(p, w.player.pos if goal == Vector2.INF else goal)
		elif off.length() > (STAY if float(p["want"]) > 0.0 else STAY + 1.5):
			p["want"] = WALK + clampf((off.length() - 9.0) * 0.4, 0.0, 2.5)
			_head_for(p, goal if held_back or ahead < 0.0 else w.player.pos)
		else:
			p["want"] = 0.0
	if _towing(who):
		p["want"] = minf(float(p["want"]), TOW + clampf((off.length() - 10.0) * 0.3, 0.0, float(cfg["speed"]) - TOW))   # 처지면 뛴다: 안 그러면 30m마다 곁으로 순간이동했다
	p["v"] = move_toward(float(p["v"]), float(p["want"]), w.dt * GAIN * (1.0 if float(p["want"]) > float(p["v"]) else 1.6))
	if float(p["v"]) < 0.3 and float(p["want"]) <= 0.0:
		p["v"] = 0.0
		p["path"] = PackedVector2Array()
	elif (p["path"] as PackedVector2Array).is_empty():
		p["v"] = minf(float(p["v"]), WALK)


func _head_for(p: Dictionary, goal: Vector2) -> void:
	p["path"] = PackedVector2Array([goal]) if w.nav.line_clear(p["pos"], goal) else w.nav.find_path(p["pos"], goal)


## 걷는 동안 곁 사람과 겹치지 않게 조금씩 비켜 간다.
func _make_room(who: String, p: Dictionary) -> void:
	if float(p["v"]) <= 0.0:
		return
	var at: Vector2 = p["pos"]
	var push := Vector2.ZERO
	var others: Array[Vector2] = [w.player.pos]
	for o: String in crew:
		if o != who:
			others.append(crew[o]["pos"])
	if not cart.is_empty() and not _towing(who):
		for k: float in [-1.0, 0.4, 1.6]:
			others.append(Vector2(cart["pos"]) + Vector2.from_angle(float(cart["face"])) * k)
	for q in others:
		var d := at.distance_to(q)
		if d < APART and d > 0.01:
			push += (at - q) / d * (APART - d)
	var to := at + push.limit_length(0.5) * w.dt * 3.0
	if push != Vector2.ZERO and w.nav.walkable(to):
		p["pos"] = to


func _move(who: String, p: Dictionary) -> void:
	if p.has("wait") and w.player.pos.distance_to(_from) > REST_GO:
		p["wait"] = float(p["wait"]) - w.dt
		if float(p["wait"]) <= 0.0:
			_get_up(p)
	var act := str(p["act"])
	if act in ["tied", "cart"]:   # 묶인 사람은 앉아 있고, 수레를 짚은 사람은 _haul이 옮긴다
		return
	p["speed"] = 0.0
	if act == "follow":
		_follow(who, p)
		_make_room(who, p)
	var path: PackedVector2Array = p["path"]
	if path.is_empty():
		if act in ["follow", "stand"]:
			p["face"] = lerp_angle(float(p["face"]), (w.player.pos - Vector2(p["pos"])).angle(), 0.06)
		return
	var v := float(cfg["speed"])
	if act == "follow":
		v = float(p["v"])
	elif act == "leave":
		v = 1.75
	elif act == "walk":
		v = 5.0
	var step := v * w.dt
	var at: Vector2 = p["pos"]
	while not path.is_empty() and step > 0.0:
		var gap := at.distance_to(path[0])
		if gap <= step:
			at = path[0]
			step -= gap
			path.remove_at(0)
		else:
			var dir := (path[0] - at) / gap
			at += dir * step
			p["face"] = lerp_angle(float(p["face"]), dir.angle(), 0.18)
			step = 0.0
	p["pos"] = at
	p["path"] = path
	p["speed"] = v
	if path.is_empty() and act == "leave":
		p["act"] = "gone"
	elif path.is_empty() and act == "walk":
		p["act"] = "stand"


# ------------------------------------------------------------------ 데이터 검사(GameData가 부름)

static func check(c: Dictionary) -> PackedStringArray:
	var bad: PackedStringArray = []
	if c.is_empty():
		return bad
	var known: Array = ["-"] + (c["cast"] as Dictionary).keys() + (c["names"] as Dictionary).keys()
	var all: Array = [c["gate"], c["wake"]]
	for b: Dictionary in c["beats"]:
		all.append(b["steps"])
		if str(b["todo"]).length() > 18:
			bad.append("prologue.%s: 할 일은 18자까지" % b["id"])
	for steps: Array in all:
		for s: Dictionary in steps:
			if s.has("say") and (not known.has(s["say"][0]) or str(s["say"][1]).length() > 130):
				bad.append("prologue: 모르는 사람이거나 너무 긴 말 '%s'" % s["say"][1])
			if s.has("who") and not (c["cast"] as Dictionary).has(s["who"]):
				bad.append("prologue: 없는 사람 '%s'" % s["who"])
			bad.append_array(NpcTalk._check_need(str(s.get("need", "")), "prologue"))
	return bad
