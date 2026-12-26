class_name EvoFx
extends Node3D
## 기술 변화 셋째 묶음(0025)의 모습. 변화(form)마다 만드는 물건이 다르다: 솟은 돌기둥 · 세운 봉화 · 부는 길 · 별자리 · 화살통 덫 · 밧줄 그물 …
## 빛나는 선으로 표시하지 않는다: 돌·쇠·밧줄처럼 만질 수 있는 물건을 세우고, 빛은 거기서 나온다. 규칙은 안 건드리고 사건·장판·탄만 읽는다.

const FIRE := RuneFx.FIRE
const FIRE_L := RuneFx.FIRE_L
const GOLD := Color(1.0, 0.82, 0.5)
const WIND := Color(0.72, 0.74, 0.68)
const GOLD_RIFT := Color(1.0, 0.7, 0.32)
const ZONES := ["ember_sea", "blink_line", "pillars", "wind_edge", "late_cut", "crater", "fireball", "wind_lane", "quiver_mine", "carried_fire",
	"powder_beacon", "share_net", "hunting_trap", "storm_seed", "constellation", "haste"]
const FORMS := ["gather", "blink", "pillars", "zigzag", "ricochet", "wind_edge", "late_cut", "leap_far", "scatter", "three_beat", "three_beat_end",
	"wind_lane", "backstep", "returning", "run_shot", "carried_fire", "powder_beacon", "share_net", "hunting_trap", "storm_seed", "three_shots", "constellation"]

var world: World
var player_view: ActorView
var rune: RuneFx
var form: FormFx
var staff: StaffFx
var path: PathFx
var quality := 1
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _zones: Dictionary = {}
var _projs: Dictionary = {}
var _cord: CylinderMesh
var _rope: StandardMaterial3D
var _wood: StandardMaterial3D
var _iron: StandardMaterial3D
var _leather: StandardMaterial3D
var _star_mat: ShaderMaterial
var _dust_mat: ShaderMaterial
var _acc := 0.0
var _turn := Vector2.ZERO
var _step := Vector3.ZERO
var _was := ""


func setup(w: World, pv: ActorView, rf: RuneFx, ff: FormFx, sf: StaffFx, pf: PathFx) -> void:
	world = w
	player_view = pv
	rune = rf
	form = ff
	staff = sf
	path = pf
	_rng.seed = 1225
	_cord = CylinderMesh.new()
	_cord.top_radius = 1.0
	_cord.bottom_radius = 1.0
	_cord.height = 1.0
	_cord.radial_segments = 7
	_cord.rings = 1
	_rope = _stuff(Color(0.36, 0.28, 0.19), 0.95, 0.0)
	_wood = _stuff(Color(0.19, 0.13, 0.085), 0.9, 0.0)
	_iron = _stuff(Color(0.12, 0.115, 0.11), 0.5, 0.75)
	_leather = _stuff(Color(0.24, 0.14, 0.08), 0.75, 0.0)
	_dust_mat = ShaderMaterial.new()
	_dust_mat.shader = preload("res://src/view/shaders/fx_stardust.gdshader")
	_dust_mat.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	_star_mat = form._mat(FormFx.LAVA)
	_star_mat.set_shader_parameter(&"band", 0.0)


