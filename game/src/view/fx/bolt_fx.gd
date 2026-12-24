class_name BoltFx
extends Node3D
## 쇠뇌를 든 길잡이의 모습: 총구에서 떠나는 살·튀는 탄피·총구 김과 쌍석궁 기술 열둘
## (쌍탄 폭주 · 유령 보법 · 작열 유탄 · 역천 강하 · 가시 지옥 · 광란 탄환 · 룬 과충전포 · 성좌 난사 · 폭풍의 질주자 · 백 개의 그림자 ·
## 연쇄 뇌관 · 사냥터 붕괴). 규칙은 안 건드리고 사건·장판·탄만 읽는다. 활 그림(ArtFx)보다 먼저 물어보고, 여기서 그린 것은 옛 그림을 끈다.

const FIRE := RuneFx.FIRE
const FIRE_L := RuneFx.FIRE_L
const DAWN := Color(1.0, 0.74, 0.46)        ## 새벽빛 살
const DAWN_L := Color(1.0, 0.8, 0.58)
const GOLD := EvoFx.GOLD
const WIND := Color(0.6, 0.78, 0.92)        ## 청백 바람
const VOLT := RuneFx.BOLT
const VIOLET := Color(0.46, 0.2, 1.0)
const CASING: Shader = preload("res://src/view/shaders/fx_casing.gdshader")
const THORN: Shader = preload("res://src/view/shaders/fx_thorn.gdshader")
const LIGHT_BOLT: PackedScene = preload("res://assets/weapons/crossbow.glb")
const HEAVY_BOLT: PackedScene = preload("res://assets/weapons/heavy_crossbow.glb")
const KINDS := ["dual_crossbow", "heavy_crossbow"]
const ZONES := ["wind_steps", "wind_shadow", "grenade", "trap", "spin_crossbows", "rune_beam", "stars", "run_wind", "hunt_ground"]
## 살마다 [모델(0 가벼운 살 · 1 굵은 살), 크기, 끌리는 빛 굵기, 빛]
const SHOT := {
	"bolt": [0, 2.6, 0.1, Color(1.0, 0.7, 0.4, 2.0)],
	"bolt_heavy": [0, 3.4, 0.16, Color(1.0, 0.72, 0.42, 2.3)],
	"bolt_huge": [1, 2.6, 0.2, Color(1.0, 0.66, 0.34, 2.3)],
	"bolt_ghost": [0, 1.9, 0.06, Color(0.62, 0.82, 1.0, 1.3)],
	"star_bolt": [0, 2.0, 0.09, Color(1.0, 0.84, 0.55, 1.8)],
}
const N_CASING := 160
const N_THORN := 260

var world: World
var player_view: ActorView
var rune: RuneFx
var form: FormFx
var staff: StaffFx
var path: PathFx
var evo: EvoFx
var cannon: CannonFx              ## 대쇠뇌 기술 열둘
var quality := 1
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _dt := 0.0
var _shots: Dictionary = {}
var _zones: Dictionary = {}
var _ghosts: Array[WindGhost] = []
var _ghost_zone: Dictionary = {}      ## 장판 id → 그 장판이 남긴 잔상들
var _cases: MultiMesh
var _thorns: MultiMesh
var _case_mat: ShaderMaterial
var _thorn_mat: ShaderMaterial
var _case_i := 0
var _thorn_i := 0
var _bolt_mesh: Array = []            ## [메시, 재질]
var _fired := {}                      ## 같은 순간 여러 발은 총구 불꽃을 한 번만
var _hot := 0.0                       ## 총구가 달아오른 정도 — 쏘고 난 뒤 김이 오른다
var _steam := 0.0
var _burst_n := 0                     ## 잇달아 터진 뇌관 몇째
var _burst_t := -9.0
var _seal_t := -9.0                   ## 문양이 마지막으로 터진 때
var _star_t := {}                     ## 별자리: 장판 id → 번쩍인 때


func setup(w: World, pv: ActorView, ef: EvoFx) -> void:
	world = w
	player_view = pv
	evo = ef
	rune = ef.rune
	form = ef.form
	staff = ef.staff
	path = ef.path
	_rng.seed = 2424
	_case_mat = ShaderMaterial.new()
	_case_mat.shader = CASING
	_cases = _pool(_case_mesh(), _case_mat, N_CASING, false)
	_thorn_mat = ShaderMaterial.new()
	_thorn_mat.shader = THORN
	_thorn_mat.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	_thorns = _pool(_thorn_mesh(), _thorn_mat, N_THORN, true)
	for sc: PackedScene in [LIGHT_BOLT, HEAVY_BOLT]:
		var n := sc.instantiate()
		var b := n.find_child("bolt", true, false) as MeshInstance3D
		_bolt_mesh.append([b.mesh, b.get_active_material(0)])
		n.free()
	cannon = CannonFx.new()
	add_child(cannon)
	cannon.setup(self)


func _pool(mesh: Mesh, m: Material, n: int, shade: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-2000, -5, -2000), Vector3(4000, 60, 4000))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99.0, 0.0, 0.0), Vector3.UP) if not shade else Basis(), Vector3.ZERO))
		mm.set_instance_custom_data(i, Color(-99.0, 0.0, 0.0, 0.0))
	return mm


## 한쪽이 트인 여섯모 통(길이 1).
static func _case_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		var p := [Vector3(cos(a) * 0.24, -0.5, sin(a) * 0.24), Vector3(cos(b) * 0.24, -0.5, sin(b) * 0.24),
			Vector3(cos(b) * 0.21, 0.5, sin(b) * 0.21), Vector3(cos(a) * 0.21, 0.5, sin(a) * 0.21)]
		var n := Vector3(cos((a + b) * 0.5), 0, sin((a + b) * 0.5))
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(Vector2(0, 0.0 if k < 2 else 1.0))
			st.add_vertex(p[k])
	return st.commit()


## 휘어 오른 가시 하나(높이 1, 밑 반지름 0.13).
static func _thorn_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 9
	var ring := 6
	for j in rows + 1:
		var h := float(j) / rows
		var c := Vector3(0.34 * h * h, h, 0.05 * sin(h * 5.0))
		var r := 0.13 * pow(1.0 - h, 0.8) * (1.0 + 0.22 * sin(h * 17.0)) + 0.002
		for i in ring:
			var a := TAU * i / ring + h * 1.1
			st.add_vertex(c + Vector3(cos(a), 0, sin(a)) * r * (1.25 if i % 2 == 0 else 0.8))
	for j in rows:
		for i in ring:
			var a := j * ring + i
			var b := j * ring + (i + 1) % ring
			for k: int in [a, b, a + ring, b, b + ring, a + ring]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _flat() -> Vector3:
	var a := _rng.randf() * TAU
	return Vector3(cos(a), 0, sin(a))


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _skill(key: Variant) -> String:
	return str((world.player.skills.get(StringName(str(key)), {}) as Dictionary).get("id", ""))


## 쇠뇌를 쥐고 있나.
func active() -> bool:
	return world != null and world.player != null and world.player.weapon in KINDS


func owns(z: Dictionary) -> bool:
	return active() and (str(z["kind"]) in ZONES or cannon.owns(z)) and str(z.get("form", "")) == ""


## 장판의 종류(사건의 kind 칸은 사건 이름으로 덮여 장판 종류를 못 읽는다).
func _zone_kind(id: int) -> String:
	for z: Dictionary in world.combat.zones:
		if int(z["id"]) == id:
			return str(z["kind"])
	return str((_zones.get(id, {}) as Dictionary).get("kind", ""))


func takes(style: String) -> bool:
	return active() and (SHOT.has(style) or CannonFx.SHOT.has(style))


## 오른손 0 · 왼손 1 쇠뇌의 움직임(없으면 null).
func _rig(side: int) -> CrossbowRig:
	var m := player_view.model if player_view != null else null
	if m == null:
		return null
	return CrossbowRig.of(m.weapon if side == 0 else m.weapon_off)


func _muzzle(side: int) -> Vector3:
	var r := _rig(side)
	if r != null and r.is_inside_tree() and r.is_visible_in_tree():
		return r.muzzle()
	return player_view.position + Vector3(0, 1.3, 0)


# ------------------------------------------------------------------ 부품

## 총구 옆으로 튀는 빈 탄피.
func _case(at: Vector3, v: Vector3, size := 0.09, life := 1.7) -> void:
	var ax := Vector3(_r(-1, 1), _r(-0.4, 0.4), _r(-1, 1)).normalized() * _r(14.0, 26.0)
	_cases.set_instance_transform(_case_i, Transform3D(Basis(v, Vector3(_now, life, size), ax), at))
	_case_i = (_case_i + 1) % N_CASING


## 가시 하나. lean = 휘어 나가는 쪽.
func _thorn(at: Vector3, tall: float, lean: Vector3, tilt: float, life: float, delay: float, lit := 1.0) -> void:
	var x := lean.normalized()
	var y := (Vector3.UP + x * tilt).normalized()
	var z := x.cross(y).normalized()
	x = y.cross(z)
	var w := tall * _r(0.75, 1.2)
	_thorns.set_instance_transform(_thorn_i, Transform3D(Basis(x * w, y * tall, z * w), at))
	_thorns.set_instance_custom_data(_thorn_i, Color(_now + delay, life, _rng.randf() * 5.0, lit))
	_thorn_i = (_thorn_i + 1) % N_THORN


