class_name LanternFx
extends RefCounted
## 등불에서 켠 룬의 효과가 일어나는 자리(PassiveTree의 tree_… 사건). 기술에 건 룬의 몸짓(RuneSign)과 같은 룬은 같은 생김새로 읽히게 한다.
## 무리를 쓸면 한꺼번에 수십 번 일어난다 → 가까이 겹친 것은 앞의 몇 개만 다 그리고, 나머지는 돌과 불티만 튀긴다.
## 규칙은 안 건드린다 — 사건에 적힌 자리·넓이·시간만 받는다.

const EMBER := Color(1.0, 0.42, 0.1)
const PALE := Color(1.0, 0.8, 0.5)
const WINDOW := 0.5       ## 이 초 안에 다 그리는 수를 센다
const BURST_FULL := 4     ## 처치 폭발: 다 그리는 수
const BURST_MID := 6      ## 그다음 불만 뿜는 수
const ARC_MAX := 7

var rune: RuneFx
var path: PathFx
var sh: ShieldFx
var _used: Dictionary = {}     ## 종류 → 요즘 그린 때
var _turn := 0
var _fire: Dictionary = {}     ## 숨등을 부은 뒤 몸을 따라다니는 불
var _scar := 0.0               ## 처치 폭발이 다시 땅에 자국을 남길 수 있을 때까지(초)
var _scar_turn := false
var _waves: Array[Dictionary] = []   ## 밀려 나가는 물결
var _gales: Dictionary = {}    ## 회오리 id → 그림


func _init(shield: ShieldFx) -> void:
	sh = shield
	rune = shield.rune
	path = shield.path


func _r(a: float, b: float) -> float:
	return rune._r(a, b)


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _hero() -> Vector3:
	return _v3(rune.world.player.pos)


## 속이 찬 불. 낮은 그래픽에서는 못 그리니 옛 불 뭉치 그림으로 대신한다(안 그러면 룬이 켜져도 아무것도 안 보인다).
func _vol(kind: RuneFx.Vol, at: Vector3, dir: Vector3, half: Vector3, life: float, fire := 1.0, smoke := 1.0, b := 0.0, a := 0.0) -> void:
	if rune.solid():
		rune.volume(kind, at, dir, half, life, fire, smoke, b, a)
		return
	var wide := maxf(half.x, half.z)
	var heat := clampf(fire, 0.0, 1.05)
	match kind:
		RuneFx.Vol.SPREAD, RuneFx.Vol.RING:
			for k in 6:
				rune._puff(at + PathFx._flat_at(TAU * k / 6.0 + _r(-0.3, 0.3)) * wide * _r(0.45, 0.75) + Vector3(0, 0.5, 0), wide * 0.75, life * 0.8, 0.02 * k, heat, 0.4 * smoke, 0.6)
		RuneFx.Vol.JET, RuneFx.Vol.RIFT, RuneFx.Vol.BREATH:
			for k in 2:
				rune._puff(at + dir.normalized() * half.x * (k - 0.5) + Vector3(0, half.y * 0.4, 0), maxf(half.x * 1.3, 1.6), life * 1.2, 0.05 * k, heat, 0.4 * smoke, 0.7)
		_:
			rune._puff(at + Vector3(0, half.y * 0.45, 0), wide * 2.4, life * 1.2, 0.0, heat, 0.5 * smoke, 0.8)


## 요즘 이 종류를 몇 번 그렸나(이번 것까지 셈).
func _count(kind: String) -> int:
	var a: Array = _used.get_or_add(kind, [])
	while not a.is_empty() and rune._now - float(a[0]) > WINDOW:
		a.pop_front()
	a.append(rune._now)
	return a.size()


