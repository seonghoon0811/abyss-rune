class_name AxeFx
extends Node3D
## 양손도끼 기술 열둘의 모습. 불보다 땅이 주인공이다: 쪼개지는 땅, 솟는 바위, 떠올라 함께 도는 돌, 집채만 한 룬 도끼날.
## 불은 갈라진 틈과 도끼 홈에서만 샌다. 부품(먼지·돌·금·판)은 ShieldFx와 같은 것을 쓰고, 사건·장판·탄만 읽는다.

const SKILLS := ["baramgaebi", "jangjak", "gorang", "seongkeum", "maetdol", "geuruteogi", "byeorang", "ure", "areumdeuri", "supgil", "neodeol", "goljjagi"]
const ZONES := ["pillars", "rift"]
const EMBER := Color(1.0, 0.46, 0.13)
const CHASM := Color(0.45, 0.19, 0.05)   ## 벌어진 틈 바닥: 거의 검고, 껍질 사이로만 깊은 잿불
const VIOLET := Color(0.44, 0.24, 0.62)

var world: World
var player_view: ActorView
var rune: RuneFx
var path: PathFx
var sh: ShieldFx
var quality := 1
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _last_t := 99.0
var _last_key := &""
var _acc := 0.0
var _zones: Dictionary = {}
var _wheels: Dictionary = {}
var _orbit: Array[Dictionary] = []   ## 거신의 원무: 떠올라 함께 도는 바위 {p, a, r, h, s}
var _held: Array[Dictionary] = []


func setup(w: World, pv: ActorView, shield: ShieldFx) -> void:
	world = w
	player_view = pv
	sh = shield
	rune = shield.rune
	path = shield.path
	_rng.seed = 733


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _skill(key: Variant) -> String:
	return str((world.player.skills.get(StringName(str(key)), {}) as Dictionary).get("id", ""))


func owns(z: Dictionary) -> bool:
	return str(z["kind"]) in ZONES and _skill(z["key"]) in SKILLS


func takes(pr: Dictionary) -> bool:
	return str(pr["style"]) == "spin_blade" and _skill(pr.get("key", &"")) in SKILLS


# ------------------------------------------------------------------ 부품

## 집채만 한 도끼(손에 든 것과 같은 모델: 룬 도끼날만 세우면 검은 천으로 보였다). mesh의 날 = +x, 자루 = -y. from → to(각)로 몸 둘레를 휩쓴다.
func _sweep_axe(at: Vector3, d: Vector3, reach: float, from: float, to: float, run: float, h := 1.0, late := 0.0, heat := 1.2) -> void:
	var s := reach * 0.3
	sh.kit.add("real_axe", run + 0.16, func(t: float) -> Transform3D:
		var u := smoothstep(0.0, run, t)
		var o := d.rotated(Vector3.UP, lerpf(from, to, u))
		var go := o.cross(Vector3.UP) * signf(from - to)
		return Transform3D(Basis(go * s, o * s, go.cross(o) * s), at + o * (reach - s * 1.05) + Vector3(0, h, 0)), heat, 0.03, 0.14, late)


## 도끼날이 훑은 둘레: 땅이 띠로 뒤집히고, 틈에서 불이 샌다. 고리가 아니라 드문드문 끊긴다.
func _churn(at: Vector3, r: float, from: float, ang: float, run: float, k := 1.0) -> void:
	var n := maxi(4, int(absf(ang) * r / 1.7))
	for i in n:
		var f := (i + _r(0.2, 0.8)) / n
		var o := PathFx._flat_at(from + ang * f)
		var go := Vector3(-o.z, 0, o.x) * signf(ang)
		var p := at + o * r * _r(0.84, 1.04)
		rune._wait(run * f, func() -> void:
			sh._dust(p, 1, (o + go).normalized(), 1.2)
			if _rng.randf() < 0.65:
				sh._rocks(p, (go + o * 0.5).normalized(), 2, 5.5 * k, 0.2, 0.3))
		if i % 3 == 0:
			path.stone(p + o * 0.3, _r(0.5, 1.1) * k, (o * 0.7 + go * 0.6), _r(0.9, 1.6), run * f)
		if i % 4 == 0 and path._rifts.size() < 22:   # (잇달아 휘두르면 틈이 잔조각처럼 널린다 → 드물게) 둘레를 따라 이은 고리가 아니라, 날이 물었다 놓은 자리마다 비스듬히 찢긴 틈
			var b := p + go * _r(1.0, 1.9) + o * _r(0.3, 1.0)
			path.rift(PackedVector3Array([p - go * 0.5 - o * 0.7, p + o * _r(-0.15, 0.15), b]), _r(0.16, 0.3) * k, 0.06, _r(1.4, 2.0), EMBER, run * f, true)
	# 도끼날이 끌고 도는 흙먼지와 불
	rune.volume(RuneFx.Vol.BLADE, at, PathFx._flat_at(from + ang * 0.5), Vector3(r * 1.25, 2.1, r * 1.25), maxf(run * 1.9, 0.42), 0.6 * k, 0.8, ang, r)


