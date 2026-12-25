class_name BossManner
extends RefCounted
## 보스의 몸가짐(g1.3.241, 성훈 님 12-22 「보스들이 그냥 허수아비 마냥 서있고 뭔 패턴들만 나오는게 문제」):
## 기술과 기술 사이에 이 보스가 누구인지 몸으로 보인다. 자료 = balance boss.manners.<종류>.
##  acts   = 단계마다 [[몸짓, 무게]…]: press 밀고 들어옴 · guard 지키는 자리와 사람 사이로 끼어듦 · circle 본 채 옆으로 돎 ·
##           back 물러나 노려봄 · stare 버티고 섬 · look 지키는 것을 돌아봄(gest 동작)
##  post   = 지키는 자리(지도 표식 id). 사람이 near 안에 들면 하던 것을 버리고 rush 기술로 막고, 사람과 자리 사이가 leave를 넘으면
##           돌아서서 자리로 간다(away — 등을 보인 동안 받는 피해 × back_k, 맞으면 answer 기술로 한 번 되갚는다).
##  reel   = 짧은 사이에 생명의 at만큼 맞으면 비틀거리며 물러난다(기술 사이에서만, cd마다 한 번).
##  still  = 이 몸짓을 하는 동안은 상대를 따라 돌지 않는다(앞을 막는 몸이 옆을 내주는 때).
## 걸음은 상대를 본 채 앞·옆·뒤로 간다: 화면은 vel을 보고 걸음 동작(<loco>_walk·_back·_side_l·_side_r)을 고른다.

const ACCEL := 5.0
const NEAR := 2.2                  ## 이보다 가까우면 더 다가가지 않고 둘레를 돈다(m)
const CALM := 5.5                  ## 상대가 이보다 가까우면 두리번거리거나 노려보며 서 있지 않는다(g1.3.469, m)

var cfg: Dictionary
var act := ""
var gest := ""                  ## 지금 몸짓 동작(화면이 튼다)
var gest_n := 0
var vel := Vector2.ZERO
var post := Vector2.INF
var away := false
var rouse := 0.0                ## 알아채고 돌아서는 시간
var errand := Vector2.INF       ## 싸우다 말고 걸어가려는 자리(FoeRules가 정한다: 오슬란의 열린 문). 닿으면 INF로 돌아간다
var pending: Dictionary = {}    ## 자리까지 간 뒤 쓸 기술(단계를 여는 기술)
var _t := 0.0
var _side := 1.0
var _hurt := 0.0
var _hurt_t := 0.0
var _reel_cd := 0.0
var _reel_t := 0.0
var _reel_dir := Vector2.ZERO
var _hit_away := false
var _pend_t := 0.0


static func make(c: Dictionary) -> BossManner:
	var m := BossManner.new()
	m.cfg = c
	return m


func reset() -> void:
	act = ""
	gest = ""
	vel = Vector2.ZERO
	away = false
	pending = {}
	errand = Vector2.INF
	_t = 0.0
	_reel_t = 0.0
	_hurt = 0.0
	rouse = 0.0


func _ph(e: Enemy) -> Dictionary:
	var a: Array = cfg["phases"]
	return a[mini(e.phase, a.size()) - 1]


## 문에 손을 대려는 상대를 막으러 갈 때 쓰는 기술들. 단계에 따로 적혀 있으면(phases[].rush) 그 단계에서는 그것만 쓴다.
func _rush(e: Enemy) -> Array:
	return _ph(e).get("rush", cfg.get("rush", []))


## 걸음·서기 동작 묶음 이름(단계마다 몸가짐이 다르다).
func loco(e: Enemy) -> String:
	return str(_ph(e).get("loco", ""))


## 이 몸의 동작 이름(뛰기 run · 무너짐 fall · 무릎 kneel · 끝 end · 헛돎 jam).
func clip(what: String) -> String:
	return str((cfg.get("clips", {}) as Dictionary).get(what, "g_" + what))


## 싸움이 시작된 순간: 등을 보이고 있던 몸이 천천히 돌아선다.
func wake() -> void:
	rouse = float(cfg.get("rouse", 0.0))
	_play(str(cfg.get("rouse_gest", "")))


func _play(g: String) -> void:
	if g != "":
		gest = g
		gest_n += 1