func on_event(e: Dictionary) -> bool:
	match e["kind"]:
		&"tree_burst":
			if bool(e.get("fx", true)):
				_burst(_v3(e["pos"]), float(e["r"]), int(e["tier"]), bool(e["chain"]))
		&"tree_arc":
			var pts: Array = e["pts"]
			for i in range(1, pts.size()):   # 한 적에게서 갈래로 튄다(줄줄이가 아니라)
				if _count("arc") > (ARC_MAX if rune.quality > 0 else 3):
					break
				rune.hop(pts[0], pts[i])
		&"tree_shock":
			_shock(_v3(e["pos"]), float(e["r"]))
		&"tree_empty":
			_empty(_v3(e["pos"]), float(e["r"]))
		&"tree_push":
			_push(_v3(e["pos"]), float(e["r"]))
		&"tree_dodge_cut":
			_dodge_cut(_v3(e["from"]), _v3(e["to"]), float(e["w"]))
		&"tree_dodge_storm":
			_dodge_storm(_v3(e["from"]), _v3(e["to"]), e["ids"])
		&"tree_fire":
			_fire_on(float(e["r"]), float(e["time"]), str(e.get("elem", "")))
		&"tree_wave":
			_wave_on(e)
		&"tree_gale":
			_gale_on(int(e["id"]), _v3(e["pos"]), float(e["r"]), float(e["t"]))
		&"tree_gale_end":
			_gale_off(int(e["id"]))
		&"tree_cheat":
			_show("endure", 1.0)
			for k in 5:
				var o := rune._flat()
				path.stone(_hero() + o * _r(1.3, 1.8), _r(0.7, 1.2), -o * 0.3, 1.2, 0.02 * k)
			rune.light(_hero() + Vector3(0, 1.4, 0), EMBER, 7.0, 7.0, 0.7)
			rune._shake(0.25)
		&"tree_echo":
			_show("echo", 0.8)
		&"tree_twin":
			_show("echo", 0.6)
		&"tree_free":
			_show("chain", 0.65)
		&"tree_feast":
			_gather(8, PALE)
		&"tree_spree":
			_spree()
		&"tree_linger":
			_linger(_v3(e["pos"]), float(e["r"]), float(e["t"]))
		&"tree_color":
			_color(_v3(e["pos"]), float(e["r"]), str(e.get("elem", "")))
		_:
			return false
	return true


# ------------------------------------------------------------------ 처치 폭발(폭발의 룬)

## 자동 룬 「파열」도 같은 몫(0.5초에 넷까지만 다 그림) 안에서 그린다.
func burst(at: Vector3, r: float) -> void:
	_burst(at, r, 1, true)


## 쓰러진 몸이 속에서부터 터진다. 셋이 번갈아 다르게: 위로 솟음 / 양옆으로 찢어짐 / 땅이 갈라지며 뿜음.
func _burst(at: Vector3, r: float, tier: int, chain: bool) -> void:
	var n := _count("burst")
	var out := (at - _hero()).normalized() if at.distance_to(_hero()) > 0.3 else rune._flat()
	var k := (0.8 if chain else 1.0) * (0.9 + 0.1 * tier)
	sh._rocks(at, out, 5 if n <= BURST_FULL else 2, 7.0 * k, 0.2, 0.9)
	for i in 6 if n <= BURST_FULL else 3:
		rune.fling(at + Vector3(0, _r(0.4, 1.1), 0), (rune._flat() + out * 0.4 + Vector3(0, _r(0.2, 1.0), 0)) * _r(4.0, 9.0) * k, _r(0.05, 0.09), _r(0.25, 0.5), Color(1.0, 0.45, 0.1, 1.8), 11.0, 1.6, 0.05)
	if n > BURST_FULL + BURST_MID:
		return
	var side := out.cross(Vector3.UP)
	if n > BURST_FULL:
		_vol(RuneFx.Vol.JET, at, out.rotated(Vector3.UP, _r(-0.8, 0.8)), Vector3(r * 0.42, 1.5, r * 0.26), 0.36, 0.9, 0.3)
		return
	_turn += 1
	match _turn % 3:
		0:
			_vol(RuneFx.Vol.BURST, at, out, Vector3(r * 0.55, r * 0.75, r * 0.55) * k, 0.55, 1.0, 0.45)
		1:
			for s: float in [-1.0, 1.0]:
				var o := (side * s + out * 0.5).normalized()
				_vol(RuneFx.Vol.JET, at + o * r * 0.32, o, Vector3(r * 0.5, 1.7, r * 0.3) * k, 0.48, 1.0, 0.4)
		_:
			_vol(RuneFx.Vol.RIFT, at, side.rotated(Vector3.UP, _r(-0.5, 0.5)), Vector3(r * 0.7, 2.3, 0.9) * k, 0.5, 1.0, 0.4)
	if _scar <= 0.0:   # 터질 때마다 금과 룬 자국을 남기면 겹쳐서 그물·물결무늬가 된다 → 한 무리에 한 번, 둘 가운데 하나만
		_scar = 1.3
		_scar_turn = not _scar_turn
		if _scar_turn:
			path.shatter(at, r * 0.5 * k, 4, 0.1, 1.2, EMBER, _r(0.0, TAU))
		else:
			rune.relic.press("burst", at, r * 0.26, 1.4)
	sh._dust(at, 1, out)
	rune.light(at + Vector3(0, 1.0, 0), EMBER, 6.5 * k, r + 3.0, 0.3)
	rune._shake(0.09 if chain else 0.14)


