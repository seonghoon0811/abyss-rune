class_name FoeRules
extends RefCounted
## 이름 있는 적의 그 싸움에만 있는 규칙(기획서 18 7·8장, 시트 05 「보스_고유규칙」). 수치 = balance named.rules.<적>. 보스의 것은 BossRules.
##  사냥개 다루는 가스(chain_gas, names): 부른 이름 — 둘레의 개는 이름이 불릴 때까지 물지 않고 돈다. every초마다 한 마리를 부르고,
##    불린 개만 hold초 동안 덤빈다. 개마다 이름과 목줄 색이 정해져 있다. 불린 개를 그사이 쓰러뜨리면 그는 stun초 말을 잃는다.
##  사슬 왕 가르드(chain_gard, debt): 빚 장부 — 그에게 맞을 때마다 한 줄이 적힌다. full줄이면 장부 넘기기(move)가 다음 차례를 제치고 온다
##    (한 싸움에 max번, again초에 한 번). 차례표 한 바퀴를 안 맞고 넘기면 off줄이 지워지고, 장부를 넘기는 동안 tear번 치면 한 줄이 찢긴다.
##    줄이 많을수록 다 넘긴 뒤에도 오래 들여다본다(한 줄에 slow초) — 그때가 틈이다.

var _w: World
var foe: Enemy = null                ## 지금 싸우는 규칙 가진 적
var cfg: Dictionary = {}
var called: Enemy = null             ## 이름이 불린 개
var lines := 0                       ## 적힌 빚
var reads := 0                       ## 빚이 차서 장부를 넘긴 횟수
var _pack: Array[Enemy] = []
var _names: Dictionary = {}          ## 개의 id → 이름 번호. 쓰러진 개의 이름은 새로 온 개가 물려받는다(같은 이름 둘이 함께 서지 않게)
var _call_t := 0.0
var _hold_t := 0.0
var _call_i := -1
var _again := 0.0
var _lap := 0
var _lap_hit := false
var _reading := false
var _tear_at := 0
var _due := false


func load_map(w: World) -> void:
	_w = w
	foe = null   # 앞 지도의 적은 화면에도 없다
	_forget()


func _forget() -> void:   # 싸움이 끝나거나 물러났다
	if foe != null and foe.alive and lines > 0:
		_w.events.push(&"debt_line", {"id": foe.id, "n": 0, "how": "reset", "pos": foe.pos})
	foe = null
	cfg = {}
	called = null
	_pack.clear()
	_names.clear()
	lines = 0
	reads = 0
	_call_i = -1
	_again = 0.0
	_lap = 0
	_lap_hit = false
	_reading = false
	_due = false


func tick(dt: float) -> void:
	if foe == null:
		_find()
		return
	if not foe.alive or foe.state in [Enemy.State.DEAD, Enemy.State.IDLE, Enemy.State.RETURN]:
		_forget()
		return
	if cfg.has("names"):
		_tick_names(cfg["names"], dt)
	if cfg.has("debt"):
		_tick_debt(cfg["debt"], dt)


func _find() -> void:
	var rules: Dictionary = _w.data.section("named").get("rules", {})
	for e in _w.active:
		if e.named_id != "" and rules.has(e.named_id) and not e.state in [Enemy.State.DEAD, Enemy.State.IDLE, Enemy.State.RETURN]:
			foe = e
			cfg = rules[e.named_id]
			_lap = e.laps
			_call_t = float((cfg.get("names", {}) as Dictionary).get("first", 2.0))
			return


# ------------------------------------------------------------------ 부른 이름

## 이 적이 지금 덤벼도 되나(RuneTurns.ask).
func may(e: Enemy) -> bool:
	return foe == null or not cfg.has("names") or e == called or not e in _pack


## 개의 이름과 목줄 색 번호(-1 = 그의 개가 아니다).
func name_of(e: Enemy) -> int:
	return int(_names.get(e.id, -1))