## 총구 불꽃: 짧은 불살이 앞으로, 옆 구멍으로 김이 샌다.
func _spit(side: int, d: Vector3, k: float, c := DAWN) -> void:
	var at := _muzzle(side)
	var rig := _rig(side)
	if rig != null:
		rig.fire()
	var n := 1.0 if quality > 0 else 0.4
	rune.fling(at, d * 24.0, 0.2 * k, 0.05, Color(c, 2.4), 0.0, 0.0, 0.03)
	rune.boom.shell(at + d * 0.22 - Vector3(0, 0.12, 0), 0.24 * sqrt(k), c, 0.11, 0.03, 0.9, 0.8, 1.7, 0.9, 0.1, d, 0.9)
	for i in int(5.0 * n * sqrt(k)):
		rune.fling(at, d.rotated(Vector3.UP, _r(-0.45, 0.45)) * _r(4.0, 13.0) * sqrt(k) + Vector3(0, _r(-1.0, 2.5), 0), _r(0.02, 0.045) * sqrt(k), _r(0.07, 0.17),
			Color(c.r, c.g * 0.85, c.b * 0.7, 1.7), 4.0, 2.2, 0.06, 0.0, 0.0, 0.5)
	var out := d.cross(Vector3.UP) * (1.0 if side == 0 else -1.0)
	_case(at - d * 0.35 + Vector3(0, 0.05, 0), out * _r(1.6, 3.2) - d * _r(0.2, 1.2) + Vector3(0, _r(2.2, 3.8), 0), 0.1 * minf(sqrt(k), 1.6))
	_hot = minf(_hot + 0.09 * k, 1.0)
	rune.light(at + d * 0.3, DAWN_L, 1.8 + 2.4 * k, 3.0 + 1.8 * k, 0.09)


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> bool:
	if not active() or player_view == null or player_view.model == null:
		return false
	cannon.world = world
	if cannon.on_event(e):
		return true
	var style := str(e.get("style", ""))
	match e["kind"]:
		&"proj_fire":
			if not SHOT.has(style):
				return false
			_loose(style, e)
			return true
		&"proj_hit":
			if not SHOT.has(style):
				return false
			_hit(style, _v3(e["pos"], 1.1), _v3(e["dir"]).normalized())
			return true
		&"proj_end":
			return SHOT.has(style)
		&"proj_burst":
			if not SHOT.has(style):
				return false
			_pop(_v3(e["pos"]), float(e["r"]), DAWN, 1.2 if style == "bolt_huge" else 0.95)
			return true
		&"trap_snap":
			_trap_snap(e)
			return true
		&"trap_chain":
			_fuse_run(_v3(e["from"]), _v3(e["to"]), maxf(float(e["gap"]), 0.06))
			return true
		&"ghost_drop":
			_ghost_drop(e)
			return true
		&"ghost_volley":
			_ghost_volley(e)
			return true
		&"ghost_swap":
			_gale(_v3(e["from"]), _v3(e["to"]), 1.0)
			return true
		&"star_pop":
			_star_pop(e)
			return true
		&"stars_fall":
			for p: Vector2 in e["pts"]:
				rune._wait(_r(0.0, 0.18), _star_burst.bind(_v3(p), float(e["r"])))
			return true
		&"catch_shots":
			_catch(e)
			return true
		&"wind_stage":
			_wind_up(_v3(e["pos"]), int(e["stage"]))
			return true
		&"thorn_spread":
			_thorn_run(_v3(e["from"]), _v3(e["to"]))
			return true
		&"zone_tick":
			var zk := _zone_kind(int(e["id"]))
			if zk != "spin_crossbows":
				return zk in ZONES
			_spin_shot(e)
			return true
		&"skill_strike":
			if str((world.player.skills.get(e["key"], {}) as Dictionary).get("weapon", "")) != "hx":
				return false
			_strike(e)
			return true
		&"delayed_strike":
			return _late(e)
	return false


func _strike(e: Dictionary) -> void:
	var c := _v3(e["center"])
	var r := float(e["radius"])
	match str(e.get("look", "")):
		"wind_melt":
			_melt(_v3(e["pos"]), r)
		"rain_down":
			_rain(c, r, int(e["i"]))
		"dive_land":
			_land(c, r)


func _late(e: Dictionary) -> bool:
	var c := _v3(e["center"])
	var r := float(e["radius"])
	match str(e["sub"]):
		"grenade_hop":
			_grenade_pop(c, r, int(e["n"]))
		"grenade_pop":
			_grenade_pop(c, r, 3)
		"wind_burst":
			_wind_burst(c - _v3(e["dir"]).normalized() * r * 0.5, _v3(e["dir"]).normalized(), r, int(e["stage"]))
		"ghost_cut":
			_gale(_v3(e["a"]), _v3(e["b"]), 1.6)
		"finger_snap":
			_snap_burst(c, r)
		"ground_collapse":
			_collapse(c, r)
		"thorn_grow":
			_thorn_bloom(c, r, 0.7)
		"fuse_rewind", "sweep_pop":
			_pop(c, maxf(r, 1.5), DAWN if str(e["sub"]) == "fuse_rewind" else Color(0.42, 0.66, 1.0), 0.9)
		_:
			return false
	return true


# ------------------------------------------------------------------ 쏘고 맞음

func _loose(style: String, e: Dictionary) -> void:
	var from: Vector2 = e["pos"]
	var d := _v3(e["dir"]).normalized()
	var pl := world.player
	if style == "bolt_ghost":   # 잔상이 쏜 것: 잔상의 두 쇠뇌에서
		for g in _ghosts:
			if g.global_position.distance_to(_v3(from)) < 1.2:
				g.flash = 1.0
		var at := _v3(from, 1.25)
		rune.fling(at, d * 22.0, 0.16, 0.05, Color(WIND, 2.2), 0.0, 0.0, 0.03)
		_case(at, d.cross(Vector3.UP) * _r(-3.0, 3.0) + Vector3(0, _r(2.0, 3.6), 0))
		rune.light(at, WIND, 2.6, 4.0, 0.1)
		return
	if from.distance_to(pl.pos) > 1.2:
		return
	var side := _hand_of(style, d)
	var k: float = {"bolt": 1.0, "bolt_heavy": 2.2, "bolt_huge": 4.0, "star_bolt": 1.0}[style]
	for s: int in ([0, 1] if side == 2 else [side]):
		if absf(_now - float(_fired.get(s, -1.0))) < 0.02:   # 한꺼번에 여러 발: 불꽃은 한 번
			continue
		_fired[s] = _now
		_spit(s, d, k)
	var foot := _v3(pl.pos)
	if style == "bolt_heavy" or style == "bolt_huge":
		evo._dust(foot + d * 0.8, 3 if style == "bolt_heavy" else 7, d, 1.0 if style == "bolt_heavy" else 1.4)
		rune._shake(0.1 if style == "bolt_heavy" else 0.3)
	else:
		rune._shake(0.025)


## 어느 손이 쏘나: 0 오른손 · 1 왼손 · 2 둘 다.
func _hand_of(style: String, d: Vector3) -> int:
	if _rig(1) == null:
		return 0
	var pl := world.player
	if style == "star_bolt":
		return 2
	if pl.act == Player.Act.ATTACK:
		return clampi(pl.combo_i % 3, 0, 2)
	var turn := pl.skill_dir.angle_to(Vector2(d.x, d.z))
	return 2 if style == "bolt_heavy" or absf(turn) < 0.03 else (0 if turn > 0.0 else 1)


func _hit(style: String, at: Vector3, d: Vector3) -> void:
	var foot := Vector3(at.x, 0, at.z)
	var c: Color = SHOT[style][3]
	var big := style == "bolt_heavy" or style == "bolt_huge"
	for i in (12 if big else 6) if quality > 0 else 3:
		rune.fling(at, (d * _r(-0.4, 1.0) + _flat() * 0.7 + Vector3(0, _r(0.0, 0.9), 0)).normalized() * _r(4.0, 12.0), _r(0.025, 0.055), _r(0.12, 0.28),
			Color(c.r, c.g * 0.82, c.b * 0.7, 1.4), 13.0, 1.4, 0.045, 0.0, 0.0, 0.5)
	if big:
		rune.boom.shell(at - Vector3(0, 0.4, 0), 0.8, DAWN, 0.26, 0.08, 1.0, 1.0, 1.7, 0.9, 0.25, d, 0.6)
		evo._rocks(foot, 4, 4.5, FIRE, 0.5, d)
		rune._shake(0.12)
	elif style != "bolt_ghost":
		rune.boom.shell(at - Vector3(0, 0.3, 0), 0.34, DAWN, 0.16, 0.05, 0.8, 1.0, 1.7, 0.9, 0.15, d, 0.6)
	rune.light(at, c, 2.4, 3.0, 0.1)