# ------------------------------------------------------------------ 메아리·룬빛·되받기

## 땅울림: 기술이 끝난 자리가 한 번 더 들썩인다.
func _shock(at: Vector3, r: float) -> void:
	_vol(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r, 1.5, r), 0.6, 0.85, 0.8)
	path.shatter(at, r * 0.85, 5, 0.11, 1.5, EMBER, _r(0.0, TAU))
	for k in 6:
		var o := rune._flat()
		sh._rocks(at + o * r * _r(0.2, 0.9), Vector3.ZERO, 1, 5.0, 0.18, 0.2)
		if k % 2 == 0:
			sh._dust(at + o * r * 0.7, 1, o)
	rune.light(at + Vector3(0, 0.9, 0), EMBER, 5.0, r + 3.0, 0.3)
	rune._shake(0.2)


## 다 쏟아붓기: 몸에 있던 룬빛이 한꺼번에 빠져나가 땅에 결정으로 엉긴다. 주인공 둘레는 비워 둔다.
func _empty(at: Vector3, r: float) -> void:
	_show("runelight", 1.2)
	_vol(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r, 1.4, r), 0.8, 0.95, 0.4)
	path.shatter(at, r * 0.8, 7, 0.16, 2.2, EMBER, _r(0.0, TAU))
	for k in 11 if rune.quality > 0 else 5:
		var o := PathFx._flat_at(TAU * k / 11.0 + _r(-0.25, 0.25))
		var f := _r(0.42, 0.95)
		rune.ice(at + o * r * f, _r(0.7, 1.5), o * 0.35, 0.3 * f, _r(1.2, 1.9), k % 3 == 0)
		sh._rocks(at + o * r * 0.4, o, 1, 10.0, 0.2, 0.3)
	rune.light(at + Vector3(0, 1.6, 0), PALE, 12.0, r + 4.0, 0.7)
	rune._shake(0.55)


## 되미는 힘: 맞은 힘이 발밑에서 되튀어 흙과 돌을 밖으로 민다. 불은 거의 없다(폭발과 헷갈리지 않게).
func _push(at: Vector3, r: float) -> void:
	_show("riposte", 0.7)
	_vol(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r, 0.9, r), 0.45, 0.32, 1.2)
	for k in 10:
		var o := PathFx._flat_at(TAU * k / 10.0 + _r(-0.2, 0.2))
		sh._rocks(at + o * 1.0, o, 1, 9.0, 0.17, 0.05)
		sh._dust(at + o * r * 0.35, 1, o, 1.4)
		sh._dust(at + o * r * 0.75, 1, o, 1.7)
	rune._shake(0.22)


# ------------------------------------------------------------------ 회피(칼바람의 룬)