func _free_name(c: Dictionary) -> int:
	var used := {}
	for o in _pack:
		if o.alive and o.state != Enemy.State.DEAD:
			used[name_of(o)] = true
	var most := (c["list"] as Array).size()
	for i in most:
		if not used.has(i):
			return i
	return _pack.size() % most


func _tick_names(c: Dictionary, dt: float) -> void:
	for o in _w.active:
		if o.kind == str(c["kind"]) and o.state != Enemy.State.DEAD and not o in _pack and o.pos.distance_to(foe.pos) < float(c["r"]):
			_names[o.id] = _free_name(c)
			_pack.append(o)
			_w.events.push(&"hound_named", {"id": o.id, "n": name_of(o)})
	if called != null:
		_hold_t -= dt
		if called.state == Enemy.State.DEAD or not called.alive:
			_w.events.push(&"hound_lost", {"id": foe.id})
			_call_t = float(c["stun"])
			called = null
		elif _hold_t <= 0.0:
			called = null
		return
	_call_t -= dt
	if _call_t > 0.0 or foe.state == Enemy.State.MOVE:   # 때리는 동안에는 부르지 않는다: 목소리가 난 뒤에는 개만 보면 된다
		return
	for k in _pack.size():
		var i := (_call_i + 1 + k) % _pack.size()
		var o := _pack[i]
		if o.alive and o.state != Enemy.State.DEAD:
			_call_i = i
			called = o
			_hold_t = float(c["hold"])
			_call_t = float(c["every"])
			o.wake()
			_w.events.push(&"hound_called", {"id": o.id, "by": foe.id, "n": name_of(o), "text": str((c["list"] as Array)[name_of(o)][0]) + str(c["cry"])})
			return


# ------------------------------------------------------------------ 빚 장부

func _tick_debt(c: Dictionary, dt: float) -> void:
	_again -= dt
	if foe.laps != _lap:   # 차례표 한 바퀴
		_lap = foe.laps
		if not _lap_hit and lines > 0:
			_write(maxi(lines - int(c["off"]), 0), "clear")
		_lap_hit = false
	var now := foe.state == Enemy.State.MOVE and str(foe.move.get("id", "")) == str(c["move"])
	if now and not _reading:
		_tear_at = foe.hits_taken + int(c["tear"])
	elif now and lines > 0 and foe.hits_taken >= _tear_at:
		_tear_at = foe.hits_taken + 999
		_write(lines - 1, "torn")
	elif _reading and not now and _due:   # 다 받아 냈다: 새 장을 편다
		_due = false
		_write(0, "read")
	_reading = now


func _write(n: int, how: String) -> void:
	lines = n
	_w.events.push(&"debt_line", {"id": foe.id, "n": n, "how": how, "pos": foe.pos})


## 적의 판정이 떨어졌다(World._resolve_order).
func struck(e: Enemy, o: Dictionary, landed: bool) -> void:
	if not landed or e == null or e != foe or not cfg.has("debt") or o.has("lingering"):
		return
	_lap_hit = true
	var full := int(cfg["debt"]["full"])
	if lines < full:
		_write(lines + 1, "full" if lines + 1 == full else "add")


## 차례표보다 먼저 할 기술(없으면 빈 것).
func lure(e: Enemy) -> Dictionary:
	if e != foe or not cfg.has("debt"):
		return {}
	var c: Dictionary = cfg["debt"]
	if lines < int(c["full"]) or reads >= int(c["max"]) or _again > 0.0:
		return {}
	return e._move_def(str(c["move"]))


## 기술을 시작할 때: 적힌 줄만큼 장부를 더 오래 들여다본다.
func shape_move(e: Enemy, m: Dictionary) -> Dictionary:
	if e != foe or not cfg.has("debt") or str(m.get("id", "")) != str(cfg["debt"]["move"]):
		return m
	var c: Dictionary = cfg["debt"]
	if lines >= int(c["full"]) and reads < int(c["max"]) and _again <= 0.0:
		reads += 1
		_again = float(c["again"])
		_due = true
	var d := m.duplicate(true)
	d["time"] = float(m["time"]) + float(c["slow"]) * float(lines)
	return d
