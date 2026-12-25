class_name StaffFx
extends Node3D
## 점등사 기술의 모습(제 그림이 없어 꺼 두었던 것들): 빙결 파동 · 암흑 각인 · 태양의 창 · 만등 유성 · 문자 도약 · 태양탑
## · 만월 강림 · 살아 있는 문장 · 천 글자의 폭풍.
## 뇌전 각인은 RuneFx.sky_bolt·번개 깔린 땅이 그린다. 규칙은 건드리지 않고 사건과 장판·줄기의 지금 상태만 읽는다.
## 기술마다 주인공이 다르다: 얼음은 땅에서 솟고, 어둠은 빛을 삼키고, 태양의 창은 곧게 뻗고, 등불은 흩어져 날고, 도약은 자리에서 자리로 튀고, 탑은 서서 돈다.

const RAY: Shader = preload("res://src/view/shaders/fx_ray.gdshader")
const DUSK: Shader = preload("res://src/view/shaders/fx_dusk.gdshader")
const SHADE := Color(0.32, 0.22, 0.46)            ## 어둠의 테두리(보라 — 몸통은 검정)
const SUN := Color(1.0, 0.66, 0.26)
const SUN_L := Color(1.0, 0.76, 0.42)
const ICE_L := Color(0.55, 0.8, 1.0)
const MOON: Shader = preload("res://src/view/shaders/fx_moon.gdshader")
const MOON_L := Color(0.66, 0.8, 1.0)
const LOOKS := ["dusk", "sun_tower", "full_moon"]

var world: World
var player_view: ActorView
var rune: RuneFx
var form: FormFx
var quality := 1
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _tube: ArrayMesh
var _disc: PlaneMesh
var _zones: Dictionary = {}      ## 장판 id → 그리는 것
var _beam: Dictionary = {}       ## 태양의 창(한 번에 하나)
var _fades: Array[Dictionary] = []   ## 사그라지는 것 {node, mats, t, life}
var _orbs: Array[Dictionary] = []    ## 떠오른 등불 {n, at, t, go}
var _glass: ArrayMesh
var _rock: ArrayMesh
var _wall: ArrayMesh
var _stone: StandardMaterial3D
var _charge := 0.0


func setup(w: World, pv: ActorView, rf: RuneFx, ff: FormFx) -> void:
	world = w
	player_view = pv
	rune = rf
	form = ff
	_rng.seed = 733
	_tube = _tube_mesh()
	_disc = PlaneMesh.new()
	_disc.size = Vector2(2, 2)
	_glass = _lamp_mesh()
	_rock = BoomFx.rock_mesh()
	_wall = _wall_mesh()
	_stone = form._rock_mat.duplicate()
	_stone.uv1_scale = Vector3.ONE * 0.8


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _flat() -> Vector3:
	var a := _rng.randf() * TAU
	return Vector3(cos(a), 0, sin(a))


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## 옛 바닥 고리를 끄는 장판.
func owns(z: Dictionary) -> bool:
	return str(z["kind"]) in LOOKS or str(z.get("glyph", "")) == "shadow" or (str(z.get("glyph", "")) == "frost" and _skill(z["key"]) == "sareoreum")


func _skill(key: Variant) -> String:
	return str((world.player.skills.get(StringName(str(key)), {}) as Dictionary).get("id", ""))


## 곧은 대롱(반지름 1, 높이 1): 뿌리만 확 벌어진다.
static func _tube_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 29:
		var h := pow(float(j) / 28.0, 1.5)
		var rad := lerpf(0.12, 1.0, 1.0 - pow(1.0 - clampf(h / 0.16, 0.0, 1.0), 2.2)) * lerpf(1.0, 0.82, smoothstep(0.7, 1.0, h))
		for i in 41:
			var a := TAU * float(i) / 40.0
			st.set_uv(Vector2(float(i) / 40.0, h))
			st.set_normal(Vector3(cos(a), 0, sin(a)))
			st.add_vertex(Vector3(cos(a) * rad, h, sin(a) * rad))
	for j in 28:
		for i in 40:
			var b := j * 41 + i
			for k: int in [b, b + 1, b + 41, b + 1, b + 42, b + 41]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


## 작은 등불: 여섯 모 유리 배 + 검은 쇠 갓과 밑받침(꼭짓점 색 = 쇠 검정, 유리 흰색 → fx_lamp).
static func _lamp_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[-0.2, 0.05, 0.0], [-0.17, 0.11, 0.0], [-0.13, 0.1, 0.0], [-0.12, 0.1, 1.0], [0.02, 0.15, 1.0], [0.13, 0.09, 1.0], [0.14, 0.13, 0.0], [0.2, 0.06, 0.0], [0.29, 0.015, 0.0]]
	for j in rings.size() - 1:
		for i in 6:
			var a := TAU * i / 6.0
			var b := TAU * (i + 1) / 6.0
			var q: Array = rings[j]
			var w: Array = rings[j + 1]
			var hot: float = minf(q[2], w[2])
			for v: Array in [[a, q], [a, w], [b, w], [a, q], [b, w], [b, q]]:
				var g: Array = v[1]
				st.set_color(Color.WHITE if hot > 0.5 else Color.BLACK)
				st.add_vertex(Vector3(cos(v[0]) * float(g[1]), g[0], sin(v[0]) * float(g[1])))
	for i in 6:   # 유리 사이 쇠 살
		var a := TAU * i / 6.0
		var o := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-o.z, 0, o.x) * 0.016
		var p := [o * 0.108 + Vector3(0, -0.13, 0), o * 0.162 + Vector3(0, 0.02, 0), o * 0.1 + Vector3(0, 0.14, 0)]
		for j in 2:
			for v: Vector3 in [p[j] - t, p[j + 1] - t, p[j + 1] + t, p[j] - t, p[j + 1] + t, p[j] + t]:
				st.set_color(Color.BLACK)
				st.add_vertex(v)
	st.generate_normals()   # 없으면 갓이 빛을 엉뚱하게 받아 하얗게 뜬다
	return st.commit()


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> bool:
	match e["kind"]:
		&"ring_wave":
			if str(e["look"]) == "ice_wave":
				_ice_wave(e)
				return true
			if str(e["look"]) == "tower_pulse":
				_pulse(_v3(e["pos"]), float(e["r1"]), float(e["speed"]))
				return true
			if str(e["look"]).begins_with("letter_wave_"):
				_letter_wave(e)
				return true
		&"sentence_on":
			_sentence_on(e)
			return true
		&"sentence_end":
			_sentence_off(_v3(e["pos"]), float(e["r"]))
			return true
		&"letters_write":
			_letters_on(e)
			return true
		&"skill_strike":
			match str(e.get("look", "")):
				"ice_wave":
					return true
				"tower_rise":
					_tower_rise(_v3(e["center"]), float(e["radius"]))
					return true
			if str(e["shape"]) in ["beam", "lanterns", "hops", "sentence", "letters"]:
				return true
			if str(e["shape"]) == "zone" and _skill(e["key"]) in ["sareoreum", "geuneul", "deungdae", "boreumdal"]:
				return true
		&"beam_on":
			_beam_on(e)
			return true
		&"beam_off":
			_beam_off()
			return true
		&"glyph_hop":
			_hop(e)
			return true
		&"glyph_array":
			_hop_end(_v3(e["pos"]), float(e["r"]))
			return true
		&"lanterns_up":
			_lanterns(e)
			return true
		&"delayed_strike":
			match str(e.get("look", "")):
				"dark_pillar":
					_dark_pillar(_v3(e["center"]), float(e["radius"]))
					return true
				"moon_fall":
					_moon_hit(_v3(e["center"]), float(e["radius"]))
					return true
				"moon_pillar":
					_moon_pillar(_v3(e["center"]), float(e["radius"]))
					return true
				"letter_burst":
					_letter_burst(_v3(e["center"]), float(e["radius"]))
					return true
				"great_letter", "sky_letter":
					_great_hit(_v3(e["center"]), float(e["radius"]))
					return true
				"glyph_beam", "tower_echo":
					_ray(_v3(e["a"]), _v3(e["b"]), 0.8 if str(e["look"]) == "glyph_beam" else 1.0, 0.32)
					return true
		&"proj_hit":
			if str(e["style"]) == "lantern":
				_lamp_hit(_v3(e["pos"], 1.0), _v3(e["dir"]))
				return true
	return false


# ------------------------------------------------------------------ 빙결 파동