## 앞으로 내달리며 쪼개지는 땅: 가운데 골 + 양쪽에 들린 바위 + 골에서 치솟는 불.
func _cleave(a: Vector3, b: Vector3, half: float, run: float, k := 1.0, fire := 1.0) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP)
	var len := a.distance_to(b)
	path.rift(path._line(a, b, 0.32), half, run, 3.4, EMBER, 0.0, true)
	var n := int(len / 1.1)
	for i in n:
		var f := (i + 0.5) / n
		var p := a + d * len * f
		for s: float in [-1.0, 1.0]:
			if _rng.randf() < 0.8:
				path.stone(p + side * s * (half + _r(0.2, 0.6)), _r(0.7, 1.7) * k * (1.0 - 0.35 * f), side * s * _r(0.5, 0.95) + d * 0.2, _r(1.5, 2.8), run * f)
		if i % 2 == 0:
			rune._wait(run * f, func() -> void:
				sh._dust(p, 2, side * (1.0 if _rng.randf() < 0.5 else -1.0), 1.3)
				sh._rocks(p, d * 0.6, 3, 7.0 * k, 0.24, 0.4))
	if fire > 0.0:
		for j in maxi(1, int(len / 6.0)):
			var f2 := (j + 0.5) / maxi(1, int(len / 6.0))
			rune._wait(run * f2, rune.volume.bind(RuneFx.Vol.RIFT, a + d * len * f2, d, Vector3(len * 0.5 / maxi(1, int(len / 6.0)) + 0.6, 1.5 + 0.8 * k, half * 2.4), 0.75, 0.75 * fire, 0.7))


func _slam(at: Vector3, r: float, k := 1.0) -> void:
	sh._cracks(at, r, 6 + int(r * 0.5), 0.2 * k, 2.8)
	sh._dust(at, 5 + int(r), Vector3.ZERO, 1.4)
	sh._rocks(at, Vector3.ZERO, 8 + int(r), 7.0 * k, 0.3, 0.35)
	for i in 5 + int(r):
		var o := PathFx._flat_at(TAU * i / (5 + int(r)) + _r(-0.25, 0.25))
		path.stone(at + o * r * _r(0.55, 0.95), _r(0.6, 1.4) * k, o * _r(0.5, 0.95), _r(1.2, 2.4), 0.03)
	rune.light(at + Vector3(0, 1.4, 0), EMBER, 9.0 * k, r + 4.0, 0.4)


func _let_go(out := 0.2) -> void:
	for p in _held:
		sh.kit.finish(p, out)
	_held.clear()


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> bool:
	match e["kind"]:
		&"skill_strike":
			var id := _skill(e["key"])
			if not id in SKILLS:
				return false
			_strike(id, e)
			return true
		&"proj_fire", &"proj_bounce", &"proj_hit", &"proj_turn", &"proj_hold", &"proj_grind", &"proj_end":
			var pid := int(e.get("id", -1))
			if str(e.get("style", "")) != "spin_blade" or not (_wheels.has(pid) or _skill(e.get("skey", &"")) in SKILLS):
				return false
			if e["kind"] == &"proj_grind":   # 제자리에서 갈아 낸다
				var g := _v3(e["pos"])
				sh._rocks(g, Vector3.ZERO, 6, 7.0, 0.22, 0.6)
				path.crack(g, sh._flat(), 2.6, 0.14, 1.6, EMBER)
				rune._shake(0.12)
			return true
		&"kill_split":   # 두 쪽으로 갈라진 몸이 날아간 자리: 갈라진 선 하나와 불티
			if not _skill(e["skey"]) in SKILLS:
				return false
			var o := _v3(e["dir"]).normalized()
			for s: float in [-0.35, 0.35]:
				rune.volume(RuneFx.Vol.JET, _v3(e["pos"]) + o.rotated(Vector3.UP, s) * 1.6, o.rotated(Vector3.UP, s), Vector3(2.0, 1.2, 0.7), 0.4, 0.7, 0.5)
			return true
		&"zone_tick":
			if not _zones.has(int(e["id"])):
				return false
			if str(_zones[int(e["id"])]["kind"]) == "rift":
				_rift_tick(_zones[int(e["id"])])
			return true
		&"delayed_strike":
			if not _skill(e["key"]) in SKILLS:
				return false
			var at := _v3(e["pos"])
			var d := _v3(e["dir"]).normalized()
			match str(e["sub"]):
				"post_shatter":
					_post_break(at, d, float(e["radius"]))
				"rift_close", "zone_end_hit":
					pass   # _zone_off가 틈이 닫히는 모습을 그린다
				"arm_echo":
					_sweep_axe(at, d, maxf(float(e["radius"]), 5.0), -1.5, 1.5, 0.16, 1.2)
					_churn(at, float(e["radius"]) * 0.8, atan2(d.z, d.x) - 1.3, 2.6, 0.14)
				"kill_split":
					sh._rocks(at, d, 4, 8.0, 0.2, 0.5)
				_:
					if str(e["shape"]) == "circle":
						_slam(_v3(e["center"]), maxf(float(e["radius"]), 1.2), 0.8)
					else:
						_cleave(at, at + d * maxf(float(e["radius"]), 3.0), 0.3, 0.1, 0.8, 0.6)
			return true
	return false