## 스치는 칼바람: 지나간 길이 반 박자 뒤에 벌어진다. 파수꾼 = 칼금, 길잡이 = 화살 자국이 줄지어 터짐, 점등사 = 결정이 차례로 돋음.
func _dodge_cut(a: Vector3, b: Vector3, w: float) -> void:
	var len := a.distance_to(b)
	if len < 0.6:
		return
	var d := (b - a) / len
	var side := d.cross(Vector3.UP)
	match rune.world.player.class_id:
		"hunter":
			var n := clampi(int(len / 1.3), 2, 6)
			for i in n:
				var p := a + d * len * (i + 0.5) / n + side * _r(-0.3, 0.3) * w
				rune._wait(0.05 + 0.05 * i, func() -> void:
					_vol(RuneFx.Vol.JET, p, d.rotated(Vector3.UP, _r(-0.5, 0.5)), Vector3(1.1, 1.4, 0.6), 0.34, 0.85, 0.3)
					sh._rocks(p, d, 2, 6.0, 0.13, 0.5))
		"mage":
			var n := clampi(int(len / 0.9), 3, 8)
			for i in n:
				var s := 1.0 if i % 2 == 0 else -1.0
				rune.ice(a + d * len * (i + 0.5) / n + side * s * _r(0.12, 0.36) * w, _r(1.2, 2.0), d * 0.45 + side * s * 0.3, 0.05 + 0.03 * i, 1.0, true)
			_vol(RuneFx.Vol.BREATH, a.lerp(b, 0.5), d, Vector3(len * 0.55, 1.5, w * 0.42), 0.6, 0.5, 6.5)
		_:
			for s: float in [-0.3, 0.25]:
				var p := a + side * w * s
				var q := b + side * w * (s + _r(-0.15, 0.15))
				rune._wait(0.1 + 0.05 * absf(s), func() -> void:
					path.rift(path._line(p, q, 0.12), 0.11, 0.05, 1.1, EMBER))
			rune._wait(0.12, _vol.bind(RuneFx.Vol.RIFT, a.lerp(b, 0.5), d, Vector3(len * 0.5, 1.5, w * 0.3), 0.42, 0.9, 0.4))
	rune.light(a.lerp(b, 0.5) + Vector3(0, 0.9, 0), EMBER, 3.6, len * 0.5 + 3.0, 0.35)


## 지나간 자리의 폭풍: 스쳐 간 적마다 엇갈린 칼날이 잇달아 지나간다.
func _dodge_storm(a: Vector3, b: Vector3, ids: Array) -> void:
	var d := (b - a).normalized() if a.distance_to(b) > 0.1 else Vector3.RIGHT
	var cls := str(rune.world.player.class_id)
	for k in mini(ids.size(), 7 if rune.quality > 0 else 3):
		var q: Vector3 = rune.enemy_at.call(ids[k]) if rune.enemy_at.is_valid() else Vector3.INF
		if q == Vector3.INF:
			continue
		q.y = 0.0
		for j in 3:
			var o := d.rotated(Vector3.UP, [0.8, -0.8, 0.0][j] + _r(-0.2, 0.2))
			var late := 0.05 * k + 0.09 * j
			match cls:
				"hunter":
					var hit := q + o * float([0.7, -0.6, 0.0][j])
					rune.arrow_fall(hit, (o * 0.6 - Vector3.UP).normalized() * 30.0, 1.7, 0.12 + late, 1.1, EMBER, 1.6)
					if j == 2:
						rune._wait(0.12 + late, _vol.bind(RuneFx.Vol.JET, q, o, Vector3(1.5, 1.5, 0.8), 0.36, 0.9, 0.4))
					else:
						rune._wait(0.12 + late, sh._rocks.bind(hit, o, 2, 5.0, 0.14, 0.5))
				"mage":
					rune.ice(q + rune._flat() * 0.5, _r(0.8, 1.4), o * 0.4, late, 0.8, j == 0)
				_:
					rune._wait(late, _vol.bind(RuneFx.Vol.JET, q, o if j % 2 == 0 else -o, Vector3(1.9, 1.5, 0.5), 0.26, 0.9, 0.3))
					if j == 0:
						path.rift(PackedVector3Array([q - o * 1.4, q + o.cross(Vector3.UP) * 0.12, q + o * 1.4]), 0.1, 0.04, 1.0, EMBER, late)
		rune._wait(0.05 * k + 0.1, sh._rocks.bind(q, d, 2, 6.0, 0.13, 0.4))
	rune.light(a.lerp(b, 0.5) + Vector3(0, 1.2, 0), EMBER, 5.5, a.distance_to(b) + 4.0, 0.45)
	rune._shake(0.2)


# ------------------------------------------------------------------ 숨등·질풍·깨움

