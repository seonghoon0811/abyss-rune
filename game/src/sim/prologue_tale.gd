class_name PrologueTale
extends RefCounted
## 프롤로그 「꺼진 등 뒤의 다섯」(g1.3.366). 화면을 모른다. 말·자리 = data/prologue.json.
##  - 서쪽 장(Prologue.ON이 켜진 동안): 길동무 넷이 따라 걷고, 자리마다 말하고, 하나씩 사라진다. 게임은 멈추지 않는다.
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
const GAIN := 3.2               ## 걸음이 빨라지는 정도(m/s²): 걷다가 뛴다
const APART := 1.6             ## 길동무끼리·나와 벌리는 거리(m)

var w: World
var cfg: Dictionary = {}
var crew: Dictionary = {}       ## 사람 → {pos, face, act: follow|rest|stand|sit|down|flee|walk, path, moving, k, light}
var lit := true                 ## 그란의 등이 켜져 있나
var tossed := false             ## 그 등을 받아 들었나(이때부터 허리에 보인다)
var black := false              ## 화면을 까맣게 닫나
var held := false               ## 쓰러져 조작이 멈춘 동안
var beat := ""                  ## 지금 장면("" = 없음)
var line := false               ## 지금 말이 나오고 있나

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
		if _reached(b):
			out = str(b["todo"])
	return out


## 할 일 자리: 다음 사건 자리. 언덕을 넘으면 야영지 쪽 길 끝.
func target_pos() -> Vector2:
	if w.flags.has(WAKE):
		return w.quests.spot("pro_gate") if beat == "" else Vector2.INF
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
	if w.flags.has(WAKE):
		if not beat in ["", "gate", "wake"]:   # 언덕에서 하던 말을 마저 못 하고 넘어왔다
			_hush()
			beat = ""
		if beat == "":
			crew.clear()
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
		if str(crew[who]["act"]) == "dragged":
			crew.erase(who)


# ------------------------------------------------------------------ 장면 잇기

func _start() -> void:
	_on = true
	crew.clear()
	lit = true
	tossed = false
	_spots.clear()
	_pace = 0.0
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
		if back:
			crew[who]["pos"] = _beside(who)
			if not str(crew[who]["act"]) in ["follow", str(cfg["cast"][who]["rest"])]:
				crew.erase(who)
			else:
				_get_up(crew[who])


func _person(at: Vector2, act: String) -> Dictionary:
	return {"pos": at, "face": 0.0, "act": act, "path": PackedVector2Array(), "speed": 0.0, "v": 0.0, "want": 0.0, "think": 0.0, "light": false}


func _clear() -> void:
	_on = false
	crew.clear()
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
		if s.has("do"):
			_do(s, true)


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
		if s.has("quiet"):
			if not w.quests.quiet():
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
		"sit":
			if not p.is_empty():
				if folded or float(p["v"]) < 0.5:
					p["act"] = "sit"
				else:   # 걷던 걸음을 멈춘 뒤에 주저앉는다
					p["then"] = "sit"
		"flee":
			if not p.is_empty():
				p["act"] = "flee"
				p["light"] = true
				p["pace"] = float(s["speed"])
				p["path"] = _pts(s["to"])
		"fall":
			if not p.is_empty():
				p["act"] = "down"
				p["light"] = false
				_cue("fall", p["pos"], folded, who)
		"left":
			if not p.is_empty() and "sit" in [str(p["act"]), str(p.get("then", ""))]:
				p["act"] = "down"
		"drag":   # 약탈단의 사슬에 채여 풀숲으로 끌려간다. 어둠 속까지 가면 사라진다
			if folded:
				crew.erase(who)
			elif not p.is_empty():
				var to := Vector2(p["pos"]) + Vector2(s["by"][0], s["by"][1])
				p["act"] = "drag"
				p["pace"] = float(s["speed"])
				p["path"] = PackedVector2Array([to])
				w.events.push(&"pro_cue", {"what": "drag", "pos": p["pos"], "to": to, "who": who})
		"rise":
			if not folded and w.spawn_enabled:
				# 수레 곁이면 수레에서, 벌써 지나갔으면 등 뒤에서 올라온다
				var gone := maxf(0.0, w.player.pos.x - float(cfg["rise"]["past_x"]))
				for q: Array in cfg["rise"]["at"]:
					var at := w.nav.nearest_walkable(Vector2(float(q[0]) + gone, float(q[1]) - gone * 0.6), 8.0)
					if at != Vector2.INF:
						w.add_enemy(str(cfg["rise"]["kind"]), at).wake()
		"toss":
			tossed = true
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
	w.player.revive_at(w.nav.nearest_walkable(at, 5.0))
	w.player.face_to(w.quests.spot("sera"))
	var k: Array = cfg["keeper_at"]
	crew["gatekeeper"] = _person(w.nav.nearest_walkable(Vector2(k[0], k[1]), 4.0), "stand")
	w.events.push(&"pro_cue", {"what": "wake", "pos": w.player.pos, "who": "hero"})


func _cue(what: String, at: Vector2, folded: bool, who := "") -> void:
	if not folded:
		w.events.push(&"pro_cue", {"what": what, "pos": at, "who": who})


func _at(who: String) -> Vector2:
	return crew[who]["pos"] if crew.has(who) else w.player.pos


func _pts(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Array in list:
		out.append(Vector2(q[0], q[1]))
	return out


func _road(from: Vector2, to: Vector2) -> PackedVector2Array:
	var goal := w.nav.nearest_walkable(to, 4.0)
	return PackedVector2Array() if goal == Vector2.INF else w.nav.find_path(from, goal)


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
		if str(crew[who]["act"]) == "follow":
			men.append(who)
	var all: Array[String] = []
	for who: String in cfg["cast"]:
		if (cfg["cast"][who] as Dictionary).has("slot"):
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
	var s: Array = cfg["cast"][owner]["slot"]
	return w.player.pos + _heading * float(s[0]) + _heading.orthogonal() * float(s[1])


## 내 뒤쪽 자리(slot = 뒤로, 옆으로). 막힌 곳이면 가까운 걷는 땅.
func _beside(who: String) -> Vector2:
	var to := _slot(str(_spots.get(who, who)))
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
	if p.has("then"):
		p["want"] = 0.0
	p["v"] = move_toward(float(p["v"]), float(p["want"]), w.dt * GAIN * (1.0 if float(p["want"]) > float(p["v"]) else 1.6))
	if float(p["v"]) < 0.3 and float(p["want"]) <= 0.0:
		p["v"] = 0.0
		p["path"] = PackedVector2Array()
		p["act"] = str(p.get("then", "follow"))
		p.erase("then")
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
		if o != who and not str(crew[o]["act"]) in ["down", "drag"]:
			others.append(crew[o]["pos"])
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
	elif act in ["flee", "drag"]:
		v = float(p["pace"])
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
			p["face"] = lerp_angle(float(p["face"]), dir.angle() + (PI if act == "drag" else 0.0), 0.18)
			step = 0.0
	p["pos"] = at
	p["path"] = path
	p["speed"] = v
	if path.is_empty() and act == "drag":
		p["act"] = "dragged"
	elif path.is_empty() and act == "leave":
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
	return bad
