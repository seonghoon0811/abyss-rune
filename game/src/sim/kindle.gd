class_name Kindle
extends RefCounted
## 타오름(g1.3.218, 기획서 17 2-4): 이어 벨수록 내 등불이 달아오르고, 끝까지 달아오르면 그 땅의 큰 무리가 일어난다.
## 숫자는 balance.json의 kindle. 점수·식는 빠르기에는 scale을 곱한다(시험 구역의 적 수가 기획서의 들판보다 적어서).
##
##   점수  적 kill · 정예 elite · 손으로 쓴 기술의 룬빛 1마다 rune · 궁극기 ult. hold초 동안 보태지 않으면 1초에 decay씩 식는다.
##   1단   쉬던 무리가 이쪽을 본다        2단   정예 무리가 화면 밖에서 걸어 들어온다
##   3단   hush초 고요 뒤 땅에서 waves번 일어난다. 쉬던 다른 무리는 끼어들지 않는다.
## 1·2단에서 밝힌 귀환 등불 곁 G = 달아오른 빛을 옮기고 빛 조각을 받는다(큰 무리를 부르지 않는 길).

enum Phase { CALM, HUSH, HORDE }
const PACK_BASE := 100000   ## 불러낸 무리 번호(지도 무리와 안 겹치고, 다시 생김 규칙에도 안 들어감)

var cfg: Dictionary = {}
var heat := 0.0
var step := 0
var phase := Phase.CALM
var hordes_won := 0            ## 시험·봇
var hordes_called := 0
var center := Vector2.ZERO     ## 큰 무리가 일어난 자리
var wave := 0
var _idle_t := 0.0             ## 마지막으로 보탠 뒤 지난 시간
var _rest_t := 0.0             ## 큰 무리 뒤 쉬는 시간(점수가 안 쌓임)
var _phase_t := 0.0
var _spent := 0.0              ## 지난 칸까지 본 기술 룬빛 합
var _ults := 0
var _queue: Array[Dictionary] = []   ## 이제 일어날 몸 {t, kind, at}
var _mobs: Array[Enemy] = []
var _pack := PACK_BASE
var _elite_sent := false
var _far_t := 0.0


func _init(c: Dictionary) -> void:
	cfg = c


func reset(p: Player) -> void:
	heat = 0.0
	step = 0
	phase = Phase.CALM
	wave = 0
	_idle_t = 0.0
	_rest_t = 0.0
	_queue.clear()
	_mobs.clear()
	_elite_sent = false
	_spent = p.rune_spent
	_ults = p.ult_n


func here(w: World) -> bool:
	return w.zone_id in ((cfg.get("zones", {}) as Dictionary).get(w.map.id, []) as Array)


func _k() -> float:
	return float(cfg["scale"])


func at_step(n: int) -> float:
	return float((cfg["steps"] as Array)[n - 1]) * _k()


## 큰 무리가 다가오는 동안 쉬던 무리는 끼어들지 않는다.
func calms(e: Enemy, w: World) -> bool:
	return phase != Phase.CALM and e.pack < PACK_BASE and e.pos.distance_to(w.player.pos) <= float(cfg["calm_r"])


## 1단부터 쉬던 무리가 불빛 쪽을 본다.
func stares(e: Enemy, w: World) -> bool:
	return step >= 1 and phase == Phase.CALM and e.pos.distance_to(w.player.pos) <= float(cfg["stare_r"])


func add(v: float, w: World) -> void:
	if v <= 0.0 or phase != Phase.CALM or _rest_t > 0.0 or not here(w):
		return
	heat += v
	_idle_t = 0.0
	var n := 0
	for i in 3:
		if heat >= at_step(i + 1):
			n = i + 1
	if n > step:
		step = n
		w.events.push(&"kindle_step", {"step": n})
		if n >= 2 and not _elite_sent:
			_elite_sent = true
			_send_elites(w)
		if n == 3:
			phase = Phase.HUSH
			_phase_t = 0.0
			hordes_called += 1
			w.events.push(&"horde_hush", {"time": float(cfg["hush"])})


func on_kill(e: Enemy, w: World) -> void:
	add(float(cfg["elite"] if e.rank != "normal" else cfg["kill"]), w)


func tick(w: World) -> void:
	var p := w.player
	var used := p.rune_spent - _spent
	_spent = p.rune_spent
	if used > 0.0:
		add(used * float(cfg["rune"]), w)
	if p.ult_n != _ults:
		_ults = p.ult_n
		add(float(cfg["ult"]), w)
	_rest_t = maxf(_rest_t - w.dt, 0.0)
	match phase:
		Phase.CALM:
			_idle_t += w.dt
			if heat > 0.0 and _idle_t > float(cfg["hold"]):
				heat = maxf(heat - float(cfg["decay"]) * _k() * w.dt, 0.0)
				if heat <= 0.0 and step > 0:
					step = 0
					_elite_sent = false
					w.events.push(&"kindle_step", {"step": 0})
		Phase.HUSH:
			_phase_t += w.dt
			if _phase_t >= float(cfg["hush"]):
				phase = Phase.HORDE
				wave = 0
				_far_t = 0.0
				center = p.pos
				_next_wave(w)
		Phase.HORDE:
			_tick_horde(w)