## 숨등을 부은 뒤: 몸 둘레 땅이 낮게 타며 따라온다. 몸을 가리지 않게 불은 무릎 높이.
func _fire_on(r: float, time: float, elem: String) -> void:
	if not _fire.is_empty():
		_fire["left"] = time
		return
	var tint := -0.55 if elem in ["bolt", "frost"] else 0.5
	_fire = {"left": time, "r": r, "acc": 0.0, "lamp": 0.0, "cold": tint < 0.0,
		"vol": rune.volume(RuneFx.Vol.GROUND, _hero(), Vector3.RIGHT, Vector3(r, 1.0, r), 1.0, tint, 0.3, 0.0, 0.0, true)}
	_gather(6, PALE)


func tick(dt: float) -> void:
	_scar -= dt
	_tick_waves(dt)
	_tick_gales(dt)
	if _fire.is_empty():
		return
	_fire["left"] = float(_fire["left"]) - dt
	var at := _hero()
	var r := float(_fire["r"])
	rune.vol_move(int(_fire["vol"]), at)
	_fire["acc"] = float(_fire["acc"]) + dt * (16.0 if rune.quality > 0 else 7.0)
	var c := Color(0.45, 0.7, 1.0, 1.7) if bool(_fire["cold"]) else Color(1.0, 0.5, 0.13, 1.9)
	while float(_fire["acc"]) > 1.0:
		_fire["acc"] = float(_fire["acc"]) - 1.0
		rune.fling(at + rune._flat() * r * _r(0.3, 1.0) + Vector3(0, 0.15, 0), Vector3(_r(-0.4, 0.4), _r(1.2, 2.8), _r(-0.4, 0.4)), _r(0.03, 0.055), _r(0.6, 1.2), c, -0.2, 0.4, 0.035, 0.0, 0.25, 0.6)
	_fire["lamp"] = float(_fire["lamp"]) - dt
	if float(_fire["lamp"]) <= 0.0:
		_fire["lamp"] = 0.35
		if not rune.solid():
			for k in 7:
				rune._puff(at + PathFx._flat_at(TAU * k / 7.0 + _r(0.0, 1.5)) * r * _r(0.5, 0.85) + Vector3(0, 0.35, 0), 1.6, 0.6, 0.05 * k, 0.9, 0.2, 0.5)
		rune.light(at + Vector3(0, 1.2, 0), Color(0.5, 0.7, 1.0) if bool(_fire["cold"]) else EMBER, 4.0, r + 3.0, 0.8, 0.2)
	if float(_fire["left"]) <= 0.0:
		rune._vol_end(int(_fire["vol"]), 0.7)
		_fire.clear()


func clear() -> void:
	if not _fire.is_empty():
		rune._vol_end(int(_fire["vol"]), 0.05)
	_fire.clear()
	_used.clear()
	for v in _waves:
		rune._vol_end(int(v["vol"]), 0.05)
	_waves.clear()
	for id: int in _gales.keys():
		_gale_off(id)


## 휩쓰는 기세: 발밑의 흙이 몸을 감고 돌며 일어난다.
func _spree() -> void:
	_show("gust", 0.7)
	_vol(RuneFx.Vol.RING, _hero(), Vector3.RIGHT, Vector3(1.9, 1.2, 1.9), 0.9, 0.3, 0.9, 17.0, 1.3)
	for k in 6:
		var o := PathFx._flat_at(TAU * k / 6.0)
		sh._dust(_hero() + o * 0.9, 1, o.cross(Vector3.UP), 1.3)
	for k in 12:
		var o := PathFx._flat_at(TAU * k / 12.0)
		rune.fling(_hero() + o * _r(0.6, 1.3) + Vector3(0, _r(0.1, 1.2), 0), o.cross(Vector3.UP) * _r(5.0, 9.0) + Vector3(0, 1.5, 0), _r(0.05, 0.08), _r(0.3, 0.6), Color(0.62, 0.5, 0.36, 0.9), 3.0, 1.0, 0.04)


## 오래 남는 빛: 끝자리에 룬 자국이 눌려 잉걸이 한동안 오른다.
func _linger(at: Vector3, r: float, time: float) -> void:
	if _count("linger") > 3:
		return
	rune.relic.press("runelight", at, r * 0.5, time + 0.8)
	for k in 14:
		rune.fling(at + rune._flat() * r * _r(0.1, 0.9), Vector3(_r(-0.3, 0.3), _r(1.0, 2.4), _r(-0.3, 0.3)), _r(0.03, 0.055), _r(0.5, 0.9), Color(1.0, 0.62, 0.25, 1.6), -0.2, 0.4, 0.035, _r(0.0, time), 0.25, 0.6)
	rune.light(at + Vector3(0, 0.8, 0), PALE, 3.0, r + 2.0, time, 0.1)


