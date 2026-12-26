class_name ShieldFx
extends Node3D
## 검과 방패 기술 열둘의 모습: 빛 판·성문·성벽은 두께가 있는 쇠돌 물건(PlateKit)이고, 그 홈에서 타는 볕이 땅과 적을 비춘다.
## 막는 순간 / 때리는 순간 / 남는 자국이 기술마다 다르다. 규칙은 안 건드리고 사건·장판·탄·주인공의 때만 읽는다.
## 때는 기술 정의의 strikes[].t에 맞춘다(동작이 바뀌어도 판정 때는 같다).

const SKILLS := ["hwimori", "dolpalmae", "doechigi", "milmul", "barammaki", "songgot", "dadeumi", "moli", "doldam", "bitjang", "bitgil", "mulkko"]
const ZONES := ["wall", "shield_mark", "cage", "rune"]   ## rune = 빛 칼이 떠 남은 자리(송곳)·몸을 도는 방패(몰이)·달궈진 골(빗길)
const SUN := Color(1.0, 0.56, 0.18)
const SUN_L := Color(1.0, 0.74, 0.42)
const FIRE := RuneFx.FIRE

var world: World
var player_view: ActorView
var rune: RuneFx
var path: PathFx
var kit: PlateKit
var quality := 1
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _last_t := 99.0
var _last_key := &""
var _acc := 0.0
var _zones: Dictionary = {}
var _shots: Dictionary = {}
var _held: Array[Dictionary] = []     ## 지금 기술이 몸 앞에 들고 있는 판(기술이 끝나면 부서짐)
var _layers := 0


func setup(w: World, pv: ActorView, rf: RuneFx, pf: PathFx) -> void:
	world = w
	player_view = pv
	rune = rf
	path = pf
	_rng.seed = 408
	kit = PlateKit.new()
	add_child(kit)


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _flat() -> Vector3:
	var a := _rng.randf() * TAU
	return Vector3(cos(a), 0, sin(a))


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _skill(key: Variant) -> String:
	return str((world.player.skills.get(StringName(str(key)), {}) as Dictionary).get("id", ""))


func owns(z: Dictionary) -> bool:
	return str(z["kind"]) in ZONES and _skill(z["key"]) in SKILLS and (str(z["kind"]) != "rune" or str(z.get("elem", "")) == "")


func takes(pr: Dictionary) -> bool:
	return str(pr["style"]) == "spin_blade" and _skill(pr.get("key", &"")) in SKILLS


# ------------------------------------------------------------------ 부품

func _dust(at: Vector3, n: int, d := Vector3.ZERO, k := 1.0) -> void:
	rune.sfx._impact.dust(at, n, 0.35, 2.8, 1.1 * k, 0.4, d, 0.0)


func _rocks(at: Vector3, d: Vector3, n: int, v: float, size := 0.2, hot := 0.45) -> void:
	for i in n if quality > 0 else n / 3:
		rune.boom.chunk(at + _flat() * 0.4, d * _r(0.4, 1.0) * v + _flat() * v * 0.35 + Vector3(0, _r(2.5, 7.5), 0), _r(0.3, 1.0) * size, _r(1.2, 2.2), FIRE, hot)


## 부채꼴 불의 파도: 앞으로 뿜는 속 찬 불 둘셋 + 휩쓸린 먼지와 그을린 땅. 고른 띠가 아니라 가운데가 앞선다.
func _fan(at: Vector3, d: Vector3, reach: float, deg: float, k := 1.0) -> void:
	var jets := (3 if deg > 100.0 else 2) if quality > 0 else 0
	for i in jets:
		var u := (float(i) + 0.5) / jets * 2.0 - 1.0
		var o := d.rotated(Vector3.UP, u * deg_to_rad(deg) * 0.42)
		var far := reach * (1.0 - 0.18 * absf(u)) * _r(0.9, 1.0)
		rune._wait(0.03 * absf(u), rune.volume.bind(RuneFx.Vol.JET, at + o * far * 0.5, o, Vector3(far * 0.55, 1.4 + reach * 0.12, far * 0.34), _r(0.45, 0.6), clampf(0.6 + 0.25 * k, 0.6, 1.0), 0.5))
	var n := (7 if quality > 0 else 3) + int(reach > 6.0) * 3
	for i in n:
		var u := (float(i) + _r(0.2, 0.8)) / n * 2.0 - 1.0
		var o := d.rotated(Vector3.UP, u * deg_to_rad(deg) * 0.5)
		var far := reach * (0.9 - 0.25 * absf(u)) * _r(0.75, 1.0)
		_dust(at + o * far * 0.7, 1, o)
		if i % 2 == 0:
			rune.mark("scorch", at + o * far * 0.75, _r(0.6, 1.0), 1.8, Color(1.0, 0.5, 0.16), 1.1)
	_rocks(at + d * 1.4, d, int(4 + reach * 0.7), 5.0, 0.14)
	rune.light(at + d * reach * 0.4 + Vector3(0, 1.3, 0), SUN_L, 7.0 * k, reach + 3.0, 0.26)


## 판이 깨져 앞으로 쏟아진다.
func _shatter(at: Vector3, d: Vector3, n: int, v: float) -> void:
	for i in n if quality > 0 else n / 3:
		var s := _r(0.12, 0.34)
		var o := d.rotated(Vector3.UP, _r(-0.6, 0.6))
		var a := at + _flat() * 0.7 + Vector3(0, _r(0.2, 1.8), 0)
		var up := _r(1.0, 4.5)
		var sp := _r(0.5, 1.0) * v
		var ax := Vector3(_r(-1, 1), _r(-1, 1), _r(-1, 1)).normalized()
		var sp2 := _r(6.0, 16.0)
		kit.add("slab", _r(0.45, 0.8), func(t: float) -> Transform3D:
			return Transform3D(Basis(ax, sp2 * t).scaled(Vector3.ONE * s), a + o * sp * t * (1.0 - 0.3 * t) + Vector3(0, up * t - 9.0 * t * t, 0)), 1.0, 0.01, 0.25)


