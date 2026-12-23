class_name StaffFx
extends Node3D
## 점등사 기술의 모습(제 그림이 없어 꺼 두었던 것들): 빙결 파동 · 암흑 각인 · 태양의 창 · 만등 유성 · 문자 도약 · 태양탑.
## 뇌전 각인은 RuneFx.sky_bolt·번개 깔린 땅이 그린다. 규칙은 건드리지 않고 사건과 장판·줄기의 지금 상태만 읽는다.
## 기술마다 주인공이 다르다: 얼음은 땅에서 솟고, 어둠은 빛을 삼키고, 태양의 창은 곧게 뻗고, 등불은 흩어져 날고, 도약은 자리에서 자리로 튀고, 탑은 서서 돈다.

const DUSK: Shader = preload("res://src/view/shaders/fx_dusk.gdshader")
const SHADE := Color(0.42, 0.3, 0.72)            ## 어둠의 테두리(보라 — 몸통은 검정)
const SUN := Color(1.0, 0.66, 0.26)
const SUN_L := Color(1.0, 0.76, 0.42)
const ICE_L := Color(0.55, 0.8, 1.0)
const LOOKS := ["dusk", "sun_tower"]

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
	_stone = form._rock_mat.duplicate()
	_stone.albedo_color = Color(0.42, 0.38, 0.35)
	_stone.uv1_world_triplanar = false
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
	return st.commit()


## 작은 등불: 여섯 모 유리 배 + 검은 쇠 갓과 밑받침(꼭짓점 색 = 쇠면 검정, 유리면 불빛).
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
				var y := clampf((float(g[0]) + 0.12) / 0.25, 0.0, 1.0)   # 심지가 있는 아래가 뜨겁고 위로 갈수록 붉다
				st.set_color(Color(lerpf(2.6, 0.75, y), lerpf(1.0, 0.17, y), lerpf(0.2, 0.02, y)) if hot > 0.5 else Color(0.035, 0.028, 0.024))
				st.add_vertex(Vector3(cos(v[0]) * float(g[1]), g[0], sin(v[0]) * float(g[1])))
	for i in 6:   # 유리 사이 쇠 살
		var a := TAU * i / 6.0
		var o := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-o.z, 0, o.x) * 0.016
		var p := [o * 0.108 + Vector3(0, -0.13, 0), o * 0.162 + Vector3(0, 0.02, 0), o * 0.1 + Vector3(0, 0.14, 0)]
		for j in 2:
			for v: Vector3 in [p[j] - t, p[j + 1] - t, p[j + 1] + t, p[j] - t, p[j + 1] + t, p[j] + t]:
				st.set_color(Color(0.035, 0.028, 0.024))
				st.add_vertex(v)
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
		&"skill_strike":
			match str(e.get("look", "")):
				"ice_wave":
					return true
				"tower_rise":
					_tower_rise(_v3(e["center"]), float(e["radius"]))
					return true
			if str(e["shape"]) in ["beam", "lanterns", "hops"]:
				return true
			if str(e["shape"]) == "zone" and _skill(e["key"]) in ["sareoreum", "geuneul", "deungdae"]:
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
	for f: float in [0.24, 0.45, 0.7, 0.95]:   # 물마루가 지난 땅에 성에 금이 뻗는다
		for s: float in [-0.55, 0.0, 0.55]:
			if f > 0.4 or s == 0.0:
				rune.boom.vein(at + fwd.rotated(Vector3.UP, s * half * 1.2) * r1 * f, r1 * 0.2, Color(0.45, 0.72, 1.0), 0.12, 3.2, 0.42, 0.35, wait + f * (r1 - 1.0) / spd)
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
		rune.fling(from, (at + side * r * 0.25 - from) / life, _r(0.02, 0.05), life, Color(1.0, 0.8, 0.5, 1.4) if _rng.randf() < 0.45 else Color(0.6, 0.42, 1.0, 1.5), 0.0, 0.0, 0.13)
	if fposmod(t, 0.2) < dt:   # 안에 든 적은 어둠에 눌린다
		rune.burn_bodies(at, r, 0.35, SHADE)