## 자동 룬이 물들어 터짐: 앞서 쓴 기술의 빛깔로 작게.
func _color(at: Vector3, r: float, elem: String) -> void:
	if _count("color") > 4:
		return
	if elem == "frost":
		for k in 3:
			var o := rune._flat()
			rune.ice(at + o * r * 0.4, _r(0.6, 1.0), o * 0.3, 0.02 * k, 0.7, k == 0)
	elif elem == "bolt":
		rune.ground_forks(at, r * 0.6, 4)
	else:
		_vol(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(r * 0.42, 1.4, r * 0.42), 0.4, 0.9, 0.3)
	sh._rocks(at, Vector3.ZERO, 2, 5.0, 0.13, 0.3)


# ------------------------------------------------------------------ 휩쓸기의 물결 · 질풍의 회오리

## 물결: 땅거죽이 한 줄로 일어서 달려 나간다. 앞줄은 솟았다 눕는 바위, 그 뒤로 먼지와 부스러기, 바위 밑에서만 불빛이 샌다.
func _wave_on(e: Dictionary) -> void:
	var d := _v3(e["dir"]).normalized()
	_waves.append({"from": _v3(e["pos"]), "d2": e["dir"], "d": d, "side": d.cross(Vector3.UP), "w": float(e["w"]), "len": float(e["len"]), "speed": float(e["speed"]),
		"at": 0.0, "row": 1.7, "n": int(e.get("n", 1)), "k": 0, "seen": false,
		"vol": rune.volume(RuneFx.Vol.WALL, _v3(e["pos"]), d, Vector3(2.0, 1.5, float(e["w"]) * 0.6), 1.0, 2.04, 0.75, 0.0, 0.0, true)})
	if int(e.get("i", 0)) == 0:
		rune._shake(0.2)
		rune.light(_v3(e["pos"]) + d * 1.5 + Vector3(0, 0.8, 0), EMBER, 4.5, 6.0, 0.35)


## 규칙이 셈하는 물결 앞자리(벽에 막히면 먼저 사라진다). 규칙 쪽에 없으면 -1.
func _wave_at(v: Dictionary) -> float:
	for q: Dictionary in rune.world.tree._waves:
		if (q["dir"] as Vector2).is_equal_approx(v["d2"]) and _v3(q["from"]).is_equal_approx(v["from"]):
			return float(q["at"])
	return -1.0


func _tick_waves(dt: float) -> void:
	var i := 0
	while i < _waves.size():
		var v := _waves[i]
		var now := _wave_at(v)
		if now >= 0.0:
			v["seen"] = true
			v["at"] = now
		else:
			v["at"] = float(v["at"]) + float(v["speed"]) * dt
		while float(v["row"]) <= float(v["at"]) and float(v["row"]) < float(v["len"]):
			_wave_row(v, float(v["row"]))
			v["row"] = float(v["row"]) + (1.15 if rune.quality > 0 else 2.0)
		rune.vol_move(int(v["vol"]), (v["from"] as Vector3) + (v["d"] as Vector3) * maxf(float(v["at"]) - 1.9, 0.3), v["d"])
		if (bool(v["seen"]) and now < 0.0) or float(v["at"]) >= float(v["len"]):
			rune._vol_end(int(v["vol"]), 0.4)
			_waves.remove_at(i)
		else:
			i += 1


