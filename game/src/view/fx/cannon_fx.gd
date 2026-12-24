class_name CannonFx
extends Node3D
## 대쇠뇌 기술 열둘의 모습(섬멸 산탄 · 관통 철추 · 혼불 유도포 · 폭렬 도약 · 전격 봉쇄망 · 천공 폭격 · 심장 파쇄탄 · 여명포 ·
## 용광로 포탄 · 종말 포격 · 거수 포박 · 신살의 창). BoltFx의 자식으로 달려 부품(총구 불꽃·탄피·터짐)을 같이 쓴다.
## 규칙은 안 건드리고 사건·장판·탄·주인공 기술 시각만 읽는다. 쏘는 시각 = tools/assets/forge/crossbow_heavy.py의 SHOTS.

const FIRE := RuneFx.FIRE
const FIRE_L := RuneFx.FIRE_L
const DAWN := BoltFx.DAWN
const DAWN_L := BoltFx.DAWN_L
const VOLT := Color(0.72, 0.62, 1.0)       ## 보랏빛 도는 흰 번개
const GHOST := Color(0.36, 0.66, 1.0)
const GATE := Color(0.42, 0.72, 1.0)       ## 신살의 창: 청백 문
const WISP: Shader = preload("res://src/view/shaders/fx_wisp.gdshader")
const MOLTEN: Shader = preload("res://src/view/shaders/fx_molten.gdshader")
const ZONES := ["iron_spike", "shock_net", "dawn_beam", "molten_trail", "molten_pool", "chain_bind"]
## 탄마다 [모델 크기, 끌리는 빛 굵기, 빛]
const SHOT := {
	"iron_spike": [7.0, 0.26, Color(1.0, 0.6, 0.28, 1.5)],
	"ghost_fire": [0.72, 0.1, Color(0.4, 0.3, 1.0, 1.4)],
	"heart_wedge": [3.0, 0.18, Color(1.0, 0.55, 0.24, 2.0)],
	"molten_shell": [0.52, 0.2, Color(1.0, 0.5, 0.14, 1.6)],
	"chain_harpoon": [4.0, 0.12, Color(0.72, 0.62, 1.0, 1.3)],
	"god_spear": [8.5, 0.4, Color(0.62, 0.82, 1.0, 1.8)],
}
const UP_SHOTS := [0.42, 0.62, 0.82, 1.02, 1.22, 1.47]     ## 천공 폭격: 하늘로 쏘는 때
const FALLS := [0.5, 0.7, 0.9, 1.1, 1.3, 1.55]             ## 떨어지는 때
const DOOM_SHOT := 0.4
const DOOM_HIT := 1.4
const GATES := [[0.42, 3.2, 1.25], [0.66, 6.6, 1.6], [0.9, 10.4, 2.0]]   ## 문마다 [열리는 때, 거리, 크기]
const N_LINK := 760

var b: BoltFx
var world: World
var rune: RuneFx
var evo: EvoFx
var path: PathFx
var staff: StaffFx
var form: FormFx
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _dt := 0.0
var _shots: Dictionary = {}
var _zones: Dictionary = {}
var _links: MultiMesh
var _link_i := 0
var _t := 0.0                 ## 지금 기술이 시작된 뒤 초
var _was := 0.0
var _art := ""                ## 지금 쓰는 대쇠뇌 기술
var _fall: Dictionary = {}    ## 떨어지는 포탄 하나 {n, m, k, big}
var _doom: Dictionary = {}    ## 종말 포격의 불덩이
var _mark: Dictionary = {}    ## 심장 파쇄탄의 과녁
var _gates: Array[Dictionary] = []
var _slabs: Array[Dictionary] = []   ## 식어 가는 쇳물 자국
var _acc := 0.0
var _shot_n := 0


func setup(own: BoltFx) -> void:
	b = own
	world = own.world
	rune = own.rune
	evo = own.evo
	path = own.path
	staff = own.staff
	form = own.form
	_rng.seed = 77
	_links = MultiMesh.new()
	_links.transform_format = MultiMesh.TRANSFORM_3D
	_links.mesh = _link_mesh()
	_links.instance_count = N_LINK
	_links.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _links
	mi.material_override = evo._stuff(Color(0.16, 0.15, 0.17), 0.42, 0.85)
	mi.custom_aabb = AABB(Vector3(-2000, -5, -2000), Vector3(4000, 60, 4000))
	add_child(mi)


## 사슬 고리 하나(길이 1, 긴 쪽 X): 납작하게 늘인 굵은 고리.
static func _link_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12
	var m := 5
	for i in n:
		var a := TAU * i / n
		var c := Vector3(cos(a) * 0.24 + signf(cos(a)) * 0.2, 0, sin(a) * 0.25)
		var o := Vector3(cos(a), 0, sin(a))
		for j in m:
			var q := TAU * j / m
			st.add_vertex(c + (o * cos(q) + Vector3.UP * sin(q)) * 0.1)
	for i in n:
		for j in m:
			var p := i * m + j
			var q := i * m + (j + 1) % m
			var r := ((i + 1) % n) * m + j
			var s := ((i + 1) % n) * m + (j + 1) % m
			for k: int in [p, q, r, q, s, r]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


func _r(lo: float, hi: float) -> float:
	return _rng.randf_range(lo, hi)


func _flat() -> Vector3:
	var a := _rng.randf() * TAU
	return Vector3(cos(a), 0, sin(a))


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _hi() -> bool:
	return b.quality > 0


func owns(z: Dictionary) -> bool:
	return str(z["kind"]) in ZONES


func _pv() -> Vector3:
	return b.player_view.position


# ------------------------------------------------------------------ 부품

## 큰 포구 불꽃: 앞으로 찢겨 나가는 불, 옆으로 눌리는 흙먼지, 큰 빈 약통.
func _blow(d: Vector3, k: float, c := DAWN, smoke := true) -> void:
	b._spit(0, d, 1.6 * k, c)
	var at := b._muzzle(0)
	var foot := _v3(world.player.pos)
	rune.boom.shell(at + d * 0.5 * k - Vector3(0, 0.35, 0), 0.62 * sqrt(k), c, 0.2, 0.06, 1.1, 0.9, 1.6, 0.8, 0.3, d, 0.95)
	for i in int(9.0 * k) if _hi() else 4:
		rune.fling(at, d.rotated(Vector3.UP, _r(-0.6, 0.6)) * _r(6.0, 19.0) + Vector3(0, _r(-1.0, 4.0), 0), _r(0.03, 0.08), _r(0.12, 0.3), Color(c.r, c.g * 0.8, c.b * 0.6, 1.5), 9.0, 2.0, 0.07, 0.0, 0.0, 0.6)
	if smoke:
		var o := d.cross(Vector3.UP)
		evo._dust(foot + d * 0.9, int(2.0 + 2.0 * k), d, 1.0 + 0.2 * k)
		evo._dust(foot, 2, o, 1.0)
		evo._dust(foot, 2, -o, 1.0)
	b._case(at - d * 0.75 + Vector3(0, 0.12, 0), d.cross(Vector3.UP) * _r(1.8, 3.0) - d * _r(0.4, 1.4) + Vector3(0, _r(2.6, 4.0), 0), 0.24, 2.6)
	rune.light(at + d * 0.8, c.lerp(DAWN_L, 0.5), 5.0 * k, 5.0 + 2.0 * k, 0.16)
	rune._shake(0.12 + 0.08 * k)


## 하늘로 쏘아 올림.
func _up(k: float, c := DAWN) -> void:
	var at := b._muzzle(0)
	b._spit(0, Vector3(0, 1, 0.02).normalized(), 1.8 * k, c)
	rune.fling(at, Vector3(0, 46.0, 0), 0.2 * k, 0.3, Color(c, 1.7), 0.0, 0.0, 0.08)
	for i in int(8.0 * k) if _hi() else 3:
		rune.fling(at, Vector3(_r(-3, 3), _r(8.0, 20.0), _r(-3, 3)), _r(0.03, 0.07), _r(0.14, 0.32), Color(c.r, c.g * 0.8, c.b * 0.6, 1.5), 8.0, 1.8, 0.08, 0.0, 0.0, 0.6)
	evo._dust(_v3(world.player.pos), int(2.0 + 2.0 * k), Vector3.ZERO, 1.0 + 0.2 * k)
	b._case(at - Vector3(0, 0.7, 0), _flat() * _r(1.6, 2.8) + Vector3(0, _r(2.0, 3.4), 0), 0.24, 2.6)
	rune._shake(0.1 + 0.08 * k)


## 하늘에서 떨어진 포탄의 터짐: 불기둥과 흙기둥이 섞여 오른다.
func _shell_pop(at: Vector3, r: float, big: bool) -> void:
	b._pop(at, r * 0.92, DAWN if big else FIRE, 1.5 if big else 1.1)
	rune.volume(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(r * 0.46, r * (1.25 if big else 0.95), r * 0.46), 0.85 if big else 0.62, 1.35, 1.1)
	for i in (18 if big else 9) if _hi() else 5:   # 흙덩이가 기둥으로 솟는다
		rune.boom.chunk(at + _flat() * _r(0.1, r * 0.3), _flat() * _r(0.6, 4.0) + Vector3(0, _r(7.0, 15.0), 0), _r(0.1, 0.42), _r(1.4, 2.3), FIRE, 0.6)
	for k in 5 if big else 3:
		path.crack(at, _flat(), r * _r(0.5, 0.9), 0.17, 2.6)
	evo._dust(at, 7 if big else 4, Vector3.ZERO, 1.6 if big else 1.2)
	rune.light(at + Vector3(0, 1.6, 0), FIRE_L, 13.0 if big else 8.0, r * 2.6, 0.4, 0.2)
	rune._shake(0.5 if big else 0.24)


## 번개 한 가닥(보랏빛 도는 흰빛).
func _zap(p: Vector3, q: Vector3, w: float, life: float, power := 1.0, jag := 1.2) -> void:
	rune._one_bolt(p, q, w, jag, _r(1, 90), 0.0, life, 0.02, Color(VOLT, power))


