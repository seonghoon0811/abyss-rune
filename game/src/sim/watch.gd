class_name Watch
extends RefCounted
## 교대 나팔(g1.3.327, 무너진 외성 보루의 규칙 하나). 지도에 watch = {every, march, warn, …}가 적힌 곳에서만 돈다.
## 60초마다 담이 스스로 운다. 사람이 나팔을 불어 앞당길 수도 있다. 울리면
##  - 교대 문(door kind "watch")이 열려 그대로 선다.
##  - 수비대(faction garrison)는 싸우던 중이라도 방패를 등에 메고 줄지어 자리를 바꾼다 → 그동안 앞을 못 막는다.
##  - 약탈단(faction bw_raid)은 담이 우는 소리에 엎드린다.
##  - 사람이 불면 그 소리를 듣고 막사에서 다음 조가 나온다(불수록 많이). 「돌아가라」 가락(bulwark_tune)을 알면 안 나온다.
##  - 두 나팔을 잇따라 불면 두 행렬이 엉켜 선다.
##  - 바닥 없는 망루(watch.drop)의 병사들은 없는 바닥으로 걸어가 아래 마당에 떨어진다.
## 수비대와 약탈단은 서로 싸운다(feud). 봉화를 켜면 한동안 수비대가 먼저 덤비지 않는다(truce).
## 종이 멎으면(bulwark_boss) 수비대는 무기를 내려놓고 담을 내려간다(leave).

const GUARD := "garrison"
const RAID := "bw_raid"
const GONE_R := 28.0   ## 한 화면(약 22 × 16m) 밖

var left := 60.0                 ## 다음 교대까지(초). 층을 오가도 이어진다
var march_t := 0.0               ## 남은 행진 시간
var truce_t := 0.0               ## 봉화 뒤 수비대가 먼저 덤비지 않는 시간
var blown := 0                   ## 사람이 분 횟수(이 판)
var fallen := 0                  ## 망루에서 떨어져 아직 아래에 안 선 병사 수
var met := false                 ## 나팔을 한 번이라도 겪었나(화면 첫 설명)
var _cool: Dictionary = {}       ## "지도/나팔" → 다시 불 수 있는 시각
var _last_blow := -99.0
var _last_id := ""
var _warned := false
var _beacon := false
var _look_t := 0.0
var _called: Array[Enemy] = []   ## 불려 나온 병사(살아 있는 끝 수를 묶는다)


func on(w: World) -> bool:
	return not w.map.watch.is_empty()


func cfg(w: World) -> Dictionary:
	return w.data.section("watch")


func march_time(w: World) -> float:
	var c := cfg(w)
	return float(c["march_long"]) if w.flags.has("bulwark_heart") else float(w.map.watch.get("march", c["march"]))


## 새 지도에 들어섰다(적은 이미 섰다).
func on_load(w: World) -> void:
	march_t = 0.0
	_called = []
	if not on(w):
		return
	for e in w.enemies:
		e.duty = ""
		e.stowed = false
	left = maxf(left, 8.0)   # 들어서자마자 울리지 않게
	_warned = false
	_beacon = w.flags.has("bulwark_beacon")
	if w.flags.has("bulwark_boss"):
		_dismiss(w)
		return
	var thin := str(w.map.watch.get("thin", ""))
	if thin != "" and blown > 0:
		# 나팔로 불러낸 만큼 막사의 침상이 비어 있다
		var n := blown * int(cfg(w)["call_base"])
		for e: Enemy in w.enemies.duplicate():
			if n <= 0:
				break
			if e.rank == "normal" and str(w._pack_zone.get(e.pack, "")) == thin:
				w.drop_enemy(e)
				n -= 1
	var land: Array = w.map.watch.get("land", [])
	if fallen > 0 and land.size() == 2:
		var at := Vector2(float(land[0]), float(land[1]))
		for m in _bring(w, "garrison_husk", fallen, at):
			m.hp *= 0.6
		fallen = 0


## 나팔을 못 부는 까닭("" = 불 수 있음).
func blocked(w: World, id: String) -> String:
	if w.flags.has("bulwark_boss"):
		return "나팔에 바람이 들지 않는다. 교대는 끝났다"
	var t := float(_cool.get(w.map.id + "/" + id, -99.0)) - w.time
	return "" if t <= 0.0 else "나팔에 아직 울림이 남아 있다 (%d초)" % ceili(t)


func blow(w: World, id: String, at: Vector2) -> void:
	var c := cfg(w)
	_cool[w.map.id + "/" + id] = w.time + float(c["horn_cd"])
	var twice := id != _last_id and w.time - _last_blow <= float(c["twice"])
	_last_blow = w.time
	_last_id = id
	blown += 1
	_sound(w, true, at)
	if twice:
		_tangle(w)
	elif not w.flags.has("bulwark_tune"):
		_call(w, at)