func _strike(id: String, e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var c := _v3(e.get("center", e["pos"]))
	var d := _v3(e["dir"]).normalized()
	var i := int(e["i"])
	var r := float(e["radius"])
	var st := sh._strike_def(e["key"], i)
	var turn := atan2(d.z, d.x)
	match id:
		"baramgaebi":   # 바퀴마다 긁힌 땅에서 바위가 떠올라 함께 돌고, 마지막에 쏟아진다
			if i < 3:
				_sweep_axe(at, d, r, -3.0, 3.0, 0.3, 0.8, 0.0, 1.0)
				_churn(at, r, turn + 3.0, -5.6, 0.3, 0.8 + 0.15 * i)
				_lift(at, r * 0.82, 4 + i * 2)
				rune.light(at + Vector3(0, 1.6, 0), EMBER, 6.0, r + 4.0, 0.3)
				rune._shake(0.2 + 0.08 * i)
			else:
				_spill(r)
				_slam(at, r * 0.75, 1.0)
				rune._shake(0.65)
		"jangjak":
			if i == 0:   # 도끼머리가 박힌다
				sh._cracks(c, 2.6, 5, 0.18, 2.6)
				rune.volume(RuneFx.Vol.BURST, c, d, Vector3(1.9, 2.3, 1.9), 0.55, 0.8, 0.8)
				sh._dust(c, 6)
				rune.light(c + Vector3(0, 1.2, 0), EMBER, 10.0, 8.0, 0.35)
				rune._shake(0.55)
			else:
				var o := d.rotated(Vector3.UP, -deg_to_rad(float(st.get("turn", 0.0))))
				_cleave(at + o * 1.2, at + o * (float(st.get("length", 9.0)) + 0.6), 0.5, 0.14, 1.0)
				rune._shake(0.35)
		"gorang":
			var pts: Array = e.get("pts", [])
			var a := _v3(e.get("from", e["pos"]))
			var b := at
			if pts.size() > 1:
				a = _v3(pts[0])
				b = _v3(pts[-1])
			if i == 0:   # 끌고 온 골
				if a.distance_to(b) > 1.0:
					path.rift(path._line(a, b, 0.22), 0.34, 0.05, 2.2, EMBER)
			elif i == 1:   # 쳐올림
				_sweep_axe(at, d, 3.2, 0.9, -0.9, 0.12, 1.1)
				sh._rocks(at + d * 1.4, d, 9, 9.0, 0.28, 0.5)
				sh._dust(at + d * 1.4, 4, d)
			elif a.distance_to(b) > 1.0:   # 골 전체에서 녹은 바위가 치솟는다
				var go := (b - a).normalized()
				var len := a.distance_to(b)
				var n := maxi(3, int(len / 1.5))
				for k in n:
					var p := a + go * len * (k + 0.5) / n + go.cross(Vector3.UP) * _r(-0.5, 0.5)
					var late := 0.02 * k
					path.stone(p, _r(1.5, 2.9), go * _r(-0.2, 0.3) + go.cross(Vector3.UP) * _r(-0.35, 0.35), _r(1.0, 1.7), late)
					rune._wait(late, sh._rocks.bind(p, Vector3.ZERO, 5, 8.0, 0.24, 1.0))
				for k in 2:
					rune.volume(RuneFx.Vol.RIFT, a + go * len * (0.25 + 0.5 * k), go, Vector3(len * 0.28, 2.6, 1.3), 0.85, 0.9, 0.8)
				path.rift(path._line(a, b, 0.3), 0.7, 0.08, 3.2, Color(0.8, 0.32, 0.08))
				rune.light(a.lerp(b, 0.5) + Vector3(0, 1.8, 0), EMBER, 11.0, len * 0.6 + 4.0, 0.55)
				rune._shake(0.6)
		"seongkeum":
			var big := 1.0 if i == 0 else 1.3
			_slam(at, r, big)
			rune.volume(RuneFx.Vol.SPREAD if i > 0 else RuneFx.Vol.BURST, at, d, Vector3(r * 0.75, 1.8 * big, r * 0.75), 0.6, 0.85, 0.5)
			rune._shake(0.45 if i == 0 else 0.75)
		"maetdol":
			sh._dust(at + d, 4, d)
		"geuruteogi":
			if i == 0:   # 앞쪽 땅이 한 덩어리로 뜯겨 일어선다
				_heave(at, d, r)
			else:        # 후려쳐 날려 보낸다
				_let_go(0.05)
				sh._shatter(at + d * 3.0, d, 20, 15.0)
				sh._rocks(at + d * 2.5, d, 18, 13.0, 0.42, 0.3)
				_sweep_axe(at, d, r * 0.8, -1.2, 1.2, 0.12, 1.4)
				path.shatter(at + d * 1.2, r, 5, 0.18, 2.4, EMBER, atan2(d.z, d.x) - 0.8, 1.6)
				for k in 5:
					var o := d.rotated(Vector3.UP, (k - 2) * 0.32)
					sh._dust(at + o * r * 0.7, 2, o, 1.6)
				rune.volume(RuneFx.Vol.JET, at + d * r * 0.55, d, Vector3(r * 0.55, 2.4, r * 0.4), 0.5, 0.8, 0.45)
				rune.light(at + d * 3.0 + Vector3(0, 1.5, 0), EMBER, 10.0, r + 3.0, 0.4)
				rune._shake(0.8)
		"byeorang":
			if str(st.get("look", "")) == "giant_axe" or i == 0:
				_cleave(at + d * 1.6, at + d * (float(st.get("length", 12.0)) + 2.0), 0.95, 0.12, 1.3)
				rune.volume(RuneFx.Vol.BURST, at + d * 6.0, d, Vector3(3.6, 3.4, 2.8), 0.7, 1.0, 0.45)
				rune.light(at + d * 6.0 + Vector3(0, 2.4, 0), EMBER, 15.0, 16.0, 0.6)
				rune._shake(1.0)
			else:        # 줄지어 솟는 봉우리: 뒤로 갈수록 높다
				for k in 4:
					var o := PathFx._flat_at(TAU * k / 4.0 + _r(0.0, 1.0))
					path.stone(c + o * _r(0.3, 1.1), (_r(1.6, 2.2) if k > 0 else 3.4) + 0.25 * i, o * _r(0.1, 0.4) + d * 0.15, _r(1.6, 2.6), 0.015 * k)
				sh._rocks(c, Vector3.ZERO, 7, 8.0, 0.28, 0.4)
				sh._dust(c, 3, Vector3.ZERO, 1.5)
				rune._shake(0.3)
		"ure":
			match str(st.get("look", "")):
				"sky_bolt":
					rune.sky_bolt(at + d * 0.6, r * 0.6, 1.3)
					rune.ground_forks(at, r * 0.8, 6)
					for k in 7:   # 번개가 땅을 타고 멀리까지
						var o := PathFx._flat_at(TAU * k / 7.0 + _r(-0.3, 0.3))
						rune._wait(0.03 + 0.012 * k, rune.bolt_node.bind(at + o * r * _r(0.55, 0.9) + Vector3(0, 0.3, 0), 1.2))
					for k in _orbit.size():   # 떠 있던 바위가 한꺼번에 깨진다
						sh._rocks(_orbit[k]["at"], Vector3.ZERO, 3, 7.0, 0.2, 0.2)
					_orbit_clear(0.05)
					_slam(at, r * 0.45, 1.1)
					rune._shake(1.0)
				"rock_rise":
					sh._cracks(at, r * 0.85, 6, 0.16, 1.1)
					_lift(at, r * 0.6, 11)
					sh._dust(at, 8, Vector3.ZERO, 1.5)
					rune._shake(0.45)
				_:
					sh._cracks(at, r * 0.55, 5, 0.13, 0.9)
					sh._dust(at, 6, Vector3.ZERO, 1.2)
					rune.light(at + Vector3(0, 1.0, 0), EMBER, 5.0, r + 2.0, 0.25)
					rune._shake(0.3)
		"areumdeuri":   # 거신의 팔: 바퀴마다 더 멀리 — 집채만 한 도끼날이 지나간다
			var way := -1.0   # 늘 오른쪽에서 왼쪽으로(동작과 같은 쪽)
			_sweep_axe(at, d, r, 2.6 * way, -2.4 * way, 0.26, 1.3 + 0.15 * i, 0.0, 1.3)
			_churn(at, r, turn - 2.6 * way, 5.0 * way, 0.26, 1.0 + 0.2 * i)
			for k in 2:
				var o := PathFx._flat_at(turn + (k - 0.5) * 1.5 * way)
				rune._wait(0.06 + 0.07 * k, rune.volume.bind(RuneFx.Vol.JET, at + o * r * 0.62, Vector3(-o.z, 0, o.x) * way, Vector3(r * 0.42, 1.7, r * 0.2), 0.5, 0.6, 0.8))
			rune.light(at + d * r * 0.4 + Vector3(0, 1.8, 0), EMBER, 8.0 + 2.0 * i, r + 4.0, 0.35)
			rune._shake(0.35 + 0.2 * i)
		"supgil":
			if str(st.get("look", "")) == "overhead_smash":
				_slam(c, r, 1.4)
				rune.volume(RuneFx.Vol.BURST, c, d, Vector3(r * 0.8, 3.4, r * 0.8), 0.75, 0.95, 0.6)
				rune._shake(1.0)
			else:
				var w2 := -1.0 if i % 2 == 0 else 1.0   # 오른→왼, 왼→오 번갈아
				_sweep_axe(at, d, r, 1.7 * w2, -1.7 * w2, 0.2, 1.1, 0.0, 1.2)
				_churn(at, r * 0.85, turn - 1.5 * w2, 3.0 * w2, 0.18, 1.0)
				sh._cracks(at, 2.4, 3, 0.14, 1.6)   # 내디딘 발
				rune.light(at + d * 3.0 + Vector3(0, 1.4, 0), EMBER, 7.0, r + 2.0, 0.25)
				rune._shake(0.4)
		"neodeol":
			if str(st.get("look", "")) == "pillar_rise":
				sh._dust(c, 3, Vector3.ZERO, 1.4)
				sh._rocks(c, Vector3.ZERO, 5, 6.0, 0.24, 0.35)
				rune._shake(0.12)
			else:
				_slam(c, r, 1.0)
				path.rift(path._line(c, c + d * 6.5, 0.6), 0.3, 0.2, 2.6, EMBER)
				rune._shake(0.5)
		"goljjagi":
			sh._cracks(at + d * 2.0, 4.0, 6, 0.24, 3.0, d, 2.4)
			sh._dust(at + d * 2.0, 6, d, 1.4)
			rune._shake(0.9)


## 땅에서 떨어져 나와 몸 둘레를 도는 바위 n개.
func _lift(at: Vector3, r: float, n: int) -> void:
	for k in n if quality > 0 else n / 2:
		var rec := {"a": TAU * k / n + _r(-0.3, 0.3), "r": r * _r(0.75, 1.1), "h": _r(0.8, 2.2), "s": _r(0.16, 0.42), "t": 0.0, "at": at}
		var ax := Vector3(_r(-1, 1), _r(-1, 1), _r(-1, 1)).normalized()
		var turn := _r(1.5, 5.0)
		rec["p"] = sh.kit.add("slab" if k % 3 == 0 else "crag", -1.0, func(t: float) -> Transform3D:
			return Transform3D(Basis(ax, turn * t).scaled(Vector3(1.0, 1.4, 1.1) * float(rec["s"])), rec["at"]), 0.55, 0.06)
		_orbit.append(rec)
	while _orbit.size() > 26:
		sh.kit.finish(_orbit.pop_front()["p"], 0.1)


func _orbit_clear(out: float) -> void:
	for rec in _orbit:
		sh.kit.finish(rec["p"], out)
	_orbit.clear()


## 돌던 바위가 사방으로 쏟아진다.
func _spill(r: float) -> void:
	var foot := player_view.position
	for rec in _orbit:
		var from: Vector3 = rec["at"]
		var o := Vector3(from.x - foot.x, 0, from.z - foot.z).normalized()
		var s := float(rec["s"]) * 1.25
		var far := r * _r(0.75, 1.1)
		var ax := o.cross(Vector3.UP)
		var land := foot + o * far
		sh.kit.finish(rec["p"], 0.01)
		sh.kit.add("slab", 0.3, func(t: float) -> Transform3D:
			var u := clampf(t / 0.24, 0.0, 1.0)
			return Transform3D(Basis(ax, -14.0 * t).scaled(Vector3(1.0, 1.4, 1.1) * s), from.lerp(land, u) + Vector3(0, 1.6 * sin(u * PI), 0)), 0.9, 0.005, 0.05)
		rune._wait(0.24, func() -> void:
			sh._dust(land, 1, o, 1.2)
			sh._rocks(land, o, 3, 5.0, 0.18, 0.5)
			path.crack(land, o, 1.6, 0.12, 1.8, EMBER))
	_orbit.clear()


## 앞쪽 땅덩이가 뜯겨 일어선다: 두꺼운 판 여럿이 뿌리째 젖혀지고 밑에서 불빛이 샌다.
func _heave(at: Vector3, d: Vector3, r: float) -> void:
	_let_go(0.05)
	for row in 2:
		for k in 4 + row:
			var u := (k + 0.5) / (4 + row) * 2.0 - 1.0
			var o := d.rotated(Vector3.UP, -u * 0.72)
			var foot := at + o * (r * (0.42 + 0.34 * row) + _r(-0.3, 0.3))
			var tall := _r(1.3, 1.9) + 0.5 * row
			var wide := _r(1.5, 2.3)
			var lean := _r(0.75, 1.05)
			var late := 0.05 * row + 0.02 * absf(u)
			_held.append(sh.kit.add("crag", -1.0, func(t: float) -> Transform3D:
				var k2 := 1.0 - pow(1.0 - clampf((t - late) / 0.2, 0.0, 1.0), 3.0)
				var a := lerpf(1.5, lean * 0.45, k2)   # 누워 있던 땅이 나를 등지고 일어선다
				var up := (Vector3.UP * cos(a) + o * sin(a)).normalized()
				return PlateKit.face(foot + Vector3(0, -0.5 + 0.7 * k2 + 0.06 * sin(t * 9.0 + k), 0), -o, Vector3(wide, tall, 1.3), up), 0.7, 0.02))
			sh._rocks(foot, Vector3.ZERO, 3, 6.0, 0.26, 0.3)
			sh._dust(foot, 2, o, 1.5)
	path.rift(path._ring(at, r * 0.36, atan2(d.z, d.x) - 0.85, 1.7, 0.08), 0.4, 0.06, 2.6, EMBER)
	rune.light(at + d * r * 0.4 + Vector3(0, 0.9, 0), EMBER, 9.0, r + 3.0, 0.6)
	rune._shake(0.6)


# ------------------------------------------------------------------ 기술을 쓰는 동안

func _begin(id: String) -> void:
	var pl := world.player
	var d := _v3(pl.skill_dir).normalized()
	match id:
		"byeorang":   # 빛이 쌓여 사람 키 네 배의 도끼가 머리 위에 서고, 앞으로 넘어간다
			var hit := float(sh._strike_def(pl.skill_key, 0).get("t", 1.0))
			_held.append(sh.kit.add("real_axe", hit + 0.22, func(t: float) -> Transform3D:
				var k := smoothstep(0.1, hit * 0.75, t)
				var fall := pow(clampf((t - hit + 0.16) / 0.16, 0.0, 1.0), 2.0)
				var a := lerpf(-0.35, 1.5, fall)
				var up := Vector3.UP * cos(a) + d * sin(a)
				var s := lerpf(1.2, 3.4, k)
				var edge := d * cos(a) - Vector3.UP * sin(a)
				return Transform3D(Basis(edge * s, up * s, edge.cross(up) * s), player_view.position + Vector3(0, 1.2, 0) + up * (2.0 + s * 1.15)), 1.5, 0.25, 0.2))
		"jangjak":    # 도끼머리에 맺히는 빛
			rune.light(player_view.position + Vector3(0, 2.6, 0), EMBER, 6.0, 6.0, 0.6)


func _tick_cast(dt: float) -> void:
	var pl := world.player
	if pl.act != Player.Act.SKILL or player_view == null:
		if _last_t < 90.0:
			_let_go()
			_orbit_clear(0.25)
		_last_t = 99.0
		return
	var id := _skill(pl.skill_key)
	if not id in SKILLS:
		return
	var t := pl.act_t
	if t < _last_t or pl.skill_key != _last_key:
		_let_go(0.1)
		_orbit_clear(0.1)
		_begin(id)
	_last_t = t
	_last_key = pl.skill_key
	_acc += dt
	var foot := player_view.position
	var d := _v3(pl.skill_dir).normalized()
	if id == "gorang" and t < 0.56 and _acc > 0.035:   # 땅에 박힌 도끼가 골을 연다
		_acc = 0.0
		var p := foot - d * 0.9
		sh._rocks(p, -d * 0.4, 3, 5.5, 0.2, 0.7)
		sh._dust(p, 1, -d, 1.2)
		rune.mark("scorch", p, 0.8, 2.2, EMBER, 1.8)
		rune.light(p + Vector3(0, 0.6, 0), EMBER, 5.0, 6.0, 0.12)


func _tick_orbit(dt: float) -> void:
	var foot := player_view.position
	for rec in _orbit:
		rec["t"] = float(rec["t"]) + dt
		rec["a"] = float(rec["a"]) - dt * 5.2
		var up := 1.0 - exp(-float(rec["t"]) * 7.0)
		rec["at"] = foot + PathFx._flat_at(float(rec["a"])) * float(rec["r"]) + Vector3(0, float(rec["h"]) * up + 0.12 * sin(_now * 3.0 + float(rec["r"]) * 9.0), 0)


# ------------------------------------------------------------------ 장판: 돌기둥 처형장 · 심연의 틈

func _zone_on(z: Dictionary) -> Dictionary:
	var at := _v3(z["pos"])
	var d := _v3(z["dir"]).normalized()
	var rec := {"kind": str(z["kind"]), "pos": at, "dir": d, "props": [], "light": -1, "vols": [], "acc": 0.0}
	if str(z["kind"]) == "pillars":
		for pt: Vector2 in z["post_at"]:
			var p := _v3(pt)
			var tall := _r(3.0, 4.1)
			var yaw := _r(0.0, TAU)
			var lean := (Vector3.UP + sh._flat() * _r(0.04, 0.16)).normalized()
			var late := 0.03 * float((rec["props"] as Array).size())
			var bare := (rec["props"] as Array).size() % 3 != 0   # 룬이 박힌 기둥은 셋에 하나(모두 같은 홈이 타면 찍어 낸 무늬로 보인다)
			var s := Vector3(tall * 0.5, tall * 1.1, tall * 0.55) if bare else Vector3(0.72 if _rng.randf() < 0.5 else -0.72, tall, 2.6)
			rec["props"].append(sh.kit.add("crag" if bare else "slab", -1.0, func(t: float) -> Transform3D:
				return PlateKit.face(p - Vector3(0, tall * (1.0 - smoothstep(late, late + 0.14, t)) + 0.1, 0), PathFx._flat_at(yaw), s, lean), 0.9, 0.02))
			for k in 4:
				var o := PathFx._flat_at(TAU * k / 4.0 + yaw)
				path.stone(p + o * 0.8, _r(0.5, 1.0), o * 0.7, 5.6, late)
		rec["light"] = rune.light(at + Vector3(0, 1.6, 0), EMBER, 4.5, 9.0, 99.0, 0.15)
		return rec
	var len := float(z["length"])
	var half := float(z["r"])
	rec["len"] = len
	rec["half"] = half
	var side := d.cross(Vector3.UP)
	path.rift(path._line(at, at + d * len, 0.7), half * 0.8, 0.22, float(z["time"]), CHASM)
	for s: float in [-1.0, 1.0]:
		path.rift(path._line(at + d + side * s * half * 0.5, at + d * len * 0.95 + side * s * half * 0.7, 0.6), half * 0.22, 0.3, float(z["time"]), CHASM, 0.08)
		var n := int(len / 1.0)
		for i in n:   # 틈 가장자리로 밀려 일어선 땅
			var f := (i + _r(0.2, 0.8)) / n
			var w := sqrt(clampf(4.0 * f * (1.0 - f), 0.15, 1.0))
			path.stone(at + d * len * f + side * s * half * (0.75 + 0.3 * w), _r(0.9, 2.3) * (0.6 + 0.5 * w), side * s * _r(0.35, 0.8), float(z["time"]) - _r(0.0, 0.5), 0.2 * f)
	for i in 2:
		var v := rune.volume(RuneFx.Vol.GROUND, at + d * len * (0.27 + 0.46 * i), d, Vector3(len * 0.27, 1.3, half * 0.6), 99.0, 0.42, 3.3, 0.0, 0.0, true)
		rec["vols"].append(v)
	rec["light"] = rune.light(at + d * len * 0.5 + Vector3(0, 1.2, 0), Color(0.8, 0.3, 0.12), 2.4, len * 0.6 + 4.0, 99.0, 0.25)
	return rec


func _rift_tick(rec: Dictionary) -> void:   ## 깊은 곳에서 돌이 끌려 내려가고 보랏빛 불티가 치솟는다
	var at: Vector3 = rec["pos"]
	var d: Vector3 = rec["dir"]
	for k in 8 if quality > 0 else 3:
		var p := at + d * float(rec["len"]) * _rng.randf() + d.cross(Vector3.UP) * _r(-1.0, 1.0) * float(rec["half"]) * 0.6
		rune.fling(p, Vector3(_r(-0.6, 0.6), _r(3.0, 8.0), _r(-0.6, 0.6)), _r(0.04, 0.08), _r(0.5, 0.9), Color(0.9, 0.45, 0.28, 1.1), 2.0, 1.2, 0.07)
	sh._dust(at + d * float(rec["len"]) * _rng.randf(), 2)
	rune._shake(0.08)


func _post_break(at: Vector3, d: Vector3, r: float) -> void:
	for rec: Dictionary in _zones.values():
		if str(rec["kind"]) != "pillars":
			continue
		for p: Dictionary in rec["props"]:
			var o := (p["n"] as Node3D).position
			if Vector2(o.x - at.x, o.z - at.z).length() < 0.7:
				sh.kit.finish(p, 0.04)
	sh._shatter(at + Vector3(0, 0.6, 0), d, 9, 13.0)
	sh._rocks(at, d, 12, 12.0, 0.34, 0.5)
	sh._dust(at + d * 1.5, 5, d, 1.5)
	path.crack(at, d, r * 0.8, 0.2, 2.2, EMBER)
	rune.volume(RuneFx.Vol.JET, at + d * r * 0.4, d, Vector3(r * 0.42, 1.8, r * 0.26), 0.4, 0.5, 0.9)
	rune.light(at + Vector3(0, 1.4, 0), EMBER, 7.0, 7.0, 0.25)
	rune._shake(0.3)


func _zone_off(rec: Dictionary, quiet := false) -> void:
	for p: Dictionary in rec["props"]:
		sh.kit.finish(p, 0.4)
	for v: int in rec["vols"]:
		rune._vol_end(v, 0.35)
	if int(rec["light"]) >= 0:
		path.staff._light_out(int(rec["light"]), 0.3)
	if quiet or str(rec["kind"]) != "rift":
		return
	var at: Vector3 = rec["pos"]   # 틈이 맞물려 닫힌다: 양쪽 바위가 안으로 쏠리며 부서진다
	var d: Vector3 = rec["dir"]
	var side := d.cross(Vector3.UP)
	var len := float(rec["len"])
	for i in int(len / 1.3):
		var p := at + d * (i + 0.5) * 1.3
		for s: float in [-1.0, 1.0]:
			path.stone(p + side * s * _r(0.3, 0.8), _r(1.4, 2.6), -side * s * _r(0.35, 0.7), _r(0.9, 1.6), 0.02 * i)
		rune._wait(0.02 * i, sh._rocks.bind(p, Vector3.ZERO, 4, 9.0, 0.3, 0.1))
		sh._dust(p, 1, side if i % 2 == 0 else -side, 1.6)
	for i in 2:
		rune.volume(RuneFx.Vol.RIFT, at + d * len * (0.27 + 0.46 * i), d, Vector3(len * 0.28, 4.0, 1.4), 0.7, 1.0, 3.7)
	rune.light(at + d * len * 0.5 + Vector3(0, 2.0, 0), VIOLET, 6.0, len * 0.7 + 4.0, 0.5)
	rune._shake(1.0)


# ------------------------------------------------------------------ 던진 도끼 바퀴

func _tick_wheels(dt: float) -> void:
	var seen := {}
	for pr: Dictionary in world.combat.projectiles:
		if not takes(pr):
			continue
		var id := int(pr["id"])
		seen[id] = true
		var s := clampf(float(pr.get("width", 3.5)) * 0.42, 0.7, 1.9)
		var at := _v3(pr["pos"], s * 0.92)
		if not _wheels.has(id):
			var rec0 := {"at": at, "acc": 0.0, "s": s, "go": _v3(pr["dir"]).normalized(), "blades": []}
			for k in 3:   # 도끼날 셋이 맞물려 한 바퀴를 이룬다. 땅을 물고 앞으로 구른다
				rec0["blades"].append(sh.kit.add("real_axe", -1.0, func(t: float) -> Transform3D:
					var go: Vector3 = rec0["go"]
					var a := t * 17.0 + TAU * k / 3.0
					var out := go * sin(a) + Vector3.UP * cos(a)
					var fwd := go * cos(a) - Vector3.UP * sin(a)
					return Transform3D(Basis(fwd * s * 0.62, out * s * 0.62, fwd.cross(out) * s * 0.8), (rec0["at"] as Vector3) + out * s * 0.34), 1.4, 0.04))
			rec0["light"] = rune.light(at, EMBER, 7.0, 8.0, 99.0, 0.15)
			_wheels[id] = rec0
		var rec: Dictionary = _wheels[id]
		var last: Vector3 = rec["at"]
		rec["at"] = at
		var step := at - last
		if step.length() > 0.02:
			rec["go"] = step.normalized()
		if int(rec["light"]) >= 0:
			rune._lights[int(rec["light"])].position = at + Vector3(0, 0.4, 0)
		rec["acc"] = float(rec["acc"]) + dt
		if float(rec["acc"]) > 0.05:   # 물린 땅이 뒤로 뿜어진다
			rec["acc"] = 0.0
			var go2: Vector3 = rec["go"]
			var ground := Vector3(at.x, 0.05, at.z)
			sh._rocks(ground, -go2, 3, 6.5, 0.2, 0.7)
			sh._dust(ground, 1, -go2, 1.1)
			rune.mark("scorch", ground, 0.75, 2.4, EMBER, 1.8)
			for k in 4 if quality > 0 else 1:
				rune.fling(ground, -go2 * _r(4.0, 10.0) + sh._flat() * 2.0 + Vector3(0, _r(2.0, 6.0), 0), _r(0.03, 0.07), _r(0.2, 0.45), Color(1.0, 0.52, 0.18, 1.4), 12.0, 1.0, 0.07)
	for id: int in _wheels.keys():
		if not seen.has(id):
			for b: Dictionary in _wheels[id]["blades"]:
				sh.kit.finish(b, 0.12)
			if int(_wheels[id]["light"]) >= 0:
				path.staff._light_out(int(_wheels[id]["light"]), 0.15)
			_wheels.erase(id)


func render(dt: float) -> void:
	_now += dt
	if world.combat == null:
		return
	_tick_cast(dt)
	_tick_orbit(dt)
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if not owns(z):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _zone_on(z)
	for id: int in _zones.keys():
		if not seen.has(id):
			_zone_off(_zones[id])
			_zones.erase(id)
	_tick_wheels(dt)


func clear_all() -> void:
	for id: int in _zones.keys():
		_zone_off(_zones[id], true)
	_zones.clear()
	_wheels.clear()
	_orbit.clear()
	_held.clear()