## 글자 하나를 세운다/눕힌다. 돌려줌 {n, m}.
func _letter(i: int, c: Color, tf: Transform3D, heat := 1.0) -> Dictionary:
	var l := staff._letter(i, c)
	(l["n"] as Node3D).global_transform = tf
	(l["m"] as ShaderMaterial).set_shader_parameter(&"heat", heat)
	return l


## d를 바라보고 선 글자의 놓임.
static func _stand(d: Vector3, at: Vector3, k: float, roll := 0.0) -> Transform3D:
	var up := Vector3.UP.rotated(d, roll)
	return Transform3D(Basis(d.cross(-up), d, -up) * Basis.from_scale(Vector3(k, k * 0.6, k)), at)


func _drop_letter(l: Dictionary, v: Vector3, life: float) -> void:
	staff._fades.append({"node": l["n"], "mats": [l["m"]], "t": 0.0, "life": life, "rise": 0.0, "v": v, "spin": _r(-2.5, 2.5)})


## 사슬 한 줄을 이번 프레임에 그린다(p에서 q로, sag = 가운데 처짐).
func _chain(p: Vector3, q: Vector3, size := 0.3, sag := 0.0, roll := 0.0) -> void:
	var len := p.distance_to(q)
	var n := int(len / (size * 0.62))
	var last := p
	for i in n:
		if _link_i >= N_LINK:
			return
		var f := float(i + 1) / float(n)
		var at := p.lerp(q, f) - Vector3(0, sag * 4.0 * f * (1.0 - f), 0)
		var x := (at - last).normalized()
		var z := x.cross(Vector3.UP).normalized() if absf(x.y) < 0.98 else Vector3.RIGHT
		_links.set_instance_transform(_link_i, Transform3D(Basis(x, z.cross(x), z).rotated(x, PI * 0.5 * (i % 2) + 0.4 + roll) * Basis.from_scale(Vector3.ONE * size), (at + last) * 0.5))
		_link_i += 1
		last = at


## 녹은 쇳물 판 하나.
func _slab(at: Vector3, r: float, y := 0.06) -> Dictionary:
	var m := form._mat(MOLTEN)
	m.set_shader_parameter(&"size", r)
	m.set_shader_parameter(&"seed", _rng.randf() * 9.0)
	m.set_shader_parameter(&"grow", 0.0)
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	var n := form._mesh(self, pm, m, -14.0)
	n.position = at + Vector3(0, y, 0)
	n.scale = Vector3(r, 1.0, r)
	return {"n": n, "m": m}


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> bool:
	var style := str(e.get("style", ""))
	match e["kind"]:
		&"proj_fire":
			if not SHOT.has(style):
				return false
			_loose(style, _v3(e["dir"]).normalized())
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
			_burst(style, _v3(e["pos"]), float(e["r"]))
			return true
		&"zone_tick":
			return b._zone_kind(int(e["id"])) in ZONES
		&"bind", &"pulse_set":
			return true
		&"net_spread":
			_net_flash(e)
			return true
		&"melt_burst":
			_melt_burst(e)
			return true
		&"skill_strike":
			if str((world.player.skills.get(e["key"], {}) as Dictionary).get("weapon", "")) != "hvx":
				return false
			_strike(e)
			return true
		&"delayed_strike":
			return _late(e)
	return false


func _strike(e: Dictionary) -> void:
	var c := _v3(e["center"])
	var r := float(e["radius"])
	var d := _v3(e["dir"]).normalized()
	match str(e.get("look", "")):
		"scatter_blast":
			_scatter(_v3(e["pos"]), d, int(e["i"]), false)
		"chamber_blast":
			_scatter(_v3(e["pos"]), d, int(e["i"]), true)
		"blast_off":
			_blast_off(c, r)
		"down_shot":
			b._spit(0, Vector3.DOWN, 3.0)
			_shell_pop(c, r, false)
		"barrel_slam":
			_slam(c, d, r)
		"net_drop":
			_net_shot(c, r)
		"shell_fall", "shell_big":
			_fall_off()
			_shell_pop(c, r, str(e["look"]) == "shell_big")
		"doom_fall":
			_doom_land(c, r)
		"light_wall":
			_light_wall(c, r)
		"fire_pillar":
			_pillar(c, r)


func _late(e: Dictionary) -> bool:
	var c := _v3(e["center"])
	var r := float(e["radius"])
	match str(e["sub"]):
		"heartbeat":
			_beat(c)
		"heart_burst":
			_heart_burst(c, r)
		"spike_burst":
			_spike_burst(c, r)
		"molten_geyser":
			_geyser(c, r)
		"bound_bolt":
			_bound_bolt(c, r)
		"spear_burst":
			_spear_burst(c, r)
		_:
			return false
	return true


# ------------------------------------------------------------------ 섬멸 산탄

func _scatter(at: Vector3, d: Vector3, i: int, last: bool) -> void:
	_blow(d, 2.6 if last else 1.7, Color(1.0, 0.82, 0.6) if last else DAWN)
	var from := b._muzzle(0)
	for j in (34 if last else 22) if _hi() else 10:   # 부채로 터지는 빛 쇠구슬
		var o := d.rotated(Vector3.UP, _r(-0.7, 0.7))
		rune.fling(from, o * _r(34.0, 56.0) + Vector3(0, _r(-7.0, 1.0), 0), _r(0.09, 0.17), _r(0.13, 0.19), Color(1.0, _r(0.55, 0.75), 0.3, 1.5), 0.0, 1.0, 0.045, _r(0.0, 0.03), 0.0, 0.3)
	for j in 7 if last else 5:   # 앞을 메우며 밀려 나가는 불티의 벽
		var a := lerpf(-0.6, 0.6, float(j) / (6.0 if last else 4.0))
		var o := d.rotated(Vector3.UP, a)
		var far: float = [4.6, 3.0, 6.4, 3.4, 5.2, 6.8, 2.6][j] * _r(0.9, 1.1)
		rune.boom.shell(at + o * far, _r(1.1, 1.7) * (1.25 if last else 1.0), FIRE, _r(0.3, 0.44), 0.1, _r(0.8, 1.15), _r(0.7, 1.1), 1.8, 0.8, 0.45, o, 0.8, far * 0.008)
		evo._dust(at + o * far, 2, o, 1.3)
		evo._rocks(at + o * far, 2, 5.0, FIRE, 0.6, o)
		if j % 2 == 0:
			path.crack(at + o * 1.6, o, _r(2.6, 5.0), 0.13, 1.8)
	rune.burn_bodies(at + d * 5.0, 5.0, 0.7)
	if last:   # 약실에 남은 빛을 모두 뿜는다
		rune.volume(RuneFx.Vol.JET, at + d * 4.4, d, Vector3(4.6, 2.3, 3.0), 0.55, 1.3, 1.0)
		for j in 5:
			rune._wait(0.35 + 0.06 * j, _vent.bind(1.0 - 0.14 * j))
	rune.light(at + d * 4.0 + Vector3(0, 1.4, 0), FIRE_L, 13.0 if last else 8.0, 12.0, 0.25, 0.2)
	rune._shake(0.34 if last else 0.16)
	_shot_n = i


## 약실에서 새는 김.
func _vent(k: float) -> void:
	var w := b.player_view.model.weapon if b.player_view != null and b.player_view.model != null else null
	if w == null:
		return
	rune._puff(w.global_position + Vector3(0, 0.25, 0), 0.7 * k, 0.8, 0.0, 0.1, 0.8 * k, 1.5, 0.4)


# ------------------------------------------------------------------ 폭렬 도약

func _blast_off(at: Vector3, r: float) -> void:
	b._spit(0, Vector3.DOWN, 3.0)
	b._pop(at, r * 0.85, FIRE, 1.4)
	for k in 7:
		path.crack(at, PathFx._flat_at(TAU * k / 7.0 + _r(-0.2, 0.2)), r * _r(0.6, 0.95), 0.16, 2.6)
	evo._dust(at, 12, Vector3.ZERO, 1.7)
	evo._rocks(at, 10, 6.5)
	rune._shake(0.5)


func _slam(at: Vector3, d: Vector3, r: float) -> void:   # 포신으로 내리찍음: 앞이 갈라지고 돌판이 들린다
	for k in 5:
		path.crack(at, d.rotated(Vector3.UP, 0.5 * (k - 2)), r * _r(0.8, 1.2), 0.18, 2.4)
	for k in 7:
		var o := d.rotated(Vector3.UP, _r(-1.6, 1.6))
		path.stone(at + o * r * _r(0.45, 0.85), _r(0.7, 1.5), o * _r(0.4, 0.9), _r(1.2, 2.0), 0.02 * k)
	rune.boom.shell(at + d * 0.6, r * 0.6, DAWN, 0.3, 0.09, 1.0, 0.7, 1.6, 0.8, 0.5)
	evo._dust(at + d * 0.8, 10, Vector3.ZERO, 1.6)
	evo._rocks(at + d * 0.8, 9, 6.0, FIRE, 0.4)
	rune.light(at + Vector3(0, 1.0, 0), DAWN_L, 6.0, 8.0, 0.25)
	rune._shake(0.5)


# ------------------------------------------------------------------ 쏘고 맞음