## 빛이 다 사라진 순간: 한 점으로 오므라들었다가 검은 기둥이 치솟는다.
func _dark_pillar(at: Vector3, r: float) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var mats: Array = []
	for k in 5:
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
	rune.boom.shell(at, r * 0.7, SHADE, 0.42, 0.16, 0.75, 0.55, 1.4, 0.7, 0.9)
	for i in int(16.0 if quality > 0 else 6.0):
		var o := _flat()
		rune.boom.chunk(at + o * r * _r(0.1, 0.5), o * _r(1.0, 4.5) + Vector3(0, _r(6.0, 13.0), 0), _r(0.1, 0.38), _r(1.5, 2.6), SHADE, 0.7)
	for i in 5:   # 삼켰던 빛이 갈라진 틈으로 한꺼번에 새어 나온다
		var o2 := _flat()
		for j in 4:
			rune.fling(at + o2 * r * 0.3 + Vector3(0, 0.3 + 0.12 * j, 0), (o2 + Vector3(0, _r(0.4, 1.0), 0)) * _r(13.0, 19.0), _r(0.04, 0.09), _r(0.2, 0.36), Color(0.75, 0.6, 1.0, 2.2), 6.0, 1.2, 0.12)
	rune.burn_bodies(at, r, 0.9, SHADE)
	rune.light(at + Vector3(0, 2.0, 0), Color(0.62, 0.45, 1.0), 9.0, r * 2.2 + 5.0, 0.5, 0.15)
	rune.sfx._impact.dust(at, 8, r * 0.5, 4.0, 1.8, 0.5, Vector3.ZERO, 0.0)
	rune._shake(0.45)


# ------------------------------------------------------------------ 빛 줄기(태양의 창 · 탑의 빛)

## 곧게 뻗는 빛: 심(희고 가늚) · 몸(금빛 가닥) · 겉(불꽃이 찢겨 뒤로 흐름).
func _make_ray(k := 1.0) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var mats: Array = []
	var arr: Array = []
	for i in 4:
		var m := form._flame([0.3, -0.5, 0.45, 0.8][i], [0.3, -0.7, 0.9, 1.4][i], [3.2, 2.8, 2.3, 1.8][i], [-0.24, 0.0, 0.07, 0.16][i], [1.0, 1.0, 2.0, 3.0][i], 0.0, 0.1)
		m.set_shader_parameter(&"tint", Vector3(1.0, [0.72, 0.62, 0.52, 0.44][i], [0.4, 0.26, 0.17, 0.11][i]))
		m.set_shader_parameter(&"heat", [1.1, 0.6, 0.42, 0.22][i])
		m.set_shader_parameter(&"tear", [0.9, 0.8, 0.66, 0.5][i])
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
		var u: float = [0.1, 0.33, 0.66, 1.0][i] * w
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
		_orbs.append({"n": mi, "at": _v3(p), "t": -0.012 * i, "go": float(e["delay"]) + (0.02 * i if not bool(e["merge"]) else 0.0), "h": _r(1.0, 1.9), "big": 3.0 if bool(e["merge"]) else _r(0.95, 1.35)})
		for j in 4:
			rune.fling(_v3(p, 0.1), _flat() * _r(0.3, 1.4) + Vector3(0, _r(2.0, 5.0), 0), _r(0.03, 0.06), _r(0.3, 0.6), Color(1.0, 0.62, 0.24, 1.8), 3.0, 1.0, 0.08, 0.012 * i)
		i += 1
	var pts: Array = e["pts"]
	for f: float in [0.15, 0.5, 0.85]:   # 길 전체가 등불빛에 밝아진다
		rune.light(_v3(pts[int(f * (pts.size() - 1))], 1.3), SUN_L, 3.4, 5.5, float(e["delay"]) + 0.5, 0.15)


var _lm: StandardMaterial3D

func _lamp_mat() -> Material:
	if _lm == null:
		_lm = StandardMaterial3D.new()
		_lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lm.vertex_color_use_as_albedo = true
		_lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _lm


func _tick_orbs(dt: float) -> void:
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
			rune.light(at + Vector3(0, 1.3, 0), Color(0.62, 0.45, 1.0), 7.0, r * 2.0 + 3.0, 0.4)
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
		var mi := form._mesh(n, form._spike, _stone, 0.0)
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
			else:
				_dusk_on(rec, z)
			_zones[id] = rec
		var rc: Dictionary = _zones[id]
		rc["t"] = float(rc["t"]) + dt
		for m: ShaderMaterial in rc["mats"]:
			m.set_shader_parameter(&"clock", _now)
		if kind == "sun_tower":
			_tick_tower(rc, z, dt)
		else:
			_tick_dusk(rc, z, dt)
	for id: int in _zones.keys():
		if not seen.has(id):
			var rc: Dictionary = _zones[id]
			_fades.append({"node": rc["node"], "mats": rc["mats"], "t": 0.0, "life": 0.3, "rise": 0.0})
			for ray: Dictionary in rc.get("rays", []):
				_fades.append({"node": ray["node"], "mats": ray["mats"], "t": 0.0, "life": 0.2, "rise": 0.0})
			_light_out(int(rc.get("light", -1)), 0.3)
			_zones.erase(id)
	_tick_beam(dt)
	_tick_charge(dt)
	_tick_flow(dt)
	_tick_orbs(dt)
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