## 땅을 쓸어 올린 쪽으로 얼음이 줄지어 솟는다: 앞줄일수록 크고 앞으로 눕는다. 솟는 때 = 판정이 지나는 때.
func _ice_wave(e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var sk: Dictionary = world.player.skills.get(e["skey"], {})
	var ang := 70.0
	for p: Dictionary in sk.get("strikes", []):
		if str(p.get("look", "")) == "ice_wave":
			ang = float(p.get("angle", 70.0))
	var dir := world.player.skill_dir
	var fwd := _v3(dir).normalized()
	var half := deg_to_rad(ang) * 0.5
	var r1 := float(e["r1"])
	var spd := float(e["speed"])
	var wait := float(e.get("delay", 0.0))
	var row := 0
	var r := 1.6
	while r < r1:
		var u := r / r1
		var n := maxi(int(2.0 * half * r / (1.55 if quality > 0 else 2.6)), 2)
		for j in n:
			var a := lerpf(-half, half, (float(j) + 0.5 + _r(-0.3, 0.3)) / float(n))
			var d := fwd.rotated(Vector3.UP, a)
			var p := at + d * (r + _r(-0.4, 0.4))
			if world.nav != null and not world.nav.walkable(Vector2(p.x, p.z)):
				continue
			var mid := 1.0 - 0.45 * absf(a) / half
			var tall := lerpf(0.7, 2.5, u) * mid * _r(0.7, 1.15)
			rune.ice(p, tall, d * _r(0.35, 0.75), wait + (r - 1.0) / spd, 0.9 + 1.7 * (1.0 - u) * _r(0.2, 1.0) if row % 2 == 0 else 2.7)
		r += 1.35 if quality > 0 else 2.2
		row += 1
	for i in 7:   # 앞서 달리는 눈보라 가루: 물마루처럼 굴러 넘어간다
		var f := (float(i) + 0.5) / 7.0
		rune._wait(wait + f * (r1 - 1.0) / spd, _frost_front.bind(at, fwd, half, lerpf(1.6, r1, f)))
	for i in int(r1 * (4.0 if quality > 0 else 1.5)):   # 큰 얼음 사이 땅에 잔얼음이 서릿발처럼 깔린다
		var rr := r1 * sqrt(_r(0.03, 1.05))
		var dd := fwd.rotated(Vector3.UP, _r(-half, half) * 1.05)
		rune.ice(at + dd * rr, _r(0.18, 0.5), _flat() * _r(0.2, 1.1), wait + maxf(rr - 1.0, 0.0) / spd + 0.04, _r(1.6, 2.9), false)
	rune.light(at + fwd * 2.0 + Vector3(0, 1.4, 0), ICE_L, 6.0, 8.0, 0.35, 0.1)
	rune._wait(wait + 0.3, func() -> void: rune.light(at + fwd * r1 * 0.65 + Vector3(0, 1.6, 0), ICE_L, 6.0, 11.0, 0.7, 0.1))
	rune._shake(0.26)


func _frost_front(at: Vector3, fwd: Vector3, half: float, r: float) -> void:
	for j in int(3.0 + r * 1.1):
		var d := fwd.rotated(Vector3.UP, _r(-half, half))
		var p := at + d * r
		rune.sfx._impact.dust(p, 1, 0.4, 3.0, _r(1.0, 1.9), 0.42, d, 0.0)
		for i in 5 if quality > 0 else 2:
			rune.fling(p + Vector3(0, _r(0.1, 1.2), 0), d * _r(6.0, 15.0) + Vector3(0, _r(0.5, 4.5), 0), _r(0.025, 0.07), _r(0.25, 0.6), Color(0.7, 0.88, 1.0, 1.5), 10.0, 1.8, 0.07)
	rune._shake(0.08)


# ------------------------------------------------------------------ 암흑 각인

func _dusk_on(rec: Dictionary, z: Dictionary) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = _v3(z["pos"], 0.05)
	var m := form._mat(DUSK)
	m.set_shader_parameter(&"size", float(z["r"]) * 1.3)
	m.set_shader_parameter(&"grow", 0.0)
	var mi := form._mesh(n, _disc, m, 54.0)
	mi.scale = Vector3(float(z["r"]) * 1.3, 1.0, float(z["r"]) * 1.3)
	rec.merge({"node": n, "mats": [m]})


func _tick_dusk(rec: Dictionary, z: Dictionary, dt: float) -> void:
	var m: ShaderMaterial = rec["mats"][0]
	var t := float(rec["t"])
	var at := _v3(z["pos"])
	var r := float(z["r"])
	var small := str(z["kind"]) != "dusk"   # 다 꺼지고 남은 어둠의 문자
	m.set_shader_parameter(&"grow", smoothstep(0.0, 0.45, t) * (0.9 if small else 1.0))
	m.set_shader_parameter(&"pull", 0.25 if small else 0.5 + 0.9 * clampf(t / float(z["time"]), 0.0, 1.0))
	if small:
		return
	rune._gloom_t = maxf(rune._gloom_t, 0.25)
	rec["acc"] = float(rec["acc"]) + dt
	while float(rec["acc"]) > (0.012 if quality > 0 else 0.04):   # 둘레의 빛이 실이 되어 땅속으로 빨려 든다
		rec["acc"] = float(rec["acc"]) - (0.012 if quality > 0 else 0.04)
		var o := _flat()
		var far := r * _r(1.0, 1.7)
		var life := _r(0.32, 0.5)
		var from := at + o * far + Vector3(0, _r(0.3, 2.6), 0)
		var side := Vector3(-o.z, 0, o.x)
		rune.fling(from, (at + side * r * 0.25 - from) / life, _r(0.02, 0.05), life, Color(1.0, 0.8, 0.5, 1.4) if _rng.randf() < 0.45 else Color(0.5, 0.36, 0.7, 1.1), 0.0, 0.0, 0.13)
	if fposmod(t, 0.2) < dt:   # 안에 든 적은 어둠에 눌린다
		rune.burn_bodies(at, r, 0.35, SHADE)


## 빛이 다 사라진 순간: 한 점으로 오므라들었다가 검은 기둥이 치솟는다.
func _dark_pillar(at: Vector3, r: float) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var mats: Array = []
	if rune.solid():   # 땅속에서 솟는 황혼빛 불기둥
		rune.volume(RuneFx.Vol.BURST, at, _flat(), Vector3(r * 0.9, r * 1.5, r * 0.9), 1.05, 0.3, 3.0 + 1.7)
	for k in 0 if rune.solid() else 5:
		var m := form._flame([1.5, -1.1, 0.9, 0.7, 1.2][k], [0.8, -0.6, 0.6, 0.5, 0.9][k], [2.6, 2.3, 2.0, 1.7, 2.9][k], [-0.3, -0.24, -0.14, -0.04, 0.12][k], [1.0, 1.0, 2.0, 2.0, 2.0][k], 0.1, 0.24)
		m.set_shader_parameter(&"tint", Vector3(SHADE.r, SHADE.g, SHADE.b))
		m.set_shader_parameter(&"ink", [1.0, 1.0, 1.0, 1.0, 0.75][k])
		m.set_shader_parameter(&"heat", 0.7)
		m.set_shader_parameter(&"tear", 0.3)
		var w: float = r * [0.26, 0.38, 0.52, 0.72, 0.8][k]
		var mi := form._mesh(n, _tube if k < 2 else form._funnel, m, 44.0 + k)
		mi.scale = Vector3(w, r * [1.35, 1.2, 1.0, 0.7, 0.8][k], w)
		mats.append(m)
	_fades.append({"node": n, "mats": mats, "t": 0.0, "life": 1.05, "rise": 0.14})
	rune.boom.vein(at, r * 1.05, SHADE, 0.12, 2.6, 1.1, 1.5)
	if not rune.solid():
		rune.boom.shell(at, r * 0.7, SHADE, 0.42, 0.16, 0.75, 0.55, 1.4, 0.7, 0.9)
	for i in int(16.0 if quality > 0 else 6.0):
		var o := _flat()
		rune.boom.chunk(at + o * r * _r(0.1, 0.5), o * _r(1.0, 4.5) + Vector3(0, _r(6.0, 13.0), 0), _r(0.1, 0.38), _r(1.5, 2.6), SHADE, 0.7)
	for i in 5:   # 삼켰던 빛이 갈라진 틈으로 한꺼번에 새어 나온다
		var o2 := _flat()
		for j in 2:
			rune.fling(at + o2 * r * 0.3 + Vector3(0, 0.3 + 0.12 * j, 0), (o2 + Vector3(0, _r(0.4, 1.0), 0)) * _r(13.0, 19.0), _r(0.04, 0.09), _r(0.2, 0.36), Color(1.0, 0.6, 0.34, 1.3), 6.0, 1.2, 0.07)
	rune.burn_bodies(at, r, 0.9, SHADE)
	rune.light(at + Vector3(0, 2.0, 0), Color(0.62, 0.45, 1.0), 3.0, r * 2.2 + 4.0, 0.5, 0.15)
	rune.sfx._impact.dust(at, 8, r * 0.5, 4.0, 1.8, 0.5, Vector3.ZERO, 0.0)
	rune._shake(0.45)


# ------------------------------------------------------------------ 빛 줄기(태양의 창 · 탑의 빛)

## 곧게 뻗는 빛: 하얗게 단 심 · 금빛 몸 · 뜯기는 불길 · 넓게 번진 볕. 실 가닥이 아니라 속이 찬 빛(fx_ray).
func _make_ray(k := 1.0) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var mats: Array = []
	var arr: Array = []
	for i in 4:
		var m := form._mat(RAY)
		m.set_shader_parameter(&"seed", _rng.randf() * 9.0)
		m.set_shader_parameter(&"flow", [9.0, 7.0, 6.0, 3.0][i])
		m.set_shader_parameter(&"rag", [0.5, 0.8, 1.0, 0.6][i])
		m.set_shader_parameter(&"tint", Vector3(1.0, [0.74, 0.56, 0.38, 0.4][i], [0.42, 0.2, 0.09, 0.12][i]))
		m.set_shader_parameter(&"heat", [0.95, 0.85, 0.75, 0.12][i])
		arr.append(form._mesh(n, _tube, m, 46.0 - i))
		mats.append(m)
	return {"node": n, "mats": mats, "arr": arr, "t": 0.0, "acc": 0.0, "acc2": 0.0, "k": k}


## from에서 to로 놓는다. w = 반너비.
func _place_ray(ray: Dictionary, from: Vector3, to: Vector3, w: float) -> void:
	var d := to - from
	var len := d.length()
	if len < 0.05:
		return
	var up := d / len
	var sx := up.cross(Vector3.UP).normalized()
	(ray["node"] as Node3D).global_transform = Transform3D(Basis(sx, up, sx.cross(up)), from)
	for i in 4:
		var u: float = [0.3, 0.7, 1.15, 1.8][i] * w
		(ray["arr"][i] as Node3D).scale = Vector3(u, len * [1.0, 0.98, 0.94, 0.86][i], u * 0.62)
	for m: ShaderMaterial in ray["mats"]:
		m.set_shader_parameter(&"clock", _now)


func _ray(a: Vector3, b: Vector3, w: float, life: float) -> void:
	var ray := _make_ray()
	_place_ray(ray, a + Vector3(0, 0.9, 0), b + Vector3(0, 0.6, 0), w)
	_fades.append({"node": ray["node"], "mats": ray["mats"], "t": 0.0, "life": life, "rise": 0.05})
	rune.light(a.lerp(b, 0.4) + Vector3(0, 1.4, 0), SUN_L, 6.0, a.distance_to(b) * 0.7 + 3.0, life)


func _beam_on(e: Dictionary) -> void:
	_beam_off()
	var rays: Array = []
	for i in maxi(int(e["n"]), 1):
		rays.append(_make_ray())
	_beam = {"rays": rays, "id": int(e["id"]), "t": 0.0, "acc": 0.0, "acc2": 0.0, "w": float(e["width"]) * 0.5,
		"l0": rune.light(_v3(e["pos"], 1.4), SUN_L, 11.0, 12.0, 99.0, 0.12), "l1": rune.light(_v3(e["pos"], 1.4), SUN_L, 8.0, 12.0, 99.0, 0.2)}
	var at := _v3(e["pos"])
	var d := _v3(e["dir"]).normalized()
	rune.boom.shell(at + d * 1.2 + Vector3(0, 0.5, 0), 1.4, SUN, 0.26, 0.1, 0.7, 1.0, 1.7, 0.0, 0.0, d, 0.6)
	rune._shake(0.4)


func _tick_beam(dt: float) -> void:
	if _beam.is_empty():
		return
	var bm: Dictionary = {}
	for b: Dictionary in world.combat.staff.beams:
		if int(b["id"]) == int(_beam["id"]):
			bm = b
	if bm.is_empty():
		_beam_off()
		return
	_beam["t"] = float(_beam["t"]) + dt
	var open := smoothstep(0.0, 0.1, float(_beam["t"]))
	var lines := world.combat.staff.beam_lines(bm)
	for j in mini(lines.size(), (_beam["rays"] as Array).size()):
		var d := _v3(lines[j][2]).normalized()
		var tip := _v3(lines[j][0], 1.15) + d * 0.5
		var wp := player_view.model.weapon if player_view.model != null else null
		if wp != null and wp.is_inside_tree():
			var w3 := wp.global_transform * Vector3(0, 0.55, 0)
			if w3.distance_to(tip) < 1.6:
				tip = tip.lerp(w3, 0.6)
		var to := _v3(lines[j][1], 0.9)

		var ray: Dictionary = _beam["rays"][j]
		_place_ray(ray, tip, tip + (to - tip) * open, float(_beam["w"]) * (0.92 + 0.08 * sin(_now * 31.0)))
		if j == 0:
			for li: Array in [["l0", 0.18], ["l1", 0.68]]:
				if int(_beam[li[0]]) >= 0:
					rune._lights[int(_beam[li[0]])].position = tip.lerp(to, li[1]) + Vector3(0, 0.7, 0)
		var side := d.cross(Vector3.UP)
		_beam["acc"] = float(_beam["acc"]) + dt
		while float(_beam["acc"]) > (0.006 if quality > 0 else 0.03):   # 줄기를 따라 떨어져 나가 뒤로 휘날리는 불티
			_beam["acc"] = float(_beam["acc"]) - (0.006 if quality > 0 else 0.03)
			var s := 1.0 if _rng.randf() < 0.5 else -1.0
			var p := tip.lerp(to, _rng.randf()) + side * s * float(_beam["w"]) * _r(0.4, 0.95) + Vector3(0, _r(-0.6, 0.6), 0)
			rune.fling(p, d * _r(10.0, 24.0) + side * s * _r(0.5, 5.0) + Vector3(0, _r(-0.5, 3.5), 0), _r(0.03, 0.1), _r(0.18, 0.42), Color(1.0, 0.68, 0.28, 2.0), 5.0, 1.2, 0.09, 0.0, 0.04, 0.6)
		_beam["acc2"] = float(_beam["acc2"]) + dt
		if float(_beam["acc2"]) > 0.11:   # 땅이 줄기를 따라 타 들어간다
			_beam["acc2"] = 0.0
			var u := _rng.randf()
			var g := _v3(lines[j][0]).lerp(_v3(lines[j][1]), u)
			rune.mark("scorch", g, _r(1.2, 1.9), 2.6, Color(1.0, 0.42, 0.1), 2.0)
			rune.sfx._impact.dust(g + side * _r(-1.5, 1.5), 1, 0.5, 2.5, 1.4, 0.35, d, 0.5)
			rune.boom.chunk(g, d * _r(2.0, 6.0) + side * _r(-3.0, 3.0) + Vector3(0, _r(3.0, 7.0), 0), _r(0.06, 0.18), 1.4, SUN, 1.0)
			for f: float in [0.12, 0.36, 0.6, 0.86]:
				rune.burn_bodies(_v3(lines[j][0]).lerp(_v3(lines[j][1]), f), float(_beam["w"]) * 1.25, 0.8, SUN)
			rune._shake(0.12)


func _beam_off() -> void:
	if _beam.is_empty():
		return
	for ray: Dictionary in _beam["rays"]:
		_fades.append({"node": ray["node"], "mats": ray["mats"], "t": 0.0, "life": 0.35, "rise": 0.0, "arr": ray["arr"]})
	for k: String in ["l0", "l1"]:
		_light_out(int(_beam[k]), 0.35)
	_beam = {}


func _light_out(i: int, life: float) -> void:
	if i >= 0:
		rune._light_d[i]["life"] = float(rune._light_d[i]["t"]) + life


## 줄기가 터지기 전: 흩어진 빛이 지팡이 끝으로 모여든다.
func _tick_charge(dt: float) -> void:
	var pl := world.player
	if pl.act != Player.Act.SKILL or _skill(pl.skill_key) != "haetgwi" or pl.act_t > 0.8 or player_view.model == null:
		_charge = 0.0
		return
	var wp := player_view.model.weapon
	var tip := wp.global_transform * Vector3(0, 0.55, 0) if wp != null and wp.is_inside_tree() else player_view.position + Vector3(0, 1.5, 0)
	var u := clampf(pl.act_t / 0.8, 0.0, 1.0)
	_charge += dt
	while _charge > lerpf(0.03, 0.007, u):
		_charge -= lerpf(0.03, 0.007, u)
		var o := Vector3(_r(-1, 1), _r(-0.5, 1), _r(-1, 1)).normalized() * _r(1.4, 3.4)
		var life := _r(0.16, 0.3)
		rune.fling(tip + o, -o / life, _r(0.025, 0.06), life, Color(1.0, 0.75, 0.38, 1.0 + 1.6 * u), 0.0, 0.0, 0.1)
	if fposmod(pl.act_t, 0.07) < dt:
		rune.light(tip, SUN_L, 1.0 + 6.0 * u * u, 4.0 + 4.0 * u, 0.12)


# ------------------------------------------------------------------ 만등 유성

## 몸이 빛으로 풀려 흐르는 동안: 몸 자리에서 나란한 금빛 가닥이 뒤로 길게 끌리고 등불 불씨가 흩어진다.
func _tick_flow(dt: float) -> void:
	var pl := world.player
	if pl.act != Player.Act.SKILL or _skill(pl.skill_key) != "bandi":
		_flow_at = Vector3.INF
		return
	var at := player_view.position
	var v := (at - _flow_at) / maxf(dt, 0.001) if _flow_at != Vector3.INF else Vector3.ZERO
	_flow_at = at
	if v.length() < 3.0 or v.length() > 80.0:
		return
	var d := v.normalized()
	var side := d.cross(Vector3.UP)
	_flow_acc += dt
	while _flow_acc > (0.004 if quality > 0 else 0.015):
		_flow_acc -= 0.004 if quality > 0 else 0.015
		var o := side * _r(-0.42, 0.42) + Vector3(0, _r(0.15, 1.75), 0)
		rune.fling(at + o - d * _r(0.0, 0.6), d * _r(1.0, 5.0) + side * _r(-0.8, 0.8) + Vector3(0, _r(-0.2, 1.6), 0), _r(0.03, 0.12), _r(0.25, 0.6), Color(1.0, 0.64, 0.26, 1.9), -1.0, 2.0, 0.22, 0.0, 0.12, 0.6)
	if fposmod(_now, 0.08) < dt:
		rune.light(at + Vector3(0, 1.2, 0), SUN_L, 5.0, 6.0, 0.4)


var _flow_at := Vector3.INF
var _flow_acc := 0.0


func _lanterns(e: Dictionary) -> void:
	var i := 0
	for p: Vector2 in e["pts"]:
		var mi := form._mesh(self, _glass, _lamp_mat(), 0.0)
		mi.position = _v3(p, 0.1)
		mi.scale = Vector3.ONE * 0.01
		_orbs.append({"n": mi, "at": _v3(p), "t": -0.012 * i, "go": float(e["delay"]) + (0.02 * i if not bool(e["merge"]) else 0.0), "h": _r(1.0, 1.9), "big": 4.0 if bool(e["merge"]) else _r(1.5, 2.0)})
		for j in 4:
			rune.fling(_v3(p, 0.1), _flat() * _r(0.3, 1.4) + Vector3(0, _r(2.0, 5.0), 0), _r(0.03, 0.06), _r(0.3, 0.6), Color(1.0, 0.62, 0.24, 1.8), 3.0, 1.0, 0.08, 0.012 * i)
		i += 1
	var pts: Array = e["pts"]
	for f: float in [0.15, 0.5, 0.85]:   # 길 전체가 등불빛에 밝아진다
		rune.light(_v3(pts[int(f * (pts.size() - 1))], 1.3), SUN_L, 3.4, 5.5, float(e["delay"]) + 0.5, 0.15)


var _lm: ShaderMaterial

func _lamp_mat() -> Material:
	if _lm == null:
		_lm = ShaderMaterial.new()
		_lm.shader = preload("res://src/view/shaders/fx_lamp.gdshader")
		_lm.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	return _lm


func _tick_orbs(dt: float) -> void:
	if _lm != null:
		_lm.set_shader_parameter(&"clock", _now)
	var i := 0
	while i < _orbs.size():
		var o := _orbs[i]
		o["t"] = float(o["t"]) + dt
		var t := float(o["t"])
		if t >= float(o["go"]):
			var p: Vector3 = (o["n"] as Node3D).position
			for j in 3:
				rune.fling(p, _flat() * _r(1.0, 3.0) + Vector3(0, _r(0.0, 2.0), 0), 0.05, 0.25, Color(1.0, 0.7, 0.3, 2.0), 4.0, 1.0, 0.07)
			(o["n"] as Node3D).queue_free()
			_orbs.remove_at(i)
			continue
		i += 1
		var g := smoothstep(0.0, 0.16, t)
		var n := o["n"] as MeshInstance3D
		n.position = (o["at"] as Vector3) + Vector3(sin(t * 5.0 + i) * 0.08, 0.1 + float(o["h"]) * (1.0 - pow(1.0 - clampf(t / 0.38, 0.0, 1.0), 2.5)), 0)
		n.scale = Vector3.ONE * maxf(g, 0.01) * float(o["big"])
		n.rotation.y = t * 2.0 + i


func _lamp_hit(at: Vector3, d: Vector3) -> void:
	if _rng.randf() < 0.45:
		rune.boom.shell(at - Vector3(0, 0.5, 0) + _flat() * 0.2, _r(0.5, 0.75), SUN, 0.24, 0.09, 0.6, 1.0, 1.4, 0.0, 0.1, d.normalized(), 0.6)
	for j in 6:
		rune.fling(at, (d.normalized() + _flat() * 0.7 + Vector3(0, _r(0.0, 0.8), 0)) * _r(4.0, 10.0), _r(0.03, 0.08), _r(0.18, 0.4), Color(1.0, 0.62, 0.22, 2.1), 9.0, 1.4, 0.08, 0.0, 0.0, 0.6)
	rune.burn_bodies(Vector3(at.x, 0, at.z), 0.6, 0.7, SUN)
	if _rng.randf() < 0.4:
		rune.light(at, SUN_L, 4.0, 4.5, 0.22)


# ------------------------------------------------------------------ 문자 도약

## 몸이 빛이 되어 튄다: 떠난 자리와 닿은 자리를 잇는 나란한 빛 가닥 + 닿은 문자의 성질대로 터짐.
func _hop(e: Dictionary) -> void:
	var a := _v3(e["from"], 1.0)
	var b := _v3(e["to"], 1.0)
	var r := float(e["radius"])
	var c := {"frost": ICE_L, "ember": SUN, "shadow": SHADE}.get(str(e["glyph"]), RuneFx.VOLT) as Color
	var d := (b - a).normalized() if a.distance_to(b) > 0.3 else Vector3.RIGHT
	var side := d.cross(Vector3.UP)
	var len := a.distance_to(b)
	for i in 16 if quality > 0 else 7:
		var off := side * _r(-0.45, 0.45) + Vector3(0, _r(-0.8, 0.8), 0)
		var life := _r(0.2, 0.36)
		rune.fling(a + off + d * len * _r(0.0, 0.5), d * len * 0.5 / life, _r(0.03, 0.11), life, Color(lerpf(c.r, 1.0, 0.45), lerpf(c.g, 1.0, 0.45), lerpf(c.b, 1.0, 0.45), 2.2), 0.0, 1.0, 0.16)
	var at := _v3(e["to"])
	match str(e["glyph"]):
		"frost":
			for i in 11:
				var o := Vector3(cos(TAU * i / 11.0), 0, sin(TAU * i / 11.0))
				rune.ice(at + o * r * _r(0.35, 0.8), _r(0.9, 1.8), o * _r(0.4, 0.8), _r(0.0, 0.08), _r(0.7, 1.2))
			rune.boom.shell(at, r * 0.7, ICE_L, 0.3, 0.12, 0.8, 0.45, 1.8, 0.7, 0.2)
			rune.light(at + Vector3(0, 1.3, 0), ICE_L, 7.0, r * 2.0 + 3.0, 0.4)
		"ember":
			rune.blast(at, r * 0.62, 1.1)
		"shadow":
			rune.boom.shell(at, r * 0.75, SHADE, 0.36, 0.14, 0.9, 0.7, 1.5, 0.8, 0.9)
			rune.boom.vein(at, r, SHADE, 0.1, 2.0, 0.9, 2.0)
			rune.light(at + Vector3(0, 1.3, 0), Color(0.62, 0.45, 1.0), 2.4, r * 2.0 + 3.0, 0.4)
		_:
			rune.sky_bolt(at, r * 0.55, 0.7)
	for i in 8:
		var o3 := _flat()
		rune.boom.chunk(at + o3 * r * 0.25, o3 * _r(1.5, 4.0) + Vector3(0, _r(3.0, 7.0), 0), _r(0.07, 0.2), 1.6, c, 0.7)
	rune._shake(0.2)


func _hop_end(at: Vector3, r: float) -> void:
	rune.boom.vein(at, r, SUN, 0.16, 3.0, 1.1, 1.3)
	rune.boom.shell(at, r * 0.72, SUN, 0.42, 0.2, 1.0, 0.45, 1.4, 1.0, 0.3)
	rune.burn_bodies(at, r, 1.0, SUN)
	rune.light(at + Vector3(0, 2.0, 0), SUN_L, 11.0, r * 2.4 + 5.0, 0.55)
	rune._shake(0.4)


# ------------------------------------------------------------------ 태양탑

func _tower_rise(at: Vector3, r: float) -> void:
	rune.boom.vein(at, r * 1.5, SUN, 0.16, 5.0, 1.0, 0.7)
	rune.boom.shell(at, r * 0.85, SUN, 0.34, 0.14, 0.55, 0.6, 1.4, 0.9, 0.4)
	for i in 20 if quality > 0 else 8:
		var o := _flat()
		rune.boom.chunk(at + o * r * _r(0.15, 0.5), o * _r(1.5, 5.0) + Vector3(0, _r(4.0, 10.0), 0), _r(0.08, 0.34), _r(1.4, 2.4), SUN, 0.8)
	rune.sfx._impact.dust(at, 10, r * 0.6, 4.0, 2.0, 0.55, Vector3.ZERO, 0.4)
	rune.light(at + Vector3(0, 1.8, 0), SUN_L, 9.0, 12.0, 0.5)
	rune._shake(0.42)


## 갈라진 검은 돌 네 조각이 해 조각 하나를 물고 선다. 틈마다 속불이 샌다.
func _tower_on(rec: Dictionary, z: Dictionary) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = _v3(z["pos"])
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var mi := form._mesh(n, form.crag(), _stone, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var o := Vector3(cos(a), 0, sin(a))
		var h: float = [3.7, 2.9, 3.3, 2.5, 3.0][k]
		mi.basis = Basis(Quaternion(Vector3.UP, (Vector3.UP + o * 0.13).normalized())) * Basis(Vector3.UP, a * 2.0) * Basis.from_scale(Vector3(2.0, h, 2.0))
		mi.position = o * 0.42
	var cm := form._mat(FormFx.LAVA)
	cm.set_shader_parameter(&"band", 0.0)
	var cy := CylinderMesh.new()
	cy.top_radius = 0.16
	cy.bottom_radius = 0.36
	cy.height = 3.0
	var core := form._mesh(n, cy, cm, 0.0)
	core.position.y = 1.4
	var sp := SphereMesh.new()
	sp.radius = 0.42
	sp.height = 0.84
	var sun := form._mesh(n, sp, cm, 0.0)
	sun.position.y = 3.5
	var fm := form._flame(0.9, 0.7, 1.2, 0.02, 2.0, 0.06, 0.25)
	fm.set_shader_parameter(&"tint", Vector3(1.0, 0.6, 0.22))
	var fl := form._mesh(n, form._tail, fm, 42.0)
	fl.scale = Vector3(0.62, 1.7, 0.62)
	fl.position.y = 3.05
	if rune.solid():   # 꼭대기의 해: 실타래 같은 불 껍질 대신 껍질 틈으로 속불이 새는 덩어리
		sun.visible = false
		fl.visible = false
		rec["vol"] = rune.volume(RuneFx.Vol.METEOR, _v3(z["pos"], 2.7), Vector3.RIGHT, Vector3(1.05, 2.9, 1.05), 1.0, 1.0, 0.5, 0.0, 0.0, true)
	rec.merge({"node": n, "mats": [cm, fm], "sun": sun, "rays": [], "light": rune.light(_v3(z["pos"], 3.6), SUN_L, 5.0, float(z["r"]) + 5.0, 99.0, 0.12)})
	var sw: Dictionary = (z.get("staff", {}) as Dictionary).get("sweep", {})
	for i in maxi(int(sw.get("n", 1)), 1) if not sw.is_empty() else 0:
		(rec["rays"] as Array).append(_make_ray())


func _tick_tower(rec: Dictionary, z: Dictionary, dt: float) -> void:
	var t := float(rec["t"])
	var n := rec["node"] as Node3D
	var up := 1.0 - pow(1.0 - clampf(t / 0.22, 0.0, 1.0), 3.0)
	var sink := clampf(float(z["left"]) / 0.4, 0.0, 1.0)
	var at := _v3(z["pos"])
	n.position = at + Vector3(0, -3.9 * (1.0 - up * sink), 0)
	rune.vol_move(int(rec.get("vol", -1)), n.position + Vector3(0, 2.7, 0))
	var top := at + Vector3(0, 3.5, 0)
	var sw: Dictionary = (z.get("staff", {}) as Dictionary).get("sweep", {})
	var rays: Array = rec["rays"]
	for j in rays.size():
		var a := float(z.get("sw_a", 0.0)) + TAU * float(j) / float(rays.size())
		var d := Vector3(cos(a), 0, sin(a))
		var end := at + d * float(sw["length"]) + Vector3(0, 0.25, 0)
		_place_ray(rays[j], top, top.lerp(end, smoothstep(0.2, 0.4, t) * sink), float(sw["width"]) * 0.46)
		rec["acc"] = float(rec["acc"]) + dt
		while float(rec["acc"]) > 0.03:   # 빛이 쓸고 가는 땅에서 불티가 인다
			rec["acc"] = float(rec["acc"]) - 0.03
			var g := at + d * float(sw["length"]) * _r(0.55, 1.0)
			rune.fling(g, Vector3(-d.z, 0, d.x) * _r(-2.0, 2.0) + Vector3(0, _r(1.5, 5.0), 0), _r(0.03, 0.09), _r(0.3, 0.7), Color(1.0, 0.6, 0.22, 1.9), 6.0, 0.8, 0.08, 0.0, 0.1, 0.6)
		if at.distance_to(rec.get("mk", Vector3.INF)) > 0.0 and (rec.get("mk", Vector3.INF) as Vector3).distance_to(end) > 1.6:
			rec["mk"] = end
			rune.mark("scorch", at + d * float(sw["length"]) * 0.82, 1.3, 1.6, Color(1.0, 0.4, 0.1), 2.0)


func _pulse(at: Vector3, r: float, spd: float) -> void:
	for i in 26 if quality > 0 else 12:
		var d := Vector3(cos(TAU * i / 26.0), 0, sin(TAU * i / 26.0))
		for j in 2:
			rune.fling(at + d + Vector3(0, 0.3 + 0.3 * j, 0), d * spd * _r(0.85, 1.05), _r(0.05, 0.1), r / spd, Color(1.0, 0.68, 0.3, 1.9), 0.0, 0.0, 0.1)
	rune.light(at + Vector3(0, 2.0, 0), SUN_L, 6.0, r + 5.0, 0.4)


# ------------------------------------------------------------------ 글자(살아 있는 문장 · 천 글자의 폭풍)

var _script: Array[Dictionary] = []   ## 땅에 쓴 글자 {n, m, at, t, t0, on}
var _words: Array[Dictionary] = []    ## 문장을 이루는 글자 {n, m, big}
var _said: Dictionary = {}            ## 떠 있는 문장


func _letter(i: int, c := Color(1.0, 0.42, 0.1)) -> Dictionary:
	var m := form._mat(GlyphKit.SHADER)
	m.set_shader_parameter(&"tint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter(&"rock", GroundImpact.ROCK_ALB)
	var mi := form._mesh(self, GlyphKit.mesh(i), m, 0.0)
	mi.extra_cull_margin = 2.0   # 셰이더가 눕히므로 상자가 어긋난다
	return {"n": mi, "m": m}


## 화면을 보고 선 글자의 기울기(누운 글자의 위쪽이 화면 위로).
func _facing(lean := 0.0) -> Basis:
	var cam := get_viewport().get_camera_3d()
	var b := cam.global_basis if cam != null else Basis()
	return Basis(b.x, b.z, -b.y).rotated(b.z, lean)


func _sentence_on(e: Dictionary) -> void:
	_sentence_drop()
	_said = {"id": int(e["id"]), "t": 0.0, "acc": 0.0, "seed": _rng.randi() % 8, "l": rune.light(player_view.position + Vector3(0, 2.0, 0), SUN_L, 6.0, float(e["r"]) + 6.0, 99.0, 0.14)}
	var at := player_view.position
	for i in 26 if quality > 0 else 10:   # 땅에 있던 글자가 뜯겨 올라온다
		var o := _flat() * _r(0.8, float(e["r"]) * 1.2)
		rune.boom.chunk(at + o, Vector3(0, _r(3.0, 7.0), 0) - o * 0.4, _r(0.05, 0.16), 1.5, SUN, 1.0, _r(0.0, 0.2))
		rune.fling(at + o, Vector3(0, _r(3.0, 9.0), 0) - o * _r(0.2, 1.2), _r(0.04, 0.09), _r(0.3, 0.6), Color(1.0, 0.6, 0.22, 2.0), 3.0, 1.0, 0.1, _r(0.0, 0.2))
	rune._shake(0.18)


func _sentence_drop() -> void:
	if _said.is_empty():
		return
	_light_out(int(_said["l"]), 0.3)
	_said = {}


## 큰 글자는 판정 자리에, 작은 글자는 그 사이를 줄지어 흐른다: 한 줄의 글이 몸을 감고 도는 모습.
func _tick_sentence(dt: float) -> void:
	if _said.is_empty():
		return
	var sn: Dictionary = {}
	for x: Dictionary in world.combat.staff.sentences:
		if int(x["id"]) == int(_said["id"]):
			sn = x
	if sn.is_empty():
		return
	_said["t"] = float(_said["t"]) + dt
	var t := float(_said["t"])
	var up := 1.0 - pow(1.0 - clampf(t / 0.4, 0.0, 1.0), 3.0)
	var last := smoothstep(0.35, 0.0, float(sn["left"]))   # 끝나기 앞서 몸 쪽으로 조여든다
	var c := player_view.position
	var shift := c - _v3(world.player.pos)
	var pts := world.combat.staff.sentence_points(sn)
	var n := pts.size()
	var per := 4 if quality > 0 else 2
	while _words.size() < n * (per + 1):
		_words.append(_letter(_words.size() * 3 + int(_said["seed"])))
	var spots: Array[Vector3] = []
	for j in n:
		var q := _v3(pts[j]) + shift
		spots.append(c + (q - c) * lerpf(0.4, 1.0, up) * (1.0 - 0.75 * last))
	var base := _facing()
	for i in _words.size():
		var w := _words[i]
		var nd := w["n"] as Node3D
		if i >= n * (per + 1):
			nd.visible = false
			continue
		var j := int(i / float(per + 1))
		var f := float(i % (per + 1))
		var big := f < 0.5
		var u := 0.0 if big else (f - 0.5 + fposmod(t * 1.1, 1.0)) / float(per)
		var a := spots[j]
		var b := spots[(j + 1) % n]
		var mid := a.lerp(b, u) - c
		mid.y = 0.0
		var chord := lerpf((a - c).length(), (b - c).length(), smoothstep(0.0, 1.0, u))   # 줄은 몸을 돌아 휘어 간다
		if mid.length() > 0.1:
			mid = mid.normalized() * lerpf(mid.length(), chord, 0.75)
		var y := 1.35 + 0.55 * sin(t * 2.6 + float(j) * 2.1 + u * 3.0) + 0.7 * last
		var p := c + mid + Vector3(0, lerpf(0.1, y, up), 0)
		var k := (0.78 if big else 0.27) * lerpf(0.2, 1.0, up)
		nd.visible = true
		nd.transform = Transform3D(base.rotated(Vector3.UP, 0.35 * sin(t * 3.0 + i)) * Basis.from_scale(Vector3(k, k * (1.4 if big else 1.0), k)), p)
		var m: ShaderMaterial = w["m"]
		m.set_shader_parameter(&"clock", _now + i)
		m.set_shader_parameter(&"heat", (1.0 if big else 0.8) + 1.6 * last)
		m.set_shader_parameter(&"grow", clampf((t - 0.02 * f) / 0.3, 0.0, 1.0))
	_said["acc"] = float(_said["acc"]) + dt
	while float(_said["acc"]) > (0.007 if quality > 0 else 0.025):   # 글자가 지나간 자리에 남는 금빛 가닥
		_said["acc"] = float(_said["acc"]) - (0.007 if quality > 0 else 0.025)
		var g := _words[_rng.randi() % (n * (per + 1))]["n"] as Node3D
		var o := g.position - c
		var tang := Vector3(-o.z, 0, o.x) * float(sn["w"])
		rune.fling(g.position + Vector3(0, _r(-0.35, 0.35), 0), tang * _r(0.35, 0.85) + Vector3(0, _r(-0.6, 0.8), 0), _r(0.02, 0.05), _r(0.2, 0.5), Color(1.0, 0.4, 0.1, 1.2), 0.0, 1.2, 0.08, 0.0, 0.05, 0.6)
	if int(_said["l"]) >= 0:
		rune._lights[int(_said["l"])].position = c + Vector3(0, 2.2, 0)
	if fposmod(t, 0.22) < dt:
		for s in spots:
			rune.burn_bodies(Vector3(s.x, 0, s.z), 1.2, 0.5, SUN)


## 마침표: 조여든 글이 한꺼번에 흩어져 날아간다.
func _sentence_off(at: Vector3, r: float) -> void:
	for w: Dictionary in _words:
		var nd := w["n"] as Node3D
		var o := nd.position - at
		o.y = 0.0
		o = o.normalized() if o.length() > 0.05 else _flat()
		_fades.append({"node": nd, "mats": [w["m"]], "t": 0.0, "life": _r(0.45, 0.75), "rise": 0.0, "v": o * _r(6.0, 13.0) + Vector3(0, _r(1.0, 4.0), 0), "spin": _r(-5.0, 5.0)})
	_words.clear()
	_sentence_drop()
	rune.boom.vein(at, r, SUN, 0.14, 2.6, 1.0, 1.4)
	rune.boom.shell(at, r * 0.62, SUN, 0.4, 0.17, 1.0, 0.55, 1.5, 0.8, 0.3)
	for i in 36 if quality > 0 else 14:
		var o := _flat()
		rune.fling(at + o * 0.6 + Vector3(0, _r(0.4, 1.8), 0), o * r * _r(2.4, 4.4) + Vector3(0, _r(0.0, 4.0), 0), _r(0.05, 0.12), _r(0.22, 0.42), Color(1.0, 0.66, 0.28, 2.3), 7.0, 1.6, 0.12, 0.0, 0.0, 0.6)
	rune.burn_bodies(at, r, 1.0, SUN)
	rune.light(at + Vector3(0, 1.8, 0), SUN_L, 11.0, r * 2.2 + 4.0, 0.5)
	rune._shake(0.36)


## 온글: 붓이 지나는 차례로 땅에 글자가 파인다.
func _letters_on(e: Dictionary) -> void:
	var pts: Array = e["pts"]
	var write := float(e["write"])
	var big := 0.95 if pts.size() > 8 else 2.5
	for i in pts.size():
		var l := _letter(i * 5 + (_rng.randi() % 3))
		var nd := l["n"] as Node3D
		nd.position = _v3(pts[i], 0.02)
		var k := big * _r(0.88, 1.12)
		nd.transform.basis = Basis(Vector3.UP, atan2(1.0, 1.0) + _r(-0.35, 0.35)) * Basis.from_scale(Vector3(k, k * 0.5, k))
		(l["m"] as ShaderMaterial).set_shader_parameter(&"grow", 0.0)
		l.merge({"at": _v3(pts[i]), "t": 0.0, "t0": write * 0.9 * float(i) / float(pts.size()), "k": k, "c": Color(1.0, 0.42, 0.1), "lit": 0.0})
		_script.append(l)
	rune.light(_v3(e["pos"], 2.5), SUN_L, 5.0, 15.0, write + 1.6, 0.15)


func _tick_letters(dt: float) -> void:
	for l: Dictionary in _script.duplicate():
		var was := float(l["t"])
		l["t"] = was + dt
		var u := clampf((float(l["t"]) - float(l["t0"])) / 0.16, 0.0, 1.0)
		var m: ShaderMaterial = l["m"]
		m.set_shader_parameter(&"grow", u)
		m.set_shader_parameter(&"clock", _now)
		l["lit"] = float(l["lit"]) * exp(-dt * 5.0)
		m.set_shader_parameter(&"heat", 0.9 + 1.0 * float(l["lit"]))
		if u > 0.0 and u < 1.0:   # 획을 파낼 때 돌가루와 불티가 튄다
			for i in 2:
				var o := _flat()
				rune.fling((l["at"] as Vector3) + o * float(l["k"]) * _r(0.2, 0.8), o * _r(1.0, 4.0) + Vector3(0, _r(2.0, 6.0), 0), _r(0.03, 0.07), _r(0.2, 0.45), Color(1.0, 0.6, 0.24, 2.0), 12.0, 0.8, 0.08, 0.0, 0.0, 0.6)
		if was < float(l["t0"]) and u > 0.0:
			rune.sfx._impact.dust(l["at"], 1, float(l["k"]) * 0.5, 2.0, 1.0, 0.35, Vector3.ZERO, 0.3)
		if float(l["t"]) > 6.0:
			_fades.append({"node": l["n"], "mats": [m], "t": 0.0, "life": 0.6, "rise": 0.0})
			_script.erase(l)


## 네 물결: 불은 굴러가고, 얼음은 돋고, 번개는 이어지고, 어둠은 덮는다. 지나간 글자는 그 빛을 머금는다.
func _letter_wave(e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var kind := str(e["look"]).trim_prefix("letter_wave_")
	var r1 := float(e["r1"])
	var spd := float(e["speed"])
	var wait := float(e["delay"])
	var steps := 8 if quality > 0 else 5
	for i in steps:
		var r := r1 * (float(i) + 0.7) / float(steps)
		rune._wait(wait + r / spd, _wave_step.bind(at, r, kind, r1 / steps))
	if kind == "ember":
		rune._wait(wait, _fire_ring.bind(at, r1, spd))
	if kind == "shadow":
		rune._wait(wait, _dark_wave.bind(at, r1, r1 / spd))


func _wave_step(at: Vector3, r: float, kind: String, gap: float) -> void:
	var c: Color = {"ember": Color(1.0, 0.36, 0.07), "frost": Color(0.3, 0.62, 1.0), "bolt": Color(0.42, 0.55, 1.0), "shadow": Color(0.4, 0.25, 0.75)}[kind]
	for l in _script:
		var d := (l["at"] as Vector3).distance_to(at)
		if absf(d - r) <= gap * 0.6:
			l["lit"] = 1.0
			(l["m"] as ShaderMaterial).set_shader_parameter(&"tint", Vector3(c.r, c.g, c.b))
	var n := int(r * (2.2 if quality > 0 else 1.1)) + 4
	var turn := _rng.randf() * TAU
	var prev := Vector3.INF
	var first := Vector3.ZERO
	for j in n:
		var a := turn + TAU * float(j) / float(n) + _r(-0.1, 0.1)
		var o := Vector3(cos(a), 0, sin(a))
		var p := at + o * (r + _r(-0.4, 0.4))
		match kind:
			"ember":
				for k in 2:
					rune.fling(p + Vector3(0, _r(0.1, 0.8), 0), o * _r(6.0, 16.0) + Vector3(0, _r(0.5, 5.0), 0), _r(0.04, 0.1), _r(0.2, 0.45), Color(1.0, 0.55, 0.18, 2.0), 8.0, 1.4, 0.09, 0.0, 0.0, 0.7)
			"frost":
				rune.ice(p, _r(0.6, 1.5), o * _r(0.5, 1.0), 0.0, _r(0.35, 0.7))
				rune.fling(p + Vector3(0, _r(0.1, 0.9), 0), o * _r(6.0, 14.0) + Vector3(0, _r(0.5, 3.0), 0), _r(0.03, 0.07), _r(0.2, 0.4), Color(0.7, 0.88, 1.0, 1.6), 8.0, 1.4, 0.08)
			"bolt":
				var q := p + Vector3(0, _r(0.15, 0.9), 0)
				if j == 0:
					first = q
				else:
					rune.bolt(prev, q, _r(0.2, 0.4), 0.2, 1, 1, 0.9)
				if j == n - 1:
					rune.bolt(q, first, 0.3, 0.2, 1, 1, 0.9)
				prev = q
	if fposmod(r, gap * 2.0) < gap:
		rune.light(at + Vector3(0, 2.0, 0), Color(lerpf(c.r, 1.0, 0.3), lerpf(c.g, 1.0, 0.3), lerpf(c.b, 1.0, 0.3)), 7.0 if kind != "shadow" else 2.0, r + 6.0, 0.2)
	rune._shake(0.1)


## 둥글게 달려 나가는 불의 담: 속이 찬 불이 들쭉날쭉한 파도로 번진다. 가벼운 그리기에서만 세 겹의 얇은 담.
func _fire_ring(at: Vector3, r: float, spd: float) -> void:
	if rune.volume(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r + 1.4, 1.7, r + 1.4), r / spd + 0.75, 1.0, 0.8, spd) >= 0:
		return
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var mats: Array = []
	for k in 3:
		var m := form._flame([0.06, -0.09, 0.05][k], [0.05, -0.08, 0.1][k], [1.5, 1.9, 2.4][k], [-0.04, 0.02, 0.1][k], [10.0, 14.0, 20.0][k], 0.0, 0.015)
		m.set_shader_parameter(&"base", 0.12)
		m.set_shader_parameter(&"tear", 0.1)
		m.set_shader_parameter(&"heat", [0.75, 0.5, 0.3][k])
		m.set_shader_parameter(&"tint", Vector3(1.0, 0.44, 0.1))
		var mi := form._mesh(n, _wall, m, 42.0 + k)
		mi.rotation.y = 2.1 * k
		mi.scale = Vector3(1.0 - 0.05 * k, [1.0, 1.25, 1.6][k], 1.0 - 0.05 * k)
		mats.append(m)
	_fades.append({"node": n, "mats": mats, "t": 0.0, "life": r / spd + 0.22, "rise": 0.0, "ring": r, "spd": spd})


## 둘러선 담(반지름 1, 높이 1): 위로 갈수록 안쪽으로 눕는다.
static func _wall_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var tall := PackedFloat32Array()   # 혀마다 키가 다르다
	for i in 160:
		tall.append(r.randf_range(0.35, 0.8) if i % 2 == 0 else r.randf_range(0.7, 1.7))
	for j in 9:
		var h := float(j) / 8.0
		var rad := 1.0 - 0.13 * h * h
		for i in 161:
			var a := TAU * float(i) / 160.0
			st.set_uv(Vector2(float(i) / 160.0, h))
			st.set_normal(Vector3(cos(a), 0, sin(a)))
			st.add_vertex(Vector3(cos(a) * rad, h * lerpf(1.0, tall[i % 160], h), sin(a) * rad))
	for j in 8:
		for i in 160:
			var b := j * 161 + i
			for k: int in [b, b + 1, b + 161, b + 1, b + 162, b + 161]:
				st.add_index(k)
	return st.commit()


func _dark_wave(at: Vector3, r: float, time: float) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = at + Vector3(0, 0.06, 0)
	var m := form._mat(DUSK)
	m.set_shader_parameter(&"size", r * 1.25)
	m.set_shader_parameter(&"pull", 0.5)
	form._mesh(n, _disc, m, 54.0).scale = Vector3(r * 1.25, 1.0, r * 1.25)
	_fades.append({"node": n, "mats": [m], "t": 0.0, "life": time + 0.75, "rise": time * 1.6})
	rune._gloom_t = maxf(rune._gloom_t, time + 0.1)


func _letter_burst(at: Vector3, r: float) -> void:
	for l: Dictionary in _script.duplicate():
		if (l["at"] as Vector3).distance_to(at) < 0.4:   # 글자가 땅에서 튀어 오르며 부서진다
			var m: ShaderMaterial = l["m"]
			m.set_shader_parameter(&"tint", Vector3(1.0, 0.46, 0.12))
			m.set_shader_parameter(&"heat", 2.6)
			_fades.append({"node": l["n"], "mats": [m], "t": 0.0, "life": _r(0.5, 0.8), "rise": 0.0, "v": Vector3(_r(-1.0, 1.0), _r(4.5, 7.5), _r(-1.0, 1.0)), "spin": _r(-2.5, 2.5)})
			_script.erase(l)
			break
	rune.boom.shell(at, r * 0.6, SUN, 0.34, 0.12, 0.85, 0.85, 1.5, 0.3, 0.35)
	rune.boom.vein(at, r * 0.85, SUN, 0.08, 2.2, 0.8, 1.6)
	for i in 4 if quality > 0 else 2:
		var o := _flat()
		rune.boom.chunk(at + o * 0.3, o * _r(1.5, 5.0) + Vector3(0, _r(5.0, 10.0), 0), _r(0.08, 0.26), 1.7, SUN, 1.1)
	for i in 9 if quality > 0 else 4:
		var o2 := _flat()
		rune.fling(at + o2 * 0.4 + Vector3(0, 0.3, 0), o2 * _r(3.0, 11.0) + Vector3(0, _r(2.0, 9.0), 0), _r(0.04, 0.1), _r(0.25, 0.5), Color(1.0, 0.6, 0.22, 2.2), 11.0, 1.0, 0.1, 0.0, 0.0, 0.6)
	rune.burn_bodies(at, r, 1.0, SUN)
	if _rng.randf() < 0.4:
		rune.light(at + Vector3(0, 1.4, 0), SUN_L, 8.0, r * 2.0 + 3.0, 0.4)
	rune._shake(0.12)


## 한 글자 · 하나의 글자: 반지름만 한 글자가 내려찍혀 땅에 박힌다.
func _great_hit(at: Vector3, r: float) -> void:
	for l in _script:
		_fades.append({"node": l["n"], "mats": [l["m"]], "t": 0.0, "life": 0.4, "rise": 0.0, "v": Vector3(0, 6.0, 0)})
	_script.clear()
	var g := _letter(_rng.randi() % 12)
	var nd := g["n"] as Node3D
	nd.transform = Transform3D(Basis(Vector3.UP, 0.785) * Basis.from_scale(Vector3(r * 0.8, r * 0.7, r * 0.8)), at)
	(g["m"] as ShaderMaterial).set_shader_parameter(&"heat", 2.0)
	_fades.append({"node": nd, "mats": [g["m"]], "t": 0.0, "life": 2.2, "rise": 0.0})
	rune.blast(at, r * 0.6, 1.4)
	rune.boom.vein(at, r * 1.15, SUN, 0.16, 3.5, 1.2, 1.0)
	rune._shake(0.7)


# ------------------------------------------------------------------ 만월 강림

func _moon_on(rec: Dictionary, z: Dictionary) -> void:
	var n := Node3D.new()
	add_child(n)
	var m := form._mat(MOON)
	m.set_shader_parameter(&"phase", 0.0)
	var sp := SphereMesh.new()
	sp.radius = 1.75
	sp.height = 3.5
	form._mesh(n, sp, m, 0.0)
	var mats: Array = [m]
	var rays: Array = []
	for i in 13 if quality > 0 else 6:   # 달이 끌고 온 돌 조각이 둘레를 천천히 돈다
		var mi := form._mesh(self, _rock, _stone, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.scale = Vector3.ONE * 0.01
		rays.append({"node": mi, "mats": [], "a": _r(0.0, TAU), "r": _r(2.3, 3.5), "y": _r(-0.7, 0.7), "k": _r(0.07, 0.24), "w": _r(0.5, 0.9)})
	rec.merge({"node": n, "mats": mats, "rays": rays, "from": Vector3.INF,
		"light": rune.light(_v3(z["pos"], 5.0), MOON_L, 7.0, float(z["r"]) + 6.0, 99.0, 0.02)})


func _moon_ray(heat: float) -> Dictionary:
	var ray := _make_ray()
	for i in 4:
		var m: ShaderMaterial = ray["mats"][i]
		m.set_shader_parameter(&"tint", Vector3(0.62, 0.78, 1.0))
		m.set_shader_parameter(&"heat", heat * [1.0, 0.7, 0.5, 0.3][i])
	return ray


## 화면 위쪽으로 조금 물러난 머리 위: 달이 주인공을 가리지 않는다.
func _tick_moon(rec: Dictionary, z: Dictionary, dt: float) -> void:
	var t := float(rec["t"])
	var left := float(z["left"])
	var at := _v3(z["pos"])
	var cam := get_viewport().get_camera_3d()
	var back := Vector3(0, 0, -1)
	if cam != null:
		back = Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized()
	var side := back.cross(Vector3.UP)
	var fall := pow(clampf(1.0 - left / 0.42, 0.0, 1.0), 2.4)
	var hang := at + back * 0.6 + side * 0.6 + Vector3(0, 4.35 + 0.15 * sin(t * 1.3), 0)
	var n := rec["node"] as Node3D
	n.position = hang.lerp(at + Vector3(0, 0.6, 0), fall)
	n.rotation = Vector3(0.2, t * 0.12, 0.1)
	n.scale = Vector3.ONE * (0.55 + 0.45 * (1.0 - pow(1.0 - clampf(t / 0.5, 0.0, 1.0), 3.0)))
	var m: ShaderMaterial = rec["mats"][0]
	m.set_shader_parameter(&"phase", smoothstep(0.05, 0.75, t))
	m.set_shader_parameter(&"crack", smoothstep(1.1, 0.0, left))
	for q: Dictionary in rec["rays"]:
		var a := float(q["a"]) + t * float(q["w"])
		var rn := q["node"] as Node3D
		rn.transform = Transform3D(Basis(Vector3(0.6, 0.8, 0).normalized(), a * 2.0) * Basis.from_scale(Vector3(1.0, 0.7, 1.2) * maxf(float(q["k"]) * smoothstep(0.2, 0.8, t), 0.001)),
			n.position + Vector3(cos(a), 0, sin(a)) * float(q["r"]) * (1.0 - 0.4 * fall) + Vector3(0, float(q["y"]) + 0.35 * cos(a), 0))
	var li := int(rec["light"])
	if li >= 0:
		rune._lights[li].position = n.position + Vector3(0, -2.3, 0)
	rec["acc"] = float(rec["acc"]) + dt
	while float(rec["acc"]) > (0.02 if quality > 0 else 0.06):   # 달빛 가루가 천천히 내려앉는다
		rec["acc"] = float(rec["acc"]) - (0.02 if quality > 0 else 0.06)
		var o := _flat() * float(z["r"]) * 0.75 * sqrt(_rng.randf())
		rune.fling(at + o + Vector3(0, _r(1.5, 4.0), 0), Vector3(_r(-0.3, 0.3), _r(-1.6, -0.7), _r(-0.3, 0.3)), _r(0.02, 0.045), _r(0.7, 1.3), Color(0.72, 0.85, 1.0, 1.2), 0.0, 0.3, 0.1, 0.0, 0.15)
	if t < 0.5:   # 그린 원을 따라 빛이 모여 달이 된다
		for i in 5:
			var o3 := _flat() * 3.2
			rune.fling(n.position + Vector3(o3.x, _r(-2.0, 2.0), o3.z), -o3 / 0.28, _r(0.03, 0.07), 0.28, Color(0.75, 0.87, 1.0, 1.7), 0.0, 0.0, 0.12)


func _moon_pillar(at: Vector3, r: float) -> void:
	var ray := _moon_ray(0.55)
	_place_ray(ray, at + Vector3(0, 11.0, 0), at, r * 0.42)
	_fades.append({"node": ray["node"], "mats": ray["mats"], "t": 0.0, "life": 0.5, "rise": 0.08, "arr": ray["arr"]})
	rune.boom.shell(at, r * 0.7, ICE_L, 0.32, 0.12, 0.8, 0.45, 1.7, 0.8, 0.2)
	for i in 14 if quality > 0 else 6:
		var o := _flat()
		rune.fling(at + o * 0.4 + Vector3(0, 0.2, 0), o * _r(4.0, 10.0) + Vector3(0, _r(1.0, 7.0), 0), _r(0.03, 0.08), _r(0.25, 0.5), Color(0.75, 0.88, 1.0, 2.0), 9.0, 1.2, 0.09)
	rune.burn_bodies(at, r, 0.8, ICE_L)
	rune.light(at + Vector3(0, 1.6, 0), MOON_L, 8.0, r * 2.0 + 4.0, 0.45)
	rune._shake(0.2)


## 달이 내려앉아 깨진다: 흰 돌 조각이 사방으로 날고 땅이 차게 갈라진다.
func _moon_hit(at: Vector3, r: float) -> void:
	rune.boom.vein(at, r * 1.15, Color(0.4, 0.62, 1.0), 0.16, 4.0, 0.55, 0.8)
	rune.boom.shell(at, r * 0.72, ICE_L, 0.42, 0.18, 0.8, 0.6, 2.4, 1.0, 0.9)
	var pale := Color(0.62, 0.78, 1.0)
	for i in 34 if quality > 0 else 12:
		var o := _flat()
		rune.boom.chunk(at + o * _r(0.2, 1.8) + Vector3(0, _r(0.2, 1.8), 0), o * _r(4.0, 13.0) + Vector3(0, _r(3.0, 11.0), 0), _r(0.1, 0.55), _r(1.8, 3.0), pale, 0.9)
	for i in 46 if quality > 0 else 16:
		var o2 := _flat()
		rune.fling(at + o2 * 0.8 + Vector3(0, _r(0.2, 1.4), 0), o2 * r * _r(1.8, 4.2) + Vector3(0, _r(0.0, 6.0), 0), _r(0.05, 0.13), _r(0.25, 0.5), Color(0.8, 0.9, 1.0, 2.3), 8.0, 1.6, 0.12)
	rune.sfx._impact.dust(at, 14, r * 0.7, 6.0, 2.4, 0.6, Vector3.ZERO, 0.0)
	rune.burn_bodies(at, r, 1.1, ICE_L)
	rune.light(at + Vector3(0, 2.4, 0), MOON_L, 15.0, r * 2.4 + 6.0, 0.7)
	rune._shake(0.8)


# ------------------------------------------------------------------ 매 프레임

func render(dt: float) -> void:
	_now += dt
	var seen := {}
	for z: Dictionary in world.combat.zones:
		var kind := str(z["kind"])
		if str(z.get("form", "")) != "" or not (kind in LOOKS or str(z.get("glyph", "")) == "shadow"):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			var rec := {"t": 0.0, "acc": 0.0, "kind": kind}
			if kind == "sun_tower":
				_tower_on(rec, z)
			elif kind == "full_moon":
				_moon_on(rec, z)
			else:
				_dusk_on(rec, z)
			_zones[id] = rec
		var rc: Dictionary = _zones[id]
		rc["t"] = float(rc["t"]) + dt
		for m: ShaderMaterial in rc["mats"]:
			m.set_shader_parameter(&"clock", _now)
		if kind == "sun_tower":
			_tick_tower(rc, z, dt)
		elif kind == "full_moon":
			_tick_moon(rc, z, dt)
		else:
			_tick_dusk(rc, z, dt)
	for id: int in _zones.keys():
		if not seen.has(id):
			var rc: Dictionary = _zones[id]
			_fades.append({"node": rc["node"], "mats": rc["mats"], "t": 0.0, "life": 0.3 if str(rc["kind"]) != "full_moon" else 0.02, "rise": 0.0})
			for ray: Dictionary in rc.get("rays", []):
				_fades.append({"node": ray["node"], "mats": ray["mats"], "t": 0.0, "life": 0.2, "rise": 0.0})
			_light_out(int(rc.get("light", -1)), 0.3)
			rune._vol_end(int(rc.get("vol", -1)), 0.3)
			_zones.erase(id)
	_tick_beam(dt)
	_tick_charge(dt)
	_tick_flow(dt)
	_tick_orbs(dt)
	_tick_sentence(dt)
	_tick_letters(dt)
	var i := 0
	while i < _fades.size():
		var f := _fades[i]
		f["t"] = float(f["t"]) + dt
		var u := clampf(float(f["t"]) / float(f["life"]), 0.0, 1.0)
		for m: ShaderMaterial in f["mats"]:
			m.set_shader_parameter(&"clock", _now)
			m.set_shader_parameter(&"gain", 1.0 - smoothstep(0.35, 1.0, u))
			if float(f["rise"]) > 0.0:
				m.set_shader_parameter(&"grow", 1.0 - pow(1.0 - clampf(float(f["t"]) / float(f["rise"]), 0.0, 1.0), 2.0))
		if f.has("ring"):   # 달려 나가는 담
			var rr := minf(0.6 + float(f["t"]) * float(f["spd"]), float(f["ring"]))
			(f["node"] as Node3D).scale = Vector3(rr, 1.0 + 0.7 * minf(float(f["t"]) * 6.0, 1.0), rr)
		if f.has("v"):   # 튀어 나가는 글자
			var nd := f["node"] as Node3D
			nd.position += (f["v"] as Vector3) * dt
			nd.rotate_object_local(Vector3.UP, float(f.get("spin", 0.0)) * dt)
		if f.has("arr"):   # 줄기는 가늘어지며 끊긴다
			for a: Node3D in f["arr"]:
				a.scale.x *= exp(-dt * 7.0)
				a.scale.z *= exp(-dt * 7.0)
		if u >= 1.0:
			(f["node"] as Node3D).queue_free()
			_fades.remove_at(i)
			continue
		i += 1


func clear_all() -> void:
	for id: int in _zones.keys():
		(_zones[id]["node"] as Node3D).queue_free()
		for ray: Dictionary in (_zones[id] as Dictionary).get("rays", []):
			(ray["node"] as Node3D).queue_free()
	_zones.clear()
	if not _beam.is_empty():
		for ray: Dictionary in _beam["rays"]:
			(ray["node"] as Node3D).queue_free()
		_beam = {}
	for f in _fades:
		(f["node"] as Node3D).queue_free()
	_fades.clear()
	for o in _orbs:
		(o["n"] as Node3D).queue_free()
	_orbs.clear()
	for l: Dictionary in _words + _script:
		(l["n"] as Node3D).queue_free()
	_words.clear()
	_script.clear()
	_said = {}