func _loose(style: String, d: Vector3) -> void:
	match style:
		"iron_spike":
			_blow(d, 2.4)
			evo._dust(_v3(world.player.pos) - d * 0.6, 5, -d, 1.3)
		"ghost_fire":
			if absf(_now - float(b._fired.get("ghost", -1.0))) < 0.03:   # 한 번에 다섯
				return
			b._fired["ghost"] = _now
			var up := (d + Vector3(0, 1.4, 0)).normalized()
			var at := b._muzzle(0)
			b._spit(0, up, 1.6, GHOST)
			rune.boom.shell(at - Vector3(0, 0.3, 0), 1.0, GHOST, 0.32, 0.1, 0.8, 1.2, 1.6, 0.9, 0.2)
			for i in 14 if _hi() else 6:
				rune.fling(at, up * _r(5.0, 13.0) + _flat() * _r(1.0, 4.0), _r(0.04, 0.09), _r(0.25, 0.5), Color(0.42, 0.4, 1.0, 1.4), 2.0, 2.0, 0.09, 0.0, 0.2)
			rune.light(at, GHOST, 8.0, 9.0, 0.4)
			rune._shake(0.2)
		"heart_wedge":
			_blow(d, 2.8)
			evo._dust(_v3(world.player.pos), 5, -d, 1.3)
		"molten_shell":
			_blow((d + Vector3(0, 0.5, 0)).normalized(), 2.4, Color(1.0, 0.6, 0.24))
			for i in 16 if _hi() else 6:   # 쇳물이 함께 튄다
				rune.fling(b._muzzle(0), d.rotated(Vector3.UP, _r(-0.5, 0.5)) * _r(3.0, 10.0) + Vector3(0, _r(2.0, 7.0), 0), _r(0.05, 0.12), _r(0.4, 0.8), Color(1.0, 0.45, 0.1, 1.6), 15.0, 0.6, 0.06, 0.0, 0.0, 0.5)
		"chain_harpoon":
			_blow(d, 1.4, Color(0.8, 0.74, 1.0))
		"god_spear":
			_blow(d, 4.0, Color(0.7, 0.86, 1.0))
			_gate_fire(d)
			evo._dust(_v3(world.player.pos), 12, -d, 1.8)
			rune._shake(0.9)


func _hit(style: String, at: Vector3, d: Vector3) -> void:
	var foot := Vector3(at.x, 0, at.z)
	match style:
		"iron_spike", "god_spear":
			var big := style == "god_spear"
			var c := Color(0.6, 0.8, 1.0) if big else DAWN
			rune.boom.shell(at - Vector3(0, 0.6, 0), 1.7 if big else 1.0, c, 0.26, 0.07, 1.1, 1.1, 1.7, 0.9, 0.2, d, 0.8)
			for i in 12 if _hi() else 5:
				rune.fling(at, (d + _flat() * 0.6 + Vector3(0, _r(-0.1, 0.8), 0)).normalized() * _r(8.0, 20.0), _r(0.04, 0.09), _r(0.15, 0.32), Color(c.r, c.g * 0.85, c.b * 0.8, 1.6), 9.0, 1.5, 0.07, 0.0, 0.0, 0.4)
			evo._rocks(foot, 4, 5.0, c, 0.4, d)
			rune.light(at, c, 5.0, 5.0, 0.15)
			rune._shake(0.3 if big else 0.16)
		"heart_wedge":
			rune.boom.shell(at - Vector3(0, 0.4, 0), 0.8, DAWN, 0.22, 0.06, 1.1, 1.0, 1.7, 0.9, 0.2, d, 0.7)
			for i in 10 if _hi() else 4:
				rune.fling(at, (_flat() - d * 0.8 + Vector3(0, 0.6, 0)).normalized() * _r(3.0, 10.0), _r(0.03, 0.07), _r(0.2, 0.4), Color(1.0, 0.6, 0.26, 1.7), 11.0, 1.2, 0.06)
			rune._shake(0.2)
		"chain_harpoon":
			for i in 5 if _hi() else 2:
				_zap(at, at + (_flat() + Vector3(0, _r(-0.4, 0.8), 0)).normalized() * _r(0.7, 1.6), 0.26, _r(0.1, 0.2))
			for i in 8 if _hi() else 3:
				rune.fling(at, (_flat() + d + Vector3(0, 0.6, 0)).normalized() * _r(4.0, 11.0), _r(0.03, 0.06), _r(0.2, 0.4), Color(VOLT, 1.6), 12.0, 1.2, 0.06)
			evo._rocks(foot, 3, 4.0, VOLT, 0.3, d)
			rune._shake(0.14)


func _burst(style: String, at: Vector3, r: float) -> void:
	if style == "ghost_fire":
		rune.boom.burst(at, r * 0.62, GHOST, 0.9)
		for i in 14 if _hi() else 5:   # 푸른 불이 울부짖으며 사방으로 핥는다
			var o := _flat()
			rune.fling(at + o * 0.3 + Vector3(0, 0.4, 0), o * _r(4.0, 11.0) + Vector3(0, _r(1.0, 5.0), 0), _r(0.05, 0.11), _r(0.25, 0.5), Color(0.36, _r(0.35, 0.7), 1.0, 1.5), 3.0, 1.6, 0.1, 0.0, 0.2)
		rune.volume(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(r * 0.4, r * 0.55, r * 0.4), 0.5, -0.8, 0.5)
		rune.burn_bodies(at, r, 1.0, GHOST)
		rune.light(at + Vector3(0, 1.2, 0), GHOST, 9.0, r * 2.4, 0.4, 0.3)
		rune._shake(0.16)
	elif style == "molten_shell":
		_shell_pop(at, r, true)
		for i in 26 if _hi() else 10:   # 사방으로 튀는 쇳물
			rune.fling(at + Vector3(0, 0.5, 0), _flat() * _r(3.0, 10.0) + Vector3(0, _r(5.0, 13.0), 0), _r(0.07, 0.17), _r(0.6, 1.1), Color(1.0, _r(0.38, 0.55), 0.1, 1.6), 17.0, 0.4, 0.06, 0.0, 0.0, 0.5)


func _tick_shots() -> void:
	var seen := {}
	for pr: Dictionary in world.combat.projectiles:
		var style := str(pr["style"])
		if not SHOT.has(style):
			continue
		var id := int(pr["id"])
		seen[id] = true
		var d := _v3(pr["dir"]).normalized()
		if not _shots.has(id):
			_shots[id] = _shot_on(style, pr, d)
		var rec: Dictionary = _shots[id]
		rec["t"] = float(rec["t"]) + _dt
		var t := float(rec["t"])
		var gone := (pr["from"] as Vector2).distance_to(pr["pos"])
		var at := _v3(pr["pos"], 1.25) + (rec["off"] as Vector3) * (1.0 - smoothstep(0.4, 4.0, gone))
		if style == "ghost_fire":   # 둥실 떠올랐다가 0.5초 뒤 내리꽂힌다
			at.y += 2.1 * sin(PI * clampf(t / 0.95, 0.0, 1.0)) + 0.12 * sin(_now * 6.0 + float(id))
		elif style == "molten_shell":
			var f := clampf(gone / maxf(float(pr["range0"]), 0.5), 0.0, 1.0)
			at.y = lerpf(at.y, 0.4, f * f) + 3.4 * 4.0 * f * (1.0 - f) * 0.5
		var last: Vector3 = rec["last"]
		var x := (at - last).normalized() if at.distance_to(last) > 0.03 else d
		_shot_move(style, rec, at, last, x, t, gone)
		rec["last"] = at
	for id: int in _shots.keys():
		if not seen.has(id):
			var rec: Dictionary = _shots[id]
			(rec["n"] as Node3D).queue_free()
			staff._light_out(int(rec["light"]), 0.15)
			_shots.erase(id)


func _shot_on(style: String, pr: Dictionary, d: Vector3) -> Dictionary:
	var from := _v3(pr["from"], 1.25)
	var off := b._muzzle(0) - from
	if off.length() > 2.6:
		off = Vector3.ZERO
	var n: MeshInstance3D
	var m: ShaderMaterial = null
	match style:
		"ghost_fire":
			m = form._mat(WISP)
			m.set_shader_parameter(&"seed", _rng.randf() * 9.0)
			var q := QuadMesh.new()
			q.size = Vector2(2, 2)
			n = form._mesh(self, q, m, 30.0)
			n.scale = Vector3.ONE * 0.2
		"molten_shell":
			m = form._mat(FormFx.LAVA)
			m.set_shader_parameter(&"band", 0.0)
			m.set_shader_parameter(&"gain", 2.1)
			n = form._mesh(self, form._ember, m, 0.0)
		_:
			var mm: Array = b._bolt_mesh[1]
			n = form._mesh(self, mm[0], mm[1], 0.0)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var c: Color = SHOT[style][2]
	return {"n": n, "m": m, "off": off, "last": from + off, "t": 0.0, "acc": 0.0, "dir": d,
		"light": rune.light(from + off, Color(c.r, c.g, c.b).lerp(GHOST, 0.75 if style == "ghost_fire" else 0.0), 2.2 if style == "ghost_fire" else 4.0, 5.5, 99.0, 0.2) if style != "chain_harpoon" else -1}