func _wave_row(v: Dictionary, f: float) -> void:
	var d: Vector3 = v["d"]
	var side: Vector3 = v["side"]
	var w := float(v["w"])
	var u := f / float(v["len"])
	var c: Vector3 = (v["from"] as Vector3) + d * f
	v["k"] = int(v["k"]) + 1
	var many := int(v["n"]) > 1
	var stones := (5 if not many else 3) if rune.quality > 0 else 2
	for j in stones:   # 줄마다 자리를 엇갈려 반듯한 벽으로 보이지 않게
		var o := (float(j) + 0.5 + _r(-0.3, 0.3)) / stones - 0.5
		var bow := (0.25 - o * o) * 1.4   # 가운데가 앞선다
		var p := c + side * o * w + d * (bow + _r(-0.5, 0.5))
		var tall := _r(0.7, 1.7) * (1.0 - 0.4 * u) * (1.2 - absf(o))
		var s := Vector3(_r(1.2, 2.3), tall, _r(0.9, 1.5))
		var tilt := _r(0.35, 0.9)   # 앞으로 숙인 채 밀려 솟는다
		var sway := side * _r(-0.55, 0.55)
		sh.kit.add("crag", 0.42, func(t: float) -> Transform3D:
			var up := 1.0 - pow(1.0 - clampf(t / 0.09, 0.0, 1.0), 2.0)
			var down := smoothstep(0.17, 0.46, t)
			var lean := (Vector3.UP + d * (tilt + 1.1 * down) + sway).normalized()   # 솟았다가 가던 쪽으로 엎어진다
			return PlateKit.face(p + Vector3(0, tall * (0.35 * up - 0.7 * down) - 0.15, 0), (sway * 0.8 - d).normalized(), s, lean), 0.55, 0.02, 0.12)
	for j in 3 if rune.quality > 0 else 1:
		var p2 := c + side * _r(-0.5, 0.5) * w
		sh._rocks(p2, d, 1, 8.0 * (1.0 - 0.4 * u), 0.15, 0.25)
		sh._dust(p2, 1, d, 1.4)
		rune.fling(p2 + Vector3(0, 0.1, 0), d * _r(5.0, 10.0) + Vector3(0, _r(0.8, 3.0), 0), _r(0.04, 0.08), _r(0.25, 0.5), Color(1.0, 0.45, 0.12, 1.4), 10.0, 1.4, 0.04)
	if not rune.solid():
		rune._puff(c - d * 0.8 + Vector3(0, 0.6, 0), w * 0.6, 0.6, 0.05, 0.1, 0.9, 0.5)
	if int(v["k"]) % 3 == 1:   # 바위 밑에서 새는 숯불 빛. 불길은 없다
		rune.light(c + Vector3(0, 0.5, 0), EMBER, 2.0, 4.0, 0.35)
	if not many and int(v["k"]) % 4 == 2:
		var q := c + side * _r(-0.25, 0.25) * w
		path.rift(path._line(q - d * 0.9 - side * _r(-0.6, 0.6), q + d * 0.9 + side * _r(-0.6, 0.6), 0.2), 0.09, 0.05, 1.0, EMBER)


## 회오리: 재와 흙을 빨아올리는 흙바람. 돌이 함께 말려 돌고, 불티는 드문드문.
func _gale_on(id: int, at: Vector3, r: float, time: float) -> void:
	_gale_off(id)
	_gales[id] = {"pos": at, "r": r, "left": time + 0.3, "acc": 0.0, "lamp": 0.0, "a": _r(0.0, TAU),
		"vol": rune.volume(RuneFx.Vol.TORNADO, at, Vector3.RIGHT, Vector3(r * 1.05, 4.4, r * 1.05), 1.0, 2.055, 1.6, 0.0, 0.0, true), "stones": []}
	var g: Dictionary = _gales[id]
	for k in 9 if rune.quality > 0 else 4:   # 바람에 말려 도는 돌: 높을수록 넓게
		var h := _r(0.3, 2.6)
		var far := r * (0.35 + 0.22 * h)
		var a0 := TAU * k / 9.0 + _r(-0.3, 0.3)
		var w := _r(5.0, 7.0)
		var size := _r(0.4, 0.85)
		var ax := Vector3(_r(-1, 1), _r(-1, 1), _r(-1, 1)).normalized()
		(g["stones"] as Array).append(sh.kit.add("crag", -1.0, func(t: float) -> Transform3D:
			var up := smoothstep(0.0, 0.4, t)
			return Transform3D(Basis(ax, 6.0 * t).scaled(Vector3(1.0, 1.4, 1.1) * size),
				(g["pos"] as Vector3) + PathFx._flat_at(a0 - w * t) * far * up + Vector3(0, h * up + 0.15 * sin(t * 5.0 + a0), 0)), 0.5, 0.06))
	for k in 8:
		var o := PathFx._flat_at(TAU * k / 8.0)
		sh._dust(at + o * r * 0.6, 1, o.cross(Vector3.UP), 1.5)
	sh._rocks(at, Vector3.ZERO, 4, 6.0, 0.16, 0.2)