## 맞은 만큼 돌려줌(등을 보인 동안은 덜 든다). 짧은 사이에 크게 맞으면 비틀거린다.
func soak(e: Enemy, amount: float, from_dir: Vector2) -> float:
	if away:
		_hit_away = true
		amount *= float(cfg.get("back_k", 0.5))
	var r: Dictionary = cfg.get("reel", {})
	if not r.is_empty():
		if _hurt_t <= 0.0:
			_hurt = 0.0
		_hurt += amount
		_hurt_t = float(r.get("win", 2.0))
		if _hurt >= e.hp_max * float(r["at"]) and _reel_cd <= 0.0 and rouse <= 0.0 and e.state == Enemy.State.CHASE and pending.is_empty():
			_reel_cd = float(r["cd"])
			_reel_t = float(r["t"])
			_reel_dir = from_dir
			_hurt = 0.0
			_play(str(r["gest"]))
	return amount


## 지키는 자리(post) 앞까지 걸어가서 쓸 기술.
func open(m: Dictionary) -> void:
	pending = m
	_pend_t = 0.0


func reeling() -> bool:
	return _reel_t > 0.0


func cool(dt: float) -> void:
	_reel_cd = maxf(_reel_cd - dt, 0.0)
	_hurt_t = maxf(_hurt_t - dt, 0.0)


## 기술 사이 한 칸. 돌려줌 = 이번 칸은 몸가짐이 썼다(기술을 고르지 않는다).
func tick(e: Enemy, dt: float, w: World, dist: float, to_pl: Vector2, gap: float) -> bool:
	var pl := w.player.pos
	if rouse > 0.0:
		rouse -= dt
		vel = Vector2.ZERO
		if rouse < float(cfg.get("rouse", 0.0)) * 0.62:
			e._turn(to_pl.angle(), dt, 1.9)
		return true
	if _reel_t > 0.0:
		_reel_t -= dt
		var r: Dictionary = cfg["reel"]
		var u := _reel_t / float(r["t"])
		_go(e, _reel_dir * (float(r["back"]) * 2.4 * maxf(u - 0.35, 0.0)), to_pl.angle(), dt, w, 40.0)
		return true
	if not pending.is_empty():   # 단계가 바뀌었다: 지키는 자리로 돌아가 그 앞에서 연다
		_pend_t += dt
		var spot := _spot(float(cfg.get("open_at", 2.4)), pl)
		if post == Vector2.INF or e.pos.distance_to(spot) < 0.6 or _pend_t > float(cfg.get("pend", 2.5)):
			var m := pending
			pending = {}
			vel = Vector2.ZERO
			e._start_move(m, w)
			return true
		e._go_toward(spot, e.run_speed, dt, w.nav)
		vel = Vector2.from_angle(e.facing) * e.speed_now
		return true
	if errand != Vector2.INF:
		if e.pos.distance_to(errand) < 0.5:
			errand = Vector2.INF
			vel = Vector2.ZERO
			return true
		e._go_toward(errand, e.run_speed, dt, w.nav)
		vel = Vector2.from_angle(e.facing) * e.speed_now
		return true
	if post != Vector2.INF:
		var pd := pl.distance_to(post)
		var near := float(cfg.get("near", 0.0))
		if pd < near:
			for id: String in _rush(e):   # 문에 손을 대려 한다: 무엇을 하던 막으러 온다
				var m := e._move_def(id)
				if m.is_empty() or float(e.move_cd.get(id, 0.0)) > 0.0:
					continue
				var rg: Array = m.get("range", [0.0, 99.0])
				if dist >= float(rg[0]) and dist <= float(rg[1]):
					away = false
					e._start_move(m, w)
					return true
		if not away and pd > float(cfg.get("leave", 99.0)):
			away = true
			_hit_away = false
			gest = ""
		elif away and pd < float(cfg.get("leave", 99.0)) - 1.5:
			away = false
			_t = 0.0
		if away:
			if _hit_away:
				_hit_away = false
				var am := e._move_def(str(cfg.get("answer", "")))
				if not am.is_empty() and float(e.move_cd.get(am["id"], 0.0)) <= 0.0:
					e._start_move(am, w)
					return true
			var home := _spot(float(cfg.get("open_at", 2.4)), pl)
			if e.pos.distance_to(home) > 0.7:
				e._go_toward(home, e.walk_speed * 1.35, dt, w.nav)
				vel = Vector2.from_angle(e.facing) * e.speed_now
			else:
				vel = Vector2.ZERO
				e._turn((post - e.pos).angle(), dt, 1.6)
			return true
	if gap <= 0.0:
		act = ""
		return false
	if act == "" or _t <= 0.0:
		_choose(e, w, gap, dist)
	_t -= dt
	var n := to_pl.normalized() if to_pl.length_squared() > 1e-4 else Vector2.from_angle(e.facing)
	var sp := float(_ph(e).get("speed", e.walk_speed))
	var go := Vector2.ZERO
	match act:
		"press":
			if dist > NEAR:
				go = n * sp
			else:   # 다 왔으면 서지 않고 둘레를 돈다(g1.3.469)
				act = "circle"
		"guard":
			var spot := _spot(clampf(pl.distance_to(post) * 0.5, 2.6, 6.0), pl) if post != Vector2.INF else pl - n * 4.0
			var d := spot - e.pos
			if d.length() > 0.5:
				go = d.normalized() * sp * clampf(d.length(), 0.4, 1.0)
		"circle":
			go = (Vector2(-n.y, n.x) * _side + n * clampf((dist - 3.0) * 0.35, -0.5, 0.6)).normalized() * sp * 0.9
		"back":
			if dist < 5.0:
				go = -n * sp
			else:
				act = "circle"
	var face := e.facing if act in (cfg.get("still", []) as Array) else to_pl.angle()
	if not _go(e, go, face, dt, w) and act == "circle":
		_side = -_side
	return true