func _shot_move(style: String, rec: Dictionary, at: Vector3, last: Vector3, x: Vector3, t: float, gone: float) -> void:
	var n := rec["n"] as Node3D
	var c: Color = SHOT[style][2]
	var k := float(SHOT[style][0])
	var w := float(SHOT[style][1])
	var len := at.distance_to(last)
	if int(rec["light"]) >= 0:
		rune._lights[int(rec["light"])].position = at
	if style == "ghost_fire":
		n.position = at
		n.scale = Vector3.ONE * k * smoothstep(0.0, 0.18, t)
		var m: ShaderMaterial = rec["m"]
		m.set_shader_parameter(&"clock", _now)
		m.set_shader_parameter(&"cry", smoothstep(0.35, 0.6, t))
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var v := cam.global_basis.inverse() * -x
			m.set_shader_parameter(&"trail", Vector2(v.x, v.y).lerp(Vector2(0, 1), 0.35 if t > 0.5 else 0.8).normalized())
		for i in 2 if _hi() else 1:
			rune.fling(last.lerp(at, _rng.randf()) + _flat() * 0.18, -x * _r(0.5, 2.0) + Vector3(0, _r(0.3, 1.4), 0), _r(0.05, 0.11), _r(0.2, 0.42), Color(c.r, _r(0.25, 0.6), 1.0, 1.2), 0.0, 1.0, 0.09, 0.0, 0.25)
		return
	if style == "molten_shell":
		n.position = at
		n.scale = Vector3.ONE * k * (1.0 + 0.1 * sin(_now * 17.0))
		n.rotation += Vector3(4.0, 2.4, 0.0) * _dt
		(rec["m"] as ShaderMaterial).set_shader_parameter(&"clock", _now)
		for i in 3 if _hi() else 1:   # 뚝뚝 흘러내리는 쇳물
			rune.fling(last.lerp(at, _rng.randf()) + _flat() * 0.28, x * _r(0.5, 3.0) + Vector3(0, _r(-1.0, 1.0), 0), _r(0.06, 0.15), _r(0.35, 0.6), Color(1.0, _r(0.36, 0.52), 0.1, 1.5), 14.0, 0.3, 0.06, 0.0, 0.0, 0.6)
		return
	var grow := 1.0
	if style == "god_spear":   # 문을 지날 때마다 커진다
		grow = 0.7
		for g: Array in GATES:
			grow += 0.42 * smoothstep(float(g[1]) - 0.4, float(g[1]) + 0.8, gone)
	var zv := x.cross(Vector3.UP).normalized() if absf(x.y) < 0.99 else Vector3.RIGHT
	n.global_transform = Transform3D(Basis(x, zv.cross(x), zv).rotated(x, _now * (16.0 if style != "chain_harpoon" else 0.0)) * Basis.from_scale(Vector3(k, k * 1.25, k * 1.25) * grow), at - x * k * grow * 0.22)
	if len > 0.05:
		rune.fling(at + x * 0.4, x * minf(len / 0.034, 55.0), w * grow, 0.07, c, 0.0, 0.0, 0.05)
	if style == "chain_harpoon":
		_chain(b._muzzle(0), at - x * 1.2, 0.34, 0.12)
		return
	var foot := Vector3(at.x, 0, at.z)
	rec["acc"] = float(rec["acc"]) + len
	while float(rec["acc"]) > (1.1 if _hi() else 2.4):   # 지나는 길에서 땅이 갈라져 밀려난다
		rec["acc"] = float(rec["acc"]) - (1.1 if _hi() else 2.4)
		var p := foot - x * float(rec["acc"])
		var side := x.cross(Vector3.UP)
		p.y = 0.0
		evo._dust(p + side * 0.5, 1, side, 1.0 * grow)
		evo._dust(p - side * 0.5, 1, -side, 1.0 * grow)
		if style != "heart_wedge":
			evo._rocks(p, 2, 4.0 * grow, Color(c.r, c.g, c.b), 0.4, x)
			rune.boom.shell(p + Vector3(0, 0.5, 0), 0.7 * grow, Color(c.r, c.g, c.b), 0.2, 0.05, 0.5, 1.0, 2.0, 0.6, 0.3, x, 0.95)
		if style == "god_spear":
			var s := side * (1.0 if _rng.randf() < 0.5 else -1.0)
			_zap(at - x * _r(0.0, 3.0), p + s * _r(1.0, 2.4) + Vector3(0, 0.1, 0), 0.4, _r(0.12, 0.24), 1.1)
			path.stone(p + s * _r(0.7, 1.3), _r(0.6, 1.4), s * 0.8 + x * 0.3, _r(1.2, 2.0))


# ------------------------------------------------------------------ 관통 철추

func _spike_burst(at: Vector3, r: float) -> void:
	b._pop(at, r, DAWN, 1.5)
	rune.volume(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(r * 0.5, r * 0.95, r * 0.5), 0.6, 1.4, 0.8)
	for i in 14 if _hi() else 6:   # 깨져 나가는 쇳조각
		rune.boom.chunk(at + Vector3(0, 0.8, 0), _flat() * _r(4.0, 11.0) + Vector3(0, _r(3.0, 9.0), 0), _r(0.1, 0.26), _r(1.2, 2.0), DAWN, 1.3)
	for k in 6:
		path.crack(at, PathFx._flat_at(TAU * k / 6.0 + _r(-0.3, 0.3)), r * _r(0.6, 1.0), 0.16, 2.6)
	rune._shake(0.5)


# ------------------------------------------------------------------ 전격 봉쇄망

func _stake_at(c: Vector3, r: float, i: int) -> Vector3:
	return c + PathFx._flat_at(TAU * i / 6.0 + 0.3) * r * 0.9


func _net_shot(c: Vector3, r: float) -> void:
	_up(1.4, Color(0.82, 0.76, 1.0))
	var from := b._muzzle(0) + Vector3(0, 5.0, 0)
	for i in 6:
		var p := _stake_at(c, r, i)
		rune.fling(from, (p - from) / 0.12, 0.2, 0.12, Color(VOLT, 1.6), 0.0, 0.0, 0.06)


func _net_flash(e: Dictionary) -> void:
	var rec: Dictionary = _zones.get(int(e["id"]), {})
	if rec.is_empty():
		return
	rec["lit"] = 1.0
	var c := _v3(e["pos"])
	for i in 6:   # 포격이 그물을 타고 번진다
		var p := _stake_at(c, float(e["r"]), i)
		rune.bolt(p + Vector3(0, 1.1, 0), c + _flat() * _r(0.2, 1.2) + Vector3(0, 0.6, 0), 0.5, 0.26, 2, 1, 1.0, 0.012 * i)
	rune.light(c + Vector3(0, 1.8, 0), VOLT, 11.0, float(e["r"]) * 2.2, 0.3, 0.4)
	rune._shake(0.14)


func _tick_net(rec: Dictionary, z: Dictionary) -> void:
	var c: Vector3 = rec["at"]
	var r := float(rec["r"])
	var t := float(rec["t"])
	rec["lit"] = maxf(float(rec["lit"]) - _dt * 3.0, 0.0)
	var lit := float(rec["lit"])
	var fall := smoothstep(0.0, 0.14, t)
	for i in 6:
		var p := _stake_at(c, r, i)
		(rec["stakes"][i] as Node3D).position = p + Vector3(0, 1.55 + 9.0 * (1.0 - fall), 0)
	if fall < 1.0:
		return
	if not bool(rec["down"]):
		rec["down"] = true
		for i in 6:
			var p := _stake_at(c, r, i)
			evo._dust(p, 3)
			evo._rocks(p, 3, 4.0, VOLT, 0.3)
			path.crack(p, (c - p).normalized(), _r(1.4, 2.4), 0.11, float(z["left"]), Color(0.5, 0.3, 1.0))
			rune.bolt_node(p + Vector3(0, 1.2, 0), 0.8)
		rune._shake(0.3)
	# 말뚝 사이에 걸린 검은 쇠사슬 그물(바깥 여섯 + 가운데로 모이는 여섯) — 번개는 사슬 위를 토막으로 달린다
	var hub := c + Vector3(0, 0.5 + 0.12 * lit, 0)
	var shiver := 0.05 * sin(_now * 41.0) * (0.4 + lit)
	var ropes: Array = []
	for i in 6:
		var p := _stake_at(c, r, i) + Vector3(0, 1.25, 0)
		ropes.append([p, _stake_at(c, r, i + 1) + Vector3(0, 1.25, 0), 0.75])
		ropes.append([p, hub, 0.3])
	for i in ropes.size():
		_chain(ropes[i][0], ropes[i][1], 0.4, float(ropes[i][2]) + shiver * (1.0 if i % 2 == 0 else -1.0))
	if float(rec["acc"]) > (0.06 if _hi() else 0.14):
		rec["acc"] = 0.0
		for i in 3 + int(4.0 * lit):
			var ro: Array = ropes[_rng.randi() % ropes.size()]
			var f0 := _r(0.0, 0.8)
			var f1 := minf(f0 + _r(0.12, 0.24), 1.0)
			var sag := float(ro[2]) * 4.0
			var u: Vector3 = (ro[0] as Vector3).lerp(ro[1], f0) - Vector3(0, sag * f0 * (1.0 - f0), 0)
			var v: Vector3 = (ro[0] as Vector3).lerp(ro[1], f1) - Vector3(0, sag * f1 * (1.0 - f1), 0)
			_zap(u, v, 0.34 + 0.25 * lit, _r(0.08, 0.16), 0.75 + 0.5 * lit, 0.7)
			rune.fling(v, Vector3(_r(-1.5, 1.5), _r(0.5, 2.5), _r(-1.5, 1.5)), 0.035, _r(0.15, 0.3), Color(VOLT, 1.3), 9.0, 0.5, 0.05)
	if float(rec["acc2"]) > 0.16:   # 걸린 적의 몸을 번개가 탄다
		rec["acc2"] = 0.0
		var n := 0
		for en: Enemy in world.enemies:
			if n < 6 and en.targetable() and en.pos.distance_to(z["pos"]) < r:
				n += 1
				rune.wrap_body(en.id, _v3(en.pos), 0.3)
		rune.ground_forks(c + _flat() * r * _r(0.1, 0.6), 1.3, 3)
	for i in (rec["letters"] as Array).size():
		var m: ShaderMaterial = rec["letters"][i]["m"]
		m.set_shader_parameter(&"clock", _now)
		m.set_shader_parameter(&"grow", smoothstep(0.1, 0.4, t - 0.03 * i))
		m.set_shader_parameter(&"heat", 0.7 + 0.35 * sin(_now * 9.0 + i) + 1.6 * lit)


# ------------------------------------------------------------------ 천공 폭격 · 떨어지는 것