func tick(w: World) -> void:
	if not on(w):
		return
	truce_t = maxf(truce_t - w.dt, 0.0)
	if not _beacon and w.flags.has("bulwark_beacon"):
		_beacon = true
		truce_t = float(cfg(w)["truce"])
		w.events.push(&"watch_truce", {"time": truce_t})
		for e in w.active:
			if e.faction == GUARD and e.rank == "normal" and e.duty == "":
				e.go_home()
	if w.flags.has("bulwark_boss"):
		if march_t >= 0.0:
			march_t = -1.0
			_dismiss(w)
		_look_t -= w.dt
		if _look_t <= 0.0:
			_look_t = 0.5
			_clear_left(w)
		return
	if march_t > 0.0:
		march_t -= w.dt
		if march_t <= 0.0:
			_settle(w)
	left -= w.dt
	if left <= float(w.map.watch.get("warn", 3)) and not _warned:
		_warned = true
		w.events.push(&"watch_warn", {"left": left})
	if left <= 0.0:
		_sound(w, false, Vector2.INF)
	_look_t -= w.dt
	if _look_t <= 0.0:
		_look_t = 0.4
		_feuds(w)


## 수비대가 지금 먼저 덤비지 않는가.
func holds_back(e: Enemy) -> bool:
	return truce_t > 0.0 and e.faction == GUARD and e.rank == "normal"


# ------------------------------------------------------------------ 울림

func _sound(w: World, by_hand: bool, at: Vector2) -> void:
	left = float(w.map.watch.get("every", 60))
	_warned = false
	march_t = march_time(w)
	_open_doors(w)
	w.events.push(&"watch_horn", {"by_hand": by_hand, "pos": at, "first": not met, "time": march_t})
	met = true
	_march(w)
	for e in w.active:
		if e.faction == RAID and e.rank != "named" and e.state != Enemy.State.DEAD and e.duty != "feud":
			e.set_duty("cower", float(cfg(w)["cower"]))


func _open_doors(w: World) -> void:
	for dr in w.map.doors:
		if str(dr["kind"]) == "watch":
			w.open_door(str(dr["id"]))


## 수비대 무리마다 갈 자리를 정한다: 가까운 무리와 서로 바꾸고, 짝이 없으면 지도에 적힌 바깥 자리(out)나 제자리.
func _march(w: World) -> void:
	var packs: Dictionary = {}
	for e in w.active:
		if e.faction != GUARD or e.state == Enemy.State.DEAD or e.duty == "fall":
			continue
		e.stowed = true
		if e.rank != "named" and e.rank != "boss":
			if not packs.has(e.pack):
				packs[e.pack] = []
			(packs[e.pack] as Array).append(e)
	var keys := packs.keys()
	var mid: Dictionary = {}
	for k: int in keys:
		mid[k] = _middle(packs[k])
	var goal: Dictionary = {}
	var drop: Array = w.map.watch.get("drop", [])
	if drop.size() == 3:
		var hole := Vector2(float(drop[0]), float(drop[1]))
		for k: int in keys:
			if (mid[k] as Vector2).distance_to(hole) < float(drop[2]) + 10.0:
				goal[k] = hole
				for e: Enemy in packs[k]:
					e.hole = hole
					e.hole_r = float(drop[2])
	var reach := march_time(w) * float(cfg(w)["pace"]) + 4.0
	for k: int in keys:
		if goal.has(k):
			continue
		var best := -1
		var bd := reach
		for o: int in keys:
			if o == k or goal.has(o):
				continue
			var d := (mid[k] as Vector2).distance_to(mid[o])
			if d < bd and w.nav.line_clear(mid[k], mid[o]):
				bd = d
				best = o
		if best >= 0:
			goal[k] = mid[best]
			goal[best] = mid[k]
			continue
		bd = 60.0
		var to := Vector2.INF
		for q: Array in w.map.watch.get("out", []):
			var p := Vector2(float(q[0]), float(q[1]))
			var d := (mid[k] as Vector2).distance_to(p)
			if d > 6.0 and d < bd:
				bd = d
				to = p
		goal[k] = to if to != Vector2.INF else mid[k]
	for k: int in keys:
		var g: Vector2 = goal[k]
		var dir := g - (mid[k] as Vector2)
		dir = dir.normalized() if dir.length_squared() > 0.5 else Vector2.from_angle((packs[k][0] as Enemy).facing)
		# 앞줄부터 두 줄로 선다: 가는 쪽에 가까운 병사가 앞
		var row: Array = packs[k]
		row.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.pos.dot(dir) > b.pos.dot(dir))
		for i in row.size():
			var e: Enemy = row[i]
			var slot := g - dir * (1.5 * float(i / 2)) + Vector2(-dir.y, dir.x) * (0.75 if i % 2 == 0 else -0.75)
			if not w.nav.walkable(slot):   # 구멍 자리면 그 가장자리까지 — 닿을 수 없는 곳으로 길을 찾으면 한 칸이 길게 걸린다
				slot = w.nav.nearest_walkable(slot, 3.0 + e.hole_r)
				if slot == Vector2.INF:
					slot = e.pos
			e.set_duty("march", march_t, slot, 0.28 * float(i / 2))


## 행진이 끝났다: 선 자리가 새 자리다. 방패를 다시 든다.
func _settle(w: World) -> void:
	for e in w.enemies:
		if e.faction != GUARD:
			continue
		e.stowed = false
		if e.duty == "march" or e.duty == "stand":
			e.end_duty()
	w.events.push(&"watch_settled", {})


