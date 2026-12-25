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
		rune.volume(RuneFx.Vol.JET, at, out.rotated(Vector3.UP, _r(-0.8, 0.8)), Vector3(r * 0.42, 1.5, r * 0.26), 0.36, 0.9, 0.3)
		return
	_turn += 1
	match _turn % 3:
		0:
			rune.volume(RuneFx.Vol.BURST, at, out, Vector3(r * 0.55, r * 0.75, r * 0.55) * k, 0.55, 1.0, 0.45)
		1:
			for s: float in [-1.0, 1.0]:
				var o := (side * s + out * 0.5).normalized()
				rune.volume(RuneFx.Vol.JET, at + o * r * 0.32, o, Vector3(r * 0.5, 1.7, r * 0.3) * k, 0.48, 1.0, 0.4)
		_:
			rune.volume(RuneFx.Vol.RIFT, at, side.rotated(Vector3.UP, _r(-0.5, 0.5)), Vector3(r * 0.7, 2.3, 0.9) * k, 0.5, 1.0, 0.4)
	if n <= 2:   # 터질 때마다 금을 남기면 무리 싸움 바닥이 그물이 된다
		path.shatter(at, r * 0.72 * k, 4, 0.1, 1.5, EMBER, _r(0.0, TAU))
		rune.relic.press("burst", at, r * 0.32, 1.8)
	sh._dust(at, 1, out)
	rune.light(at + Vector3(0, 1.0, 0), EMBER, 6.5 * k, r + 3.0, 0.3)
	rune._shake(0.09 if chain else 0.14)


# ------------------------------------------------------------------ 메아리·룬빛·되받기

## 땅울림: 기술이 끝난 자리가 한 번 더 들썩인다.
func _shock(at: Vector3, r: float) -> void:
	rune.volume(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r, 1.5, r), 0.6, 0.85, 0.8)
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
	rune.volume(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r, 1.4, r), 0.8, 0.95, 0.4)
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
	rune.volume(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r, 0.9, r), 0.45, 0.32, 1.2)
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
					rune.volume(RuneFx.Vol.JET, p, d.rotated(Vector3.UP, _r(-0.5, 0.5)), Vector3(1.1, 1.4, 0.6), 0.34, 0.85, 0.3)
					sh._rocks(p, d, 2, 6.0, 0.13, 0.5))
		"mage":
			var n := clampi(int(len / 0.9), 3, 8)
			for i in n:
				rune.ice(a + d * len * (i + 0.5) / n + side * _r(-0.35, 0.35) * w, _r(0.5, 1.0), d * 0.3, 0.05 + 0.04 * i, 0.9, i % 2 == 0)
		_:
			for s: float in [-0.3, 0.25]:
				var p := a + side * w * s
				var q := b + side * w * (s + _r(-0.15, 0.15))
				rune._wait(0.1 + 0.05 * absf(s), func() -> void:
					path.rift(path._line(p, q, 0.12), 0.11, 0.05, 1.1, EMBER))
			rune._wait(0.12, rune.volume.bind(RuneFx.Vol.RIFT, a.lerp(b, 0.5), d, Vector3(len * 0.5, 1.5, w * 0.3), 0.42, 0.9, 0.4))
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
					rune.arrow_fall(q + rune._flat() * 0.4, (o * 0.5 - Vector3.UP).normalized() * 30.0, 0.9, 0.12 + late, 0.9, EMBER, 1.6)
				"mage":
					rune.ice(q + rune._flat() * 0.5, _r(0.8, 1.4), o * 0.4, late, 0.8, j == 0)
				_:
					rune._wait(late, rune.volume.bind(RuneFx.Vol.JET, q, o if j % 2 == 0 else -o, Vector3(1.9, 1.5, 0.5), 0.26, 0.9, 0.3))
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
		rune.light(at + Vector3(0, 1.2, 0), Color(0.5, 0.7, 1.0) if bool(_fire["cold"]) else EMBER, 4.0, r + 3.0, 0.8, 0.2)
	if float(_fire["left"]) <= 0.0:
		rune._vol_end(int(_fire["vol"]), 0.7)
		_fire.clear()


func clear() -> void:
	if not _fire.is_empty():
		rune._vol_end(int(_fire["vol"]), 0.05)
	_fire.clear()
	_used.clear()


## 휩쓰는 기세: 발밑의 흙이 몸을 감고 돌며 일어난다.
func _spree() -> void:
	_show("gust", 0.7)
	rune.volume(RuneFx.Vol.RING, _hero(), Vector3.RIGHT, Vector3(1.9, 1.2, 1.9), 0.9, 0.3, 0.9, 17.0, 1.3)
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
		rune.volume(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(r * 0.42, 1.4, r * 0.42), 0.4, 0.9, 0.3)
	sh._rocks(at, Vector3.ZERO, 2, 5.0, 0.13, 0.3)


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