func _fall_tick() -> void:
	var k := -1
	for i in FALLS.size():
		var lead := minf(0.26, float(FALLS[i]) - float(UP_SHOTS[i]) + 0.04)
		if _t >= float(FALLS[i]) - lead and _t < float(FALLS[i]):
			k = i
	if k < 0:
		_fall_off()
		return
	if int(_fall.get("k", -1)) != k:
		_fall_off()
		var mm: Array = b._bolt_mesh[1]
		var n := form._mesh(self, mm[0], mm[1], 0.0)
		_fall = {"n": n, "k": k, "last": Vector3.ZERO}
	var big := k == FALLS.size() - 1
	var pl := world.player
	var to := pl.cursor - pl.pos
	var at := _v3(pl.pos + to.limit_length(8.0))
	var lead := minf(0.26, float(FALLS[k]) - float(UP_SHOTS[k]) + 0.04)
	var f := clampf(1.0 - (float(FALLS[k]) - _t) / lead, 0.0, 1.0)
	var y := 13.0 * (1.0 - f)
	var p := at + Vector3(-0.25, 1.0, -0.12) * y
	var x := Vector3(0.25, -1.0, 0.12).normalized()
	var s := 7.0 if big else 4.6
	var zv := x.cross(Vector3.FORWARD).normalized()
	(_fall["n"] as Node3D).global_transform = Transform3D(Basis(x, zv.cross(x), zv) * Basis.from_scale(Vector3(s * 0.8, s * 1.5, s * 1.5)), p)
	var last: Vector3 = _fall["last"]
	if last != Vector3.ZERO:
		for i in 6 if _hi() else 2:
			rune.fling(last.lerp(p, _rng.randf()) + _flat() * 0.2, -x * _r(1.0, 5.0) + _flat(), _r(0.1, 0.24) * (1.5 if big else 1.0), _r(0.16, 0.34), Color(1.0, _r(0.42, 0.62), 0.16, 1.5), 0.0, 1.4, 0.09, 0.0, 0.1, 0.6)
	_fall["last"] = p
	if f > 0.35 and not _fall.has("wind"):   # 떨어지기 앞서 바람이 먼저 땅을 누른다
		_fall["wind"] = true
		evo._dust(at, 6 if big else 4, Vector3.ZERO, 1.5)


func _fall_off() -> void:
	if not _fall.is_empty():
		(_fall["n"] as Node3D).queue_free()
		_fall = {}


# ------------------------------------------------------------------ 심장 파쇄탄

func _tick_mark() -> void:   # 겨누는 1초: 적의 몸에 룬 과녁이 좁혀진다
	var pl := world.player
	var e := world.enemy_by_id(world.combat.aimed_target(pl.skill_to, pl.pos))   # 규칙이 쫓을 바로 그 적
	if e == null:
		_mark_off()
		return
	if _mark.is_empty():
		_mark = {"l": staff._letter(4, Color(1.0, 0.5, 0.18)), "id": e.id}
	var f := clampf(_t / 1.0, 0.0, 1.0)
	var k := lerpf(1.5, 0.5, smoothstep(0.0, 0.92, f))
	var n: Node3D = _mark["l"]["n"]
	var base := staff._facing(0.9 * (1.0 - f) * (1.0 - f))
	n.global_transform = Transform3D(base * Basis.from_scale(Vector3(k, k * 0.4, k)), _v3(e.pos, 1.25) + base.y * 0.7)
	var m: ShaderMaterial = _mark["l"]["m"]
	m.set_shader_parameter(&"clock", _now)
	m.set_shader_parameter(&"grow", smoothstep(0.0, 0.35, f))
	m.set_shader_parameter(&"heat", 0.7 + 1.8 * f * f)
	if _hi() and _rng.randf() < 0.6:
		var o := _flat()
		rune.fling(_v3(e.pos, _r(0.3, 1.8)) + o * _r(1.0, 1.7), -o * _r(3.0, 6.0), _r(0.03, 0.06), 0.24, Color(1.0, 0.55, 0.2, 1.5), 0.0, 0.0, 0.08)


func _mark_off() -> void:
	if not _mark.is_empty():
		_drop_letter(_mark["l"], Vector3(0, 0.4, 0), 0.16)
		_mark = {}


func _beat(at: Vector3) -> void:   # 몸속에서 비쳐 나오는 고동
	rune.burn_bodies(at, 0.7, 0.32, Color(1.0, 0.42, 0.1))
	rune.light(at + Vector3(0, 1.1, 0), FIRE_L, 11.0, 4.5, 0.26)
	rune.boom.shell(at + Vector3(0, 0.55, 0), 0.85, Color(1.0, 0.4, 0.1), 0.24, 0.07, 0.55, 1.1, 2.2, 0.8, 0.0)
	for i in 12 if _hi() else 4:   # 터진 살갗 틈으로 새는 불
		var o := (_flat() + Vector3(0, _r(-0.3, 0.9), 0)).normalized()
		rune.fling(at + Vector3(0, 1.1, 0) + o * 0.3, o * _r(4.0, 9.0), _r(0.03, 0.07), _r(0.12, 0.26), Color(1.0, 0.46, 0.12, 1.8), 6.0, 1.6, 0.08)
	evo._dust(at, 3, Vector3.ZERO, 1.0)
	rune._shake(0.12)


func _heart_burst(at: Vector3, r: float) -> void:
	_shell_pop(at, r * 0.8, true)
	var d := _v3(at_dir(at))
	rune.volume(RuneFx.Vol.JET, at + d * r * 0.42, d, Vector3(r * 0.5, 2.4, 1.6), 0.5, 1.3, 0.8)   # 등 뒤로 터져 나오는 불
	for i in 20 if _hi() else 8:
		rune.fling(at + Vector3(0, 1.1, 0), d.rotated(Vector3.UP, _r(-0.5, 0.5)) * _r(10.0, 22.0) + Vector3(0, _r(0.0, 5.0), 0), _r(0.05, 0.12), _r(0.2, 0.42), Color(1.0, _r(0.4, 0.65), 0.16, 1.7), 8.0, 1.6, 0.09, 0.0, 0.0, 0.6)
	rune._shake(0.35)


## 주인공에서 그 자리로 가는 쪽.
func at_dir(at: Vector3) -> Vector2:
	var d := Vector2(at.x, at.z) - world.player.pos
	return d.normalized() if d.length() > 0.1 else Vector2.from_angle(world.player.facing)


# ------------------------------------------------------------------ 여명포

func _tick_beam(rec: Dictionary, z: Dictionary) -> void:
	var t := float(rec["t"])
	var d := _v3(z["dir"]).normalized()
	var a := b._muzzle(0)
	var far := _v3(z["pos"]) + d * float(z["length"])
	far.y = 1.0
	var q := a + (far - a) * smoothstep(0.0, 0.1, t)
	var w := float(z["r"]) * 0.62
	staff._place_ray(rec["ray"], a + d * 0.2, q, w * (0.95 + 0.07 * sin(_now * 39.0)))
	for li: Array in [["light", 0.2], ["light2", 0.7]]:
		if int(rec[li[0]]) >= 0:
			rune._lights[int(rec[li[0]])].position = a.lerp(q, li[1]) + Vector3(0, 0.8, 0)
	for i in 3:   # 포구 앞에 겹쳐 뜨는 글자 셋
		var l: Dictionary = rec["letters"][i]
		(l["n"] as Node3D).global_transform = _stand(d, a + d * (0.5 + 0.75 * i), (0.62 + 0.24 * i) * smoothstep(0.04 * i, 0.12 + 0.04 * i, t), _now * (1.6 if i % 2 == 0 else -1.2))
		(l["m"] as ShaderMaterial).set_shader_parameter(&"clock", _now)
		(l["m"] as ShaderMaterial).set_shader_parameter(&"heat", 1.5)
	var side := d.cross(Vector3.UP)
	var step := 0.02 if _hi() else 0.06
	while float(rec["acc"]) > step:   # 줄기에서 뜯겨 달리는 불티
		rec["acc"] = float(rec["acc"]) - step
		var p := a.lerp(q, _r(0.05, 0.95)) + side * _r(-1.0, 1.0) * w * 0.8
		rune.fling(p, d * _r(9.0, 24.0) + side * _r(-4.0, 4.0) + Vector3(0, _r(-0.5, 4.0), 0), _r(0.04, 0.1), _r(0.16, 0.38), Color(1.0, _r(0.5, 0.75), 0.24, 1.5), 5.0, 1.2, 0.09, 0.0, 0.05, 0.6)
	if float(rec["acc2"]) > 0.1:   # 포가 지난 땅이 녹아 빛난다
		rec["acc2"] = 0.0
		var foot := _v3(z["pos"])
		if (rec["cut"] as Vector3).angle_to(d) > 0.09:
			rec["cut"] = d
			path.rift(path._line(foot + d * 1.6, foot + d * float(z["length"]), 0.35), 0.5, 0.12, 2.6 + float(z["left"]))
		for i in 2:
			var g := foot + d * _r(1.5, float(z["length"]))
			evo._rocks(g, 1, 4.0, FIRE, 0.6, d)
			evo._dust(g + side * _r(-1.2, 1.2), 1, d, 1.2)
			rune.burn_bodies(g, 2.4, 0.4)
		evo._dust(_v3(world.player.pos) - d * 0.8, 1, -d, 1.3)
		rune._shake(0.13)
	b._hot = 1.0


func _melt_burst(e: Dictionary) -> void:   # 훑은 줄 전체가 뒤늦게 솟구친다
	var foot := _v3(e["pos"])
	var len := float(e["length"])
	var dirs: Array = e["dirs"]
	var every := maxi(1, int(ceil(dirs.size() / 5.0)))
	for j in range(0, dirs.size(), every):
		var d := _v3(dirs[j]).normalized()
		var n := 6 if j == 0 else 4
		for i in n:
			var f := (float(i) + _r(0.3, 0.8)) / float(n)
			var p := foot + d * (1.8 + (len - 1.8) * f)
			var lag := 0.13 * f + _r(0.0, 0.03)
			rune._wait(lag, _melt_pop.bind(p, d, i % 2 == 0 and j == 0))
	for f: float in [0.25, 0.6, 0.92]:
		rune.light(foot + _v3(dirs[dirs.size() / 2]) * len * f + Vector3(0, 2.2, 0), FIRE_L, 13.0, 11.0, 0.7, 0.2)
	rune._shake(0.8)


func _melt_pop(p: Vector3, d: Vector3, tall: bool) -> void:
	rune.boom.shell(p, _r(1.3, 2.0), FIRE, _r(0.4, 0.56), 0.13, 1.1, _r(1.6, 2.6), 1.5, 0.8, 0.5)
	if tall:
		rune.volume(RuneFx.Vol.BURST, p, d, Vector3(1.6, _r(2.8, 3.8), 1.4), 0.7, 1.35, 1.0)
	path.stone(p + _flat() * _r(0.4, 1.2), _r(0.8, 1.7), _flat() * 0.6, _r(1.2, 2.2))
	for i in 4 if _hi() else 2:
		rune.boom.chunk(p + _flat() * 0.5, _flat() * _r(1.0, 5.0) + Vector3(0, _r(6.0, 12.0), 0), _r(0.1, 0.36), _r(1.4, 2.2), FIRE, 0.9)
	evo._dust(p, 2, Vector3.ZERO, 1.4)
	rune.burn_bodies(p, 2.4, 1.0)
	rune.mark("scorch", p, _r(1.3, 2.0), 3.6, Color(1.0, 0.36, 0.08), 0.8)