## 두 나팔이 엇갈렸다: 두 행렬이 길 한가운데서 마주 서서 비키지 못한다.
func _tangle(w: World) -> void:
	march_t = maxf(march_t, float(cfg(w)["tangle"]))
	var n := 0
	for e in w.active:
		if e.faction == GUARD and e.duty == "march":
			e.set_duty("stand", march_t)
			n += 1
	w.events.push(&"watch_tangle", {"n": n, "time": march_t})


static func _middle(list: Array) -> Vector2:
	var s := Vector2.ZERO
	for e: Enemy in list:
		s += e.pos
	return s / float(maxi(list.size(), 1))


# ------------------------------------------------------------------ 불려 나온 조 · 떨어진 병사 · 끝

func _call(w: World, to: Vector2) -> void:
	for i in range(_called.size() - 1, -1, -1):
		if not _called[i].alive or _called[i].state == Enemy.State.DEAD:
			_called.remove_at(i)
	var c := cfg(w)
	var n := mini(mini(int(c["call_base"]) + blown, int(c["call_max"])), int(c["call_cap"]) - _called.size())
	var from := w.map.markers_of("muster")
	if n <= 0 or from.is_empty():
		return
	var at := MapDef.marker_pos(from[0])
	var list := _bring(w, "garrison_husk", n - 1, at)
	list.append_array(_bring(w, "faceless_shield", 1, at))
	var way := w.nav.find_path(at, to)
	for i in list.size():
		var e := list[i]
		var g := w.nav.nearest_walkable(to + Vector2.from_angle(TAU * float(i) / float(list.size())) * 2.6, 3.0)
		e.leash = 60.0
		e.stowed = true
		e.set_duty("march", 40.0, g if g != Vector2.INF else to, 0.3 * float(i))
		e.follow_path(way)
	_called.append_array(list)
	w.events.push(&"watch_called", {"n": list.size(), "pos": at})


func _bring(w: World, kind: String, n: int, at: Vector2) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var pack := -100
	for i in n:
		var p := w.nav.nearest_walkable(at + Vector2.from_angle(float(i) * 2.4) * (0.8 + 0.45 * sqrt(float(i))), 3.0)
		var e := w.add_enemy(kind, p if p != Vector2.INF else at)
		if i == 0:
			pack = e.pack
		else:
			w.join_pack(e, pack)
		w.level_enemy(e, w._lv_far)
		e.faction = GUARD
		out.append(e)
	return out


## 병사 하나가 바닥 없는 자리로 떨어졌다(Enemy의 fall이 끝날 때 World가 부른다).
func fell(w: World, e: Enemy) -> void:
	fallen = mini(fallen + 1, int(cfg(w)["fallen_max"]))
	w.events.push(&"watch_fell", {"pos": e.pos, "n": fallen})
	w.drop_enemy(e)


func _dismiss(w: World) -> void:
	_open_doors(w)   # 나팔이 더는 안 울리니 교대 문은 열린 채로 남는다(안 그러면 태엽 방에 영영 못 든다)
	var out := w.map.spawn
	for mk in w.map.markers_of("exit"):
		if str(mk["id"]) == "back":
			out = MapDef.marker_pos(mk)
	var i := 0
	_clear_left(w)
	for e in w.enemies:
		if e.faction == GUARD and e.state != Enemy.State.DEAD:
			e.stowed = true
			e.set_duty("leave", 999.0, out, 0.2 * float(i % 12))
			i += 1


## 임무가 끝난 수비대 가운데 화면 밖에 있는 병사는 치운다 — 수백 명이 한꺼번에 먼 문까지 길을 찾으면 게임이 멎는다.
func _clear_left(w: World) -> void:
	for e: Enemy in w.enemies.duplicate():
		if e.faction == GUARD and e.state != Enemy.State.DEAD and e.pos.distance_to(w.player.pos) > GONE_R:
			w.drop_enemy(e)


# ------------------------------------------------------------------ 수비대와 약탈단

func _feuds(w: World) -> void:
	var r := float(cfg(w)["feud_r"])
	var keep := float(cfg(w)["feud_break"])
	for e in w.active:
		if e.faction != GUARD or not _can_feud(e, w, keep):
			continue
		var best: Enemy = null
		var bd := r
		for o in w.hash.query(e.pos, r, 0.0):
			var f := o as Enemy
			if f == null or f.faction != RAID or not (_can_feud(f, w, keep) or f.duty == "feud"):
				continue
			var d := f.pos.distance_to(e.pos)
			if d < bd and w.nav.line_clear(e.pos, f.pos):
				bd = d
				best = f
		if best != null:
			e.foe = best
			e.set_duty("feud", 60.0)
			if best.duty != "feud":
				best.foe = e
				best.set_duty("feud", 60.0)


func _can_feud(e: Enemy, w: World, keep: float) -> bool:
	return e.state == Enemy.State.IDLE and e.duty == "" and e.rank == "normal" and e.pos.distance_to(w.player.pos) > keep