func _stuff(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.normal_enabled = true
	m.normal_texture = GroundImpact.ROCK_NOR
	m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 2.2
	return m


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _flat() -> Vector3:
	var a := _rng.randf() * TAU
	return Vector3(cos(a), 0, sin(a))


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


static func owns(z: Dictionary) -> bool:
	return _name_of(z) in ZONES


## 장판의 모습 이름: 변화 이름이 없으면 빨라지는 자리(haste)만 여기서 그린다(옛 노란 선 문양 대신).
static func _name_of(z: Dictionary) -> String:
	var f := str(z.get("form", ""))
	return "haste" if f == "" and str(z["kind"]) == "haste" else f


func _part(parent: Node3D, mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := form._mesh(parent, mesh, m, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


## 원통 하나를 두 점 사이에 놓는다(밧줄·막대).
func _bar(m: MeshInstance3D, a: Vector3, b: Vector3, w: float) -> void:
	var v := b - a
	if v.length_squared() < 0.0001:
		return
	var y := v.normalized()
	var x := y.cross(Vector3.UP).normalized() if absf(y.y) < 0.99 else Vector3.RIGHT
	m.transform = Transform3D(Basis(x * w, v, x.cross(y) * w), (a + b) * 0.5)


func _dust(at: Vector3, n: int, to := Vector3.ZERO, k := 1.0) -> void:
	rune.sfx._impact.dust(at, n, 0.5 * k, 3.0 * k, 1.5, 0.45, to, 0.3 if to != Vector3.ZERO else 0.0)


func _rocks(at: Vector3, n: int, v: float, c := FIRE, power := 0.8, to := Vector3.ZERO) -> void:
	for i in n if quality > 0 else n / 3:
		rune.boom.chunk(at + _flat() * 0.3, (_flat() * 0.8 + to * 1.6) * _r(0.3, 1.0) * v + Vector3(0, _r(0.6, 1.4) * v, 0), _r(0.07, 0.3), _r(1.3, 2.3), c, power)


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> bool:
	match e["kind"]:
		&"skill_strike":
			var f := FormFx.form_of(world, e["key"])
			if not f in FORMS:
				return false
			_strike(str(e.get("look", "")) if str(e.get("look", "")) == "three_beat_end" else f, e)
			return true
		&"ring_wave":
			if str(e["look"]) == "gather":
				var at := _v3(e["pos"])
				staff._fire_ring(at, float(e["r1"]), float(e["speed"]))
				path.shatter(at, 3.4, 5, 0.2, 2.6, GOLD_RIFT, _r(0.0, TAU))   # 한 점에서 길게 뻗는 금 일곱은 꽃잎으로 보였다
				rune.boom.shell(at, 2.6, FIRE, 0.36, 0.1, 1.4, 1.1, 1.3, 0.8, 0.2)
				_rocks(at, 14, 6.0)
				rune.light(at + Vector3(0, 1.8, 0), FIRE_L, 15.0, float(e["r1"]) + 5.0, 0.7, 0.2)
				rune._shake(0.6)
				return true
		&"delayed_strike":
			return _late(e)
		&"star_pop":
			if _zones.has(int(e["id"])):
				_star_pop(_zones[int(e["id"])], int(e["k"]), _v3(e["pos"]))
				return true
		&"net_spread":
			if _zones.has(int(e["id"])):
				(_zones[int(e["id"])] as Dictionary)["pluck"] = 1.0
				return true
		&"zone_tick":
			return _zones.has(int(e["id"]))
		&"trap_snap":
			var tf := FormFx.form_of(world, e.get("skey", e.get("key", &"")))
			if tf == "hunting_trap":
				_knot_snap(_v3(e["pos"]), float(e["r"]))
				return true
			if tf == "backstep":
				_quiver_pop(_v3(e["pos"]), float(e["r"]))
				return true
		&"proj_fire":
			return str(e.get("style", "")) == "spin_blade" and FormFx.form_of(world, e.get("skey", &"")) == "ricochet"
		&"proj_bounce":
			if str(e.get("style", "")) == "spin_blade":
				var p := _v3(e["pos"], 1.1)
				var d := (_v3(e["to"], 1.1) - p).normalized()
				for i in 14 if quality > 0 else 6:
					rune.fling(p, (d + _flat() * 0.6).normalized() * _r(5.0, 15.0) + Vector3(0, _r(0.0, 5.0), 0), _r(0.03, 0.08), _r(0.15, 0.35), Color(1.0, 0.72, 0.36, 2.3), 14.0, 1.6, 0.08, 0.0, 0.0, 0.5)
				rune.light(p, FIRE_L, 6.0, 5.0, 0.16)
				return true
		&"proj_burst":
			if str(e.get("style", "")) == "spin_blade" or str(e.get("style", "")) == "arrow_rapid":
				_small_pop(_v3(e["pos"]), float(e["r"]) * (1.0 if str(e["style"]) == "spin_blade" else 0.55))
				return true
	return false


## 작은 폭발: 적을 가리지 않게 낮고 짧게(불붙은 질주·터지며 튕기는 대검).
func _small_pop(at: Vector3, r: float) -> void:
	rune.boom.shell(at + Vector3(0, 0.3, 0), r * 0.75, FIRE, 0.24, 0.08, 0.9, 0.9, 1.6, 0.8, 0.25)
	for i in 6 if quality > 0 else 3:
		rune.fling(at + Vector3(0, 0.6, 0), _flat() * _r(3.0, 9.0) + Vector3(0, _r(1.0, 5.0), 0), _r(0.03, 0.06), _r(0.15, 0.3), Color(1.0, 0.62, 0.24, 2.0), 12.0, 1.0, 0.07)
	_rocks(at, 3, 4.0)
	rune.light(at + Vector3(0, 0.9, 0), FIRE_L, 5.0, 4.5, 0.18)


func _strike(f: String, e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var d := _v3(e["dir"]).normalized()
	var dir: Vector2 = e["dir"]
	var h := at + Vector3(0, 1.05, 0)
	match f:
		"blink":   # 나타나며 굵은 가로 베기 하나
			rune.boom.arc(h, dir, 4.4, 1.5, deg_to_rad(-210.0), FIRE, 0.06, 0.36, 1.25, 0.6, 0.12)
			rune.burn_bodies(_v3(e["center"]), float(e["radius"]), 1.0)
			_rocks(at + d, 5, 4.0, FIRE, 0.7, d)
			rune.light(h, FIRE_L, 8.0, 8.0, 0.3)
			rune._shake(0.3)
		"pillars":
			_dust(_v3(e["center"]), 8)
			rune._shake(0.45)
		"zigzag":   # 길 전체가 한꺼번에 터짐
			rune.burn_bodies(at, 6.0, 1.0)
			rune.light(h, FIRE_L, 10.0, 10.0, 0.4)
			rune._shake(0.4)
		"wind_edge":
			_wind_cut(at, dir, 3.4, 330.0, 1.0)
		"leap_far":
			_crash(_v3(e["center"]), float(e["radius"]), true)
		"three_beat_end":
			_crash(_v3(e["center"]), float(e["radius"]), false)
			rune.boom.arc(h, dir, 5.0, 1.8, deg_to_rad(120.0), FIRE, 0.05, 0.3, 1.1, 0.5, 1.2)
		"three_beat":   # 파고드는 베기: 한 번은 오른쪽, 한 번은 왼쪽
			var s := 1.0 if int(world.time * 4.0) % 2 == 0 else -1.0
			rune.boom.arc(h, dir, 4.6, 1.7, deg_to_rad(190.0) * s, FIRE, 0.07, 0.32, 1.0, 0.5, 0.25 * s)
			rune.burn_bodies(at + d * 2.0, 2.6, 0.8)
			rune.light(h + d, FIRE_L, 6.0, 7.0, 0.22)
			rune._shake(0.18)
		"backstep":   # 코앞에서 터지는 화살 다발: 부채꼴로 박힌 살이 남는다
			for i in 26 if quality > 0 else 10:
				var o := d.rotated(Vector3.UP, _r(-0.95, 0.95))
				rune.fling(h + o * _r(0.4, 1.4), o * _r(16.0, 32.0) + Vector3(0, _r(-3.0, 2.0), 0), _r(0.04, 0.09), _r(0.1, 0.22), Color(GOLD, 2.0), 0.0, 1.5, 0.1)
			for i in 9:
				var o := d.rotated(Vector3.UP, _r(-0.9, 0.9))
				form._shaft(at + o * _r(2.0, 5.2), (Vector3.UP * 0.8 - o).normalized(), _r(0.95, 1.2), _r(1.6, 2.6))
			_dust(at + d * 2.0, 6, d)
			_rocks(at + d * 1.6, 6, 4.0, GOLD, 0.4, d)
			rune.light(h + d, FIRE_L, 7.0, 7.0, 0.2)
			rune._shake(0.3)
		"carried_fire":
			rune.boom.shell(at + Vector3(0, 1.3, 0), 1.1, FIRE, 0.3, 0.1, 0.9, 1.0, 1.3, 0.8, 0.2)
		"scatter":   # 칼끝에서 떨어져 나가는 불덩이
			rune.light(h + d, FIRE_L, 5.0, 6.0, 0.18)
			for i in 6:
				rune.fling(h + d * 1.4, d * _r(5.0, 12.0) + _flat() * 2.0 + Vector3(0, _r(0.0, 4.0), 0), _r(0.04, 0.09), _r(0.2, 0.4), Color(1.0, 0.56, 0.18, 2.2), 12.0, 1.0, 0.08, 0.0, 0.0, 0.6)
		"wind_lane":
			_dust(at + d, 6, d, 1.2)
			rune._shake(0.2)


func _late(e: Dictionary) -> bool:
	var c := _v3(e["center"])
	var r := float(e["radius"])
	var d := _v3(e["dir"]).normalized()
	match str(e.get("look", "")):
		"post_shatter":
			_post_break(_v3(e["pos"]), d)
			return true
		"powder_beacon":
			rune.boom.burst(c, r * 0.7, FIRE, 1.3)
			rune.blast(c, r * 0.62, 1.2)
			for k in 6:
				var o := _flat()
				path.rift(PackedVector3Array([c + o * 0.4, c + o * r * 0.5 + _flat() * 0.4, c + o * r * _r(0.7, 0.95)]), 0.22, 0.08, 2.4)
			for z: Dictionary in _zones.values():
				if str(z["form"]) == "powder_beacon":
					z["kick"] = 1.0
			rune.burn_bodies(c, r, 1.3)
			rune.light(c + Vector3(0, 2.0, 0), FIRE_L, 16.0, r * 2.0 + 4.0, 0.6)
			rune._shake(0.6)
			return true
		"blink_echo":
			rune.boom.burst(c, r * 0.6, FIRE, 1.0)
			rune.burn_bodies(c, r, 1.0)
			rune.light(c + Vector3(0, 1.5, 0), FIRE_L, 11.0, r * 2.0 + 3.0, 0.4)
			rune._shake(0.35)
			return true
		"crater_pop":
			rune.boom.burst(c, r * 0.75, FIRE, 1.4)
			rune.pillar(c, r * 0.5, e["key"])
			rune.burn_bodies(c, r, 1.3)
			rune._shake(0.6)
			return true
		"giant_arm":
			if FormFx.form_of(world, e["key"]) == "wind_edge":
				var big := r > 7.5 and str(e.get("shape", "")) != "cone"
				_wind_cut(_v3(e["pos"]), e["dir"], 7.0, 70.0, 1.0)
				if big:
					_wind_cut(_v3(e["pos"]), e["dir"], 8.0, 350.0, 1.4)
				return true
		"late_cut":
			if FormFx.form_of(world, e["key"]) != "late_cut":
				return false
			_long_cut(_v3(e["a"]), _v3(e["b"]))
			return true
		"grenade_hop":
			if FormFx.form_of(world, e["key"]) == "scatter":
				rune.boom.shell(c, r * 0.62, FIRE, 0.34, 0.12, 1.1, 1.0, 1.4, 0.8, 0.45)
				_rocks(c, 5, 4.5, FIRE, 0.9)
				rune.mark("scorch", c, r * 0.6, 2.4, Color(1.0, 0.36, 0.07), 2.2)
				_dust(c, 2)
				rune.burn_bodies(c, r, 0.8)
				rune.light(c + Vector3(0, 0.9, 0), FIRE_L, 7.0, r * 2.0 + 2.0, 0.25)
				return true
		"bound_bolt":
			var seed_at := c + Vector3(0, 1.2, 0)
			for z: Dictionary in _zones.values():
				if str(z["form"]) == "storm_seed":
					seed_at = (z["pos"] as Vector3) + Vector3(0, 1.3, 0)
			var n := 0
			for en in world.enemies:
				if en.targetable() and n < 5 and _v3(en.pos).distance_to(seed_at) < 6.5 and _v3(en.pos).distance_to(seed_at) > 1.4:
					rune.bolt(seed_at, _v3(en.pos, 1.1), 0.42, 0.26, 3, 1, 1.0, 0.015 * n, 1.0, 0.03)
					rune.wrap_body(en.id, _v3(en.pos), 0.4)
					n += 1
			rune.light(seed_at, RuneFx.BOLT_L, 9.0, 8.0, 0.18, 0.5)
			return true
		"wind_lane", "zone_end_hit":
			if FormFx.form_of(world, e["key"]) == "wind_lane":
				_lane_burst(_v3(e["a"]), _v3(e["b"]))
				return true
			if FormFx.form_of(world, e["key"]) == "share_net":
				_net_cut(c, r)
				return true
	return false


# ------------------------------------------------------------------ 때리는 모습

## 바람 칼날: 빛이 아니라 휘어 달리는 공기 — 흙과 재를 끌고 가는 옅은 결 여러 겹.
func _wind_cut(at: Vector3, dir: Vector2, reach: float, ang: float, k: float) -> void:
	var h := at + Vector3(0, 0.9, 0)
	var a := deg_to_rad(ang)
	if rune.solid():
		rune.volume(RuneFx.Vol.BLADE, Vector3(h.x, 0.0, h.z), Vector3(dir.x, 0, dir.y), Vector3(reach * 1.3, 1.7, reach * 1.3), 0.4, 2.3 + 0.2 * k, 0.4, -a, reach)
	else:
		rune.boom.arc(h, dir, reach, reach * 0.66, -a, WIND, 0.12, 0.34, 0.3 * k, 0.3, 0.05)
		rune.boom.arc(h + Vector3(0, 0.25, 0), dir, reach * 0.8, reach * 0.6, -a * 0.85, WIND, 0.14, 0.28, 0.16 * k, 0.2, 0.05, 0.03)
	var d := _v3(dir).normalized()
	for i in int(26.0 * k) if quality > 0 else 8:
		var o := d.rotated(Vector3.UP, _r(-0.5, 0.5) * a)
		rune.fling(at + o * reach * _r(0.35, 0.9) + Vector3(0, _r(0.1, 1.2), 0), o * _r(5.0, 12.0) + o.cross(Vector3.UP) * _r(-8.0, -2.0), _r(0.02, 0.06), _r(0.16, 0.36), Color(WIND, 1.0), 3.0, 1.8, 0.1)
	for i in 5:
		_dust(at + d.rotated(Vector3.UP, _r(-0.5, 0.5) * a) * reach * 0.8, 1, d)
	rune._shake(0.12 * k)


## 뒤늦게 베이는 길: 아무 일 없던 길이 한꺼번에 갈라진다.
func _long_cut(a: Vector3, b: Vector3) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP)
	var len := a.distance_to(b)
	path.rift(path._line(a, b, 0.12), 0.42, 0.05, 2.6)
	for i in 34 if quality > 0 else 12:
		var p := a.lerp(b, _rng.randf()) + Vector3(0, _r(0.3, 1.5), 0)
		var s := -1.0 if i % 2 == 0 else 1.0
		rune.fling(p, side * s * _r(7.0, 18.0) + d * _r(3.0, 9.0) + Vector3(0, _r(0.0, 4.0), 0), _r(0.03, 0.09), _r(0.14, 0.32), Color(0.98, 0.84, 0.66, 2.0), 5.0, 2.4, 0.1)
	for i in int(len / 1.6):
		var p := a + d * (0.8 + 1.6 * i)
		rune.boom.shell(p, _r(0.8, 1.2), FIRE, 0.3, 0.1, 0.9, 1.4, 1.7, 0.9, 0.2)
		_rocks(p, 2, 5.0)
	rune.burn_bodies(a.lerp(b, 0.5), len * 0.5, 1.0)
	rune.light(a.lerp(b, 0.5) + Vector3(0, 1.6, 0), FIRE_L, 12.0, len * 0.8 + 3.0, 0.35)
	rune._shake(0.45)


## 떨어져 찍음: 땅이 패고 돌판이 둘레로 들린다.
func _crash(c: Vector3, r: float, big: bool) -> void:
	var n := 11 if big else 7
	for k in n:
		var o := PathFx._flat_at(TAU * k / float(n) + _r(-0.15, 0.15))
		path.stone(c + o * r * _r(0.55, 0.72), _r(0.8, 1.7) if big else _r(0.6, 1.1), o * _r(0.7, 1.2), _r(1.6, 3.0), 0.015 + 0.02 * (k % 2))
		if k % 2 == 0:
			path.rift(PackedVector3Array([c + o * 0.3, c + o * r * 0.6 + _flat() * 0.4, c + o * r * _r(1.0, 1.4)]), 0.32, 0.07, 3.0)
	rune.boom.burst(c, r * (0.85 if big else 0.65), FIRE, 1.4 if big else 1.0)
	_dust(c, 12, Vector3.ZERO, 1.4)
	rune.burn_bodies(c, r, 1.2)
	rune.light(c + Vector3(0, 1.8, 0), FIRE_L, 15.0, r * 2.4 + 3.0, 0.5)
	rune._shake(0.85 if big else 0.5)


func _post_break(p: Vector3, d: Vector3) -> void:
	for i in 20 if quality > 0 else 8:
		var o := d.rotated(Vector3.UP, _r(-0.6, 0.6))
		rune.boom.chunk(p + Vector3(0, _r(0.3, 2.4), 0) + _flat() * 0.4, o * _r(5.0, 15.0) + Vector3(0, _r(0.0, 5.0), 0), _r(0.1, 0.42), _r(1.2, 2.2), FIRE, 0.35)
	for i in 10:
		rune.fling(p + Vector3(0, _r(0.4, 2.0), 0), d.rotated(Vector3.UP, _r(-0.6, 0.6)) * _r(10.0, 20.0), _r(0.03, 0.08), _r(0.14, 0.3), Color(0.9, 0.76, 0.58, 1.6), 4.0, 1.4, 0.1)
	_dust(p, 6, d, 1.4)
	path.stone(p, 0.6, _flat() * 0.4, 2.0)
	rune.light(p + Vector3(0, 1.2, 0), FIRE_L, 5.0, 6.0, 0.18)
	rune._shake(0.3)


func _quiver_pop(at: Vector3, r: float) -> void:
	rune.boom.burst(at, r * 0.55, FIRE, 1.0)
	for i in 22 if quality > 0 else 9:   # 통 속 화살이 사방으로
		var o := _flat()
		rune.fling(at + Vector3(0, 0.6, 0), o * _r(12.0, 26.0) + Vector3(0, _r(1.0, 8.0), 0), _r(0.05, 0.09), _r(0.18, 0.34), Color(GOLD, 2.2), 14.0, 0.6, 0.08)
		if i % 2 == 0:
			form._shaft(at + o * r * _r(0.45, 1.05), (Vector3.UP * 0.9 - o).normalized(), _r(0.9, 1.15), _r(1.5, 2.6))
	rune.burn_bodies(at, r, 1.0)
	rune.light(at + Vector3(0, 1.4, 0), FIRE_L, 12.0, r * 2.0 + 3.0, 0.4)
	rune._shake(0.4)


func _knot_snap(at: Vector3, r: float) -> void:
	for i in 10 if quality > 0 else 4:   # 풀리며 조이는 바람: 바깥에서 안으로 감긴다
		var o := _flat()
		var p := at + o * r * _r(0.6, 1.0) + Vector3(0, _r(0.1, 1.4), 0)
		rune.fling(p, -o * _r(5.0, 10.0) + o.cross(Vector3.UP) * _r(6.0, 12.0), _r(0.03, 0.07), _r(0.16, 0.34), Color(WIND, 0.8), 0.0, 2.0, 0.07)
	rune.boom.shell(at, r * 0.6, WIND, 0.34, 0.12, 0.3, 0.7, 1.6, 0.8, 0.8)
	_rocks(at, 6, 4.0, GOLD, 0.2)
	_dust(at, 5)
	rune._shake(0.2)


func _lane_burst(a: Vector3, b: Vector3) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP)
	var n := int(a.distance_to(b) / 1.5)
	for i in n:
		var p := a.lerp(b, (float(i) + 0.5) / float(n))
		_dust(p, 3, side * (1.0 if i % 2 == 0 else -1.0), 1.3)
		rune._wait(0.012 * i, rune.boom.shell.bind(p, 1.7, WIND, 0.34, 0.12, 0.55, 1.2, 1.6, 0.9, 0.5))
		_rocks(p, 4, 5.0, GOLD, 0.15, d)
		for k in 5:
			rune.fling(p + Vector3(0, _r(0.2, 1.4), 0), side * _r(-14.0, 14.0) + Vector3(0, _r(2.0, 9.0), 0), _r(0.03, 0.08), _r(0.18, 0.36), Color(WIND, 1.6), 6.0, 1.4, 0.1)
	rune._shake(0.5)


func _net_cut(c: Vector3, r: float) -> void:
	for i in 40 if quality > 0 else 14:
		var o := _flat()
		rune.fling(c + o * r * _r(0.3, 1.0) + Vector3(0, _r(0.2, 1.0), 0), -o * _r(8.0, 18.0), _r(0.03, 0.08), _r(0.16, 0.3), Color(0.95, 0.88, 0.74, 1.8), 0.0, 1.4, 0.12)
	_dust(c, 8)
	rune._shake(0.35)


# ------------------------------------------------------------------ 장판

func _on(z: Dictionary) -> Dictionary:
	var f := _name_of(z)
	var at := _v3(z["pos"])
	var r := float(z["r"])
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var rec := {"form": f, "node": n, "t": 0.0, "acc": 0.0, "acc2": 0.0, "acc3": 0.0, "light": -1, "pos": at, "r": r, "pluck": 0.0, "kick": 0.0, "mats": []}
	match f:
		"pillars":
			var ps: Array = []
			for p: Vector2 in z["post_at"]:
				var q := Node3D.new()
				n.add_child(q)
				q.position = _v3(p) - at
				var tall := _r(2.5, 3.2)
				for k in 4:   # 기둥 하나 = 기댄 모난 돌 넷(한 덩이로 솟은 바위)
					var s := _part(q, form.crag(), form._rock_mat)
					var o := Vector3.ZERO if k == 0 else PathFx._flat_at(TAU * k / 3.0 + _r(-0.4, 0.4)) * _r(0.3, 0.5)
					var t := tall * (1.0 if k == 0 else _r(0.4, 0.7))
					s.position = o - Vector3(0, 0.15, 0)
					s.basis = Basis(Quaternion(Vector3.UP, (Vector3.UP + o * _r(0.2, 0.5) + _flat() * 0.08).normalized())) * Basis(Vector3.UP, _r(0.0, TAU)) * Basis.from_scale(Vector3(t * (1.15 if k == 0 else 1.4), t, t * (1.15 if k == 0 else 1.4)))
				ps.append({"n": q, "wait": 0.05 * ps.size(), "up": false, "at": _v3(p)})
			rec["posts"] = ps
		"powder_beacon":
			for k in 3:   # 세 다리 쇠 받침 + 숯 그릇 + 타는 불
				var o := PathFx._flat_at(TAU * k / 3.0 + 0.4)
				_bar(_part(n, _cord, _iron), o * 0.62, o * -0.1 + Vector3(0, 1.75, 0), 0.05)
			var bowl := CylinderMesh.new()
			bowl.top_radius = 0.52
			bowl.bottom_radius = 0.26
			bowl.height = 0.36
			bowl.radial_segments = 9
			var bm := _part(n, bowl, _iron)
			bm.position.y = 1.55
			for k in 5:
				var c := _part(n, form._ember, _star_mat)
				c.position = PathFx._flat_at(TAU * k / 5.0) * 0.24 + Vector3(0, 1.75, 0)
				c.scale = Vector3.ONE * _r(0.12, 0.17)
			for k in 2:   # 받침에 매단 화약 자루: 쏘면 터질 물건으로 보이게
				var bag := _part(n, form._ember, _leather)
				bag.position = PathFx._flat_at(0.4 + TAU * (k + 0.5) / 3.0) * 0.42 + Vector3(0, 0.32, 0)
				bag.scale = Vector3(0.24, 0.3, 0.24)
			_torch(rec, Vector3(0, 1.7, 0), 0.62, 1.5)
			rec["light"] = rune.light(at + Vector3(0, 2.3, 0), FIRE_L, 6.0, 9.0, 99.0, 0.35)
			_dust(at, 4)
			_rocks(at, 4, 2.5)
		"carried_fire":
			for k in 3:
				_bar(_part(n, _cord, _wood), Vector3(0.05 * k - 0.05, 1.05, 0), Vector3(0.1 * k - 0.1, 1.85, 0.05), 0.035)
			_torch(rec, Vector3(0, 1.8, 0), 0.34, 0.95)
			rec["light"] = rune.light(at + Vector3(0, 2.4, 0), FIRE_L, 8.0, r * 1.5, 99.0, 0.3)
		"quiver_mine":
			n.scale = Vector3.ONE * 1.3
			var tube := CylinderMesh.new()
			tube.top_radius = 0.2
			tube.bottom_radius = 0.15
			tube.height = 0.85
			tube.radial_segments = 9
			var tm := _part(n, tube, _leather)
			tm.position.y = 0.36
			tm.rotation = Vector3(0.24, 0, 0.16)
			for y: float in [0.12, 0.62]:
				var band := _part(n, tube, _iron)
				band.scale = Vector3(1.12, 0.09, 1.12)
				band.position = Vector3(-0.16 * (y - 0.36), y, 0.24 * (y - 0.36))
				band.rotation = tm.rotation
			for k in 7:
				form._shaft(at + PathFx._flat_at(TAU * k / 7.0) * 0.1 + Vector3(0, 0.42, 0), Vector3(-0.16, 1, 0.24) + _flat() * 0.14, 0.8, float(z["time"]))
			rec["light"] = rune.light(at + Vector3(0, 1.1, 0), FIRE_L, 2.4, 4.0, 99.0, 0.6)
			_dust(at, 2)
		"wind_lane":
			var ld := _v3(z["dir"]).normalized()
			var half := float(z["length"]) * 0.5
			rec["vol"] = rune.volume(RuneFx.Vol.BREATH, at + ld * half, ld, Vector3(half + 0.6, 2.0, r * 1.5), 1.0, 2.22, 1.0, 1.0, 0.0, true)
			rec["light"] = rune.light(at + ld * half + Vector3(0, 1.8, 0), Color(0.9, 0.84, 0.7), 2.4, half + 4.0, 99.0, 0.05)
		"share_net":
			# 고르게 짠 그물은 거미줄로 읽힌다 → 둘레에 박힌 돌에서 나온 밧줄이 갇힌 적의 몸에 감기고, 남는 밧줄은 적과 적을 묶는다(함께 나누는 피해)
			var cords: Array = []
			for k in 11:
				var peg := PathFx._flat_at(TAU * k / 6.0 + _r(-0.3, 0.3)) * r * _r(0.8, 1.0)
				if k < 6:
					path.stone(at + peg, _r(0.5, 0.95), peg.normalized() * 0.5, float(z["time"]))
				var seg: Array = []
				for q in 9:
					seg.append(_part(n, _cord, _rope))
				var rest := peg * _r(0.3, 0.6) + _flat() * 0.8
				cords.append({"peg": k < 6, "a": peg + Vector3(0, 0.3, 0), "b": rest, "rest": rest, "m": seg, "ph": _r(0.0, 6.0)})
			rec["cords"] = cords
			rec["light"] = rune.light(at + Vector3(0, 1.2, 0), GOLD, 1.8, r * 1.3, 99.0, 0.1)
			_dust(at, 6)
		"hunting_trap":
			var ks: Array = []
			for k in 5:
				var s := _part(n, form._ember, form._rock_mat)
				s.scale = Vector3.ONE * _r(0.14, 0.27)
				ks.append(s)
			rec["bits"] = ks
		"storm_seed":
			rec["light"] = rune.light(at + Vector3(0, 1.4, 0), RuneFx.BOLT_L, 4.0, 6.0, 99.0, 0.7)
		"constellation":
			var ss: Array = []
			for p: Vector2 in z["star_pts"]:
				var s := form._mesh(n, form._ember, _star_mat, 0.0)
				s.position = _v3(p, 1.15) - at
				ss.append(s)
				for i in 5:
					rune.fling(_v3(p, 9.0), Vector3(0, -26.0, 0) + _flat(), 0.07, 0.3, Color(GOLD, 2.2), 0.0, 0.0, 0.1, 0.02 * i + _r(0.0, 0.1))
			rec["stars"] = ss
			var ls: Array = []
			for sg: Array in world.combat.star_segs(z):
				var tube := CylinderMesh.new()
				tube.top_radius = 1.0
				tube.bottom_radius = 1.0
				tube.height = 1.0
				tube.cap_top = false
				tube.cap_bottom = false
				tube.radial_segments = 8
				tube.rings = 14
				ls.append(form._mesh(n, tube, _dust_mat, 30.0))
			rec["links"] = ls
			rec["light"] = rune.light(at + Vector3(0, 2.6, 0), GOLD, 2.0, r * 1.2, 99.0, 0.05)
		"ember_sea":
			var a0 := _r(0.0, TAU)
			for k in 3:   # 들판 세 곳이 따로 깨져 있고 그 사이는 성한 땅
				var o := PathFx._flat_at(a0 + TAU * k / 3.0 + _r(-0.3, 0.3))
				path.shatter(at + o * r * _r(0.55, 0.68), r * _r(0.28, 0.38), 4, 0.2, float(z["time"]) + 0.4, GOLD_RIFT, _r(0.0, TAU), TAU, 0.1 * k)
			rec["light"] = rune.light(at + Vector3(0, 1.4, 0), FIRE_L, 8.0, r * 2.0 + 2.0, 99.0, 0.3)
		"crater":
			var pit := PlaneMesh.new()
			pit.size = Vector2.ONE * r * 1.5
			pit.subdivide_depth = 2
			var lm := form._mat(FormFx.LAVA)
			lm.set_shader_parameter(&"span", pit.size)
			lm.set_shader_parameter(&"grow", 1.0)
			var pm := form._mesh(n, pit, lm, -19.0)
			pm.position.y = 0.06
			(rec["mats"] as Array).append(lm)
			for k in 9:
				var o := PathFx._flat_at(TAU * k / 9.0 + _r(-0.1, 0.1))
				path.stone(at + o * r * _r(0.8, 0.95), _r(0.7, 1.5), o * _r(0.5, 0.9), float(z["time"]) + 0.4)
			rec["light"] = rune.light(at + Vector3(0, 1.2, 0), FIRE_L, 9.0, r * 2.4, 99.0, 0.3)
		"fireball":
			var b := form._mesh(n, form._ember, _star_mat, 0.0)
			b.scale = Vector3.ONE * 0.36
			rec["ball"] = b
			rec["from"] = at
			rec["i"] = 0
			rec["hop"] = 0.0
			rec["light"] = rune.light(at + Vector3(0, 1.0, 0), FIRE_L, 5.0, 5.0, 99.0, 0.3)
		"haste":   # 꺾은 자리에 남은 잉걸: 밟으면 불씨가 발을 민다
			for k in 9:
				var c := _part(n, form._ember, _star_mat)
				c.position = PathFx._flat_at(TAU * k / 9.0 + _r(-0.3, 0.3)) * r * _r(0.15, 0.8) + Vector3(0, 0.06, 0)
				c.scale = Vector3.ONE * _r(0.08, 0.17)
			rune.mark("scorch", at, r * 0.8, float(z["time"]), Color(1.0, 0.42, 0.1), 2.2)
			rec["light"] = rune.light(at + Vector3(0, 0.9, 0), FIRE_L, 4.5, r * 2.2, 99.0, 0.3)
		"blink_line":
			rec["light"] = rune.light(at + Vector3(0, 1.2, 0), FIRE_L, 3.0, 5.0, 99.0, 0.3)
	return rec


## 타는 불: 야영지 횃불·모닥불과 같은 불(FireFx).
func _torch(rec: Dictionary, at: Vector3, w: float, h: float) -> void:
	(rec["node"] as Node3D).add_child(FireFx.flame(at, w * 0.62, h * 1.35, "ember", "", true))


func _tick(rec: Dictionary, z: Dictionary, dt: float) -> void:
	rec["t"] = float(rec["t"]) + dt
	rec["acc"] = float(rec["acc"]) + dt
	rec["acc2"] = float(rec["acc2"]) + dt
	rec["pluck"] = maxf(0.0, float(rec["pluck"]) - dt * 3.0)
	rec["kick"] = maxf(0.0, float(rec["kick"]) - dt * 2.0)
	var t := float(rec["t"])
	var left := float(z["left"])
	var at := _v3(z["pos"])
	var r := float(rec["r"])
	var n := rec["node"] as Node3D
	var li := int(rec["light"])
	rec["pos"] = at
	n.position = at
	for m: ShaderMaterial in rec["mats"]:
		m.set_shader_parameter(&"clock", _now)
		m.set_shader_parameter(&"gain", smoothstep(0.0, 0.2, t) * smoothstep(0.0, 0.3, left))
	match str(rec["form"]):
		"pillars":
			var ups: Array = z["post_up"]
			var ps: Array = rec["posts"]
			for k in ps.size():
				var q: Dictionary = ps[k]
				var u := t - float(q["wait"])
				var node := q["n"] as Node3D
				node.visible = u > 0.0 and bool(ups[k])
				if u <= 0.0 or not bool(ups[k]):
					continue
				if not bool(q["up"]):
					q["up"] = true
					rune.boom.shell(q["at"], 1.1, FIRE, 0.26, 0.1, 0.5, 1.2, 1.7, 0.9, 0.6)
					_rocks(q["at"], 8, 6.0, FIRE, 0.3)
					_dust(q["at"], 5, Vector3.ZERO, 1.2)
					path.rift(PackedVector3Array([q["at"], (q["at"] as Vector3) + _flat() * 0.9, (q["at"] as Vector3) + _flat() * 1.7]), 0.24, 0.05, 2.4)
					rune._shake(0.14)
				var g := smoothstep(0.0, 0.12, u) * (1.0 + 0.12 * exp(-pow((u - 0.13) / 0.05, 2.0)))
				node.position.y = -3.2 * (1.0 - g) - 3.2 * pow(1.0 - smoothstep(0.0, 0.5, left), 2.0)
		"powder_beacon":
			n.scale = Vector3.ONE * smoothstep(0.0, 0.15, t) * (1.0 + 0.25 * float(rec["kick"]))
			_embers(rec, at + Vector3(0, 1.9, 0), 0.03, 0.3)
			if li >= 0:
				rune._light_d[li]["e"] = 6.0 + 8.0 * float(rec["kick"])
		"carried_fire":   # 등에 멘 봉화: 몸이 도는 쪽을 따라 돈다
			var pv := player_view
			n.position = pv.position + Vector3(0, 0.0, 0)
			var back := -Vector3(cos(world.player.facing), 0, sin(world.player.facing))
			n.position += back * 0.32
			_embers(rec, n.position + Vector3(0, 1.9, 0), 0.02, 0.35)
			if li >= 0:
				rune._lights[li].position = n.position + Vector3(0, 2.4, 0)
			if float(rec["acc2"]) > 0.12:   # 불빛이 닿는 데까지 떠다니는 재 불티
				rec["acc2"] = 0.0
				var o := _flat() * r * sqrt(_rng.randf())
				rune.fling(n.position + o + Vector3(0, 0.1, 0), o.cross(Vector3.UP).normalized() * 1.2 + Vector3(0, _r(0.8, 2.0), 0), _r(0.03, 0.05), _r(0.6, 1.1), Color(1.0, 0.5, 0.15, 1.8), -0.6, 0.4, 0.05, 0.0, 0.5)
		"quiver_mine":
			if float(rec["acc2"]) > 0.05:
				rec["acc2"] = 0.0
				rune.fling(at + Vector3(-0.1, 0.9, 0.12), _flat() * _r(0.4, 1.8) + Vector3(0, _r(1.0, 3.0), 0), 0.035, _r(0.12, 0.25), Color(1.0, 0.74, 0.36, 2.3), 9.0, 0.5, 0.05)
		"wind_lane":
			_tick_lane(rec, z, dt)
		"share_net":
			_tick_net(rec, t, left)
		"hunting_trap":
			var bits: Array = rec["bits"]
			for k in bits.size():
				var a := t * (7.0 + k) + TAU * k / bits.size()
				(bits[k] as Node3D).position = Vector3(cos(a), 0, sin(a)) * (0.35 + 0.09 * k) + Vector3(0, 0.2 + 0.13 * k, 0)
				(bits[k] as Node3D).rotation = Vector3(a, a * 0.7, 0)
			while float(rec["acc"]) > 0.012:
				rec["acc"] = float(rec["acc"]) - 0.012
				var o := _flat()
				var y := _r(0.05, 1.1)
				rune.fling(at + o * (0.25 + 0.5 * y) + Vector3(0, y, 0), o.cross(Vector3.UP) * _r(4.0, 7.0) + Vector3(0, _r(0.5, 1.6), 0), _r(0.04, 0.08), _r(0.12, 0.24), Color(WIND, 1.8), 0.0, 0.5, 0.14, 0.0, 0.2)
			if float(rec["acc2"]) > 0.13:
				rec["acc2"] = 0.0
				_dust(at, 1, Vector3.ZERO, 0.6)
		"storm_seed":
			var bt := world.enemy_by_id(int(z["chase_id"]))
			if bt != null and t < 0.05:
				rune.wrap_body(bt.id, at, float(z["time"]))
			if float(rec["acc2"]) > 0.16:
				rec["acc2"] = 0.0
				var o := _flat() * _r(0.5, 0.9)
				rune.bolt(at + o + Vector3(0, _r(0.2, 0.7), 0), at - o * 0.6 + Vector3(0, _r(1.3, 2.1), 0), 0.16, 0.12, 1, 1, 0.9, 0.0, 1.4, 0.02)
			if li >= 0:
				rune._lights[li].position = at + Vector3(0, 1.4, 0)
		"constellation":
			_tick_stars(rec, z, t, left)
		"haste":
			while float(rec["acc"]) > 0.022:
				rec["acc"] = float(rec["acc"]) - 0.022
				var o := _flat() * r * sqrt(_rng.randf())
				rune.fling(at + o + Vector3(0, 0.05, 0), o.cross(Vector3.UP).normalized() * 2.4 + Vector3(0, _r(1.2, 3.0), 0), _r(0.03, 0.06), _r(0.4, 0.8), Color(1.0, 0.58, 0.2, 1.9), -0.5, 0.4, 0.08, 0.0, 0.2, 0.4)
		"ember_sea":   # 틈마다 돌아가며 불길이 일렁인다(한꺼번에 덮지 않아 안에 선 사람이 보인다)
			if float(rec["acc2"]) > 0.16 and left > 0.5:
				rec["acc2"] = 0.0
				var p := at + _flat() * r * _r(0.25, 0.95)
				rune.volume(RuneFx.Vol.GROUND, p, Vector3.RIGHT, Vector3(_r(0.8, 1.4), _r(0.8, 1.3), _r(0.8, 1.4)), _r(1.0, 1.6), 0.9, 0.7)
			_embers(rec, at + _flat() * r * sqrt(_rng.randf()), 0.02, 0.4)
		"crater":
			if float(rec["acc2"]) > 0.11:   # 끓는 거품이 터짐
				rec["acc2"] = 0.0
				var p := at + _flat() * r * 0.6 * sqrt(_rng.randf())
				rune.boom.shell(p, _r(0.3, 0.6), FIRE, 0.3, 0.12, 0.9, 1.0, 1.6, 0.8, 0.1)
				for i in 3:
					rune.fling(p, _flat() * _r(0.5, 2.0) + Vector3(0, _r(3.0, 6.0), 0), _r(0.05, 0.1), _r(0.3, 0.6), Color(1.0, 0.5, 0.14, 2.2), 13.0, 0.3, 0.08, 0.0, 0.0, 0.6)
			_embers(rec, at + _flat() * r * 0.5, 0.03, 0.4)
		"fireball":
			var hops: Dictionary = z["hops"]
			var i := int(z["hop_i"])
			var pts: Array = hops["pts"]
			if i != int(rec["i"]):
				rec["i"] = i
				rec["from"] = at
				rec["hop"] = 0.0
			rec["hop"] = float(rec["hop"]) + dt
			var full := float(hops["first"]) if i == 0 else float(hops["gap"])
			var u := clampf(float(rec["hop"]) / maxf(full, 0.01), 0.0, 1.0)
			var to := at
			if i < pts.size():
				var dv: Vector2 = z["dir"]
				to = _v3((z["hop_base"] as Vector2) + dv * float(pts[i][0]) + Vector2(-dv.y, dv.x) * float(pts[i][1]))
			var p := (rec["from"] as Vector3).lerp(to, u) + Vector3(0, 0.35 + (4.0 * 1.3 * u * (1.0 - u) if i > 0 else 0.9 * (1.0 - u)), 0)
			n.position = p
			(rec["ball"] as Node3D).rotation += Vector3(9.0, 5.0, 0) * dt
			if li >= 0:
				rune._lights[li].position = p + Vector3(0, 0.6, 0)
			while float(rec["acc"]) > 0.01:
				rec["acc"] = float(rec["acc"]) - 0.01
				rune.fling(p + _flat() * 0.2, _flat() * 0.8 + Vector3(0, _r(0.3, 1.8), 0), _r(0.08, 0.18), _r(0.14, 0.3), Color(1.0, 0.5, 0.14, 1.9), -2.0, 1.0, 0.06, 0.0, 0.1, 0.6)
		"blink_line":   # 떠난 자리에 남은 몸: 불티로 이루어진 사람 꼴이 부풀다 터진다
			while float(rec["acc"]) > 0.005:
				rec["acc"] = float(rec["acc"]) - 0.005
				_body_mote(at, 1.0 + 0.6 * t, 0.2)
			if li >= 0:
				rune._light_d[li]["e"] = 3.0 + 14.0 * t
		"wind_edge":
			if float(rec["acc2"]) > 0.03:   # 칼에 감긴 바람
				rec["acc2"] = 0.0
				var bl := path._blade(_rng.randf())
				rune.fling(bl + _flat() * 0.16, _flat() * _r(1.0, 3.0), _r(0.03, 0.06), _r(0.12, 0.24), Color(WIND, 1.5), 0.0, 1.0, 0.1, 0.0, 0.3)


func _embers(rec: Dictionary, at: Vector3, every: float, spread: float) -> void:
	while float(rec["acc"]) > every:
		rec["acc"] = float(rec["acc"]) - every
		rune.fling(at + _flat() * spread * _rng.randf(), _flat() * 0.5 + Vector3(0, _r(1.6, 4.0), 0), _r(0.025, 0.055), _r(0.4, 0.9), Color(1.0, 0.56, 0.18, 2.0), -1.0, 0.8, 0.05, 0.0, 0.5, 0.5)


## 사람 꼴 자리에서 이는 불티 하나.
func _body_mote(at: Vector3, k: float, life: float) -> void:
	var y := _rng.randf()
	var w := 0.16 if y > 0.86 else (0.34 if y > 0.5 else 0.22)
	rune.fling(at + _flat() * w * k * sqrt(_rng.randf()) + Vector3(0, y * 1.8, 0), _flat() * 0.4 + Vector3(0, _r(0.3, 1.4), 0), _r(0.05, 0.11), life * _r(0.7, 1.2), Color(1.0, 0.48, 0.13, 1.8), -1.5, 0.6, 0.06, 0.0, 0.2, 0.6)


## 바람길: 길 위로 나란히 흐르는 흙먼지·재·마른 잎. 빛나는 띠가 없고 휩쓸리는 것들로 길이 보인다.
func _tick_lane(rec: Dictionary, z: Dictionary, _dt: float) -> void:
	var a := _v3(z["pos"])
	var d := _v3(z["dir"]).normalized()
	var side := d.cross(Vector3.UP)
	var len := float(z["length"])
	var r := float(z["r"])
	var every := 0.0028 if quality > 0 else 0.014
	while float(rec["acc"]) > every:
		rec["acc"] = float(rec["acc"]) - every
		var x := _r(-1.0, 1.0)
		var sp := _r(15.0, 24.0)
		var life := _r(0.22, 0.5)
		var p := a + d * _r(-0.5, maxf(len - sp * life * 0.8, 1.0)) + side * x * r
		var lean := side * _r(-1.6, 1.6)
		if _rng.randf() < 0.16:   # 마른 잎·검불: 크고 어둡게 뒹군다
			rune.boom.chunk(p + Vector3(0, _r(0.2, 1.0), 0), d * sp * 0.7 + lean + Vector3(0, _r(0.5, 3.0), 0), _r(0.035, 0.08), _r(0.5, 0.9), GOLD, 0.0)
		else:
			rune.fling(p + Vector3(0, 0.08 + 1.3 * _rng.randf() * (1.0 - 0.6 * absf(x)), 0), d * sp + lean, _r(0.025, 0.07), life, Color(WIND, _r(0.8, 1.9)), 0.0, 0.2, 0.16, 0.0, 0.12)
	if float(rec["acc2"]) > 0.045:
		rec["acc2"] = 0.0
		var x := _r(-1.0, 1.0)
		rune.sfx._impact.dust(a + d * _r(0.0, len * 0.85) + side * x * r, 1, 0.3, 7.0, 1.7, 0.4, d, 1.0)


func _tick_net(rec: Dictionary, t: float, left: float) -> void:
	var pl := float(rec["pluck"])
	var lie := smoothstep(0.0, 0.22, t)
	var pull := 1.0 - smoothstep(0.0, 0.35, left)   # 걷힐 때 밧줄이 팽팽해진다
	var at: Vector3 = rec["pos"]
	var caught: Array[Vector3] = []
	for en in world.enemies:
		if en.targetable() and caught.size() < 6:
			var q: Vector3 = rune.enemy_at.call(en.id) if rune.enemy_at.is_valid() else _v3(en.pos)
			if q != Vector3.INF and Vector2(q.x - at.x, q.z - at.z).length() < float(rec["r"]):
				caught.append(Vector3(q.x - at.x, 0.95, q.z - at.z))
	var n := 0
	for c: Dictionary in rec["cords"]:
		var a: Vector3 = c["a"]
		var want: Vector3 = c["rest"]
		var held := false
		if bool(c["peg"]):
			var near := INF
			for q in caught:
				if q.distance_to(a) < near:
					near = q.distance_to(a)
					want = q
					held = true
		else:   # 적과 다음 적 사이
			held = n + 1 < caught.size()
			if held:
				a = caught[n]
				want = caught[n + 1]
			n += 1
			for s: Node3D in c["m"]:
				s.visible = held
			if not held:
				c["b"] = c["rest"]
				continue
		var b := (c["b"] as Vector3).lerp(want, 0.25)
		c["b"] = b
		var side := (b - a).cross(Vector3.UP).normalized()
		var slack := (0.55 if held else 0.3) * (1.0 - pull)
		var prev := a
		var m: Array = c["m"]
		for k in m.size():
			var f := float(k + 1) / float(m.size()) * maxf(lie, 0.02)   # 돌에서 풀려 나간다
			var mid := sin(PI * f)
			var p := a.lerp(b, f) + side * (sin(f * 9.0 + float(c["ph"])) * 0.16 * (1.0 - pull) + mid * 0.2 * pl * sin(_now * 52.0 + float(c["ph"])))
			p.y = maxf(p.y - slack * mid, 0.05)
			_bar(m[k], prev, p, 0.034 + 0.01 * pl)
			prev = p
		if pl > 0.2 and _rng.randf() < 0.25:
			var q := at + a.lerp(b, _rng.randf())
			rune.fling(q, (b - a).normalized() * _r(-7.0, 7.0) + Vector3(0, _r(0.0, 2.0), 0), _r(0.03, 0.06), _r(0.12, 0.26), Color(1.0, 0.84, 0.56, 2.0), 4.0, 0.8, 0.1)
	if float(rec["acc2"]) > 0.03:   # 그물 안을 도는 바람
		rec["acc2"] = 0.0
		var o := _flat() * float(rec["r"]) * _r(0.2, 0.95)
		rune.fling((rec["pos"] as Vector3) + o + Vector3(0, _r(0.1, 0.9), 0), o.cross(Vector3.UP).normalized() * _r(4.0, 8.0) - o * 0.6, _r(0.02, 0.045), _r(0.2, 0.4), Color(WIND, 0.9), 0.0, 0.4, 0.14)


## 별자리: 별은 속이 타는 돌, 잇는 것은 줄이 아니라 한 별에서 다음 별로 흐르는 별가루.
func _tick_stars(rec: Dictionary, z: Dictionary, t: float, left: float) -> void:
	var pts: Array = z["star_pts"]
	var out: Dictionary = z["star_out"]
	var ss: Array = rec["stars"]
	var g := smoothstep(0.1, 0.3, t) * smoothstep(0.0, 0.3, left)
	for k in ss.size():
		var s := ss[k] as Node3D
		s.visible = not out.has(k) and g > 0.01
		s.position = _v3(pts[k], 1.15 + 0.1 * sin(_now * 2.0 + k)) - (rec["pos"] as Vector3)
		s.scale = Vector3.ONE * maxf((0.42 + 0.16 * sin(k * 2.7)) * g, 0.001) * (1.0 + 0.3 * float(rec["pluck"]))
		s.rotation = Vector3(_now * 0.9 + k, _now * 1.3, 0)
	var segs := world.combat.star_segs(z)
	var ls: Array = rec["links"]
	for k in mini(ls.size(), segs.size()):
		_bar(ls[k], _v3(segs[k][0], 1.15) - (rec["pos"] as Vector3), _v3(segs[k][1], 1.15) - (rec["pos"] as Vector3), 0.1 + 0.1 * float(rec["pluck"]))
	_dust_mat.set_shader_parameter(&"clock", _now)
	_dust_mat.set_shader_parameter(&"gain", g)
	_dust_mat.set_shader_parameter(&"flash", rec["pluck"])
	while float(rec["acc"]) > 0.01:   # 별에서 떨어지는 부스러기
		rec["acc"] = float(rec["acc"]) - 0.01
		if g > 0.4:
			var p: Vector2 = pts[_rng.randi() % pts.size()]
			rune.fling(_v3(p, 1.15) + _flat() * 0.25, _flat() * _r(0.3, 1.4) + Vector3(0, _r(-0.6, 1.0), 0), _r(0.025, 0.05), _r(0.3, 0.7), Color(GOLD, 1.9), 2.5, 0.5, 0.05)


func _star_pop(rec: Dictionary, _k: int, at: Vector3) -> void:
	rec["pluck"] = 1.0
	rune.boom.shell(at + Vector3(0, 0.3, 0), 1.3, Color(1.0, 0.7, 0.32), 0.34, 0.1, 1.2, 1.2, 1.7, 1.0, 0.1)
	_rocks(at, 6, 6.0, GOLD, 0.9)
	rune.burn_bodies(at, 1.9, 0.9, GOLD)
	rune.light(at + Vector3(0, 1.4, 0), GOLD, 8.0, 7.0, 0.35, 0.1)
	rune._shake(0.2)


# ------------------------------------------------------------------ 탄

func _tick_projs(dt: float) -> void:
	var seen := {}
	for pr: Dictionary in world.combat.projectiles:
		var st := str(pr["style"])
		var f := FormFx.form_of(world, pr.get("key", &""))
		var id := int(pr["id"])
		if st == "spin_blade" and f == "ricochet":   # 진짜 대검이 돌며 날아다닌다
			seen[id] = true
			if not _projs.has(id):
				var sw := form._ghost_sword()
				var hub := Node3D.new()
				add_child(hub)
				hub.add_child(sw)
				sw.rotation.x = PI * 0.5
				sw.position.z = -0.9
				_projs[id] = {"node": hub, "light": rune.light(_v3(pr["pos"], 1.4), FIRE_L, 5.0, 6.0, 99.0, 0.2), "a": 0.0, "acc": 0.0}
			var rec: Dictionary = _projs[id]
			rec["a"] = float(rec["a"]) + dt * 24.0
			var hub2 := rec["node"] as Node3D
			hub2.position = _v3(pr["pos"], 1.05)
			hub2.rotation = Vector3(0.12, float(rec["a"]), 0)
			if int(rec["light"]) >= 0:
				rune._lights[int(rec["light"])].position = hub2.position + Vector3(0, 0.6, 0)
			rec["acc"] = float(rec["acc"]) + dt
			while float(rec["acc"]) > 0.006:
				rec["acc"] = float(rec["acc"]) - 0.006
				var o := PathFx._flat_at(_rng.randf() * TAU)
				rune.fling(hub2.position + o * _r(0.6, 1.2), o.cross(Vector3.UP) * _r(6.0, 11.0), _r(0.04, 0.09), _r(0.1, 0.22), Color(1.0, 0.56, 0.2, 1.8), 2.0, 0.8, 0.1, 0.0, 0.1, 0.4)
		elif f == "returning" and _rng.randf() < dt * 70.0:   # 되돌아오는 살: 뒤에 끌리는 바람결
			var d := _v3(pr["dir"]).normalized()
			rune.fling(_v3(pr["pos"], 1.1) + _flat() * 0.12, d * 5.0 + _flat(), _r(0.03, 0.06), _r(0.2, 0.38), Color(GOLD, 1.3), 0.0, 0.8, 0.16, 0.0, 0.2)
	for id: int in _projs.keys():
		if not seen.has(id):
			(_projs[id]["node"] as Node3D).queue_free()
			staff._light_out(int(_projs[id]["light"]), 0.15)
			_projs.erase(id)


# ------------------------------------------------------------------ 몸(예비 동작·달린 길)

func _tick_body(dt: float) -> void:
	var pl := world.player
	var f := FormFx.form_of(world, pl.skill_key) if pl.act == Player.Act.SKILL else ""
	var foot := player_view.position
	if f != _was:
		_was = f
		_step = foot
		_turn = Vector2.ZERO
		_acc = 0.0
		if f == "blink":   # 떠난 자리에 불티로 흩어지는 몸
			for i in 70 if quality > 0 else 24:
				_body_mote(foot, 1.0, 0.5)
			rune.light(foot + Vector3(0, 1.1, 0), FIRE_L, 5.0, 5.0, 0.4)
	_acc += dt
	match f:
		"gather":
			while _acc > 0.006 and pl.act_t < 1.4:
				_acc -= 0.006
				var o := _flat() * _r(1.8, 6.0)
				var to := path._blade(_r(0.3, 1.0))
				var life := _r(0.22, 0.38)
				rune.fling(foot + o + Vector3(0, 0.1, 0), (to - foot - o) / life, _r(0.03, 0.08), life, Color(1.0, 0.52, 0.16, 1.4 + pl.act_t), 0.0, 0.0, 0.1, 0.0, 0.25, 0.2)
			if fposmod(pl.act_t, 0.07) < dt:
				rune.light(path._blade(0.7), FIRE_L, 3.0 + 8.0 * minf(pl.act_t, 1.0), 7.0, 0.13)
		"zigzag", "late_cut":
			var mv := foot - _step
			if mv.length() > 1.1:
				var d := mv.normalized()
				if f == "zigzag":
					path.rift(PackedVector3Array([_step, _step.lerp(foot, 0.5) + _flat() * 0.15, foot]), 0.3, 0.05, 2.6)
					rune.mark("scorch", foot, 1.0, 2.6, Color(1.0, 0.34, 0.07), 2.2)
					for i in 9:
						rune.fling(_step.lerp(foot, _rng.randf()) + Vector3(0, _r(0.1, 1.4), 0), -d * _r(1.0, 5.0) + _flat() * 1.5 + Vector3(0, _r(0.5, 4.0), 0), _r(0.05, 0.12), _r(0.2, 0.5), Color(1.0, 0.54, 0.17, 2.0), 3.0, 1.0, 0.09, 0.0, 0.1, 0.6)
					var nd := Vector2(d.x, d.z)
					if _turn != Vector2.ZERO and _turn.dot(nd) < 0.7:   # 꺾는 자리: 발이 땅을 긁어 튀는 불똥과 흙
						_rocks(_step, 8, 5.0, FIRE, 0.9, _v3(_turn))
						rune.boom.shell(_step, 1.2, FIRE, 0.28, 0.1, 1.1, 1.0, 1.5, 0.8, 0.3)
						_dust(_step, 4, _v3(_turn))
						rune.light(_step + Vector3(0, 1.0, 0), FIRE_L, 8.0, 6.0, 0.25)
					_turn = nd
				else:
					for i in 8:
						rune.fling(_step.lerp(foot, _rng.randf()) + Vector3(0, _r(0.2, 1.6), 0), d * _r(4.0, 12.0), _r(0.02, 0.05), _r(0.14, 0.3), Color(WIND, 1.4), 0.0, 1.0, 0.14)
					_dust(foot, 1, -d)
				_step = foot
		"leap_far", "three_beat_end":
			if pl.act_t > 0.15 and foot.y > 0.4 or (f == "leap_far" and pl.act_t > 0.25 and pl.act_t < 0.82):
				while _acc > 0.006:
					_acc -= 0.006
					rune.fling(path._blade(_rng.randf()) + _flat() * 0.3, Vector3(0, _r(2.0, 7.0), 0) + _flat(), _r(0.07, 0.17), _r(0.16, 0.36), Color(1.0, 0.5, 0.15, 1.9), -2.0, 1.0, 0.07, 0.0, 0.1, 0.6)
				if fposmod(pl.act_t, 0.07) < dt:
					rune.light(foot + Vector3(0, 1.4, 0), FIRE_L, 8.0, 8.0, 0.14)
		_:
			_acc = 0.0


# ------------------------------------------------------------------ 매 프레임

func render(dt: float) -> void:
	_now += dt
	if world.combat == null or player_view == null or player_view.model == null:
		return
	_star_mat.set_shader_parameter(&"clock", _now)
	_tick_body(dt)
	_tick_projs(dt)
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if not owns(z):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _on(z)
		_tick(_zones[id], z, dt)
	for id: int in _zones.keys():
		if not seen.has(id):
			_off(_zones[id])
			_zones.erase(id)


func _off(rec: Dictionary) -> void:
	(rec["node"] as Node3D).queue_free()
	staff._light_out(int(rec["light"]), 0.3)
	if rec.has("vol"):
		rune._vol_end(int(rec["vol"]), 0.5)


func clear_all() -> void:
	for id: int in _zones.keys():
		_off(_zones[id])
	_zones.clear()
	for id: int in _projs.keys():
		(_projs[id]["node"] as Node3D).queue_free()
	_projs.clear()
	_was = ""