## 터짐 한 번(뇌관·받는 순간·유탄 공용): 흰 번쩍 → 찢기는 껍질 → 튀는 돌 → 그을음.
func _pop(at: Vector3, r: float, c: Color, k: float) -> void:
	rune.boom.burst(at, r * 0.72, c, k)
	for i in int(16.0 * k) if quality > 0 else 6:
		var o := _flat()
		rune.fling(at + o * 0.3 + Vector3(0, 0.4, 0), o * _r(3.0, 11.0) * sqrt(r * 0.4) + Vector3(0, _r(2.0, 9.0), 0), _r(0.03, 0.08), _r(0.25, 0.55),
			Color(c.r, c.g * 0.8, c.b * 0.6, 1.7), 13.0, 1.0, 0.08, 0.0, 0.0, 0.6)
	evo._dust(at, 4, Vector3.ZERO, 0.7 + 0.2 * r)
	rune.burn_bodies(at, r, 0.8, c)
	rune._wait(0.1, rune.mark.bind("scorch", at, r * 0.8, 3.4, Color(c.r, c.g * 0.6, c.b * 0.25), 0.7))
	rune.light(at + Vector3(0, 1.0, 0), c, 8.0 * k, r * 2.4 + 3.0, 0.32, 0.2)
	rune._shake(0.12 + 0.05 * r)


func _tick_shots() -> void:
	var seen := {}
	for pr: Dictionary in world.combat.projectiles:
		var style := str(pr["style"])
		if not SHOT.has(style):
			continue
		var id := int(pr["id"])
		seen[id] = true
		var d := _v3(pr["dir"]).normalized()
		var at := _v3(pr["pos"], 1.25)
		if not _shots.has(id):
			var row: Array = SHOT[style]
			var mm: Array = _bolt_mesh[int(row[0])]
			var n := form._mesh(self, mm[0], mm[1], 0.0)
			var from := _v3(pr["from"], 1.25)
			var off := Vector3.ZERO
			if (pr["from"] as Vector2).distance_to(world.player.pos) < 1.2 and style != "bolt_ghost":
				var s := _hand_of(style, d)
				off = _muzzle(s if s < 2 else (0 if _shots.size() % 2 == 0 else 1)) - from
				if off.length() > 1.8:
					off = Vector3.ZERO
			_shots[id] = {"n": n, "last": from + off, "off": off, "acc": 0.0}
		var rec: Dictionary = _shots[id]
		at += (rec["off"] as Vector3) * (1.0 - smoothstep(0.4, 3.5, (pr["from"] as Vector2).distance_to(pr["pos"])))
		var last: Vector3 = rec["last"]
		var x := (at - last).normalized() if at.distance_to(last) > 0.03 else d
		var s2 := float(SHOT[style][1])
		var zv := x.cross(Vector3.UP).normalized() if absf(x.y) < 0.99 else Vector3.RIGHT
		var b := Basis(x, zv.cross(x), zv).rotated(x, _now * 22.0)
		(rec["n"] as Node3D).global_transform = Transform3D(b * Basis.from_scale(Vector3.ONE * s2), at - x * 0.1)
		_streak(style, last, at, x)
		rec["last"] = at
	for id: int in _shots.keys():
		if not seen.has(id):
			(_shots[id]["n"] as Node3D).queue_free()
			_shots.erase(id)