# ------------------------------------------------------------------ 용광로 포탄

func _tick_pool(rec: Dictionary, z: Dictionary) -> void:
	var t := float(rec["t"])
	var left := float(z["left"])
	var pool := str(z["kind"]) == "molten_pool"
	var m: ShaderMaterial = rec["m"]
	m.set_shader_parameter(&"clock", _now)
	m.set_shader_parameter(&"grow", 1.0 - pow(1.0 - clampf(t / (0.35 if pool else 0.2), 0.0, 1.0), 3.0))
	m.set_shader_parameter(&"cool", smoothstep(0.9, 0.0, left) * 0.75)
	if not pool:
		return
	var at: Vector3 = rec["at"]
	var r := float(rec["r"])
	var l: Dictionary = rec["l"]
	(l["m"] as ShaderMaterial).set_shader_parameter(&"clock", _now)
	(l["m"] as ShaderMaterial).set_shader_parameter(&"grow", smoothstep(0.2, 0.9, t))
	(l["m"] as ShaderMaterial).set_shader_parameter(&"heat", 1.5 + 0.4 * sin(_now * 3.0))
	if float(rec["acc"]) > (0.05 if _hi() else 0.15) and left > 0.5:   # 끓어 튀는 방울
		rec["acc"] = 0.0
		var p := at + _flat() * r * 0.8 * sqrt(_rng.randf()) + Vector3(0, 0.1, 0)
		rune.fling(p, Vector3(_r(-1, 1), _r(2.5, 6.0), _r(-1, 1)), _r(0.05, 0.12), _r(0.4, 0.75), Color(1.0, _r(0.4, 0.55), 0.1, 1.5), 13.0, 0.3, 0.05, 0.0, 0.0, 0.5)
	if float(rec["acc2"]) > 0.5 and left > 0.6:
		rec["acc2"] = 0.0
		rune.volume(RuneFx.Vol.GROUND, at + _flat() * r * _r(0.2, 0.65), Vector3.RIGHT, Vector3(_r(0.8, 1.3), _r(0.7, 1.3), _r(0.8, 1.3)), 1.1, 0.85, 0.8)


func _geyser(at: Vector3, r: float) -> void:   # 못에 포격을 더하면 쇳물이 하늘로 솟구친다
	for i in 4:
		var p := at + (_flat() * r * _r(0.3, 0.6) if i > 0 else Vector3.ZERO)
		rune._wait(0.05 * i, rune.volume.bind(RuneFx.Vol.BURST, p, Vector3.RIGHT, Vector3(1.5, _r(3.4, 5.0), 1.5) * (1.35 if i == 0 else 1.0), 0.8, 1.45, 0.7))
	for i in 44 if _hi() else 14:
		var o := _flat()
		rune.fling(at + o * r * 0.7 * sqrt(_rng.randf()), o * _r(0.5, 4.0) + Vector3(0, _r(9.0, 18.0), 0), _r(0.08, 0.2), _r(0.8, 1.3), Color(1.0, _r(0.4, 0.6), 0.12, 1.6), 19.0, 0.3, 0.06, _r(0.0, 0.15), 0.0, 0.5)
	b._pop(at, r * 0.8, FIRE, 1.4)
	rune.light(at + Vector3(0, 3.0, 0), FIRE_L, 15.0, r * 2.6, 0.7, 0.3)
	rune._shake(0.55)


# ------------------------------------------------------------------ 종말 포격

func _tick_doom() -> void:
	var at := _v3(world.player.skill_spot)
	if _t < DOOM_SHOT + 0.2 or _t >= DOOM_HIT:
		return
	if _doom.is_empty():
		var m := form._mat(FormFx.LAVA)
		m.set_shader_parameter(&"band", 0.0)
		m.set_shader_parameter(&"gain", 1.7)
		var ls: Array = []
		for i in 5:
			ls.append(staff._letter(i + 2, Color(1.0, 0.5, 0.16)))
		_doom = {"n": form._mesh(self, form._ember, m, 0.0), "m": m, "ls": ls, "t": 0.0,
			"light": rune.light(at + Vector3(0, 5.0, 0), FIRE_L, 3.0, 13.0, 99.0, 0.2)}
	var f := clampf((_t - DOOM_SHOT - 0.2) / (DOOM_HIT - DOOM_SHOT - 0.2), 0.0, 1.0)
	var y := lerpf(13.0, 1.6, f * f * 0.75 + f * 0.25)   # 천천히 내려오다 끝에 꽂힌다
	var p := at + Vector3(-0.12, 1.0, -0.06) * y
	var k := 1.75 * smoothstep(0.0, 0.2, f)
	var n := _doom["n"] as Node3D
	n.position = p
	n.scale = Vector3.ONE * k
	n.rotation += Vector3(0.5, 0.8, 0.0) * _dt
	(_doom["m"] as ShaderMaterial).set_shader_parameter(&"clock", _now)
	for i in (_doom["ls"] as Array).size():   # 겉을 도는 글자들
		var l: Dictionary = _doom["ls"][i]
		var o := PathFx._flat_at(TAU * i / 5.0 + _now * 1.7)
		(l["n"] as Node3D).global_transform = _stand(o, p + o * k * 1.35, 0.6 * smoothstep(0.1, 0.35, f))
		(l["m"] as ShaderMaterial).set_shader_parameter(&"clock", _now)
		(l["m"] as ShaderMaterial).set_shader_parameter(&"heat", 1.3 + f)
	if int(_doom["light"]) >= 0:
		rune._lights[int(_doom["light"])].position = p - Vector3(0, 1.0, 0)
		rune._lights[int(_doom["light"])].light_energy = 3.0 + 9.0 * f
	for i in 6 if _hi() else 2:   # 위로 끌리는 불꼬리
		rune.fling(p + _flat() * k * _r(0.2, 0.9), Vector3(_r(-1, 1), _r(3.0, 8.0), _r(-1, 1)), _r(0.12, 0.3), _r(0.25, 0.5), Color(1.0, _r(0.36, 0.55), 0.12, 1.3), 0.0, 1.0, 0.1, 0.0, 0.15, 0.6)
	_acc += _dt
	if _acc > 0.07:   # 고요: 먼지와 재가 떨어질 자리에서 밖으로 눌려 나간다
		_acc = 0.0
		var o := _flat()
		evo._dust(at + o * lerpf(1.5, 6.0, _rng.randf()), 1, o, 1.2 + f)


func _doom_off() -> void:
	if _doom.is_empty():
		return
	(_doom["n"] as Node3D).queue_free()
	for l: Dictionary in _doom["ls"]:
		_drop_letter(l, _flat() * _r(5.0, 10.0) + Vector3(0, _r(3.0, 7.0), 0), _r(0.4, 0.7))
	staff._light_out(int(_doom["light"]), 0.1)
	_doom = {}


func _doom_land(at: Vector3, r: float) -> void:
	_doom_off()
	_shell_pop(at, r, true)
	rune.volume(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(r * 0.75, r * 1.2, r * 0.75), 1.0, 1.7, 1.0)
	for k in 9:
		path.crack(at, PathFx._flat_at(TAU * k / 9.0 + _r(-0.2, 0.2)), r * _r(1.0, 1.7), 0.26, 4.0)
	for k in 10:
		var o := PathFx._flat_at(TAU * k / 10.0 + _r(-0.2, 0.2))
		path.stone(at + o * r * _r(0.55, 0.9), _r(1.2, 2.4), o * _r(0.6, 1.2), _r(2.0, 3.4), 0.01 * k)
	rune.light(at + Vector3(0, 4.0, 0), Color(1.0, 0.88, 0.7), 22.0, 22.0, 0.7)
	rune._shake(1.0)


func _light_wall(at: Vector3, r: float) -> void:   # 화면 끝까지 밀려 나가는 빛의 벽
	staff._fire_ring(at, r, 30.0)
	var n := 26 if _hi() else 10
	for i in n:
		var o := PathFx._flat_at(TAU * i / float(n) + _r(-0.1, 0.1))
		for j in 2:
			var q := r * (0.45 + 0.45 * j) * _r(0.9, 1.1)
			rune.boom.shell(at + o * q, _r(0.9, 1.6), FIRE, _r(0.34, 0.5), 0.1, 0.8, _r(0.8, 1.5), 1.7, 0.8, 0.5, o, 0.8, q / 30.0)
		rune.fling(at + o * 1.5 + Vector3(0, 0.5, 0), o * _r(26.0, 34.0) + Vector3(0, _r(0.0, 3.0), 0), _r(0.07, 0.15), 0.36, Color(1.0, 0.66, 0.3, 1.6), 2.0, 0.3, 0.12, 0.0, 0.0, 0.5)
		if i % 2 == 0:
			evo._dust(at + o * r * 0.7, 1, o, 1.8)
	rune.burn_bodies(at, r, 1.6)
	for i in 70 if _hi() else 16:   # 재가 눈처럼 내리고 잉걸이 남는다
		var p := at + _flat() * r * sqrt(_rng.randf())
		rune.fling(p + Vector3(0, _r(3.0, 8.0), 0), Vector3(_r(-0.6, 0.6), _r(-2.0, -0.9), _r(-0.6, 0.6)), _r(0.02, 0.045), _r(2.0, 3.4), Color(1.0, 0.45, 0.14, _r(0.6, 1.3)), 0.0, 0.2, 0.03, _r(0.3, 1.0), 0.4, 0.5)


func _pillar(at: Vector3, r: float) -> void:
	_shell_pop(at, r, false)
	rune.volume(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(r * 0.5, r * 2.0, r * 0.5), 0.95, 1.5, 1.0)


# ------------------------------------------------------------------ 거수 포박