## 지키는 자리 앞 r m, 사람 쪽.
func _spot(r: float, pl: Vector2) -> Vector2:
	if post == Vector2.INF:
		return pl
	var d := pl - post
	return post + (d.normalized() if d.length_squared() > 0.01 else Vector2.RIGHT) * r


func _choose(e: Enemy, w: World, gap: float, dist: float) -> void:
	var ph := _ph(e)
	var tr: Array = ph.get("time", [0.9, 1.6])
	_t = w.rng.range_f(float(tr[0]), float(tr[1]))
	var total := 0.0
	var ok: Array = []
	for a: Array in (cfg["rest"] if e.resting and gap > 1.6 and cfg.has("rest") else ph["acts"]):
		var id := str(a[0])
		if id == act or (id == "back" and dist > 4.0) or (id == "press" and dist < NEAR + 0.3) or (id in ["look", "stare"] and dist < CALM) or (id == "guard" and post == Vector2.INF):
			continue
		var k := float(a[1]) * (2.5 if dist < 2.6 and id in ["back", "circle"] else 1.0)   # 바짝 붙으면 선 채로 맞지 않고 자리를 옮긴다
		ok.append([id, k])
		total += k
	var x := w.rng.range_f(0.0, maxf(total, 0.01))
	act = "stare" if dist >= CALM else "circle"
	for a: Array in ok:
		x -= float(a[1])
		if x <= 0.0:
			act = str(a[0])
			break
	_side = 1.0 if w.rng.chance(0.5) else -1.0
	var gs: Dictionary = ph.get("gest", {})
	if gs.has(act):
		_play(str(gs[act]))
		_t = maxf(_t, minf(float(cfg.get("gest_t", 1.6)), gap))
	else:
		gest = ""


## 상대를 본 채 걷는다(무거운 몸이라 빨라지고 멈추는 데 시간이 든다). 돌려줌 = 갔다(막히면 false).
func _go(e: Enemy, want: Vector2, face: float, dt: float, w: World, accel := ACCEL) -> bool:
	e._turn(face, dt, float(cfg.get("turn", 2.6)))
	vel = vel.move_toward(want * (1.0 - e.slow_k if e.slow_t > 0.0 else 1.0), accel * dt)
	if vel.length_squared() < 0.0025:
		return true
	var nxt := e.pos + vel * dt
	if not w.nav.walkable(nxt) or not w.nav.walkable(nxt + vel.normalized() * e.radius * 0.6):
		vel = Vector2.ZERO
		return false
	e.pos = nxt
	e.speed_now = vel.length()
	return true