func _streak(style: String, a: Vector3, b: Vector3, x: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.05:
		return
	var c: Color = SHOT[style][3]
	var w := float(SHOT[style][2])
	rune.fling(b, x * minf(len / 0.034, 55.0), w * 1.5, 0.06, c, 0.0, 0.0, 0.04)
	for i in clampi(int(len / 0.6), 1, 3) if quality > 0 else 1:
		rune.fling(a.lerp(b, _rng.randf()) + _flat() * w * 0.6, x * _r(2.0, 7.0) + _flat() * 0.6 + Vector3(0, _r(-0.4, 0.5), 0), w * _r(0.35, 0.7), _r(0.1, 0.22),
			Color(c.r, c.g * 0.88, c.b * 0.8, c.a * 0.8), 1.0, 1.6, 0.07, 0.0, 0.1, 0.5)
	if style == "bolt_huge" and quality > 0:
		evo._dust(Vector3(b.x, 0, b.z), 1, x, 0.7)


# ------------------------------------------------------------------ 바람 잔상

func _melt(at: Vector3, r: float) -> void:   # 몸이 바람으로 풀리는 순간
	for i in 26 if quality > 0 else 10:
		var o := _flat()
		rune.fling(at + o * _r(0.3, 0.8) + Vector3(0, _r(0.1, 1.7), 0), o.cross(Vector3.UP) * _r(5.0, 11.0) + o * _r(1.0, 5.0), _r(0.025, 0.06), _r(0.2, 0.42),
			Color(WIND, _r(0.6, 1.2)), 0.0, 1.8, 0.1, 0.0, 0.15)
	evo._dust(at, 7, Vector3.ZERO, r * 0.6)
	rune.boom.shell(at, r * 0.7, WIND, 0.32, 0.1, 0.35, 0.5, 1.7, 0.9, 0.6)
	rune.light(at + Vector3(0, 1.2, 0), WIND, 4.0, 6.0, 0.25)


func _ghost_drop(e: Dictionary) -> void:
	var cap := 20 if quality > 1 else (10 if quality > 0 else 4)
	var at := _v3(e["pos"])
	if _zone_kind(int(e["id"])) == "wind_shadow":   # 가만히 서 있으면 잔상이 한자리에 겹쳐 하나로 보임 → 둘레를 돌며 하나씩 멈춰 선다(그림만)
		for g: WindGhost in _ghost_zone.get(int(e["id"]), []):
			if is_instance_valid(g) and Vector2(g.global_position.x - at.x, g.global_position.z - at.z).length() < 1.5:
				var n := int(e["n"])
				var q := (e["pos"] as Vector2) + Vector2.from_angle(2.39996 * n) * (2.4 + 0.2 * n)
				if world.nav == null or world.nav.walkable(q):
					_gale(at, _v3(q), 0.5)
					at = _v3(q)
				break
	var m := player_view.model
	if _ghosts.size() < cap:
		var pl := world.player
		var ne := world.near_enemy(e["pos"], 12.0, {})
		var face := Vector2.from_angle(pl.facing)
		var tf := player_view.global_transform
		tf.origin = Vector3(at.x, tf.origin.y, at.z)
		if _zone_kind(int(e["id"])) == "wind_shadow" and ne != null:
			face = (ne.pos - Vector2(at.x, at.z)).normalized()
			tf.basis = Basis(Vector3.UP, player_view.rotation.y - Vector2.from_angle(pl.facing).angle_to(face))
		var g := WindGhost.take(m, tf, -_v3(face).normalized(), WIND)
		add_child(g)
		_ghosts.append(g)
		var id := int(e["id"])
		if not _ghost_zone.has(id):
			_ghost_zone[id] = []
		(_ghost_zone[id] as Array).append(g)
	for i in 9 if quality > 0 else 4:
		var o := _flat()
		rune.fling(at + o * _r(0.2, 0.7) + Vector3(0, _r(0.05, 1.5), 0), o.cross(Vector3.UP) * _r(3.0, 7.0), _r(0.02, 0.05), _r(0.18, 0.4), Color(WIND, 0.9), 0.0, 1.4, 0.09, 0.0, 0.1)
	evo._dust(at, 2)


## 끝: 잔상이 한꺼번에 쏘고, 몸은 바람 줄로 풀려 주인에게 돌아간다.
func _ghost_volley(e: Dictionary) -> void:
	if _zone_kind(int(e["id"])) == "wind_shadow" or str(e["to"]) == "cursor":
		player_view.after_clip("hx_snap")
	var home := _v3(world.player.pos, 1.1)
	for p: Vector2 in e["pts"]:
		var a := _v3(p, 1.1)
		_case(a, _flat() * _r(0.5, 2.0) + Vector3(0, 2.4, 0))
		if str(e["to"]) == "cursor":
			continue
		var d := (home - a).normalized()
		for i in 4 if quality > 0 else 2:
			rune.fling(a + Vector3(0, _r(-0.6, 0.5), 0), d * _r(14.0, 24.0), _r(0.03, 0.06), _r(0.18, 0.34), Color(WIND, 1.0), 0.0, 0.8, 0.12, 0.08 + _r(0.0, 0.1), 0.15)
	for g: WindGhost in _ghost_zone.get(int(e["id"]), []):
		if is_instance_valid(g):
			g.flash = 1.2
			if str(e["to"]) == "cursor":   # 멈춰 선 잔상마다 겨눈 곳으로 한 줄기
				var gp := g.global_position + Vector3(0, 1.2, 0)
				var gd := (_v3(e["pos"], 1.0) - gp)
				rune.fling(gp, gd / 0.12, 0.12, 0.12, Color(WIND, 1.5), 0.0, 0.0, 0.05)
			g.leave(0.55)
	rune._shake(0.25)


## 두 자리를 잇는 바람길.
func _gale(a: Vector3, b: Vector3, k: float) -> void:
	var d := (b - a).normalized()
	var len := a.distance_to(b)
	for i in int(len * 5.0 * k) if quality > 0 else 8:
		var p := a.lerp(b, _rng.randf()) + d.cross(Vector3.UP) * _r(-0.7, 0.7) + Vector3(0, _r(0.2, 1.6), 0)
		rune.fling(p, d * _r(12.0, 26.0), _r(0.03, 0.07), _r(0.16, 0.34), Color(WIND, 1.1), 0.0, 1.0, 0.12, 0.0, 0.12)
	for i in int(len / 1.2):
		evo._dust(a + d * 1.2 * i, 1, d, 1.1)


## 백 개의 그림자의 끝: 손가락 튕기는 순간 한 점으로 꽂힌 살들이 터진다.
func _snap_burst(at: Vector3, r: float) -> void:
	_pop(at, r, WIND, 1.3)
	for k in 7:
		var o := PathFx._flat_at(TAU * k / 7.0 + _r(-0.2, 0.2))
		path.crack(at, o, r * _r(0.6, 1.0), 0.14, 2.4, Color(0.4, 0.66, 1.0))
	for i in 24 if quality > 0 else 8:
		var o := _flat()
		rune.fling(at + o * r * _r(1.0, 1.6) + Vector3(0, _r(0.4, 2.2), 0), -o * _r(14.0, 24.0), _r(0.03, 0.07), 0.12, Color(WIND, 1.6), 0.0, 0.0, 0.1)
	rune._shake(0.45)


# ------------------------------------------------------------------ 작열 유탄

func _grenade_pop(at: Vector3, r: float, n: int) -> void:   # n 0·1·2 튄 차례, 3 = 쏘아 맞힘
	var white := n >= 2
	var c := Color(1.0, 0.5 + 0.13 * mini(n, 2), 0.14 + 0.16 * mini(n, 2))
	_pop(at, r, c, 0.85 + 0.22 * mini(n, 2))
	if white:
		rune.volume(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(r * 0.8, r * 0.95, r * 0.8), 0.6, 1.3, 0.8)
	for k in 3 + n:
		path.crack(at, _flat(), r * _r(0.4, 0.7), 0.1, 2.0, Color(1.0, 0.42, 0.1))


# ------------------------------------------------------------------ 역천 강하

func _rain(c: Vector3, r: float, i: int) -> void:   # 거꾸로 뜬 몸 아래로 쏟는 빛 살
	var from := (_muzzle(0) + _muzzle(1)) * 0.5
	for s in 2:
		_spit(s, (c - _muzzle(s)).normalized(), 1.2)
	for j in 7 if quality > 0 else 3:
		var p := c + _flat() * r * sqrt(_rng.randf())
		var v := (p - from) / 0.1
		rune.arrow_fall(p, v, _r(0.8, 1.05), 0.09, _r(0.9, 1.5), DAWN, 1.7)
		rune._wait(0.09 + _r(0.0, 0.04), _rain_hit.bind(p))
	if i == 0:
		rune.light(c + Vector3(0, 2.0, 0), DAWN_L, 6.0, r * 2.4, 0.5, 0.3)


func _rain_hit(p: Vector3) -> void:
	rune.boom.shell(p, _r(0.4, 0.65), DAWN, 0.22, 0.07, 0.9, 1.1, 1.7, 0.9, 0.3)
	evo._dust(p, 1, Vector3.ZERO, 0.6)
	if quality > 0:
		evo._rocks(p, 1, 3.4, FIRE, 0.4)


func _land(at: Vector3, r: float) -> void:
	for k in 6:
		var o := PathFx._flat_at(TAU * k / 6.0 + _r(-0.2, 0.2))
		path.crack(at, o, r * _r(0.6, 1.0), 0.13, 2.2, EvoFx.GOLD_RIFT)
	rune.boom.shell(at, r * 0.5, WIND, 0.3, 0.1, 0.5, 0.35, 1.7, 0.9, 0.6)
	evo._dust(at, 9, Vector3.ZERO, 1.3)
	evo._rocks(at, 7, 5.0, GOLD, 0.2)
	for i in 10:   # 뒤늦게 떨어지는 탄피
		_case(at + _flat() * _r(0.2, 1.6) + Vector3(0, _r(2.4, 4.2), 0), _flat() * _r(0.2, 1.2), 0.1, 2.2)
	rune._shake(0.3)


# ------------------------------------------------------------------ 덫 셋: 가시 · 뇌관 · 사냥터의 문양

func _trap_snap(e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var r := float(e["r"])
	match _skill(e["skey"]):
		"bamsongi":
			_thorn_bloom(at, r, 1.0)
		"beoljip":
			_seal_pop(at, r)
		_:
			if _now - _burst_t > 0.6:
				_burst_n = 0
			_burst_n += 1
			_burst_t = _now
			_pop(at, r * (0.62 + 0.09 * mini(_burst_n, 6)) if not bool(e["last"]) else r * 1.25, DAWN, 0.8 + 0.1 * mini(_burst_n, 6))
			rune._puff(at + Vector3(0, 1.4, 0), r * 1.1, 1.3, 0.12, 0.0, 1.0, 1.8, 0.4)


## 가시가 활짝 피듯 솟는다: 안쪽은 곧고 바깥은 눕는다.
func _thorn_bloom(at: Vector3, r: float, k: float) -> void:
	var n := int((30.0 if quality > 0 else 14.0) * k)
	for i in n:
		var f := (float(i) + 0.5) / float(n)
		var a := 2.39996 * i + _r(-0.2, 0.2)
		var o := PathFx._flat_at(a)
		var d := sqrt(f)
		_thorn(at + o * r * 0.86 * d, lerpf(2.1, 0.95, d) * _r(0.75, 1.2) * lerpf(0.8, 1.0, k), o.rotated(Vector3.UP, _r(-0.5, 0.5)), lerpf(0.12, 0.75, d),
			_r(1.7, 2.2), 0.09 * d + _r(0.0, 0.03))
	for k2 in 6:
		path.crack(at, PathFx._flat_at(TAU * k2 / 6.0 + _r(-0.3, 0.3)), r * _r(0.6, 0.95), 0.12, 2.0, Color(0.3, 0.12, 0.5))
	evo._dust(at, 7, Vector3.ZERO, 1.2)
	evo._rocks(at, 9, 5.5, VIOLET, 0.25)
	rune.light(at + Vector3(0, 1.2, 0), Color(0.6, 0.38, 1.0), 2.6, r * 1.6, 0.35)
	rune._shake(0.28)


func _thorn_run(a: Vector3, b: Vector3) -> void:
	var n := maxi(int(a.distance_to(b) / 0.5), 2)
	var d := (b - a).normalized()
	for i in n:
		_thorn(a.lerp(b, float(i) / n) + _flat() * 0.2, _r(0.5, 0.9), d, 0.6, 1.2, 0.02 * i)


## 도화선을 타고 달리는 불씨.
func _fuse_run(a: Vector3, b: Vector3, gap: float) -> void:
	var v := (b - a) / gap
	rune.fling(a + Vector3(0, 0.12, 0), v, 0.22, gap, Color(DAWN, 2.4), 0.0, 0.0, 0.05)
	for i in 10 if quality > 0 else 4:
		var f := _rng.randf()
		rune.fling(a.lerp(b, f) + Vector3(0, 0.1, 0), _flat() * _r(0.6, 2.4) + Vector3(0, _r(1.0, 4.0), 0), _r(0.02, 0.05), _r(0.2, 0.4), Color(1.0, 0.6, 0.24, 1.8), 12.0, 1.0, 0.06, f * gap)


func _seal_pop(at: Vector3, r: float) -> void:   # 문양 하나: 땅이 안에서 밀려 올라 깨진다
	rune.boom.shell(at, r * 0.62, DAWN, 0.34, 0.12, 1.1, 1.1, 1.5, 0.8, 0.4)
	if _now - _seal_t > 0.12:   # 한꺼번에 무너질 땐 금이 겹쳐 그물이 되지 않게
		rune.boom.vein(at, r * 0.8, Color(1.0, 0.56, 0.24), 0.08, 1.3, 0.7, 2.2)
	_seal_t = _now
	path.stone(at + _flat() * r * 0.35, _r(0.5, 0.9), _flat() * 0.6, _r(0.8, 1.4))
	evo._rocks(at, 4, 5.0, GOLD, 0.6)
	evo._dust(at, 3)
	rune.burn_bodies(at, r, 0.5, DAWN)
	if _rng.randf() < 0.35:
		rune.light(at + Vector3(0, 1.0, 0), DAWN_L, 7.0, r * 2.2, 0.3)
	rune._shake(0.12)


## 사냥터 붕괴의 끝: 바깥 테부터 안으로 차례로 무너져 가운데가 터진다.
func _collapse(at: Vector3, r: float) -> void:
	for j in 4:
		var q := r * (1.0 - 0.24 * j)
		rune._wait(0.05 * j, _collapse_ring.bind(at, q, j))
	rune._wait(0.2, _pop.bind(at, r * 0.36, DAWN, 1.4))
	rune._wait(0.2, rune.volume.bind(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(r * 0.24, r * 0.4, r * 0.24), 0.7, 1.4, 0.8))
	rune.light(at + Vector3(0, 3.0, 0), DAWN_L, 14.0, r * 1.7, 0.8, 0.2)
	rune._shake(0.85)


func _collapse_ring(at: Vector3, r: float, j: int) -> void:
	var n := int(r * 1.5) + 4
	for i in n:
		var o := PathFx._flat_at(TAU * i / float(n) + _r(-0.12, 0.12))
		var p := at + o * r * _r(0.9, 1.05)
		if i % 2 == 0:
			path.stone(p, _r(0.7, 1.5), -o * _r(0.5, 1.1), _r(1.0, 2.0), _r(0.0, 0.04))
		evo._dust(p, 1, -o, 1.4)
		rune.boom.chunk(p, -o * _r(4.0, 9.0) + Vector3(0, _r(3.0, 7.0), 0), _r(0.1, 0.32), 1.6, DAWN, 0.8)
		if quality > 0:
			rune.fling(p + Vector3(0, 0.3, 0), -o * _r(10.0, 20.0) + Vector3(0, _r(1.0, 4.0), 0), _r(0.04, 0.09), _r(0.2, 0.4), Color(1.0, 0.66, 0.34, 1.8), 6.0, 0.8, 0.1)


# ------------------------------------------------------------------ 광란 탄환

func _spin_shot(e: Dictionary) -> void:
	for rec: Dictionary in _zones.values():
		if str(rec["kind"]) != "spin_crossbows":
			continue
		var k := int(rec["n_shot"]) % 2
		rec["n_shot"] = int(rec["n_shot"]) + 1
		var bow := (rec["bows"] as Array)[k] as Node3D
		var rig := CrossbowRig.of(bow)
		if rig == null:
			return
		rig.fire()
		var a := rig.muzzle()
		var one: Vector2 = e["one"]
		var b := _v3(one, 0.9) if one != Vector2.INF else a + (rig.aim() + Vector3(0, -0.35, 0)).normalized() * 7.0
		var d := (b - a).normalized()
		var len := a.distance_to(b)
		rune.fling(a, d * 24.0, 0.16, 0.05, Color(DAWN, 2.3), 0.0, 0.0, 0.03)
		rune.fling(a, d * 70.0, 0.1, minf(len / 70.0, 0.2), Color(DAWN, 1.8), 0.0, 0.0, 0.02)
		_case(a - d * 0.4, _flat() * _r(0.8, 2.2) + Vector3(0, _r(0.5, 2.0), 0), 0.1)
		if one != Vector2.INF:
			rune._wait(minf(len / 70.0, 0.2), _hit.bind("bolt", b, d))
		return


## 떨어지는 두 석궁을 받아 쏜다.
func _catch(e: Dictionary) -> void:
	player_view.after_clip("hx_finale")
	var at := _v3(e["pos"])
	var d := _v3(e["dir"]).normalized()
	for s in 2:
		_spit(s, d, 2.4)
	if bool(e["pressed"]):
		rune.boom.shell(at, 1.5, DAWN, 0.3, 0.1, 0.7, 0.5, 1.7, 0.9, 0.2)
	evo._dust(at, 5, -d)
	rune._shake(0.25)


# ------------------------------------------------------------------ 성좌

func _star_pop(e: Dictionary) -> void:
	_star_t[int(e["id"])] = _now
	_star_burst(_v3(e["pos"]), 2.5)


func _star_burst(at: Vector3, r: float) -> void:
	_pop(at, r, Color(1.0, 0.8, 0.5), 0.9)
	for i in 10 if quality > 0 else 4:
		rune.fling(at + Vector3(0, 0.7, 0), _flat() * _r(2.0, 7.0) + Vector3(0, _r(3.0, 9.0), 0), _r(0.03, 0.06), _r(0.35, 0.7), Color(1.0, 0.86, 0.6, 2.0), 13.0, 0.8, 0.06, 0.0, 0.1, 0.3)


# ------------------------------------------------------------------ 질주자의 바람

func _wind_up(at: Vector3, stage: int) -> void:
	var c := WIND if stage < 3 else VIOLET
	for i in 18 if quality > 0 else 8:
		var o := _flat()
		rune.fling(at + o * _r(0.8, 2.4) + Vector3(0, _r(0.1, 1.8), 0), o.cross(Vector3.UP) * _r(8.0, 15.0), _r(0.03, 0.07), _r(0.2, 0.45), Color(c, 1.4), 0.0, 1.0, 0.1, 0.0, 0.1)
	evo._dust(at, 6, Vector3.ZERO, 1.0 + 0.3 * stage)
	if stage >= 3:
		rune.ground_forks(at, 2.6, 7)
		rune.light(at + Vector3(0, 1.4, 0), Color(0.62, 0.46, 1.0), 8.0, 8.0, 0.3, 0.4)
	rune._shake(0.08 * stage)


func _wind_burst(at: Vector3, d: Vector3, r: float, stage: int) -> void:
	rune.volume(RuneFx.Vol.BREATH, at + d * r * 0.5, d, Vector3(r * 0.55, 1.6 + 0.3 * stage, r * 0.42), 0.6, 2.22 if stage < 3 else -0.7, 0.9)
	for i in int(14.0 + 8.0 * stage) if quality > 0 else 10:
		var o := d.rotated(Vector3.UP, _r(-0.8, 0.8))
		rune.fling(at + o * _r(0.6, 2.0) + Vector3(0, _r(0.1, 1.6), 0), o * _r(14.0, 26.0), _r(0.03, 0.08), _r(0.18, 0.38), Color(WIND if stage < 3 or i % 3 > 0 else VIOLET, 1.3), 0.0, 1.4, 0.1, 0.0, 0.1)
	for k in 5:
		var o := d.rotated(Vector3.UP, 0.32 * (k - 2))
		evo._dust(at + o * r * 0.5, 2, o, 1.5)
		if stage >= 3:
			rune.bolt(at + o * 0.6 + Vector3(0, 0.6, 0), at + o * r + Vector3(0, 0.2, 0), 0.5, 0.3, 4, 1, 1.0, 0.01 * k)
	evo._rocks(at + d * 1.5, 4 + 2 * stage, 5.0, WIND, 0.05, d)
	rune._shake(0.14 + 0.1 * stage)


# ------------------------------------------------------------------ 장판

func _on(z: Dictionary) -> Dictionary:
	var at := _v3(z["pos"])
	var r := float(z["r"])
	var kind := str(z["kind"])
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var rec := {"kind": kind, "n": n, "at": at, "r": r, "t": 0.0, "acc": 0.0, "acc2": 0.0, "light": -1, "vol": -1, "id": int(z["id"]), "skill": _skill(z["key"])}
	match kind:
		"grenade":
			var d := _v3(z["dir"]).normalized()
			var side := 0 if world.player.skill_dir.angle_to(Vector2(d.x, d.z)) >= 0.0 else 1
			var m := form._mat(FormFx.LAVA)
			m.set_shader_parameter(&"band", 0.0)
			var ball := form._mesh(n, form._ember, m, 0.0)
			rec.merge({"ball": ball, "m": m, "from": _muzzle(side), "hop": 0, "last": _muzzle(side)})
			rec["light"] = rune.light(at + Vector3(0, 1.0, 0), FIRE_L, 3.0, 4.5, 99.0, 0.3)
			_spit(side, (d + Vector3(0, -0.3, 0)).normalized(), 3.0, FIRE)
			evo._dust(_v3(world.player.pos) + d, 4, d)
			rune._shake(0.12)
		"trap":
			_trap_on(rec, z)
		"spin_crossbows":
			var bows: Array = []
			for k in 2:
				var b := LIGHT_BOLT.instantiate() as Node3D
				n.add_child(b)
				CrossbowRig.attach(b)
				b.scale = Vector3.ONE * 1.7
				bows.append(b)
			rec.merge({"bows": bows, "n_shot": 0, "from": [_muzzle(0), _muzzle(1)]})
			rec["light"] = rune.light(at + Vector3(0, 2.9, 0), DAWN_L, 5.0, 8.0, 99.0, 0.35)
		"rune_beam":
			var ray := staff._make_ray()
			var tints := [Vector3(0.75, 0.9, 1.0), Vector3(0.4, 0.68, 1.0), Vector3(0.2, 0.46, 1.0), Vector3(0.12, 0.3, 1.0)]
			for i in 4:
				(ray["mats"][i] as ShaderMaterial).set_shader_parameter(&"tint", tints[i])
			rec["ray"] = ray
			rec["light"] = rune.light(at + Vector3(0, 1.4, 0), RuneFx.BOLT_L, 11.0, 11.0, 99.0, 0.35)
			rec["light2"] = rune.light(at + Vector3(0, 1.4, 0), RuneFx.BOLT_L, 8.0, 11.0, 99.0, 0.35)
			for s in 2:
				_spit(s, _v3(z["dir"]).normalized(), 4.0, Color(0.5, 0.75, 1.0))
				if _rig(s) != null:
					_rig(s).hold_open = true
			evo._dust(at, 9, -_v3(z["dir"]), 1.3)
			rune._shake(0.45)
		"stars":
			_stars_on(rec, z)
		"run_wind":
			_melt(at, 2.0)
		"hunt_ground":
			rec["light"] = rune.light(at + Vector3(0, 2.4, 0), DAWN_L, 3.0, r * 1.6, 99.0, 0.15)
			evo._dust(at, 10, Vector3.ZERO, 1.5)
			evo._rocks(at, 8, 5.0, GOLD, 0.4)
			for k in 7:
				path.crack(at, PathFx._flat_at(TAU * k / 7.0 + _r(-0.2, 0.2)), r * _r(0.3, 0.55), 0.16, float(z["time"]), EvoFx.GOLD_RIFT)
			for s in 2:
				_spit(s, Vector3.DOWN, 3.0)
			rune._shake(0.4)
		"wind_steps", "wind_shadow":
			if kind == "wind_shadow":
				_melt(at, 3.0)
	return rec


func _trap_on(rec: Dictionary, z: Dictionary) -> void:
	var n := rec["n"] as Node3D
	var at: Vector3 = rec["at"]
	var from := (_muzzle(0) + _muzzle(1)) * 0.5
	match str(rec["skill"]):
		"bamsongi":   # 땅에 박힌 살 둘레로 가시 싹이 고개를 내민다
			rune.arrow_fall(at, (at - from) / 0.1, 0.9, 0.1, float(z["time"]), Color(0.7, 0.4, 1.0), 1.2)
			for i in 7:
				var o := PathFx._flat_at(TAU * i / 7.0 + _r(-0.3, 0.3))
				_thorn(at + o * _r(0.25, 0.7), _r(0.22, 0.42), o, 0.7, float(z["time"]), 0.12 + 0.03 * i, 0.5)
			rec["thorns"] = [_thorn_i - 7, 7]
			path.crack(at, _flat(), 1.0, 0.09, float(z["time"]), Color(0.5, 0.2, 0.9))
			path.crack(at, _flat(), 0.8, 0.08, float(z["time"]), Color(0.5, 0.2, 0.9))
			rec["light"] = rune.light(at + Vector3(0, 0.6, 0), Color(0.6, 0.36, 1.0), 1.6, 3.0, 99.0, 0.3)
			evo._dust(at, 3)
		"beoljip":   # 땅을 뚫고 들어간 뇌관: 돌이 벌어져 솟고 그 안에서 쇳물이 끓는다
			var pit := cannon._slab(at, 0.1, 0.05)
			rec["pit"] = pit
			var rocks: Array = []
			var yaw := _rng.randf() * TAU
			for i in 5 if quality > 0 else 3:
				var o := PathFx._flat_at(yaw + TAU * i / (5.0 if quality > 0 else 3.0) + _r(-0.35, 0.35))
				var mi := form._mesh(n, form._spike, form._rock_mat, 0.0)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				mi.visible = false
				rocks.append({"n": mi, "o": o, "h": _r(0.4, 0.95), "w": _r(0.5, 0.8), "up": Quaternion(Vector3.UP, (Vector3.UP + o * _r(0.5, 1.0)).normalized()), "yaw": _rng.randf() * TAU})
			rec["rocks"] = rocks
			var bm: Array = _bolt_mesh[1]
			var peg := form._mesh(n, bm[0], bm[1], 0.0)
			peg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			peg.transform = Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5 + _r(-0.3, 0.3)).rotated(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * 1.6), Vector3(0, 0.5, 0))
			peg.visible = false
			rec["peg"] = peg
			rec["wait"] = at.distance_to(_v3(world.player.pos)) * 0.018
		_:   # 뇌관: 땅에 박힌 쇠 심지 — 앞 뇌관과 도화선으로 이어진다
			var mm: Array = _bolt_mesh[1]
			var pin := form._mesh(n, mm[0], mm[1], 0.0)
			pin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			pin.transform = Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5 + _r(-0.25, 0.25)).rotated(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * 1.5), Vector3(0, 0.55, 0))
			rec["pin"] = pin
			rec["light"] = rune.light(at + Vector3(0, 0.7, 0), FIRE_L, 0.4, 2.0, 99.0, 0.6)
			evo._dust(at, 2)
			evo._rocks(at, 2, 3.0, GOLD, 0.4)
			var prev: Dictionary = {}
			for o: Dictionary in _zones.values():
				if o.has("pin") and (prev.is_empty() or int(o["id"]) > int(prev["id"])):
					prev = o
			if not prev.is_empty() and (prev["at"] as Vector3).distance_to(at) < 6.0:
				var a: Vector3 = prev["at"]
				var pts := PackedVector3Array()
				var s := (at - a).normalized().cross(Vector3.UP)
				for i in 9:   # 구불구불 늘어진 도화선
					var f := i / 8.0
					pts.append(a.lerp(at, f) + s * 0.22 * sin(f * 9.0 + float(int(z["id"]))) * sin(PI * f) + Vector3(0, 0.05, 0))
				var rope := Node3D.new()
				rope.top_level = true
				n.add_child(rope)
				for i in 8:
					evo._bar(evo._part(rope, evo._cord, evo._rope), pts[i], pts[i + 1], 0.035)
				rec["fuse"] = pts