func _anchor(rec: Dictionary, i: int) -> Vector3:
	return (rec["base"] as Vector3) + PathFx._flat_at(float(rec["ang"]) + TAU * i / 3.0) * 4.2


func _tick_bind(rec: Dictionary, z: Dictionary) -> void:
	var t := float(rec["t"])
	var at := _v3(z["pos"], 1.15)
	for i in 3:
		var g := smoothstep(0.0, 0.1, t - 0.25 * i)
		var a := _anchor(rec, i)
		var pin := rec["pins"][i] as Node3D
		pin.visible = g > 0.5
		if g <= 0.0:
			continue
		if g >= 1.0 and i >= int(rec["set"]):   # 한 줄씩 땅에 박힌다
			rec["set"] = i + 1
			evo._dust(a, 4)
			evo._rocks(a, 4, 4.5, VOLT, 0.3)
			path.crack(a, _flat(), 1.3, 0.11, 2.4, Color(0.5, 0.3, 1.0))
			rune._shake(0.16)
		var end := at.lerp(a + Vector3(0, 0.35, 0), g)
		_chain(at, end, 0.36, 0.05 + 0.05 * sin(_now * 31.0 + i * 2.0))
		if float(rec["acc"]) > (0.08 if _hi() else 0.18):   # 사슬을 타고 흐르는 번개
			var f := _r(0.0, 0.6)
			_zap(at.lerp(end, f), at.lerp(end, f + _r(0.25, 0.4)), 0.3, _r(0.08, 0.15), 1.0, 1.4)
	if float(rec["acc"]) > (0.08 if _hi() else 0.18):
		rec["acc"] = 0.0
	if float(rec["acc2"]) > 0.3:
		rec["acc2"] = 0.0
		rune.wrap_body(int(z["chase_id"]), _v3(z["pos"]), 0.35)
		rune.ground_forks(_v3(z["pos"]), 1.6, 3)


func _bound_bolt(at: Vector3, r: float) -> void:
	for i in 7 if _hi() else 4:
		var o := PathFx._flat_at(TAU * i / 7.0 + _r(-0.3, 0.3))
		rune.bolt(at + Vector3(0, 1.1, 0), at + o * r * _r(0.7, 1.0) + Vector3(0, 0.1, 0), 0.5, 0.24, 3, 1, 1.0, 0.008 * i)
	rune.boom.shell(at, r * 0.42, VOLT, 0.26, 0.08, 0.8, 0.8, 1.8, 0.9, 0.2)
	rune.bolt_node(at + Vector3(0, 1.1, 0), 1.3)
	evo._rocks(at, 6, 5.0, VOLT, 0.3)
	rune.light(at + Vector3(0, 1.4, 0), VOLT, 11.0, r * 2.2, 0.26, 0.4)
	rune._shake(0.24)


func _bind_off(rec: Dictionary, at: Vector3) -> void:   # 사슬이 끊어지며 튕긴다
	for i in 3:
		var a := _anchor(rec, i)
		for j in 7:
			var p := at.lerp(a, (j + 0.5) / 7.0) + Vector3(0, 1.0 * (1.0 - j / 7.0), 0)
			rune.boom.chunk(p, _flat() * _r(1.0, 4.0) + Vector3(0, _r(2.0, 6.0), 0), _r(0.08, 0.16), _r(0.9, 1.5), VOLT, 0.7)
		rune.bolt_node(a + Vector3(0, 0.4, 0), 0.8)


# ------------------------------------------------------------------ 신살의 창

func _tick_gates() -> void:
	var pl := world.player
	var d := _v3(pl.skill_dir).normalized()
	var foot := _v3(pl.pos)
	for i in GATES.size():
		var g: Array = GATES[i]
		if _t < float(g[0]) or _t > 1.32:
			continue
		if _gates.size() <= i:
			_gates.append(staff._letter([2, 5, 0][i], GATE))
			var p0 := foot + d * float(g[1])
			evo._dust(p0, 4)
			path.crack(p0, d.cross(Vector3.UP), 1.6, 0.13, 2.2, GATE)
			path.crack(p0, -d.cross(Vector3.UP), 1.6, 0.13, 2.2, GATE)
			rune._shake(0.12)
		var u := _t - float(g[0])
		var k := float(g[2]) * (1.0 - pow(1.0 - clampf(u / 0.25, 0.0, 1.0), 3.0))
		var p := foot + d * float(g[1]) + Vector3(0, 0.15 + float(g[2]) * 1.0, 0)
		var l := _gates[i]
		(l["n"] as Node3D).global_transform = _stand(-d, p, k)
		var m: ShaderMaterial = l["m"]
		m.set_shader_parameter(&"clock", _now)
		m.set_shader_parameter(&"grow", smoothstep(0.0, 0.4, u))
		m.set_shader_parameter(&"heat", 1.0 + 1.5 * smoothstep(0.9, 1.3, _t))
		if _hi() and _rng.randf() < 0.5:
			var o := _flat()
			_zap(p + o * k * 0.5, p + o.rotated(Vector3.UP, 1.2) * k + Vector3(0, _r(-k, k), 0), 0.24, _r(0.08, 0.16), 0.9)
	if _hi():   # 땅에 박은 포로 빛이 빨려 든다
		var a := b._muzzle(0)
		var o := (_flat() + Vector3(0, _r(-0.2, 0.7), 0)).normalized()
		rune.fling(a + o * _r(1.2, 2.4), -o * _r(5.0, 9.0), _r(0.03, 0.07), 0.24, Color(GATE, 1.4), 0.0, 0.0, 0.08)


func _gate_fire(d: Vector3) -> void:   # 창이 지나며 문이 차례로 깨진다
	for i in _gates.size():
		var l := _gates[i]
		var at := (l["n"] as Node3D).global_position
		var lag := float(GATES[i][1]) / 60.0
		rune._wait(lag, _gate_break.bind(l, at, d, float(GATES[i][2])))
	_gates.clear()


func _gate_break(l: Dictionary, at: Vector3, d: Vector3, k: float) -> void:
	_drop_letter(l, d * _r(5.0, 9.0) + Vector3(0, _r(1.0, 3.0), 0), 0.45)
	for i in 18 if _hi() else 6:
		var o := (d.cross(Vector3.UP) * _r(-1, 1) + Vector3(0, _r(-1, 1), 0)).normalized()
		rune.fling(at + o * k * 0.7, o * _r(4.0, 12.0) + d * _r(4.0, 12.0), _r(0.04, 0.1), _r(0.18, 0.4), Color(GATE, 1.5), 2.0, 2.0, 0.1)
		if i % 4 == 0:
			_zap(at + o * k * 0.5, at + o * k * _r(1.6, 2.4), 0.34, _r(0.12, 0.24), 1.1)
	rune.light(at, GATE, 12.0, 10.0, 0.3)
	rune._shake(0.3)


func _gates_off() -> void:
	for l in _gates:
		_drop_letter(l, Vector3(0, 1.0, 0), 0.3)
	_gates.clear()


func _spear_burst(at: Vector3, r: float) -> void:
	b._pop(at, r, GATE, 1.5)
	rune.volume(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(r * 0.5, r * 1.2, r * 0.5), 0.6, -0.9, 0.7)
	for i in 5 if _hi() else 2:
		rune.bolt(at + Vector3(0, 0.6, 0), at + _flat() * r * _r(0.8, 1.2) + Vector3(0, _r(0.0, 2.0), 0), 0.5, 0.3, 3, 1, 1.0, 0.01 * i)
	for k in 5:
		path.crack(at, _flat(), r * _r(0.6, 1.0), 0.15, 2.4, GATE)
	rune._shake(0.45)


# ------------------------------------------------------------------ 장판