func _burst(at: Vector3, r: float, k := 1.0, to := Vector3.ZERO) -> void:
	rune.boom.shell(at, r * 0.85, SUN, 0.4, 0.13, 0.5 * k, 0.75, 1.7, 0.9, 0.4, to, 0.7 if to != Vector3.ZERO else 0.0)
	rune.boom.shell(at, r * 1.1, SUN, 0.3, 0.2, 0.3 * k, 0.25, 2.2, 1.2, 0.0)
	rune.light(at + Vector3(0, 1.5, 0), SUN_L, 11.0 * k, r * 2.0 + 4.0, 0.45)
	rune.burn_bodies(at, r, 0.7, SUN_L)


func _cracks(at: Vector3, r: float, n: int, half := 0.18, life := 2.2, d := Vector3.ZERO, wide := TAU) -> void:
	var a0 := atan2(d.z, d.x) - wide * 0.5 if d != Vector3.ZERO else _r(0.0, TAU)
	path.shatter(at, r, clampi(n - 1, 3, 7) if quality > 0 else 3, half, life, SUN, a0, wide)


## 몸 앞에 드는 방패 판: 기술이 끝날 때까지 주인공을 따라다닌다.
func _hold(kind: String, off: Vector3, s: Vector3, heat := 1.0, lean := 0.0) -> Dictionary:
	var p := kit.add(kind, -1.0, func(_t: float) -> Transform3D:
		var d := _v3(world.player.skill_dir).normalized()
		var at := player_view.position + d * off.z + d.cross(Vector3.UP) * off.x + Vector3(0, off.y, 0)
		return PlateKit.face(at, d.rotated(d.cross(Vector3.UP).normalized(), lean), s), heat, 0.1)
	_held.append(p)
	return p


func _let_go(out := 0.2) -> void:
	for p in _held:
		kit.finish(p, out)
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
		&"proj_fire", &"proj_bounce", &"proj_hit", &"proj_turn":
			if str(e.get("style", "")) != "spin_blade" or not (_shots.has(int(e["id"])) or _skill(e.get("skey", &"")) in SKILLS):
				return false
			if e["kind"] != &"proj_fire":
				_clang(_v3(e["pos"], 1.0))
			return true
		&"proj_end":
			return _shots.has(int(e["id"]))
		&"wall_block":
			if not _zones.has(int(e["id"])):
				return false
			_clang(_v3(e["pos"], 1.2))
			return true
		&"zone_tick":
			if not _zones.has(int(e["id"])):
				return false
			if str(_zones[int(e["id"])]["kind"]) == "cage":
				_cage_tick(_zones[int(e["id"])])
			return true
		&"delayed_strike":
			if not _skill(e["key"]) in SKILLS:
				return false
			var at := _v3(e["center"])
			match str(e["sub"]):
				"catch":   # 돌아온 방패를 받아 낸 힘이 발밑에서 퍼진다
					_burst(at, float(e["radius"]), 0.8)
					_cracks(at, float(e["radius"]) * 0.9, 5, 0.13, 1.6)
					_dust(at, 6)
					rune._shake(0.25)
				"wall_shatter":
					var d := _v3(e["dir"]).normalized()
					_shatter(_v3(e["pos"]), d, 16, 13.0)
					_fan(_v3(e["pos"]), d, float(e["radius"]), 70.0)
					rune._shake(0.35)
				_:
					if str(e["shape"]) == "cone":
						_fan(_v3(e["pos"]), _v3(e["dir"]).normalized(), float(e["radius"]), 90.0)
					else:
						_burst(at, maxf(float(e["radius"]), 1.2), 0.9)
						_rocks(at, Vector3.ZERO, 6, 5.0)
			return true
	return false


func _clang(at: Vector3) -> void:   ## 판에 부딪힌 자리
	rune.boom.shell(at, 0.55, SUN, 0.18, 0.05, 0.6, 1.4, 1.8, 0.8, 0.0)
	rune.light(at, SUN_L, 5.0, 5.0, 0.14)
	for i in 7 if quality > 0 else 3:
		rune.fling(at, _flat() * _r(2.0, 6.0) + Vector3(0, _r(0.5, 4.0), 0), _r(0.02, 0.05), _r(0.15, 0.32), Color(1.0, 0.6, 0.24, 1.3), 12.0, 1.0, 0.05)