func _gale_off(id: int) -> void:
	if _gales.has(id):
		rune._vol_end(int(_gales[id]["vol"]), 0.45)
		for st: Variant in _gales[id]["stones"]:
			sh.kit.finish(st, 0.25)
		_gales.erase(id)


func _tick_gales(dt: float) -> void:
	for id: int in _gales.keys():
		var g: Dictionary = _gales[id]
		g["left"] = float(g["left"]) - dt
		if float(g["left"]) <= 0.0:   # 끝났다는 사건을 놓쳤을 때
			_gale_off(id)
			continue
		for q: Dictionary in rune.world.tree.gales:
			if int(q["id"]) == id:
				g["pos"] = _v3(q["pos"])
		var at: Vector3 = g["pos"]
		var r := float(g["r"])
		rune.vol_move(int(g["vol"]), at)
		g["acc"] = float(g["acc"]) + dt * (34.0 if rune.quality > 0 else 12.0)
		while float(g["acc"]) > 1.0:   # 둘레의 재·부스러기가 돌며 빨려 오른다
			g["acc"] = float(g["acc"]) - 1.0
			g["a"] = float(g["a"]) + 2.4
			var o := PathFx._flat_at(float(g["a"]))
			var h := _r(0.1, 1.6)
			var hot := _r(0.0, 1.0) < 0.35
			rune.fling(at + o * r * _r(0.45, 1.0) + Vector3(0, h, 0), o.cross(Vector3.UP) * _r(6.0, 9.0) - o * 3.0 + Vector3(0, _r(2.0, 4.5), 0), _r(0.05, 0.1), _r(0.3, 0.55),
				Color(1.0, 0.45, 0.12, 1.7) if hot else Color(0.5, 0.42, 0.33, 0.8), -1.0, 0.6, 0.045)
		g["lamp"] = float(g["lamp"]) - dt
		if float(g["lamp"]) <= 0.0:
			g["lamp"] = 0.3
			if not rune.solid():
				for k in 3:
					rune._puff(at + rune._flat() * 0.4 * (k + 1) + Vector3(0, 0.6 + 1.0 * k, 0), r * (0.7 + 0.3 * k), 0.7, 0.08 * k, 0.12, 1.0, 1.2)
			sh._dust(at + rune._flat() * r * 0.5, 1, rune._flat(), 1.5)
			sh._rocks(at + rune._flat() * r * 0.6, Vector3.ZERO, 1, 5.0, 0.13, 0.1)
			rune.light(at + Vector3(0, 1.3, 0), EMBER, 1.2, r + 1.5, 0.6, 0.2)


# ------------------------------------------------------------------ 함께 쓰는 것

## 그 룬이 주인공 곁에 잠깐 맺혔다 부서진다(어느 룬이 일했는지 읽히게). 몸을 가리지 않는 자리에.
func _show(id: String, size: float) -> void:
	if rune.quality <= 0 or _count("show") > 2:
		return
	var d := _v3(Vector2.from_angle(rune.world.player.facing))
	rune.relic.show_rune(id, rune._clear_of_hero(d.rotated(Vector3.UP, 1.9), size), size, 0.14, 1.0, size + 0.75)


## 둘레의 빛 알갱이가 몸으로 빨려 든다.
func _gather(n: int, c: Color) -> void:
	for i in n:
		var p := _hero() + rune._flat() * _r(1.6, 2.8) + Vector3(0, _r(0.2, 1.4), 0)
		var t := _r(0.25, 0.4)
		rune.fling(p, (_hero() + Vector3(0, 1.1, 0) - p) / t, _r(0.1, 0.16), t, Color(c.r, c.g, c.b, 2.2), 0.0, 0.0, 0.06, _r(0.0, 0.15))
	rune.light(_hero() + Vector3(0, 1.3, 0), c, 3.0, 5.0, 0.5)
