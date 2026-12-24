class_name Hordes
extends RefCounted
## 몰려오는 떼(g1.3.211, 성훈 님 12-22 「몹이 왕창 오는 것도 있고 내가 돌아댕기면서 썰어 버리기도 하고」).
## 지도 표식 type = horde {at, hold 이 조건이 맞는 동안은 안 일어남, r 들어서면 시작, name, waves: [{n, mix: [적 종류…], with: [[종류, 순위], …]}]}.
## 파도마다 한 덩이(clump)씩 한쪽에서 재를 털고 일어나 쏟아져 온다. 한 떼를 거의 베면 다음 파도, 다 베면 빛 조각.
## 멀리 달아나거나 쓰러지면 떼는 도로 재가 되고, 다시 들어서면 처음부터. 지도에 새로 들어오면 다시 선다(층 사이는 유지).
## 한꺼번에 살아 있는 수(cap)와 한꺼번에 때리는 수(World.swarm_cap)를 묶어, 수는 많되 피할 틈이 있게 한다.

var done: Dictionary = {}            ## 표식 id → true(이 지도에 머무는 동안)
var on: Dictionary = {}              ## 지금 도는 떼의 표식(빈 사전 = 없음)
var wave: int = -1
var slain: int = 0
var _left: Array = []                ## 이번 파도에서 아직 안 나온 몹 [[종류, 순위], …]
var _alive: Array[Enemy] = []
var _spawn_t := 0.0
var _wave_t := 0.0
var _rest := 0.0
var _side := 0.0                     ## 지금 몰려오는 쪽(라디안) — 한 덩이씩 한쪽에서 쏟아진다
var _side_n := 0


func reset() -> void:
	done = {}
	_stop()


func _stop() -> void:
	on = {}
	wave = -1
	slain = 0
	_left = []
	_alive = []


func alive_n() -> int:
	return _alive.size()


func tick(w: World) -> void:
	var cfg: Dictionary = w.data.section("spawn").get("horde", {})
	if on.is_empty():
		_rest -= w.dt
		if _rest > 0.0 or not w.spawn_enabled or w.player.act == Player.Act.DOWN:
			return
		for mk in w.map.markers_of("horde"):
			if str(mk.get("hold", "")) != "" and w.happened(str(mk["hold"])):   # 다른 이들이 그 자리에 있는 동안은 일어나지 않는다
				continue
			if not done.has(str(mk["id"])) and w.player.pos.distance_to(MapDef.marker_pos(mk)) <= float(mk.get("r", 7.0)):
				on = mk
				w.events.push(&"horde_start", {"id": str(mk["id"]), "name": str(mk.get("name", "")), "say": str(mk.get("say", "")),
					"waves": (mk["waves"] as Array).size()})
				_next_wave(w)
				return
		return
	if w.player.act == Player.Act.DOWN or w.player.pos.distance_to(MapDef.marker_pos(on)) > float(cfg.get("quit_r", 34.0)):
		for e in _alive:
			w.remove_enemy(e)
		w.events.push(&"horde_lost", {"id": str(on["id"]), "name": str(on.get("name", ""))})
		_stop()
		_rest = 3.0
		return
	for i in range(_alive.size() - 1, -1, -1):
		if _alive[i].state == Enemy.State.DEAD or not _alive[i].alive:
			_alive.remove_at(i)
			slain += 1
	_spawn_t -= w.dt
	_wave_t += w.dt
	if not _left.is_empty():
		if _spawn_t <= 0.0 and _alive.size() < int(cfg.get("cap", 26)):
			_spawn_t = float(cfg.get("every", 0.1))
			_rise(w, _left.pop_back())
		return
	var waves: Array = on["waves"]
	if wave + 1 < waves.size():
		if _alive.size() <= int(cfg.get("next_at", 4)):
			_next_wave(w)
	elif _alive.is_empty():
		done[str(on["id"])] = true
		w.events.push(&"horde_done", {"id": str(on["id"]), "name": str(on.get("name", "")), "n": slain})
		w.horde_reward(cfg)
		_stop()


func _next_wave(w: World) -> void:
	wave += 1
	_wave_t = 0.0
	var wv: Dictionary = (on["waves"] as Array)[wave]
	var mix: Array = wv["mix"]
	_left = []
	for x: Array in wv.get("with", []):
		_left.append(x)   # 뒤에서부터 꺼내므로 센 몹은 떼 뒤에 나온다
	for i in int(wv["n"]):
		_left.append([mix[i % mix.size()], ""])
	w.events.push(&"horde_wave", {"id": str(on["id"]), "wave": wave + 1, "of": (on["waves"] as Array).size(), "n": _left.size()})


## 하나가 재를 털고 일어난다: 주인공에게서 near~far 떨어진, 걸어서 닿는 자리. 못 찾으면 표식 자리.
func _rise(w: World, spec: Array) -> void:
	var cfg: Dictionary = w.data.section("spawn").get("horde", {})
	var lo := float(cfg.get("near", 8.0))
	var hi := float(cfg.get("far", 12.0))
	var center := MapDef.marker_pos(on)
	var at := Vector2.INF
	_side_n -= 1
	if _side_n <= 0:
		_side_n = int(cfg.get("clump", 9))
		_side = w.rng.range_f(-PI, PI)
	for i in 10:
		var spread := 0.55 if i < 6 else PI   # 그쪽이 벽이면 아무 쪽이나
		var p := w.player.pos + Vector2.from_angle(_side + w.rng.range_f(-spread, spread)) * w.rng.range_f(lo, hi)
		if not w.nav.walkable(p):
			continue
		if not w.nav.line_clear(p, w.player.pos):
			var path := w.nav.find_path(p, w.player.pos)
			if path.is_empty() or path.size() > 12:
				continue
		at = p
		break
	if at == Vector2.INF:
		at = w.nav.nearest_walkable(center, 6.0)
	var e := w.add_enemy(str(spec[0]), at)
	e.apply_rank(str(spec[1]), w.data.section("spawn"), "")
	w.level_enemy(e, w._lv_far)
	e.home = center if w.nav.walkable(center) else at
	e.leash = 80.0
	e.faction = str(w.map.faction)
	e.facing = (w.player.pos - at).angle()
	e.prev_facing = e.facing
	e.rise(float(cfg.get("rise", 0.7)))
	_alive.append(e)
	w.events.push(&"horde_rise", {"id": e.id, "pos": at})