func _stars_on(rec: Dictionary, z: Dictionary) -> void:
	var n := rec["n"] as Node3D
	n.position = Vector3.ZERO
	var m := form._mat(FormFx.LAVA)
	m.set_shader_parameter(&"band", 0.0)
	var stars: Array = []
	for p: Vector2 in z["star_pts"]:
		var at := _v3(p)
		rune.arrow_fall(at, Vector3(at.x - (rec["at"] as Vector3).x, -9.0, at.z - (rec["at"] as Vector3).z).normalized() * 40.0, 0.9, 0.02, float(z["time"]), Color(1.0, 0.8, 0.46), 1.6)
		stars.append(form._mesh(n, form._ember, m, 0.0))
		rune.boom.shell(at, 0.6, GOLD, 0.24, 0.08, 1.0, 1.2, 1.7, 0.9, 0.2)
		evo._dust(at, 1)
	rec["stars"] = stars
	rec["m"] = m
	rec["segs"] = world.combat.star_segs(z)
	for p: Vector2 in z["star_pts"]:   # 별이 박힌 자리에서 안쪽으로 땅이 갈라진다(줄 자체는 흐르는 불씨로 보인다)
		var q := _v3(p)
		path.crack(q, ((rec["at"] as Vector3) - q).normalized(), _r(1.6, 2.6), 0.13, float(z["time"]), EvoFx.GOLD_RIFT)
	rec["light"] = rune.light((rec["at"] as Vector3) + Vector3(0, 2.4, 0), DAWN_L, 5.0, 12.0, 99.0, 0.1)