func _on(z: Dictionary) -> Dictionary:
	var at := _v3(z["pos"])
	var r := float(z["r"])
	var kind := str(z["kind"])
	var rec := {"kind": kind, "at": at, "r": r, "t": 0.0, "acc": 0.0, "acc2": 0.0, "light": -1, "nodes": []}
	var mm: Array = b._bolt_mesh[1]
	match kind:
		"iron_spike":   # 박힌 쇠못: 비스듬히 반쯤 묻혀 선다
			var d := _v3(z["dir"]).normalized()
			var n := form._mesh(self, mm[0], mm[1], 0.0)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var x := (d * 0.62 + Vector3.DOWN).normalized()
			var zv := x.cross(Vector3.UP).normalized()
			n.global_transform = Transform3D(Basis(x, zv.cross(x), zv) * Basis.from_scale(Vector3(5.2, 6.5, 6.5)), at - x * 1.75)
			rec["nodes"] = [n]
			rec["light"] = rune.light(at + Vector3(0, 1.0, 0), FIRE_L, 3.0, 4.5, 99.0, 0.3)
			for k in 5:
				path.crack(at, d.rotated(Vector3.UP, 0.5 * (k - 2)), _r(1.2, 2.2), 0.15, float(z["time"]))
			evo._dust(at, 8, d, 1.5)
			evo._rocks(at, 8, 5.5, FIRE, 0.5, d)
			rune._shake(0.3)
		"shock_net":
			var st: Array = []
			var ls: Array = []
			for i in 6:
				var n := form._mesh(self, mm[0], mm[1], 0.0)
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				n.transform = Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5 + _r(-0.15, 0.15)) * Basis.from_scale(Vector3(4.0, 5.0, 5.0)), at + Vector3(0, 12.0, 0))
				st.append(n)
				var p := at + PathFx._flat_at(TAU * i / 6.0 + 0.8) * r * 0.45
				ls.append(_letter(i, Color(0.6, 0.42, 1.0), Transform3D(Basis(Vector3.UP, 0.78 + _r(-0.2, 0.2)) * Basis.from_scale(Vector3(0.62, 0.2, 0.62)), p + Vector3(0, 0.01, 0))))
			rec.merge({"stakes": st, "nodes": st, "letters": ls, "down": false, "lit": 0.6}, true)
			rec["light"] = rune.light(at + Vector3(0, 2.0, 0), VOLT, 5.0, r * 1.8, 99.0, 0.45)
		"dawn_beam":
			var ray := staff._make_ray()
			var ls: Array = []
			for i in 3:
				ls.append(staff._letter([6, 0, 3][i], Color(1.0, 0.62, 0.24)))
			var d := _v3(z["dir"]).normalized()
			rec.merge({"ray": ray, "letters": ls, "cut": d})
			rec["light"] = rune.light(at + Vector3(0, 1.4, 0), DAWN_L, 12.0, 13.0, 99.0, 0.25)
			rec["light2"] = rune.light(at + Vector3(0, 1.4, 0), DAWN_L, 9.0, 13.0, 99.0, 0.25)
			path.rift(path._line(at + d * 1.6, at + d * float(z["length"]), 0.35), 0.5, 0.12, 2.6 + float(z["time"]))
			_blow(d, 3.2)
			if b._rig(0) != null:
				b._rig(0).hold_open = true
			evo._dust(at, 9, -d, 1.6)
			rune._shake(0.5)
		"molten_trail", "molten_pool":
			var s := _slab(at, r * (1.12 if kind == "molten_pool" else 1.5), 0.05 if kind == "molten_trail" else 0.07)
			rec.merge({"m": s["m"], "slab": s})
			if kind == "molten_pool":
				rec["l"] = _letter(5, Color(1.0, 0.55, 0.16), Transform3D(Basis(Vector3.UP, 0.78) * Basis.from_scale(Vector3(r * 0.5, 0.5, r * 0.5)), at + Vector3(0, -0.01, 0)))
				rec["light"] = rune.light(at + Vector3(0, 1.4, 0), FIRE_L, 7.0, r * 1.8, 99.0, 0.25)
		"chain_bind":
			var pins: Array = []
			var ang := _v3(at_dir(at)).signed_angle_to(Vector3.RIGHT, Vector3.UP) + PI
			rec.merge({"base": at, "ang": ang, "set": 0})
			for i in 3:
				var n := form._mesh(self, mm[0], mm[1], 0.0)
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				var a := _anchor(rec, i)
				var x := ((a - at).normalized() * 0.7 + Vector3.DOWN).normalized()
				var zv := x.cross(Vector3.UP).normalized()
				n.global_transform = Transform3D(Basis(x, zv.cross(x), zv) * Basis.from_scale(Vector3(3.0, 4.2, 4.2)), a - x * 0.85)
				n.visible = false
				pins.append(n)
			rec["pins"] = pins
			rec["nodes"] = pins
			rec["light"] = rune.light(at + Vector3(0, 1.4, 0), VOLT, 6.0, 7.0, 99.0, 0.5)
	return rec


func _tick(rec: Dictionary, z: Dictionary) -> void:
	rec["t"] = float(rec["t"]) + _dt
	rec["acc"] = float(rec["acc"]) + _dt
	rec["acc2"] = float(rec["acc2"]) + _dt
	match str(rec["kind"]):
		"iron_spike":
			var n := rec["nodes"][0] as Node3D
			n.rotation.z += 0.05 * exp(-float(rec["t"]) * 5.0) * sin(_now * 70.0)   # 웅 하고 떤다
			if float(rec["acc"]) > (0.06 if _hi() else 0.16):
				rec["acc"] = 0.0
				var at: Vector3 = rec["at"]
				rune.fling(at + _flat() * _r(0.1, 0.6) + Vector3(0, _r(0.1, 1.4), 0), Vector3(_r(-0.4, 0.4), _r(0.8, 2.4), _r(-0.4, 0.4)), _r(0.025, 0.05), _r(0.4, 0.8), Color(1.0, 0.55, 0.2, 1.5), 0.0, 0.4, 0.05, 0.0, 0.25)
		"shock_net":
			_tick_net(rec, z)
		"dawn_beam":
			_tick_beam(rec, z)
		"molten_trail", "molten_pool":
			_tick_pool(rec, z)
		"chain_bind":
			rec["pos"] = _v3(z["pos"])
			if int(rec["light"]) >= 0:
				rune._lights[int(rec["light"])].position = _v3(z["pos"], 1.6)
			_tick_bind(rec, z)


func _off(rec: Dictionary) -> void:
	staff._light_out(int(rec["light"]), 0.3)
	if rec.has("light2"):
		staff._light_out(int(rec["light2"]), 0.3)
	for n: Node3D in rec["nodes"]:
		n.queue_free()
	for l: Dictionary in rec.get("letters", []):
		_drop_letter(l, Vector3(0, _r(1.0, 3.0), 0) if str(rec["kind"]) == "shock_net" else _flat() * 3.0, _r(0.25, 0.45))
	match str(rec["kind"]):
		"shock_net":   # 한 번 번쩍이고 끊어진다
			var c: Vector3 = rec["at"]
			for i in 6:
				var p := _stake_at(c, float(rec["r"]), i)
				_zap(p + Vector3(0, 1.2, 0), _stake_at(c, float(rec["r"]), i + 1) + Vector3(0, 1.2, 0), 0.5, 0.22, 1.3)
				rune.bolt_node(p + Vector3(0, 0.8, 0), 1.0)
				evo._rocks(p, 3, 4.0, VOLT, 0.4)
		"dawn_beam":
			var ray: Dictionary = rec["ray"]
			staff._fades.append({"node": ray["node"], "mats": ray["mats"], "t": 0.0, "life": 0.3, "rise": 0.0, "arr": ray["arr"]})
			if b._rig(0) != null:
				b._rig(0).hold_open = false
			for j in 5:
				rune._wait(0.1 + 0.08 * j, _vent.bind(1.3 - 0.16 * j))
		"molten_trail", "molten_pool":   # 검게 굳으며 갈라진다
			var s: Dictionary = rec["slab"]
			_slabs.append({"n": s["n"], "m": s["m"], "t": 0.0})
			if rec.has("l"):
				_drop_letter(rec["l"], Vector3.ZERO, 0.8)
		"chain_bind":
			_bind_off(rec, rec.get("pos", rec["at"]))


# ------------------------------------------------------------------ 매 프레임

## 지금 쓰는 기술의 준비 그림(쏘아 올림 · 떨어지는 포탄 · 과녁 · 문 · 달아오르는 포).
func _tick_prep() -> void:
	var pl := world.player
	var id := ""
	if pl.act == Player.Act.SKILL and str((pl.skills.get(pl.skill_key, {}) as Dictionary).get("weapon", "")) == "hvx":
		id = b._skill(pl.skill_key)
	if id != _art or pl.act_t < _t - 0.001:
		_art = id
		_was = -0.01
		_mark_off()
		_fall_off()
		_gates_off()
		_doom_off()
	else:
		_was = _t
	_t = pl.act_t
	match _art:
		"hambaknun":
			for i in UP_SHOTS.size():
				if _was < float(UP_SHOTS[i]) and _t >= float(UP_SHOTS[i]):
					_up(2.0 if i == UP_SHOTS.size() - 1 else 1.1)
			_fall_tick()
		"sswaegi":
			if _t < 1.0:
				_tick_mark()
			else:
				_mark_off()
		"bulbada":
			if _was < DOOM_SHOT and _t >= DOOM_SHOT:
				_up(3.0)
			_tick_doom()
		"kkochi":
			_tick_gates()
		"dwitgeoleum":
			if _t > 0.12 and _t < 0.82:   # 하늘로 이어지는 연기 꼬리
				var p := _pv() + Vector3(0, 0.7, 0)
				rune._puff(p + _flat() * 0.2, _r(0.7, 1.1), 0.9, 0.0, 0.35, 0.8, 0.4, 0.4)
				rune.fling(p, _flat() * _r(0.5, 2.0) + Vector3(0, _r(-4.0, -1.0), 0), _r(0.05, 0.12), _r(0.2, 0.4), Color(1.0, 0.5, 0.16, 1.4), 4.0, 1.0, 0.08, 0.0, 0.1, 0.6)
		"bulgama":
			if _t < 0.5:   # 백열로 달아오르는 포
				var a := b._muzzle(0)
				for i in 2:
					rune.fling(a + _flat() * 0.1, _flat() * _r(0.4, 1.6) + Vector3(0, _r(0.5, 3.0), 0), _r(0.04, 0.09), _r(0.2, 0.4), Color(1.0, 0.5 + 0.3 * _t, 0.14 + 0.3 * _t, 1.6), 5.0, 1.0, 0.06)
				if _was < 0.08 and _t >= 0.08:
					rune.light(a, FIRE_L, 6.0, 5.0, 0.42, 0.3)


func render(dt: float, on: bool) -> void:
	_now += dt
	_dt = dt
	_link_i = 0
	for s: Dictionary in _slabs.duplicate():
		s["t"] = float(s["t"]) + dt
		var u := float(s["t"]) / 1.8
		(s["m"] as ShaderMaterial).set_shader_parameter(&"cool", 0.75 + 0.25 * minf(u * 2.0, 1.0))
		(s["m"] as ShaderMaterial).set_shader_parameter(&"gain", 1.0 - smoothstep(0.4, 1.0, u))
		if u >= 1.0:
			(s["n"] as Node3D).queue_free()
			_slabs.erase(s)
	if not on:
		_links.visible_instance_count = 0
		return
	_tick_prep()
	_tick_shots()
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if not owns(z):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _on(z)
		_tick(_zones[id], z)
	for id: int in _zones.keys():
		if not seen.has(id):
			_off(_zones[id])
			_zones.erase(id)
	_links.visible_instance_count = _link_i


func busy() -> bool:
	return not _zones.is_empty() or not _shots.is_empty()


func clear_all() -> void:
	for id: int in _zones.keys():
		_off(_zones[id])
	_zones.clear()
	for id: int in _shots.keys():
		(_shots[id]["n"] as Node3D).queue_free()
		staff._light_out(int(_shots[id]["light"]), 0.1)
	_shots.clear()
	for s: Dictionary in _slabs:
		(s["n"] as Node3D).queue_free()
	_slabs.clear()
	_mark_off()
	_fall_off()
	_gates_off()
	_doom_off()
	_art = ""
	_links.visible_instance_count = 0