func _strike(id: String, e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var d := _v3(e["dir"]).normalized()
	var side := d.cross(Vector3.UP)
	var i := int(e["i"])
	var r := float(e["radius"])
	match id:
		"hwimori":   # 방패로 밀고 칼로 베기: 판이 앞으로 튀어나가고 볕의 파도가 뒤따른다
			var big := i % 4 == 3
			_fan(at + d * 0.8, d, r, 120.0 if not big else 150.0, 0.8 if not big else 1.3)
			rune.boom.arc(at + Vector3(0, 1.0, 0), Vector2(d.x, d.z), r * 0.72, r * 0.35, deg_to_rad(130.0 if i % 2 == 0 else -130.0), SUN, 0.07, 0.24, 0.6, 0.3, 0.15 if i % 2 == 0 else -0.15, 0.03)
			if big:
				_cracks(at + d, 4.5, 5, 0.17, 2.2, d, 1.9)
			rune._shake(0.12 if not big else 0.4)
		"dolpalmae":
			_dust(at + d, 3, d)
			rune.light(at + d + Vector3(0, 1.2, 0), SUN_L, 6.0, 6.0, 0.2)
		"doechigi":   # 되베기: 막았으면 두 배로 긴 빛의 칼
			_let_go(0.12)
			var full := r > 5.0
			var a0 := 1.75
			kit.add("blade", 0.3, func(t: float) -> Transform3D:
				var o := d.rotated(Vector3.UP, lerpf(a0, -a0, smoothstep(0.0, 0.13, t)))
				return Transform3D(Basis(o * r, o.cross(Vector3.DOWN) * r * 0.34, Vector3.UP * r * 0.34), at + Vector3(0, 1.1, 0)), 1.2, 0.02, 0.16)
			rune.boom.arc(at + Vector3(0, 1.05, 0), Vector2(d.x, d.z), r, r * 0.3, deg_to_rad(190.0), SUN, 0.13, 0.36, 0.8 if full else 0.5, 0.35, 0.08)
			_fan(at, d, r, 170.0, 1.1 if full else 0.6)
			if full:
				path.rift(path._ring(at, r * 0.8, atan2(d.z, d.x) - 1.3, 2.6, 0.05), 0.3, 0.12, 2.4, SUN)
				_shatter(at + d * 1.2, d, 9, 9.0)
			rune._shake(0.55 if full else 0.2)
		"milmul":
			if i == 0:
				return
			_let_go(0.05)   # 문이 폭발한다
			var c := _v3(e["center"])
			_shatter(c, d, 22, 12.0)
			_burst(c, r, 1.2, d)
			_cracks(c, r * 1.5, 7, 0.22, 2.4, d, 2.6)
			_rocks(c, d, 14, 8.0, 0.26)
			_dust(c, 8, d)
			rune._shake(0.65)
		"barammaki":
			if i == 0:
				_cracks(at + d * 1.5, 3.0, 4, 0.14, 2.0, d, 2.6)
				rune._shake(0.45)
		"songgot":   # 방패 룬 틈으로 찌르는 빛의 칼
			var last := i == 6
			var o := d
			var spec := _strike_def(e["key"], i)
			if spec.has("turn"):
				o = d.rotated(Vector3.UP, -deg_to_rad(float(spec["turn"])))
			var len := float(spec.get("length", 8.0))
			var w := 2.6 if last else 1.5
			kit.add("blade", 0.34 if last else 0.2, func(t: float) -> Transform3D:
				var k := smoothstep(0.0, 0.05, t)
				return Transform3D(Basis(o * len * lerpf(0.35, 1.0, k), Vector3.UP * w * 1.7, o.cross(Vector3.UP) * w * 1.7), at + o * 1.6 + Vector3(0, 1.15, 0)), 1.3, 0.02, 0.14 if not last else 0.24)
			for k in 3 if not last else 6:
				var f := (k + 0.7) / (3.0 if not last else 6.0)
				rune.boom.shell(at + o * len * f, _r(0.35, 0.6) * w * 0.7, SUN, 0.24, 0.07, 0.35, 1.0, 1.9, 0.9, 0.2, o, 1.1, f * 0.03)
			for k in 5 if quality > 0 else 2:
				rune.fling(at + o * len * 0.9 + Vector3(0, 1.1, 0), o * _r(6.0, 15.0) + _flat() * 2.5, _r(0.03, 0.06), _r(0.12, 0.26), Color(1.0, 0.6, 0.24, 1.4), 5.0, 1.5, 0.06)
			_dust(at + o * len * 0.6, 1 if not last else 5, o)
			rune.light(at + o * len * 0.5 + Vector3(0, 1.2, 0), SUN_L, 6.0 if not last else 12.0, 7.0, 0.16 if not last else 0.35)
			if last:
				path.rift(PackedVector3Array([at + o * 1.2, at + o * len * 0.5 + side * 0.2, at + o * len]), 0.42, 0.06, 2.6, SUN)
				_rocks(at + o * len * 0.7, o, 12, 8.0, 0.22)
			rune._shake(0.08 if not last else 0.5)
		"dadeumi":
			if i > 0:
				return
			_burst(at, r * 0.75, 1.1)
			_cracks(at, r * 1.15, 9, 0.24, 3.0)
			for k in 11:
				var o2 := PathFx._flat_at(TAU * k / 11.0 + _r(-0.15, 0.15))
				path.stone(at + o2 * r * _r(0.92, 1.05), _r(0.6, 1.3), o2 * _r(0.5, 0.9), _r(1.4, 2.6), 0.03)
				_dust(at + o2 * r * 0.95, 1, o2, 1.4)
			_rocks(at, Vector3.ZERO, 18, 8.0, 0.32)
			rune._shake(0.9)
		"moli":
			if i < 5:
				var turn := deg_to_rad([-30.0, 30.0, -30.0, 30.0, 0.0][i])
				var o3 := d.rotated(Vector3.UP, turn)
				var dirn := 1.0 if i % 2 == 0 else -1.0
				for k in 8:   # 판 여덟이 같은 쪽으로 함께 벤다
					var f2 := (k + 0.5) / 8.0
					var hh := 0.7 + 0.18 * (k % 3)
					kit.add("real_shield", 0.24, func(t: float) -> Transform3D:
						var a := lerpf(-1.3, 1.3, f2) - dirn * lerpf(0.9, -0.5, smoothstep(0.0, 0.14, t))
						var q := o3.rotated(Vector3.UP, a)
						return PlateKit.face(at + q * lerpf(2.2, 4.9, smoothstep(0.0, 0.16, t)) + Vector3(0, hh + 0.2, 0), q, Vector3.ONE * 0.62, (Vector3.UP + q.cross(Vector3.UP) * dirn * 0.9).normalized()), 1.2, 0.02, 0.1)
				rune.boom.arc(at + Vector3(0, 0.9, 0), Vector2(o3.x, o3.z), r, r * 0.5, deg_to_rad(150.0) * dirn, SUN, 0.1, 0.26, 0.6, 0.35, 0.1 * dirn)
				_dust(at + o3 * r * 0.6, 3, o3)
				rune.light(at + o3 * 3.0 + Vector3(0, 1.2, 0), SUN_L, 5.0, 7.0, 0.18)
				rune._shake(0.12)
			else:   # 모두 모여 큰 방패로 닫히며 터진다
				kit.add("real_shield", 0.42, func(t: float) -> Transform3D:
					return PlateKit.face(at + d * 0.9 + Vector3(0, 1.7, 0), d, Vector3.ONE * lerpf(2.3, 1.7, smoothstep(0.0, 0.08, t))), 1.5, 0.03, 0.26)
				_burst(at, r * 0.8, 1.1)
				_cracks(at, r, 8, 0.2, 2.4)
				_shatter(at, d, 12, 10.0)
				rune._shake(0.6)
		"doldam":
			if i == 0:
				_fan(at, d, r, 170.0, 0.6)
				_dust(at + d, 5, d)
				rune._shake(0.25)
			else:   # 쌓인 성벽이 통째로 밀려 나간다
				_let_go(0.02)
				var spec2 := _strike_def(e["key"], i)
				var len2 := float(spec2.get("length", 9.0))
				var more := i > 1   # 여덟 쪽으로 나가는 갈래: 앞쪽 벽만 겹겹이, 나머지는 한 겹
				if more:
					d = d.rotated(Vector3.UP, -deg_to_rad(float(spec2.get("turn", 0.0))))
					side = d.cross(Vector3.UP)
				for row in mini(1 + _layers, 4) if not more else 1:
					for k in 5 if not more else 3:
						var x := (k - (2 if not more else 1)) * 1.45
						var tall := _r(2.1, 2.9)
						var late := row * 0.05
						kit.add("slab", 0.5 + late, func(t: float) -> Transform3D:
							var far := lerpf(1.4, len2, 1.0 - pow(1.0 - clampf((t - late) / 0.3, 0.0, 1.0), 2.0)) - row * 0.7
							return PlateKit.face(at + d * far + side * x, d, Vector3(0.95, tall, 1.1), (Vector3.UP + d * 0.5 * smoothstep(0.1, 0.45, t)).normalized()), 1.3, 0.01, 0.2)
				for k in 9 if not more else 3:
					var p := at + d * len2 * (k + 0.5) / (9.0 if not more else 3.0) + side * _r(-3.0, 3.0)
					rune._wait(0.3 * k / 9.0, func() -> void:
						_dust(p, 2, d, 1.4)
						_rocks(p, d, 4, 7.0, 0.24)
						rune.boom.shell(p, _r(0.9, 1.5), SUN, 0.34, 0.12, 0.4, 0.8, 1.8, 0.9, 0.5, d, 0.9))
				if more and i % 2 == 0:   # 갈래마다 금을 그으면 바큇살 거미줄이 된다 → 하나 걸러, 저마다 다른 데서 짧게
					var p3 := at + d * len2 * _r(0.45, 0.7) + side * _r(-1.4, 1.4)
					path.shatter(p3, _r(1.6, 2.4), 3, 0.2, 2.4, SUN, atan2(d.z, d.x) - 0.9, 1.8, 0.2)
				for s: float in [-1.0, 0.0, 1.0] if not more else []:
					path.rift(path._line(at + d * 1.5 + side * s * 2.4, at + d * len2 + side * s * 2.9, 0.4), 0.26, 0.28, 2.6, SUN)
				if not more:
					rune.light(at + d * len2 * 0.5 + Vector3(0, 1.6, 0), SUN_L, 12.0, len2 + 3.0, 0.5)
				rune._shake(0.8)
		"bitjang":
			if i > 7:
				return
			var c2 := _v3(e["center"])   # 성문이 내리꽂힌 자리
			_cracks(c2, 2.4, 4, 0.15, 2.4)
			_dust(c2, 4, Vector3.ZERO, 1.3)
			_rocks(c2, Vector3.ZERO, 5, 5.0, 0.2)
			rune.boom.shell(c2, 1.6, SUN, 0.28, 0.1, 0.4, 0.5, 1.9, 0.9, 0.3)
			rune.light(c2 + Vector3(0, 1.2, 0), SUN_L, 6.0, 6.0, 0.24)
			rune._shake(0.2)
		"bitgil":
			_clang(at + d * 0.9 + Vector3(0, 0.4, 0))
			_dust(at + d, 2, d)
		"mulkko":
			var pts: Array = e.get("pts", [])
			if i == 0:
				for k in range(1, pts.size()):   # 꺾은 자리마다 성문이 선다
					var g := _v3(pts[k])
					var gd := (_v3(pts[k]) - _v3(pts[k - 1])).normalized()
					kit.add("gate", 0.5, func(t: float) -> Transform3D:
						return PlateKit.face(g - Vector3(0, 2.4 * (1.0 - smoothstep(0.0, 0.1, t)), 0), gd, Vector3(0.62, 2.6, 0.8)), 1.3, 0.05, 0.16, 0.0)
					_dust(g, 4)
					rune.light(g + Vector3(0, 1.4, 0), SUN_L, 7.0, 7.0, 0.35)
					var from := _v3(pts[k - 1])
					var way := from.distance_to(g)
					path.rift(path._line(from, g, 0.3), 0.3, 0.1, 2.2, SUN)
					if way > 1.0:   # 달려간 자리의 땅이 양쪽으로 갈라지며 불이 따라붙는다
						for m in 3:
							var p := from.lerp(g, (m + 0.5) / 3.0)
							var late := 0.05 * m
							rune._wait(late, rune.volume.bind(RuneFx.Vol.RIFT, p, gd, Vector3(way / 5.0, 1.5, 0.8), 0.55, 0.8, 0.8))
							rune._wait(late, _rocks.bind(p, gd * 0.4, 5, 6.0, 0.24, 0.8))
							var o := gd.cross(Vector3.UP) * (1.0 if m % 2 == 0 else -1.0)
							path.stone(p + o * _r(0.7, 1.0), _r(0.7, 1.2), o * 0.6 + gd * 0.3, _r(0.8, 1.2), late)
							_dust(p, 2, -gd)
			else:
				for k in range(1, pts.size()):   # 세 줄이 한꺼번에 터진다
					var a := _v3(pts[k - 1])
					var b := _v3(pts[k])
					var gd2 := (b - a).normalized()
					path.rift(path._line(a, b, 0.4), 0.7, 0.07, 3.0, SUN)
					for m in 5:
						var p2 := a.lerp(b, (m + 0.5) / 5.0) + _flat() * 0.4
						rune.boom.shell(p2, _r(0.8, 1.5), SUN, _r(0.32, 0.5), 0.14, 0.42, _r(1.2, 2.0), 1.6, 0.9, 0.4, _flat(), 0.3, 0.015 * m)
						if m % 2 == 0:
							_rocks(p2, Vector3.ZERO, 5, 6.0, 0.24)
							path.stone(p2 + gd2.cross(Vector3.UP) * _r(-1.3, 1.3), _r(0.6, 1.2), _flat() * 0.5, _r(1.0, 1.8))
					_shatter(b, gd2, 7, 9.0)
					rune.light(a.lerp(b, 0.5) + Vector3(0, 1.5, 0), SUN_L, 10.0, 9.0, 0.5)
					rune.burn_bodies(a.lerp(b, 0.5), a.distance_to(b) * 0.5, 0.9, SUN_L)
				rune._shake(0.8)


func _strike_def(key: Variant, i: int) -> Dictionary:
	var st: Array = (world.player.skills.get(StringName(str(key)), {}) as Dictionary).get("strikes", [])
	return st[i] if i < st.size() else {}


# ------------------------------------------------------------------ 기술을 쓰는 동안

func _begin(id: String) -> void:
	var pl := world.player
	var at := _v3(pl.pos)
	var d := _v3(pl.skill_dir).normalized()
	match id:
		"doechigi":   # 막는 0.4초: 단단한 방패가 앞에 선다
			rune.light(at + d + Vector3(0, 1.1, 0), SUN_L, 5.0, 5.0, 0.4)   # 손의 방패가 막는다
		"milmul":     # 문을 밀며 달린다
			_hold("gate", Vector3(0, -0.15, 2.3), Vector3(1.0, 2.2, 1.0), 1.1)
		"moli":       # 판 여덟이 몸 둘레를 돈다
			for k in 8:
				var p := kit.add("real_shield", -1.0, func(t: float) -> Transform3D:
					var o := PathFx._flat_at(TAU * k / 8.0 + t * 7.0)
					return PlateKit.face(player_view.position + o * 1.9 + Vector3(0, 1.0 + 0.12 * sin(t * 6.0 + k), 0), o, Vector3.ONE * 0.5), 0.8, 0.12)
				_held.append(p)
		"doldam":     # 성벽이 겹겹이 솟는다
			_layers = 0
			_raise_layer()
		"dadeumi":    # 하늘에서 함께 떨어지는 집채만 한 방패(판정 0.66초)
			var goal := _v3(pl.skill_to)
			var hit := float(_strike_def(pl.skill_key, 0).get("t", 0.66))
			var rr := float(_strike_def(pl.skill_key, 0).get("radius", 6.0))
			var s := Vector3(rr * 0.82, rr * 0.7, 3.6)
			kit.add("real_shield", 0.62, func(t: float) -> Transform3D:
				var u := clampf(t / 0.36, 0.0, 1.0)
				var h := lerpf(11.0, 0.2, pow(u, 2.6))
				return PlateKit.face(goal + Vector3(0, h, 0), (Vector3.DOWN + d * 0.5 * (1.0 - u)).normalized(), s, d), 1.3, 0.14, 0.24, hit - 0.36)
		"bitjang":
			var def: Array = (pl.skills.get(pl.skill_key, {}) as Dictionary).get("strikes", [])
			var side := Vector3(-d.z, 0, d.x)
			var nth := 0
			for st: Dictionary in def:
				if str(st.get("look", "")) != "gate":
					continue
				var c := at + d * float(st.get("at", 0.0)) + side * float(st.get("side", 0.0))
				_gate_fall(c, (c - at).normalized(), float(st["t"]), nth % 2 == 1)
				nth += 1
		"bitgil":
			_dust(at, 4)   # 발밑 방패는 ActorView가 진짜 방패를 옮겨 그린다(KitView ride)


func _raise_layer() -> void:
	_layers += 1
	var row := mini(_layers, 4)
	for k in 5:
		var x := (k - 2) * 1.35
		var tall := _r(1.7, 2.2) + 0.25 * row
		var s := Vector3(0.9 if row % 2 == 0 else -0.9, tall, 0.8) if k == 2 else Vector3(1.85, tall * 1.05, 1.2)
		var p := kit.add("slab" if k == 2 else "crag", -1.0, func(t: float) -> Transform3D:
			var d := _v3(world.player.skill_dir).normalized()
			var side := d.cross(Vector3.UP)
			var bow := 0.16 * (k - 2) * (k - 2)
			return PlateKit.face(player_view.position + d * (0.9 + row * 0.62 - bow) + side * x - Vector3(0, tall * (1.0 - smoothstep(0.02 * k, 0.12 + 0.02 * k, t)), 0),
				d.rotated(Vector3.UP, -0.16 * (k - 2)), s), 0.9, 0.05)   # 룬은 가운데 조각에만
		_held.append(p)
	_dust(player_view.position + _v3(world.player.skill_dir) * 1.4, 4)
	rune._shake(0.12)


## 땅을 뚫고 솟는 성문(하늘에서 떨어뜨리면 화면에서 주인공 앞을 지나며 몸을 가린다). hit = 다 솟는 때.
## 문과 문 사이를 막는 바위 셋. hit = 다 솟는 때, life < 0이면 끝낼 때까지.
func _bluff(c: Vector3, out: Vector3, hit: float, life: float) -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	var side := out.cross(Vector3.UP).normalized()
	for i in 3:
		var p := c + side * (i - 1) * 1.95 + out * (0.25 if i != 1 else -0.1)
		var tall := 3.3 - 0.5 * absf(i - 1.0) + 0.3 * sin(c.x * 3.1 + i * 2.0)
		var lean := (Vector3.UP + side * (i - 1) * 0.09).normalized()
		made.append(kit.add("crag", life, func(t: float) -> Transform3D:
			var u := clampf(t / 0.2, 0.0, 1.0) if hit > 0.0 else 1.0
			return PlateKit.face(p - Vector3(0, (tall + 0.4) * (1.0 - u * u), 0), out, Vector3(2.7, tall, 1.7), lean), 0.05, 0.01, 0.02, maxf(hit - 0.2, 0.0)))
	return made


func _gate_fall(c: Vector3, out: Vector3, hit: float, bare := false) -> void:
	if bare:
		_bluff(c, out, hit, 0.75)
		return
	kit.add("gate", 0.75, func(t: float) -> Transform3D:
		var u := clampf(t / 0.2, 0.0, 1.0)
		return PlateKit.face(c - Vector3(0, 3.0 * (1.0 - u * u), 0), out, Vector3(1.1, 2.9, 1.0)), 0.16, 0.05, 0.02, maxf(hit - 0.2, 0.0))


func _tick_cast(dt: float) -> void:
	var pl := world.player
	if pl.act != Player.Act.SKILL or player_view == null:
		if _last_t < 90.0:
			_let_go()
		_last_t = 99.0
		return
	var id := _skill(pl.skill_key)
	if not id in SKILLS:
		return
	var t := pl.act_t
	if t < _last_t or pl.skill_key != _last_key:
		_let_go(0.1)
		_begin(id)
	_last_t = t
	_last_key = pl.skill_key
	_acc += dt
	var foot := player_view.position
	var d := _v3(pl.skill_dir).normalized()
	match id:
		"milmul":
			if t < 0.52 and _acc > 0.03:   # 문이 땅을 긁으며 간다
				_acc = 0.0
				for s: float in [-1.0, 1.0]:
					var p := foot + d * 2.5 + d.cross(Vector3.UP) * s * _r(1.6, 2.4)
					rune.fling(p + Vector3(0, 0.1, 0), -d * _r(2.0, 6.0) + d.cross(Vector3.UP) * s * _r(1.0, 4.0) + Vector3(0, _r(1.0, 4.0), 0), _r(0.04, 0.08), _r(0.2, 0.4), Color(1.0, 0.52, 0.18, 1.4), 10.0, 1.0, 0.06)
					_dust(p, 1, -d)
					rune.mark("scorch", p, 0.6, 1.8, Color(1.0, 0.46, 0.14), 1.2)
				rune.light(foot + d * 2.2 + Vector3(0, 1.4, 0), SUN_L, 6.0, 7.0, 0.1)
		"doldam":
			if pl.guard_hits > _layers - 1 and _layers < 4:
				_raise_layer()
		"mulkko":   # 방패로 밀고 달리는 동안: 앞은 흙과 돌이 갈라져 튀고, 뒤로 불이 끌린다
			if t < 0.64 and _acc > 0.03:
				_acc = 0.0
				var run := _v3(pl.vel)
				if run.length() < 3.0:
					return
				run = run.normalized()
				var wing := run.cross(Vector3.UP)
				rune.volume(RuneFx.Vol.RIFT, foot - run * 1.6, run, Vector3(1.7, 1.5, 0.9), 0.42, 0.75, 0.6)
				rune.mark("scorch", foot - run * 0.4, 1.0, 2.2, Color(1.0, 0.5, 0.16), 2.0)
				_dust(foot + run * 0.6, 2, -run)
				for s: float in [-1.0, 1.0]:
					_rocks(foot + run * 0.8 + wing * s * 0.5, (wing * s - run * 0.3).normalized(), 2, 6.0, 0.2, 0.7)
				rune.light(foot + Vector3(0, 1.0, 0), SUN_L, 5.0, 7.0, 0.14)
		"bitgil":   # 미끄러진 자리에 달궈진 골이 남는다
			if _acc > 0.05:
				_acc = 0.0
				var v := _v3(pl.vel)
				var b := -v.normalized() if v.length() > 0.5 else -d
				rune.mark("scorch", foot + b * 0.5, 0.85, 2.4, Color(1.0, 0.54, 0.18), 2.2)
				_dust(foot + b * 0.7, 1, b)
				for k in 3 if quality > 0 else 1:
					rune.fling(foot + b * 0.6 + _flat() * 0.3 + Vector3(0, 0.1, 0), b * _r(3.0, 7.0) + _flat() * 1.6 + Vector3(0, _r(0.6, 2.8), 0), _r(0.03, 0.07), _r(0.2, 0.45), Color(1.0, 0.56, 0.2, 1.4), 9.0, 1.0, 0.07)
				rune.light(foot + Vector3(0, 0.5, 0), SUN_L, 4.5, 6.0, 0.12)
		_:
			_acc = 0.0


# ------------------------------------------------------------------ 장판: 천벽 · 찍힌 방패 자국 · 봉쇄 성채

func _zone_on(z: Dictionary) -> Dictionary:
	var at := _v3(z["pos"])
	var d := _v3(z["dir"]).normalized()
	var rec := {"kind": str(z["kind"]), "pos": at, "r": float(z["r"]), "props": [], "light": -1, "dir": d}
	match str(z["kind"]):
		"wall":
			for sg: Array in world.combat.wall_segs(z):
				var a := _v3(sg[0])
				var b := _v3(sg[1])
				var c := maxi(1, int(round(a.distance_to(b) / 1.35)))
				var out := (b - a).normalized().cross(Vector3.UP)
				if out.dot(d) < 0.0:
					out = -out
				for k in c:
					var p := a.lerp(b, (k + 0.5) / c)
					var tall := _r(3.2, 4.4) * (1.0 - 0.12 * absf((k + 0.5) / c * 2.0 - 1.0))
					var late := 0.02 * absf(k - c * 0.5)
					var wide := a.distance_to(b) / c / 1.5
					var flip := 1.0 if k % 2 == 0 else -1.0
					var lean := (Vector3.UP + (b - a).normalized() * _r(-0.05, 0.05) + out * _r(-0.02, 0.08)).normalized()
					var bare := k % 3 != 1   # 조각마다 같은 홈이 있으면 글자가 되풀이된 것처럼 읽힌다 → 셋에 둘은 맨바위
					var s := Vector3(wide * 2.1, tall * 1.05, 1.5) if bare else Vector3(wide * flip, tall, 1.0)
					rec["props"].append(kit.add("crag" if bare else "slab", -1.0, func(t: float) -> Transform3D:
						return PlateKit.face(p - Vector3(0, tall * (1.0 - smoothstep(late, late + 0.13, t)), 0), out, s, lean), 0.1, 0.03))
					_dust(p, 2, out if k % 2 == 0 else -out, 1.3)
					_rocks(p, out, 3, 4.0, 0.2)
				var cam := get_viewport().get_camera_3d()   # 벽 한 면에 룬 하나가 크게 박혀 탄다(보이는 쪽)
				var seen := -out if cam != null and out.dot(cam.global_basis.z) < 0.0 else out
				var mid := a.lerp(b, 0.5) + seen * 0.45
				rec["props"].append(kit.add("rune", -1.0, func(t: float) -> Transform3D:
					return PlateKit.face(mid + Vector3(0, lerpf(-1.2, 1.9, smoothstep(0.03, 0.18, t)), 0), seen, Vector3.ONE * 1.25), 1.2, 0.05))
			rec["light"] = rune.light(at + d * 0.8 + Vector3(0, 1.8, 0), SUN_L, 7.0, 9.0, 99.0, 0.1)
		"shield_mark":   # 방패가 찍힌 자리: 룬 꼴로 눌린 땅의 홈만 타다가 식는다(커다란 판을 눕혀 두면 화면을 덮는 찰흙 판이 된다)
			var rr: float = rec["r"]
			rune.relic.press("endure", at, rr * 0.62, 2.6)
			for k in 3:
				path.rift(path._ring(at, rr * 0.86, atan2(d.z, d.x) + TAU * k / 3.0 + _r(-0.2, 0.2), 1.3, 0.1), 0.13, 0.1, 2.4, SUN, 0.03 * k)
			rune.light(at + Vector3(0, 1.4, 0), SUN_L, 2.4, rr * 1.4, 0.9, 0.15)
		"cage":
			rec["pts"] = []
			for k in 8:
				var o := d.rotated(Vector3.UP, -TAU * k / 8.0)
				var c := at + o * 8.0
				rec["pts"].append(c)
				if k % 2 == 1:   # 같은 무늬 문 여덟이 늘어서면 과녁판으로 읽힌다 → 문과 문 사이는 솟은 맨바위 벽
					for b: Dictionary in _bluff(c, o, 0.0, -1.0):
						rec["props"].append(b)
					continue
				rec["props"].append(kit.add("gate", -1.0, func(_t: float) -> Transform3D:
					return PlateKit.face(c, o, Vector3(1.1, 2.9, 1.0)), 0.13, 0.01))
			rec["light"] = rune.light(at + Vector3(0, 3.0, 0), SUN_L, 4.5, 15.0, 99.0, 0.12)
		"rune":
			_rune_on(rec, z)
	return rec


func _rune_on(rec: Dictionary, z: Dictionary) -> void:
	var at: Vector3 = rec["pos"]
	var d: Vector3 = rec["dir"]
	var r: float = rec["r"]
	rec["id"] = _skill(z["key"])
	rec["acc"] = 0.0
	match str(rec["id"]):
		"songgot":   # 찌른 칼들이 허공에 박힌 채 남아 식는다: 저마다 다른 쪽·높이로
			for k in 7 if quality > 0 else 4:
				var o := d.rotated(Vector3.UP, _r(-0.7, 0.7))
				var p := at + _flat() * r * sqrt(_rng.randf()) * 0.85 + Vector3(0, _r(0.7, 1.9), 0)
				var dip := _r(0.15, 0.6)
				var len := _r(1.6, 2.6)
				var seed_t := _r(0.0, TAU)
				rec["props"].append(kit.add("blade", -1.0, func(t: float) -> Transform3D:
					var x := (o + Vector3.DOWN * dip).normalized()
					var y := (Vector3.UP - x * x.y).normalized()
					return Transform3D(Basis(x * len, y * 0.9, x.cross(y) * 0.9), p + x * 0.12 * sin(t * 2.2 + seed_t) - x * 1.4 * (1.0 - smoothstep(0.0, 0.1, t))), _r(0.4, 0.8), 0.04, 0.25, 0.04 * k))
			rec["light"] = rune.light(at + Vector3(0, 1.3, 0), SUN_L, 3.0, r + 3.0, 99.0, 0.2)
		"moli":      # 기술이 끝나도 방패 여덟이 몸 둘레를 돈다
			for k in 8:
				var a0 := TAU * k / 8.0
				var h := 0.9 + 0.35 * (k % 2)
				rec["props"].append(kit.add("real_shield", -1.0, func(t: float) -> Transform3D:
					var o := PathFx._flat_at(a0 + t * 4.2)
					var far := r * lerpf(0.45, 0.82, smoothstep(0.0, 0.35, t))
					return PlateKit.face((rec["pos"] as Vector3) + o * far + Vector3(0, h + 0.1 * sin(t * 3.0 + k), 0), o, Vector3.ONE * 0.55, (Vector3.UP + o.cross(Vector3.UP) * 0.35).normalized()), 0.7, 0.12))
			rec["light"] = rune.light(at + Vector3(0, 0.6, 0), SUN_L, 2.2, r + 2.5, 99.0, 0.15)
		_:           # 빗길: 지나온 자리가 갈라져 속이 탄다
			for o2: Dictionary in _zones.values():
				if str(o2.get("id", "")) != str(rec["id"]) or o2["pos"] == at:
					continue
				var a: Vector3 = o2["pos"]
				if a.distance_to(at) < r * 2.2 and not o2.has("next"):
					o2["next"] = true
					path.rift(path._line(a, at, 0.3), 0.26, 0.1, float(z["time"]), SUN)
			rune.mark("scorch", at, r * 0.9, float(z["time"]), Color(1.0, 0.46, 0.14), 1.4)


func _rune_tick(rec: Dictionary, z: Dictionary, dt: float) -> void:
	rec["acc"] = float(rec["acc"]) + dt
	var r: float = rec["r"]
	if bool(z.get("follow", false)):
		rec["pos"] = player_view.position
		if int(rec["light"]) >= 0:
			rune._lights[int(rec["light"])].position = player_view.position + Vector3(0, 0.6, 0)
	if float(rec["acc"]) < (0.06 if quality > 0 else 0.2):
		return
	rec["acc"] = 0.0
	var at: Vector3 = rec["pos"]
	var o := _flat()
	match str(rec["id"]):
		"songgot":   # 칼에서 떨어지는 쇳불
			rune.fling(at + o * r * _r(0.1, 0.85) + Vector3(0, _r(0.8, 1.9), 0), Vector3(_r(-0.6, 0.6), _r(-0.4, 0.8), _r(-0.6, 0.6)), _r(0.03, 0.05), _r(0.4, 0.8), Color(1.0, 0.56, 0.2, 1.3), 6.0, 0.6, 0.05)
		"moli":      # 도는 방패가 끌고 가는 흙먼지와 불티
			var go := Vector3(-o.z, 0, o.x)
			_dust(at + o * r * 0.85, 1, go, 0.7)
			rune.fling(at + o * r * 0.8 + Vector3(0, _r(0.6, 1.4), 0), go * _r(3.0, 7.0), _r(0.03, 0.05), _r(0.15, 0.35), Color(1.0, 0.56, 0.2, 1.4), 8.0, 1.0, 0.06)
		_:
			if _rng.randf() < 0.5:
				rune.fling(at + o * r * 0.4 + Vector3(0, 0.08, 0), o * 0.5 + Vector3(0, _r(0.8, 2.6), 0), _r(0.03, 0.06), _r(0.5, 0.9), Color(1.0, 0.5, 0.16, 1.4), 1.0, 0.6, 0.05, 0.0, 0.1)


## 성문에서 성문으로 땅이 갈라지며 불이 달린다.
func _cage_tick(rec: Dictionary) -> void:
	var pts: Array = rec["pts"]
	var i := _rng.randi() % 8
	var a: Vector3 = pts[i]
	var b: Vector3 = pts[(i + 3 + _rng.randi() % 2) % 8]
	var o := (b - a).normalized()
	var len := a.distance_to(b)
	path.rift(path._line(a, b, 0.5), 0.2, 0.2, 1.1, SUN)
	for m in 3:
		var p := a.lerp(b, (m + 0.5) / 3.0)
		rune._wait(0.06 * m, rune.volume.bind(RuneFx.Vol.RIFT, p, o, Vector3(len / 5.0, 1.5, 0.7), 0.45, 0.7, 0.6))
		_dust(p, 1, o)
	rune.light(a.lerp(b, 0.5) + Vector3(0, 1.0, 0), SUN_L, 5.0, 8.0, 0.25)


func _zone_off(rec: Dictionary, quiet := false) -> void:
	for p: Dictionary in rec["props"]:
		kit.finish(p, 0.45)
	if int(rec["light"]) >= 0:
		path.staff._light_out(int(rec["light"]), 0.3)
	if quiet:
		return
	if str(rec["kind"]) == "cage":   # 여덟 문이 안으로 쓰러진다
		var at: Vector3 = rec["pos"]
		for p: Dictionary in rec["props"]:
			(p["n"] as Node3D).visible = false
			p["life"] = 0.0
		for c: Vector3 in rec["pts"]:
			var o := (c - at).normalized()
			kit.add("gate", 0.75, func(t: float) -> Transform3D:
				var a := minf(pow(t / 0.3, 2.2), 1.0) * 1.45
				return PlateKit.face(c, o.rotated(o.cross(Vector3.UP).normalized(), a), Vector3(1.1, 2.9, 1.0), (Vector3.UP * cos(a) - o * sin(a)).normalized()), 0.35, 0.01, 0.3)
			rune._wait(0.3, func() -> void:
				var p2 := at + o * 6.0
				_dust(p2, 4, -o, 1.5)
				_rocks(p2, -o, 5, 5.0, 0.24)
				path.crack(p2, -o, 5.0, 0.2, 2.6, SUN))
		rune._wait(0.3, func() -> void:
			_burst(at, 5.0, 1.0)
			rune._shake(0.8))
	elif str(rec["kind"]) == "wall":
		_shatter(rec["pos"], rec["dir"], 8, 3.0)
		_dust(rec["pos"], 5)


# ------------------------------------------------------------------ 던진 방패

func _tick_shots(dt: float) -> void:
	var seen := {}
	for pr: Dictionary in world.combat.projectiles:
		if not takes(pr):
			continue
		var id := int(pr["id"])
		seen[id] = true
		var at := _v3(pr["pos"], 1.0)
		if not _shots.has(id):
			var rec0 := {"at": at, "acc": 0.0, "s": clampf(float(pr.get("width", 1.4)) * 0.62, 0.6, 1.6)}
			rec0["p"] = kit.add("real_shield", -1.0, func(t: float) -> Transform3D:
				return Transform3D(Basis(Vector3.RIGHT, 0.22) * Basis(Vector3.UP, t * 24.0) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3.ONE * float(rec0["s"])), rec0["at"]), 1.5, 0.03)
			rec0["light"] = rune.light(at, SUN_L, 2.6, 7.0, 99.0, 0.15)   # 땅 가까이에서 비춘다: 위에서 세게 비추면 방패가 노란 덩어리로 탄다
			_shots[id] = rec0
		var rec: Dictionary = _shots[id]
		var last: Vector3 = rec["at"]
		rec["at"] = at
		if int(rec["light"]) >= 0:
			rune._lights[int(rec["light"])].position = at - Vector3(0, 0.6, 0)
		rec["acc"] = float(rec["acc"]) + dt
		if float(rec["acc"]) > 0.03:   # 톱날이 뿌리는 쇳불과 땅에 끌리는 바람
			rec["acc"] = 0.0
			var go := (at - last).normalized()
			rune.boom.arc(at, Vector2.from_angle(_now * 24.0), float(rec["s"]) * 1.5, float(rec["s"]) * 0.8, 2.6, SUN, 0.05, 0.16, 0.45, 0.2)
			for k in 3 if quality > 0 else 1:
				var o := _flat()
				rune.fling(at + o * float(rec["s"]), o.cross(Vector3.UP) * _r(3.0, 7.0) - go * 3.0, _r(0.03, 0.06), _r(0.14, 0.3), Color(1.0, 0.56, 0.2, 1.4), 9.0, 1.0, 0.06)
			_dust(Vector3(at.x, 0.05, at.z), 1, -go, 0.8)
	for id: int in _shots.keys():
		if not seen.has(id):
			kit.finish(_shots[id]["p"], 0.12)
			if int(_shots[id]["light"]) >= 0:
				path.staff._light_out(int(_shots[id]["light"]), 0.15)
			_shots.erase(id)


func render(dt: float) -> void:
	_now += dt
	if world.combat == null:
		return
	_tick_cast(dt)
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if not owns(z):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _zone_on(z)
		if str(z["kind"]) == "rune":
			_rune_tick(_zones[id], z, dt)
	for id: int in _zones.keys():
		if not seen.has(id):
			_zone_off(_zones[id])
			_zones.erase(id)
	_tick_shots(dt)
	kit.render(dt)


func clear_all() -> void:
	for id: int in _zones.keys():
		_zone_off(_zones[id], true)
	_zones.clear()
	_shots.clear()
	_held.clear()
	kit.clear_all()