func _tick(rec: Dictionary, z: Dictionary, dt: float) -> void:
	rec["t"] = float(rec["t"]) + dt
	rec["acc"] = float(rec["acc"]) + dt
	rec["acc2"] = float(rec["acc2"]) + dt
	var at := _v3(z["pos"])
	var n := rec["n"] as Node3D
	var thin := 1.0 if quality > 0 else 3.0
	match str(rec["kind"]):
		"grenade":
			_fly_grenade(rec, z, dt)
		"trap":
			_tick_trap(rec, z, thin)
		"spin_crossbows":
			_tick_spin(rec, z, dt, thin)
		"rune_beam":
			_tick_beam(rec, z, thin)
		"stars":
			_tick_stars(rec, z, thin)
		"run_wind":
			_tick_wind(rec, z, thin)
		"hunt_ground":
			if float(rec["acc"]) > 0.05 * thin:   # 문양들이 안쪽으로 끌어당긴다
				rec["acc"] = 0.0
				var o := _flat()
				rune.fling(at + o * float(rec["r"]) * _r(0.4, 1.0) + Vector3(0, _r(0.05, 0.5), 0), -o * _r(3.0, 7.0) + Vector3(0, _r(0.2, 1.4), 0), _r(0.03, 0.06), _r(0.4, 0.8), Color(1.0, 0.66, 0.32, 1.5), 0.0, 0.3, 0.08, 0.0, 0.2, 0.4)
		"wind_steps", "wind_shadow":
			n.position = at
			while float(rec["acc"]) > 0.022 * thin:   # 달리는 몸에서 뜯겨 나가는 바람
				rec["acc"] = float(rec["acc"]) - 0.022 * thin
				var p := player_view.position + _flat() * _r(0.2, 0.5) + Vector3(0, _r(0.1, 1.7), 0)
				var v := -_v3(Vector2.from_angle(world.player.facing)) * _r(1.0, 5.0)
				rune.fling(p, v + _flat() * 0.8, _r(0.02, 0.05), _r(0.18, 0.4), Color(WIND, 0.9), 0.0, 1.0, 0.12, 0.0, 0.15)


func _fly_grenade(rec: Dictionary, z: Dictionary, dt: float) -> void:
	var hp: Dictionary = z["hops"]
	var i := int(z["hop_i"])
	var pts: Array = hp.get("pts", [])
	if i >= pts.size():
		return
	if i != int(rec["hop"]):
		rec["hop"] = i
		rec["from"] = _v3(z["pos"], 0.25)
	var d2: Vector2 = z["dir"]
	var q: Vector2 = (z["hop_base"] as Vector2) + d2 * float(pts[i][0]) + Vector2(-d2.y, d2.x) * float(pts[i][1])
	var span := float(hp.get("first", 0.15)) if i == 0 else float(hp.get("gap", 0.25))
	var f := clampf(1.0 - float(z["hop_t"]) / span, 0.0, 1.0)
	var a: Vector3 = rec["from"]
	var p := a.lerp(_v3(q, 0.2), f) + Vector3(0, (0.15 if i == 0 else 1.5) * 4.0 * f * (1.0 - f), 0)
	var ball := rec["ball"] as Node3D
	ball.global_position = p
	ball.scale = Vector3.ONE * (0.15 + 0.06 * i)
	ball.rotation += Vector3(13.0, 7.0, 0.0) * dt
	(rec["m"] as ShaderMaterial).set_shader_parameter(&"clock", _now)
	(rec["m"] as ShaderMaterial).set_shader_parameter(&"gain", 1.4 + 0.9 * i)
	if int(rec["light"]) >= 0:
		rune._lights[int(rec["light"])].position = p + Vector3(0, 0.4, 0)
	var last: Vector3 = rec["last"]
	var v := (p - last) / maxf(dt, 0.001)
	for k in (3 if quality > 0 else 1):
		rune.fling(last.lerp(p, _rng.randf()) + _flat() * 0.06, v * _r(0.05, 0.3) + _flat() * 0.6 + Vector3(0, _r(0.0, 1.0), 0), _r(0.05, 0.11), _r(0.15, 0.32), Color(1.0, 0.5, 0.14, 1.7), 3.0, 1.6, 0.07, 0.0, 0.05, 0.7)
	rec["last"] = p