func _tick_horde(w: World) -> void:
	_phase_t += w.dt
	var p := w.player
	for i in range(_queue.size() - 1, -1, -1):
		_queue[i]["t"] = float(_queue[i]["t"]) - w.dt
		if float(_queue[i]["t"]) <= 0.0:
			_rise(w, _queue[i])
			_queue.remove_at(i)
	var alive := 0
	for m in _mobs:
		if m.alive and m.state != Enemy.State.DEAD:
			alive += 1
	_far_t = _far_t + w.dt if p.pos.distance_to(center) > float(cfg["leave_r"]) else 0.0
	if p.act == Player.Act.DOWN or _far_t > float(cfg["leave_t"]):
		_finish(w, false)
	elif _queue.is_empty():
		var waves: Array = cfg["waves"]
		if wave < waves.size():
			if alive <= int(cfg["next_left"]) or (_phase_t >= float(cfg["next_t"]) and alive + (waves[wave] as Array).size() <= int(cfg["alive_max"])):
				_next_wave(w)
		elif alive == 0:
			_finish(w, true)


## 다음 물결: 둘레에 자리를 잡고(금이 먼저 간다) warn초 뒤부터 하나씩 일어난다.
func _next_wave(w: World) -> void:
	var kinds: Array = (cfg["waves"] as Array)[wave]
	wave += 1
	_phase_t = 0.0
	var ring: Array = cfg["ring"]
	var spots: Array[Vector2] = []
	var turn := w.wander_rng.range_f(-PI, PI)
	for i in kinds.size():
		var a := turn + TAU * float(i) / float(kinds.size())
		for k in 6:   # 막힌 쪽이면 조금씩 돌려 본다
			var r := w.wander_rng.range_f(float(ring[0]), float(ring[1]))
			var at := w.nav.nearest_walkable(w.player.pos + Vector2.from_angle(a + 0.5 * k) * r, 1.5)
			if at != Vector2.INF and at.distance_to(w.player.pos) > float(ring[0]) * 0.6 and w.nav.line_clear(w.player.pos, at):
				spots.append(at)
				_queue.append({"t": float(cfg["warn"]) + float(cfg["stagger"]) * i, "kind": str(kinds[i]), "at": at})
				break
	w.events.push(&"horde_wave", {"n": wave, "of": (cfg["waves"] as Array).size(), "spots": spots, "warn": float(cfg["warn"])})


func _rise(w: World, q: Dictionary) -> void:
	var e := _call(w, str(q["kind"]), q["at"])
	var rt: Array = cfg["rise"]
	e.rise(w.wander_rng.range_f(float(rt[0]), float(rt[1])))
	_mobs.append(e)
	w.events.push(&"enemy_rise", {"id": e.id, "pos": e.pos, "time": e.rise_time})


## 2단: 정예 하나와 졸개가 화면 밖 걷는 길에서 들어온다(순간이동해 나타나지 않게).
func _send_elites(w: World) -> void:
	var base := w.wander_rng.range_f(-PI, PI)
	var r := float(cfg["elite_r"])
	for i in 12:
		var at := w.nav.nearest_walkable(w.player.pos + Vector2.from_angle(base + TAU * i / 12.0) * r, 2.0)
		if at == Vector2.INF or w.turns.on_screen(at, w.player.pos):
			continue
		var path := w.nav.find_path(at, w.player.pos)
		if path.is_empty():
			continue
		var kinds: Array = cfg["elite_pack"]
		for k in kinds.size():
			var spot := w.nav.nearest_walkable(at + Vector2.from_angle(TAU * k / kinds.size()) * (1.3 if k > 0 else 0.0), 2.0)
			if spot != Vector2.INF:
				_call(w, str(kinds[k]), spot).wake()
		w.events.push(&"kindle_elite", {"pos": at})
		return


func _call(w: World, kind: String, at: Vector2) -> Enemy:
	_pack += 1
	w._spawn_pack(_pack, {"mobs": [{"kind": kind, "at": at}], "faction": str(cfg["faction"])})
	var e: Enemy = (w._packs[_pack] as Array)[0]
	e.called = true
	e.aggro = 99.0
	e.leash = 90.0
	e.facing = (w.player.pos - at).angle()
	e.prev_facing = e.facing
	w.turns.enlist(e)
	return e


func _finish(w: World, won: bool) -> void:
	phase = Phase.CALM
	heat = 0.0
	step = 0
	_elite_sent = false
	_rest_t = float(cfg["rest"])
	_queue.clear()
	if won:
		hordes_won += 1
		_pay(w, int(cfg["win_shards"]), "horde")
	else:
		for m in _mobs:
			if m.alive and m.state != Enemy.State.DEAD:
				m.crumble()   # 부른 빛이 멀어지면 다시 재로 돌아간다(처치로 세지 않음)
	_mobs.clear()
	w.events.push(&"horde_end", {"won": won, "shards": int(cfg["win_shards"]) if won else 0})


func _pay(w: World, n: int, source: String) -> void:
	w.player.growth.add_shards(n)
	w.events.push(&"shards_gained", {"n": n, "pos": w.player.pos, "source": source})


## 옮길 수 있나: 1단 이상이고 밝힌 귀환 등불이 bank_r 안.
func can_bank(w: World) -> bool:
	if step < 1 or phase != Phase.CALM:
		return false
	for mk in w.map.markers_of("lamp"):
		if w.is_lamp_lit(str(mk["id"])) and MapDef.marker_pos(mk).distance_to(w.player.pos) <= float(cfg["bank_r"]):
			return true
	return false


## 달아오른 빛을 귀환 등불에 옮긴다.
func bank(w: World) -> bool:
	if not can_bank(w):
		return false
	var n := int((cfg["bank"] as Array)[step - 1])
	heat = 0.0
	step = 0
	_elite_sent = false
	_pay(w, n, "bank")
	w.events.push(&"kindle_banked", {"shards": n})
	return true