func _tick_trap(rec: Dictionary, z: Dictionary, thin: float) -> void:
	var t := float(rec["t"])
	var at: Vector3 = rec["at"]
	if rec.has("pit"):
		var u := t - float(rec["wait"])
		var left := float(z["left"])
		var r := float(z["r"]) * 0.62   # 하나가 터질 때마다 다음 구덩이가 벌어진다
		var up := smoothstep(0.0, 0.14, u) * (1.0 + 0.2 * exp(-pow((u - 0.14) / 0.06, 2.0)))
		var swell := 1.0 + 0.3 * smoothstep(1.0, 0.0, left)   # 끝이 가까우면 속에서 밀려 올라온다
		var pit: Dictionary = rec["pit"]
		var pm: ShaderMaterial = pit["m"]
		var pr := r * 1.15 * swell
		(pit["n"] as Node3D).scale = Vector3(pr, 1.0, pr)
		pm.set_shader_parameter(&"size", pr)
		pm.set_shader_parameter(&"clock", _now * (1.0 + 1.5 * smoothstep(1.2, 0.0, left)))
		pm.set_shader_parameter(&"grow", smoothstep(0.05, 0.3, u))
		for k: Dictionary in rec["rocks"]:
			var mi := k["n"] as Node3D
			mi.visible = u > 0.0
			var h := float(k["h"]) * swell * (0.6 + 0.4 * r)
			mi.transform = Transform3D(Basis(k["up"] as Quaternion) * Basis(Vector3.UP, float(k["yaw"])) * Basis.from_scale(Vector3(float(k["w"]), h, float(k["w"])) * maxf(up, 0.01)), (k["o"] as Vector3) * r * 0.62)
		(rec["peg"] as Node3D).visible = u > 0.0
		if u > 0.0 and not rec.has("broke"):
			rec["broke"] = true
			evo._dust(at, 2)
			if quality > 0:
				evo._rocks(at, 2, 3.5, GOLD, 0.4)
		if u > 0.0 and float(rec["acc"]) > (0.03 if u < 0.3 else 0.22) * thin:
			rec["acc"] = 0.0
			rune.fling(at + _flat() * r * 0.5 * _rng.randf() + Vector3(0, 0.1, 0), Vector3(_r(-0.8, 0.8), _r(1.5, 4.0), _r(-0.8, 0.8)), _r(0.02, 0.05), _r(0.25, 0.5), Color(1.0, 0.55, 0.2, 1.5), 9.0, 1.0, 0.06)
	elif rec.has("fuse") or rec.has("pin"):
		if float(rec["acc"]) > 0.07 * thin:   # 심지 끝에서 튀는 불씨
			rec["acc"] = 0.0
			rune.fling(at + Vector3(0, 0.6, 0), _flat() * _r(0.4, 1.6) + Vector3(0, _r(1.0, 3.0), 0), _r(0.02, 0.04), _r(0.2, 0.4), Color(1.0, 0.6, 0.22, 1.8), 10.0, 1.0, 0.05)
			if rec.has("fuse"):
				var pts: PackedVector3Array = rec["fuse"]
				var i := _rng.randi() % (pts.size() - 1)
				rune.fling(pts[i], (pts[i + 1] - pts[i]).normalized() * _r(1.0, 3.0) + Vector3(0, 0.4, 0), 0.03, 0.3, Color(1.0, 0.56, 0.2, 1.6), 0.0, 0.5, 0.08, 0.0, 0.1)
	elif float(rec["acc"]) > 0.12 * thin:
		rec["acc"] = 0.0
		rune.fling(at + _flat() * _r(0.1, 0.8) + Vector3(0, 0.1, 0), Vector3(0, _r(0.4, 1.2), 0), _r(0.02, 0.04), _r(0.5, 0.9), Color(0.6, 0.34, 1.0, 1.2), 0.0, 0.3, 0.05, 0.0, 0.3)


## 머리 위에서 서로 등지고 도는 두 석궁. 던져 올린 손에서 떠올라, 끝에 손으로 떨어진다.
func _tick_spin(rec: Dictionary, z: Dictionary, dt: float, thin: float) -> void:
	var t := float(rec["t"])
	var left := float(z["left"])
	var c := player_view.position + Vector3(0, 2.85 + 0.08 * sin(t * 7.0), 0)
	var up := smoothstep(0.0, 0.2, t) * smoothstep(-0.02, 0.14, left)
	for k in 2:
		var b := (rec["bows"] as Array)[k] as Node3D
		var a := t * 15.0 + PI * k
		var hand := player_view.position + Vector3(0, 1.3, 0)
		var p := hand.lerp(c + Vector3(cos(a), 0.0, sin(a)) * 0.4, up)
		b.global_transform = Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3(0, 0, 1), -0.16) * Basis.from_scale(Vector3.ONE * 1.7), p)
		if quality > 0 and t > 0.1:   # 도는 끝에서 뜯기는 불티
			var rig := CrossbowRig.of(b)
			var m := rig.muzzle()
			var o := (m - c).normalized()
			rune.fling(m, o.cross(Vector3.UP) * -_r(5.0, 9.0) + o, _r(0.03, 0.05), _r(0.08, 0.16), Color(1.0, 0.68, 0.36, 1.3), 1.0, 1.0, 0.08)
	if float(rec["acc"]) > 0.07 * thin and up > 0.8:   # 도는 활대가 가르는 바람
		rec["acc"] = 0.0
		for k in 2:
			rune.boom.arc(c, Vector2.from_angle(t * 15.0 + PI * k), 1.15, 0.8, 1.7, Color(0.9, 0.55, 0.28), 0.06, 0.13, 0.3, 0.1)
	if int(rec["light"]) >= 0:
		rune._lights[int(rec["light"])].position = c + Vector3(0, 0.3, 0)
	rec["dt"] = dt


func _tick_beam(rec: Dictionary, z: Dictionary, thin: float) -> void:
	var t := float(rec["t"])
	var d := _v3(z["dir"]).normalized()
	var a := (_muzzle(0) + _muzzle(1)) * 0.5
	var far := _v3(z["pos"]) + d * float(z["length"])
	far.y = 0.85
	var open := smoothstep(0.0, 0.09, t)
	var w := float(z["r"]) * 0.5
	var b := a + (far - a) * open
	staff._place_ray(rec["ray"], a, b, w * (0.94 + 0.08 * sin(_now * 41.0)))
	for li: Array in [["light", 0.15], ["light2", 0.65]]:
		if int(rec[li[0]]) >= 0:
			rune._lights[int(rec[li[0]])].position = a.lerp(b, li[1]) + Vector3(0, 0.7, 0)
	var side := d.cross(Vector3.UP)
	while float(rec["acc"]) > 0.028 * thin:   # 줄기를 감고 달리는 번개와 떨어져 나가는 불티
		rec["acc"] = float(rec["acc"]) - 0.028 * thin
		var f := _rng.randf()
		var p := a.lerp(b, f * 0.8) + side * _r(-1.0, 1.0) * w
		rune._one_bolt(p, a.lerp(b, minf(f * 0.8 + _r(0.15, 0.35), 1.0)) + side * _r(-1.3, 1.3) * w + Vector3(0, _r(-0.5, 0.5), 0), _r(0.24, 0.46), 1.3, _r(1, 90), 0.0, _r(0.07, 0.15), 0.02, Color(VOLT, 1.2))
		rune.fling(p, d * _r(8.0, 20.0) + side * _r(-5.0, 5.0) + Vector3(0, _r(-0.5, 4.0), 0), _r(0.03, 0.07), _r(0.16, 0.36), Color(0.45, 0.7, 1.0, 1.7), 7.0, 1.2, 0.08, 0.0, 0.05, 0.4)
		_hot = 1.0
	if float(rec["acc2"]) > 0.09:   # 땅이 줄기를 따라 튀고, 끝에서 번개가 갈라진다
		rec["acc2"] = 0.0
		var g := _v3(z["pos"]).lerp(Vector3(b.x, 0, b.z), _rng.randf())
		rune.mark("scorch", g, _r(0.9, 1.4), 2.0, Color(0.3, 0.55, 1.0), 1.4)
		evo._rocks(g, 2, 4.0, Color(0.4, 0.65, 1.0), 0.5, d)
		evo._dust(g + side * _r(-1.0, 1.0), 1, d)
		rune.ground_forks(Vector3(b.x, 0, b.z), 1.6, 3)
		for f: float in [0.2, 0.5, 0.85]:
			var q := _v3(z["pos"]).lerp(Vector3(b.x, 0, b.z), f)
			rune.burn_bodies(q, w * 1.6, 0.4, Color(0.35, 0.6, 1.0))
		evo._dust(_v3(world.player.pos) - d * 0.6, 1, -d, 1.2)   # 버티는 발밑
		rune._shake(0.12)


func _tick_stars(rec: Dictionary, z: Dictionary, thin: float) -> void:
	var t := float(rec["t"])
	var left := float(z["left"])
	(rec["m"] as ShaderMaterial).set_shader_parameter(&"clock", _now)
	var lit := exp(-(_now - float(_star_t.get(int(rec["id"]), -9.0))) * 5.0)
	(rec["m"] as ShaderMaterial).set_shader_parameter(&"gain", 1.7 + 0.35 * sin(_now * 5.0) + 2.0 * lit)
	var pts: Array = z["star_pts"]
	for k in mini(pts.size(), (rec["stars"] as Array).size()):
		var s := (rec["stars"] as Array)[k] as Node3D
		var gone: bool = (z["star_out"] as Dictionary).has(k)
		var fall := smoothstep(0.0, 1.0, clampf((0.5 - left + 0.03 * k) / 0.4, 0.0, 1.0))
		s.visible = not gone
		s.position = _v3(pts[k], (1.25 + 0.1 * sin(_now * 2.6 + k)) * smoothstep(0.0, 0.25, t - 0.015 * k) * (1.0 - fall) + 0.1)
		s.scale = Vector3.ONE * 0.3 * (1.0 - 0.6 * fall) * (1.0 + 0.5 * lit)
		s.rotation = Vector3(_now * 0.9 + k, _now * 1.3, 0)
	while float(rec["acc"]) > 0.006 * thin:   # 줄을 따라 별빛이 흐른다
		rec["acc"] = float(rec["acc"]) - 0.006 * thin
		var sg: Array = (rec["segs"] as Array)[_rng.randi() % (rec["segs"] as Array).size()]
		var a := _v3(sg[0], 0.9)
		var b := _v3(sg[1], 0.9)
		var f := _rng.randf() * 0.7
		var life := _r(0.2, 0.34)
		rune.fling(a.lerp(b, f), (b - a) * 0.22 / life + Vector3(0, _r(-0.5, 0.5), 0), _r(0.07, 0.15), life, Color(1.0, _r(0.6, 0.82), _r(0.26, 0.5), 1.6), 0.0, 0.0, 0.1)
	if lit > 0.12 and float(rec["acc2"]) > 0.03 * thin:   # 별이 터지는 순간 줄이 번개로 튄다
		rec["acc2"] = 0.0
		var sg: Array = (rec["segs"] as Array)[_rng.randi() % (rec["segs"] as Array).size()]
		rune._one_bolt(_v3(sg[0], 1.1), _v3(sg[1], 1.1), 0.3 + 0.2 * lit, 0.55, _r(1, 90), 0.0, _r(0.14, 0.24), 0.05, Color(1.0, 0.72, 0.36, 0.8 + 0.6 * lit))


func _tick_wind(rec: Dictionary, z: Dictionary, thin: float) -> void:
	var at := player_view.position
	var st := int(z["stage"])
	var r := float(z["r"])
	rec["gust"] = float(rec.get("gust", 0.0)) + _dt
	if float(rec["gust"]) > (0.1 - 0.02 * st) * thin:   # 몸을 비껴 감아 도는 바람 결 — 몸은 늘 보인다
		rec["gust"] = 0.0
		var c := Color(0.3, 0.4, 0.48) if st < 3 or _rng.randf() < 0.55 else Color(0.5, 0.3, 0.9)
		var q := r * _r(0.26, 0.48)
		rune.boom.arc(at + Vector3(0, _r(0.1, 0.5 + 0.35 * st), 0), Vector2.from_angle(_rng.randf() * TAU), q, q * 0.72, _r(1.6, 2.7), c, 0.12, 0.28, 0.25 + 0.08 * st, 0.14, _r(-0.25, 0.25))
	while float(rec["acc"]) > (0.02 / st) * thin:   # 발밑에서 감아 오르는 바람
		rec["acc"] = float(rec["acc"]) - (0.02 / st) * thin
		var o := _flat()
		rune.fling(at + o * r * _r(0.3, 0.75) + Vector3(0, _r(0.05, 0.9 + 0.3 * st), 0), o.cross(Vector3.UP) * _r(7.0, 13.0) - o * 2.0 + Vector3(0, _r(0.0, 1.5), 0), _r(0.025, 0.06), _r(0.16, 0.34),
			Color(WIND, 1.0) if st < 3 or _rng.randf() < 0.6 else Color(0.62, 0.4, 1.0, 1.7), 0.0, 0.6, 0.1, 0.0, 0.1)
	if float(rec["acc2"]) > (0.14 if st < 3 else 0.05) * thin:
		rec["acc2"] = 0.0
		evo._dust(at + _flat() * r * 0.4, 1, _flat(), 0.8 + 0.2 * st)
		if st >= 3:
			var o := _flat()
			rune._one_bolt(at + o * r * 0.55 + Vector3(0, _r(0.1, 0.5), 0), at + o.rotated(Vector3.UP, _r(0.6, 1.2)) * r * 0.6 + Vector3(0, _r(0.5, 1.8), 0), _r(0.26, 0.42), 1.5, _r(1, 90), 0.0, _r(0.1, 0.18), 0.02, Color(VIOLET, 1.3))


func _off(rec: Dictionary) -> void:
	staff._light_out(int(rec["light"]), 0.25)
	if rec.has("light2"):
		staff._light_out(int(rec["light2"]), 0.3)
	rune._vol_end(int(rec["vol"]), 0.35)
	if rec.has("ray"):
		var ray: Dictionary = rec["ray"]
		staff._fades.append({"node": ray["node"], "mats": ray["mats"], "t": 0.0, "life": 0.28, "rise": 0.0, "arr": ray["arr"]})
		for s in 2:
			if _rig(s) != null:
				_rig(s).hold_open = false
	if rec.has("pit"):   # 터진 자리는 검게 굳는다
		var pit: Dictionary = rec["pit"]
		cannon._slabs.append({"n": pit["n"], "m": pit["m"], "t": 0.0})
	if rec.has("thorns"):   # 싹은 큰 가시에 묻힌다
		for i in int(rec["thorns"][1]):
			_thorns.set_instance_custom_data(posmod(int(rec["thorns"][0]) + i, N_THORN), Color(-99.0, 0.0, 0.0, 0.0))
	for g: WindGhost in _ghost_zone.get(int(rec["id"]), []):
		if is_instance_valid(g):
			g.leave(0.5)
	_ghost_zone.erase(int(rec["id"]))
	(rec["n"] as Node3D).queue_free()


# ------------------------------------------------------------------ 매 프레임

func render(dt: float) -> void:
	_now += dt
	_dt = dt
	_case_mat.set_shader_parameter(&"clock", _now)
	_thorn_mat.set_shader_parameter(&"clock", _now)
	for g: WindGhost in _ghosts.duplicate():
		if g.tick(dt, _now):
			_ghosts.erase(g)
			g.queue_free()
	rune.soot = world.combat == null or player_view == null or not active()
	cannon.world = world
	cannon.render(dt, world.combat != null and player_view != null and player_view.model != null and active())
	if world.combat == null or player_view == null or player_view.model == null or not active():
		if not _zones.is_empty() or not _shots.is_empty() or cannon.busy():
			clear_all()
		return
	_tick_shots()
	var seen := {}
	var thrown := false
	for z: Dictionary in world.combat.zones:
		if not owns(z) or cannon.owns(z):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _on(z)
		_tick(_zones[id], z, dt)
		thrown = thrown or str(z["kind"]) == "spin_crossbows"
	for id: int in _zones.keys():
		if not seen.has(id):
			_off(_zones[id])
			_zones.erase(id)
	_hands(thrown)
	_tick_steam(dt)


## 던져 올린 동안 손의 석궁을 숨긴다(다른 공격을 하면 다시 쥔 것으로 보인다).
func _hands(thrown: bool) -> void:
	var pl := world.player
	var busy := pl.act == Player.Act.ATTACK or (pl.act == Player.Act.SKILL and _skill(pl.skill_key) != "twibap")
	var show := not thrown or busy
	for w: Node3D in [player_view.model.weapon, player_view.model.weapon_off]:
		if w != null and CrossbowRig.of(w) != null and w.visible != show:
			w.visible = show


## 잇달아 쏜 총구: 멈추면 김이 오른다.
func _tick_steam(dt: float) -> void:
	_hot = maxf(_hot - dt * 0.45, 0.0)
	if _hot < 0.25 or world.player.act == Player.Act.SKILL and world.player.act_t < 0.2:
		return
	_steam += dt
	if _steam > (0.07 if quality > 0 else 0.2):
		_steam = 0.0
		for s in 2:
			if _rig(s) != null and _rig(s).is_visible_in_tree():
				rune._puff(_muzzle(s), 0.16 + 0.2 * _hot, 0.7, 0.0, 0.0, 0.45 * _hot, 0.7, 0.3)


func clear_all() -> void:
	for id: int in _zones.keys():
		_off(_zones[id])
	_zones.clear()
	cannon.clear_all()   # 뇌관 구덩이도 여기서 걷힌다
	for id: int in _shots.keys():
		(_shots[id]["n"] as Node3D).queue_free()
	_shots.clear()
	for g in _ghosts:
		g.queue_free()
	_ghosts.clear()
	_ghost_zone.clear()
	_star_t.clear()
