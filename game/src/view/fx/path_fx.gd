class_name PathFx
extends Node3D
## 전직 기술의 모습: 잿불 제단 · 겁화 · 일도양단 · 천지 양단(파수꾼), 샛별 저격 · 하늘을 매는 시위 · 광휘의 비(길잡이).
## 바닥에 선으로 그은 룬 원 대신 땅이 갈라진 틈(fx_rift)·솟은 돌·매인 빛 줄·내리는 볕으로 그린다. 규칙은 안 건드리고 사건과 장판 상태만 읽는다.
## 기술마다 예비 동작 / 때리는 순간 / 남는 흔적이 다르다. 때는 동작(b_altar·b_wildfire·b_iai·b_rift·h_star·h_strings·h_sunrain)에 맞춤.

const RIFT: Shader = preload("res://src/view/shaders/fx_rift.gdshader")
const CORD: Shader = preload("res://src/view/shaders/fx_cord.gdshader")
const BEAM: Shader = preload("res://src/view/shaders/fx_sunbeam.gdshader")
const FIRE := RuneFx.FIRE
const STEEL := Color(0.92, 0.84, 0.74)
const STAR := Color(1.0, 0.86, 0.6)
const SUN_L := Color(1.0, 0.8, 0.5)
const SKILLS := ["hwatotbul", "deulbul", "hankal", "gareuma", "saetbyeol", "oejul", "yeoubi"]
const ZONES := ["sky_strings", "light_rain"]

var world: World
var player_view: ActorView
var rune: RuneFx
var form: FormFx
var staff: StaffFx
var quality := 1
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _rifts: Array[Dictionary] = []
var _stones: Array[Dictionary] = []
var _curtains: Array[Dictionary] = []   ## 멸망의 화살비: 물결과 함께 달리는 볕
var _zones: Dictionary = {}
var _acc := 0.0
var _last_t := -1.0
var _cord: CylinderMesh
var _cord_mat: ShaderMaterial


func setup(w: World, pv: ActorView, rf: RuneFx, ff: FormFx, sf: StaffFx) -> void:
	world = w
	player_view = pv
	rune = rf
	form = ff
	staff = sf
	_rng.seed = 905
	if rune.boom != null:
		rune.boom.fissure = _fissure
	if rune.sfx != null:
		rune.sfx._impact.fissure = _fissure
	_cord = CylinderMesh.new()
	_cord.top_radius = 1.0
	_cord.bottom_radius = 1.0
	_cord.height = 1.0
	_cord.radial_segments = 9
	_cord.rings = 1
	_cord_mat = ShaderMaterial.new()
	_cord_mat.shader = CORD
	_cord_mat.set_shader_parameter(&"noise3", RuneFx.NOISE3)


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _flat() -> Vector3:
	var a := _rng.randf() * TAU
	return Vector3(cos(a), 0, sin(a))


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


static func owns(z: Dictionary) -> bool:
	return str(z["kind"]) in ZONES and str(z.get("form", "")) == ""


func _skill(key: Variant) -> String:
	return str((world.player.skills.get(StringName(str(key)), {}) as Dictionary).get("id", ""))


# ------------------------------------------------------------------ 부품

## 점들을 따라 땅이 갈라진다. half = 벌어진 반너비(m), run = 다 갈라지는 초, life = 남아 있는 초.
func rift(pts: PackedVector3Array, half: float, run: float, life: float, tint := Color(1.0, 0.42, 0.1), delay := 0.0, spike := false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	var rows := PackedVector3Array()
	var step := 0.22 if quality > 0 else 0.5
	var at_m := PackedFloat32Array()
	var side := PackedVector3Array()
	var gone := 0.0
	for i in range(1, pts.size()):   # 촘촘히 나눠야 들쭉날쭉하다
		var a := pts[i - 1]
		var b := pts[i]
		var l := a.distance_to(b)
		var n := maxi(1, int(l / step))
		for k in n + (1 if i == pts.size() - 1 else 0):
			var f := float(k) / float(n)
			rows.append(a.lerp(b, f))
			at_m.append(gone + l * f)
			side.append((b - a).normalized().cross(Vector3.UP))
		gone += l
	var span := int(half * 1.5 / step)   # 너비보다 급하게 꺾이는 자리에서 판이 접혀 구겨진 종이처럼 보인다 → 넓을수록 옆 쪽을 고르게
	if span >= 2:
		for i in rows.size():
			side[i] = (rows[mini(i + span, rows.size() - 1)] - rows[maxi(i - span, 0)]).normalized().cross(Vector3.UP)
	var across := [-1.0, -0.62, -0.3, 0.0, 0.3, 0.62, 1.0]
	for i in rows.size():
		var u := at_m[i] / maxf(total, 0.01)
		var w := half * 1.55 * (0.2 + 0.8 * sqrt(clampf(4.0 * u * (1.0 - u), 0.0, 1.0)))   # 양 끝은 가늘게 닫힌다
		if spike:   # 가운데서 바깥으로 갈라져 나간 금: 갈수록 바늘처럼 가늘어진다
			w = half * 1.55 * maxf(pow(1.0 - u, 1.25) * smoothstep(-0.05, 0.08, u), 0.05)
		for x: float in across:
			st.set_uv(Vector2(x, at_m[i]))
			st.set_uv2(Vector2(u, w))
			st.set_normal(side[i])
			st.add_vertex(rows[i] + Vector3(0, 0.055, 0))
	var c := across.size()
	for i in rows.size() - 1:
		for j in c - 1:
			var b := i * c + j
			for k: int in [b, b + 1, b + c, b + 1, b + c + 1, b + c]:
				st.add_index(k)
	var m := ShaderMaterial.new()
	m.shader = RIFT
	m.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	m.set_shader_parameter(&"seed", _rng.randf() * 7.0)
	m.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	m.set_shader_parameter(&"grow", 0.0)
	var mi := MeshInstance3D.new()
	mi.layers = CharacterModel.ACTOR_LAYER   # 불·연기 상자에 땅 자국(Decal)이 찍히지 않게
	mi.mesh = st.commit()
	mi.material_override = m
	mi.extra_cull_margin = half * 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.sorting_offset = -18.0
	add_child(mi)
	_rifts.append({"n": mi, "m": m, "t": -delay, "run": maxf(run, 0.01), "life": life})


## 한 점에서 바깥으로 갈라져 나간 금 하나: 꺾이고, 도중에 가지를 친다.
func crack(at: Vector3, o: Vector3, len: float, half: float, life: float, tint := Color(1.0, 0.42, 0.1)) -> void:
	# 실금이 사방으로 길게 뻗으면 거미줄로 보인다 → 짧고 넓게, 불은 뿌리 쪽 깊은 데만
	len *= 0.72
	half *= 1.55
	tint = Color(tint.r * 0.72, tint.g * 0.66, tint.b * 0.72)
	var pts := PackedVector3Array([at + o * 0.1])
	var h := o
	var p := pts[0]
	var n := clampi(int(len / 0.45), 5, 9)
	var way := 1.0 if _rng.randf() < 0.5 else -1.0
	for i in n:   # 돌이 깨지듯 이쪽저쪽 꺾인다(부드럽게 휘면 나무뿌리로 보인다)
		h = o.rotated(Vector3.UP, way * _rng.randf_range(0.15, 0.8))
		way = -way if _rng.randf() < 0.8 else way
		p += h * len / n * _rng.randf_range(0.7, 1.3)
		pts.append(p)
	rift(pts, half, 0.1, life, tint, 0.0, true)
	for k in 2:
		var j := 1 + k * 2
		var b := h.rotated(Vector3.UP, _rng.randf_range(0.6, 1.0) * (1.0 if _rng.randf() < 0.5 else -1.0))
		var q := pts[j] + b * len * _rng.randf_range(0.1, 0.17)
		rift(PackedVector3Array([pts[j], q, q + (b * 0.4 + o).normalized() * len * _rng.randf_range(0.08, 0.16)]), half * (0.6 - 0.2 * k), 0.08, life, tint, 0.05, true)


var _broken: Array[Dictionary] = []   ## 방금 깨진 자리 {at, r, t}


## 깨져 주저앉은 땅: 한 점에서 뻗는 가지만 있으면 거미 다리·나무뿌리로 보인다 → 가운데를 비운 갈래들을 옆 금이 이어 땅이 판으로 쪼개진다.
func shatter(at: Vector3, r: float, n: int, half: float, life: float, tint: Color, a0 := 0.0, wide := TAU, delay := 0.0) -> void:
	var g := Vector3(at.x, 0.0, at.z)
	var full := wide > TAU - 0.01
	var near := 0
	for k in range(_broken.size() - 1, -1, -1):
		if _now - float(_broken[k]["t"]) > 1.6:
			_broken.remove_at(k)
		elif g.distance_to(_broken[k]["at"]) < maxf(r, float(_broken[k]["r"])) * 0.7:
			near += 1
	_broken.append({"at": g, "r": r, "t": _now})
	if near > 0:   # 방금 깨진 땅을 또 깨면 금이 겹쳐 그물이 된다 → 이미 있는 금 밖으로 두어 갈래만 더 뻗는다
		for i in mini(2, n) if near < 3 else 0:
			var o := _flat_at(a0 + wide * _rng.randf())
			rift(_jag(g + o * r * _r(0.6, 0.75), g + o.rotated(Vector3.UP, _r(-0.3, 0.3)) * r * _r(1.05, 1.3), 0.22), half * _r(0.9, 1.3), 0.08, life, tint, delay, true)
		return
	var mids := PackedVector3Array()
	var outs := PackedVector3Array()
	for i in n:
		var a := a0 + wide * (i + 0.5 + _r(-0.3, 0.3)) / n
		var m := g + _flat_at(a) * r * _r(0.32, 0.55)
		mids.append(m)
		outs.append(g + _flat_at(a + _r(-0.3, 0.3)) * r * _r(0.75, 1.15))
	for i in n:
		var w := half * _r(0.8, 1.3)
		if i % 2 == 0:   # 가운데까지 닿는 갈래는 절반만
			rift(_jag(g + _flat() * r * 0.12, mids[i], 0.22), w, 0.05, life, tint, delay)
		rift(_jag(mids[i], outs[i], 0.22), w, 0.09, life, tint, delay + 0.03, true)
		if i < n - 1 or full:   # 갈래와 갈래를 잇는 금
			if i % 2 == 0 and n > 3 and _rng.randf() < 0.8:   # 이웃을 다 이으면 세모·그물이 된다 → 하나 걸러만
				rift(_jag(mids[i], mids[(i + 1) % n], 0.3), w * 0.7, 0.08, life, tint, delay + 0.05)


func _jag(a: Vector3, b: Vector3, k: float) -> PackedVector3Array:
	var out := PackedVector3Array([a])
	var side := (b - a).cross(Vector3.UP).normalized()
	var len := a.distance_to(b)
	var n := clampi(int(len / 0.6), 2, 6)
	for i in range(1, n):
		out.append(a.lerp(b, (i + _r(-0.25, 0.25)) / n) + side * _r(-k, k) * minf(len / n, 0.9))
	out.append(b)
	return out


## 터진 자리의 갈라진 틈(BoomFx.vein 대신). 이미 금이 가득하면 더 긋지 않는다.
func _fissure(at: Vector3, r: float, c: Color, life: float, power: float, delay: float) -> bool:
	if _rifts.size() > (70 if quality > 0 else 24):
		return true
	if c.b > c.r:   # 번개 금은 금세 식는다(푸른 줄이 남으면 네온 선으로 보인다)
		life = minf(life, 1.1)
	shatter(at, r, 3 if quality <= 0 else clampi(int(r * 0.6) + 2, 3, 5), clampf(0.05 + r * 0.025, 0.07, 0.2) * (1.0 if c.b <= c.r else 0.55), life,
		Color(c.r, c.g, c.b) * clampf(power, 0.5, 1.0) * (0.8 if c.b <= c.r else 0.2), _r(0.0, TAU), TAU, delay)
	return true


## 두 자리를 잇는 금(대검 마지막 타·불의 길): 곧은 빛줄 대신 꺾이며 갈라진 땅.
func split(from: Vector3, to: Vector3, width: float, hot := true) -> void:
	var d := to - from
	d.y = 0.0
	crack(from, d.normalized(), d.length() / 0.72, width * 0.16, 0.9, Color(1.0, 0.42, 0.1) if hot else GroundImpact.COLD_CRACK)


func _ring(at: Vector3, r: float, from: float, ang: float, wob := 0.12) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := maxi(5, int(absf(ang) * r / 0.9))
	for i in n + 1:
		var a := from + ang * float(i) / float(n)
		out.append(at + Vector3(cos(a), 0, sin(a)) * r * _r(1.0 - wob, 1.0 + wob))
	return out


## 땅에서 치솟아 life초 서 있다 도로 가라앉는 돌. lean = 기우는 쪽.
func stone(at: Vector3, tall: float, lean: Vector3, life: float, delay := 0.0) -> void:
	var mi := form._mesh(self, form.crag(), form._rock_mat, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.visible = false
	if tall > 1.4:   # 큰 바위는 곁에 작은 조각을 달고 솟는다
		var o := _flat_at(_rng.randf() * TAU)
		stone(at + o * tall * 0.3, tall * _r(0.35, 0.6), o * _r(0.25, 0.6), life * 0.9, delay + 0.02)
	_stones.append({"n": mi, "at": at, "h": tall, "w": tall * _r(0.8, 1.15) * (1.0 - 0.45 * smoothstep(1.8, 4.0, tall)), "up": (Vector3.UP + lean).normalized(), "yaw": _rng.randf() * TAU, "t": -delay, "life": life})


func _blade(f: float) -> Vector3:   ## 칼날 위 한 자리(0 칼밑 ~ 1 칼끝)
	var w := player_view.model.weapon if player_view.model != null else null
	if w == null or not w.is_inside_tree():
		return player_view.position + Vector3(0, 1.2, 0)
	return w.global_transform * Vector3(0, lerpf(0.4, 1.75, f), 0)


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> bool:
	match e["kind"]:
		&"skill_strike":
			var id := _skill(e["key"])
			if id == "eoksu" and int(e["i"]) == 0:
				_volley_up(_v3(e["pos"]), _v3(e["dir"]).normalized())   # 화살 다발은 RuneFx가 쏘고, 여기서는 힘과 빛을 더한다
			if not id in SKILLS:
				return false
			var at := _v3(e["pos"])
			var d := _v3(e["dir"]).normalized()
			var i := int(e["i"])
			match id:
				"hwatotbul":
					if i == 0:
						_altar(at, d, float(e["radius"]))
					elif i >= 2:
						_altar_stone(_v3(e["center"]), at)
				"deulbul":
					if i == 0:
						_wild_slam(at, d, float(e["radius"]))
					else:
						_wild_fires(e)
				"hankal":
					if i == 0:
						_iai(at, d)
				"gareuma":
					if i == 0:
						_sky_cut(at, d)
				"saetbyeol":
					_star_shot(d)
				"oejul":
					_string_shot(d)
			return true
		&"ring_wave":
			if str(e["look"]) == "fire_wall" or str(e["look"]) == "fire_wall_back":
				return _skill(e.get("skey", &"")) == "deulbul"   # 벽은 _wild_fires가 한 번에 그린다
		&"sky_wave":
			_sun_curtain(e)
		&"delayed_strike":
			if str(e.get("sub", "")) in ["sky_pillar", "sky_fall"] and _skill(e["key"]) == "eoksu":
				_pillar_down(_v3(e["center"]), float(e["radius"]), str(e["sub"]) == "sky_fall")
			match str(e.get("look", "")):
				"late_cut" when _skill(e["key"]) == "hankal":
					_iai_open(_v3(e["pos"]), _v3(e["dir"]).normalized())
					var arc := PackedVector3Array()
					for k in 3:
						arc.append(_v3(e["pos"]) + _v3(e["dir"]).normalized().rotated(Vector3.UP, 0.85 - 0.85 * k) * 4.7)
					_runes_in_fire(arc, e["key"], 1.0, 2.5, 0.05)
					return true
				"late_cut_far":
					_iai_far(_v3(e["pos"]), _v3(e["dir"]).normalized(), float(e["radius"]))
					return true
				"late_cut_three":
					_iai_three(_v3(e["pos"]), _v3(e["dir"]).normalized())
					return true
				"sky_rift":
					_sky_rift(_v3(e["a"]), _v3(e["b"]))
					var cut := PackedVector3Array()
					for k in 4:
						cut.append(_v3(e["a"]).lerp(_v3(e["b"]), 0.14 + 0.23 * k))
					_runes_in_fire(cut, e["key"], 1.3, 3.3, 0.06)
					return true
				"fire_pillar":
					if _skill(e["key"]) == "deulbul":
						rune.pillar(_v3(e["center"]), float(e["radius"]), e["key"])
						rune.blast(_v3(e["center"]), float(e["radius"]), 1.3)
						return true
				"star_burst":
					_star_burst(_v3(e["center"]), float(e["radius"]))
					return true
				"sun_shaft":
					_sun_shaft(_v3(e["center"]), float(e["radius"]))
					return true
		&"strings_pluck":
			if _zones.has(int(e["id"])):
				(_zones[int(e["id"])] as Dictionary)["pluck"] = 1.0
				return true
		&"strings_snap":
			if _zones.has(int(e["id"])):
				_strings_snap(_zones[int(e["id"])])
				return true
	return false


# ------------------------------------------------------------------ 잿불 제단: 불을 땅에 심는다 — 둥근 틈이 갈라지고 돌 여섯이 둘러선다

func _altar(at: Vector3, d: Vector3, r: float) -> void:
	var p := at + d * 0.7
	for k in 3:   # 한 바퀴 이어진 고른 원이 아니라 길이가 다른 틈 셋
		var a := TAU * float(k) / 3.0 + _r(0.0, 0.6)
		rift(_ring(at, r * 0.9, a, _r(1.2, 1.6), 0.09), 0.55, 0.22, 6.2, Color(1.0, 0.42, 0.1), 0.06)
	for k in 5:   # 칼 박힌 자리에서 둘레로 이어지는 금
		var o := _flat_at(TAU * float(k) / 5.0 + _r(-0.3, 0.3))
		rift(PackedVector3Array([p, p + o * r * 0.35 + _flat() * 0.4, at + o * r * _r(0.6, 0.82)]), 0.4, 0.1, 6.0)
	rune.boom.shell(p, 1.9, FIRE, 0.36, 0.1, 1.3, 1.5, 1.2, 0.8, 0.2)
	for i in 16 if quality > 0 else 6:
		var o2 := _flat()
		rune.boom.chunk(p + o2 * _r(0.2, 1.0), o2 * _r(1.0, 5.0) + Vector3(0, _r(4.0, 9.0), 0), _r(0.08, 0.32), _r(1.4, 2.4), FIRE, 0.9)
	rune.burn_bodies(at, r, 1.2)
	rune.sfx._impact.dust(p, 10, 0.8, 5.0, 1.8, 0.55, Vector3.ZERO, 0.0)
	rune.light(p + Vector3(0, 1.6, 0), RuneFx.FIRE_L, 13.0, r * 2.4 + 4.0, 0.7, 0.2)
	rune._shake(0.55)


static func _flat_at(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


func _altar_stone(p: Vector3, at: Vector3) -> void:
	var o := (p - at).normalized()
	var q := at + o * 4.3
	stone(q, _r(2.0, 2.5), -o * 0.28, 5.4)   # 큰 돌은 안쪽으로 굽어 제단을 감싼다
	stone(q + _flat() * 0.65, _r(0.8, 1.3), o * _r(0.1, 0.4), 5.4, 0.04)
	rune.boom.shell(q, 0.9, FIRE, 0.34, 0.12, 0.9, 1.6, 1.6, 0.9, 0.4)
	for i in 5:
		rune.boom.chunk(q, o.rotated(Vector3.UP, _r(-0.9, 0.9)) * _r(1.0, 4.0) + Vector3(0, _r(3.0, 7.0), 0), _r(0.07, 0.22), 1.6, FIRE, 0.7)
	rune.sfx._impact.dust(q, 2, 0.4, 2.6, 1.4, 0.45, o, 0.2)


# ------------------------------------------------------------------ 겁화: 끌고 달린 칼이 긁어 올린 불이 사방으로 번진다

func _wild_slam(at: Vector3, d: Vector3, r: float) -> void:
	var p := at + d * 1.2
	for k in 4:
		var o := d.rotated(Vector3.UP, (float(k) - 1.5) * 0.5 + _r(-0.1, 0.1))
		rift(PackedVector3Array([p - d * 0.5, p + o * r * 0.5 + _flat() * 0.3, p + o * r * _r(0.9, 1.3)]), 0.24, 0.08, 1.6)
	rune.boom.shell(p + d * 1.0, r * 0.5, FIRE, 0.32, 0.12, 1.0, 0.8, 1.5, 0.9, 0.3, d, 0.9)
	for i in 10 if quality > 0 else 4:
		rune.boom.chunk(p, (d + _flat() * 0.7) * _r(2.0, 6.0) + Vector3(0, _r(3.0, 7.0), 0), _r(0.07, 0.26), 1.7, FIRE, 0.8)
	rune.burn_bodies(at, r, 0.8)
	rune.light(p + Vector3(0, 1.4, 0), RuneFx.FIRE_L, 9.0, r + 5.0, 0.4, 0.2)
	rune._shake(0.35)


func _wild_fires(e: Dictionary) -> void:
	var srcs: Array = e.get("srcs", [e["pos"]])
	for s: Vector2 in srcs:
		var at := _v3(s)
		var full := float(e["radius"])
		staff._fire_ring(at, full, 14.0)
		rune.boom.shell(at, 2.0, FIRE, 0.3, 0.1, 0.8, 0.6, 1.7, 0.9, 0.3)
		rune.light(at + Vector3(0, 2.0, 0), RuneFx.FIRE_L, 12.0, float(e["radius"]) + 7.0, 0.8, 0.3)
		for k in 7 if quality > 0 else 3:   # 벽이 지나간 들판: 군데군데 타다 식는 자리
			var o := _flat() * float(e["radius"]) * _r(0.3, 0.9)
			var t := o.length() / 14.0
			rune._wait(t, rune.mark.bind("scorch", at + o, _r(0.9, 1.6), 3.0, Color(1.0, 0.3, 0.05), 1.8))
			rune._wait(t, rune.sfx._impact.dust.bind(at + o, 1, 0.4, 2.0, 1.6, 0.4, o.normalized(), 0.2))
			if k < 4:   # 벽이 지나가고도 붙어 타는 풀숲
				rune._wait(t, rune.volume.bind(RuneFx.Vol.GROUND, at + o, Vector3.RIGHT, Vector3(1.2, _r(0.9, 1.4), 1.2), _r(1.4, 2.2), 0.9, 0.8))
		for f: float in [0.25, 0.55, 0.85]:
			rune._wait(f * float(e["radius"]) / 14.0, rune.burn_bodies.bind(at, float(e["radius"]) * f, 1.2))
	rune._shake(0.4)


# ------------------------------------------------------------------ 일도양단: 소리 없는 쇠빛 한 줄 → 잠깐 멎었다가 → 벤 자리가 통째로 벌어진다

func _iai(at: Vector3, d: Vector3) -> void:
	var h := at + Vector3(0, 1.0, 0)
	var dir := Vector2(d.x, d.z)
	if rune.solid():   # 아직 불은 없다: 칼이 지나간 쪽으로 흙먼지가 호를 따라 찢겨 나간다(하얀 띠 금지)
		rune.volume(RuneFx.Vol.BLADE, at, d, Vector3(7.6, 1.5, 7.6), 0.3, 2.1, 0.5, deg_to_rad(-156.0), 5.8)
	else:
		rune.boom.arc(h, dir, 6.2, 5.0, deg_to_rad(-156.0), STEEL, 0.05, 0.34, 1.0, 0.12, 0.1)
	for i in 20 if quality > 0 else 8:   # 칼바람에 밀려난 흙과 재: 불은 아직 없다
		var a := d.rotated(Vector3.UP, _r(-1.3, 1.3))
		rune.fling(at + a * _r(2.0, 5.6) + Vector3(0, _r(0.4, 1.2), 0), a.cross(Vector3.UP) * _r(-9.0, -4.0) + a * _r(1.0, 5.0), _r(0.02, 0.05), _r(0.12, 0.3), Color(0.95, 0.88, 0.78, 1.5), 2.0, 2.0, 0.07)
	rune.light(at + d * 2.0 + Vector3(0, 1.6, 0), STEEL, 6.0, 9.0, 0.16)


func _iai_open(at: Vector3, d: Vector3) -> void:
	var h := at + Vector3(0, 0.95, 0)
	var a0 := atan2(d.z, d.x)
	rift(_ring(at, 4.6, a0 - 1.25, 2.5, 0.04), 0.55, 0.07, 3.0)   # 호를 따라 땅이 벌어진다
	rune.boom.arc(h, Vector2(d.x, d.z), 6.5, 3.4, deg_to_rad(156.0), FIRE, 0.07, 0.42, 0.7, 0.4, 0.1)
	for i in 11:   # 벌어진 틈에서 불의 장막이 칼이 지나간 차례로 솟는다
		var f := (float(i) + 0.5) / 11.0
		var o := d.rotated(Vector3.UP, lerpf(1.25, -1.25, f) + _r(-0.07, 0.07))
		var p := at + o * _r(4.3, 4.9)
		if i % 4 == 1:   # 벤 호를 따라 이어지는 불의 담 세 자락(껍질을 늘어놓으면 무늬 입힌 판으로 보인다)
			rune._wait(f * 0.1, rune.volume.bind(RuneFx.Vol.RIFT, at + d.rotated(Vector3.UP, lerpf(1.25, -1.25, f)) * 4.5, o.cross(Vector3.UP), Vector3(2.5, 2.7, 1.7), _r(0.75, 0.95), 1.0, 0.7, 1.0))
		if i % 2 == 1:
			continue
		stone(p + o * 0.4, _r(0.6, 1.2), o * _r(0.5, 0.9), _r(0.8, 1.4), 0.01 * i)
		for k in 2:
			rune.boom.chunk(p, o * _r(2.0, 7.0) + Vector3(0, _r(3.0, 8.0), 0), _r(0.07, 0.3), _r(1.4, 2.2), FIRE, 0.9)
	rune.burn_bodies(at + d * 3.0, 4.5, 1.3)
	rune.light(at + d * 3.4 + Vector3(0, 1.8, 0), RuneFx.FIRE_L, 9.0, 12.0, 0.5, 0.15)
	rune._shake(0.6)


## 두 번째 침묵: 갈라진 적마다 칼금이 하나씩 더 뻗어 뒤의 적까지 땅째 벌어진다.
func _iai_far(at: Vector3, d: Vector3, reach: float) -> void:
	var from: Array[Vector3] = []
	for en in world.enemies:
		var to := _v3(en.pos) - at
		if en.targetable() and from.size() < 4 and to.length() > 2.0 and to.length() < reach and to.normalized().dot(d) > 0.8:
			from.append(_v3(en.pos))
	if from.is_empty():
		from.append(at + d * 5.0)
	for i in from.size():
		var a := from[i] - d * 0.8
		var go := (d * 3.0 + (from[i] - at).normalized()).normalized()
		_cut_open(a, go, _r(4.2, 5.6), 0.32, 0.05 * i)
	rune.light(at + d * reach * 0.6 + Vector3(0, 1.8, 0), RuneFx.FIRE_L, 9.0, 12.0, 0.5, 0.15)
	rune._shake(0.5)


## 멈춘 세상: 멎은 사이에 그은 세 칼이 한꺼번에 벌어진다 — 엇갈린 골짜기 셋.
func _iai_three(at: Vector3, d: Vector3) -> void:
	var mid := at + d * 3.4
	for i in 3:
		var go := d.cross(Vector3.UP).rotated(Vector3.UP, [0.55, -0.5, 0.04][i])
		_cut_open(mid + d * [-0.9, 0.2, 1.5][i] - go * 4.4, go, 8.8, 0.46, 0.07 * i)
	rune.burn_bodies(mid, 5.0, 1.4)
	rune.light(mid + Vector3(0, 2.0, 0), RuneFx.FIRE_L, 13.0, 14.0, 0.6, 0.15)
	rune._shake(0.9)


## 칼금 하나가 벌어짐: 금이 달리고, 불의 담이 솟고, 가장자리 땅이 들린다.
func _cut_open(a: Vector3, go: Vector3, len: float, half: float, delay: float) -> void:
	var side := go.cross(Vector3.UP)
	rift(_line(a, a + go * len, 0.22), half, 0.08, 3.0, Color(1.0, 0.42, 0.1), delay)
	rune._wait(delay + 0.03, rune.volume.bind(RuneFx.Vol.RIFT, a + go * len * 0.5, go, Vector3(len * 0.52, 1.5 + half * 3.0, 0.7 + half), _r(0.6, 0.8), 1.0, 0.7))
	for i in 5 if quality > 0 else 2:
		var p := a + go * len * _r(0.1, 0.9)
		var s := -1.0 if i % 2 == 0 else 1.0
		stone(p + side * s * (half + 0.2), _r(0.5, 1.0), side * s * _r(0.5, 0.9), _r(1.0, 1.8), delay + 0.02 * i)
		rune.boom.chunk(p, side * s * _r(1.5, 5.0) + Vector3(0, _r(3.0, 8.0), 0), _r(0.08, 0.28), _r(1.3, 2.0), RuneFx.FIRE, 0.9, delay)
	rune.sfx._impact.dust(a + go * len * 0.5, 3, len * 0.3, 2.6, 1.4, 0.35, go, 0.3)


# ------------------------------------------------------------------ 천지 양단: 칼금 한 줄이 끝까지 달리고 → 땅이 골짜기로 벌어져 불이 치솟는다

## 치솟는 불에서 그 기술의 룬 돌이 차례로 떠올라 홈을 태우다 깨진다. 불이 잦아든 땅에는 룬 꼴 자국이 달궈진 채 남는다.
func _runes_in_fire(pts: PackedVector3Array, key: Variant, size: float, rise: float, step: float) -> void:
	var id := rune.rune_of(key)
	if id == "" or quality < 1:
		return
	for i in pts.size():
		var p := pts[i]
		var hold := 0.42 + 0.04 * i
		rune._wait(0.06 + step * i, func() -> void:
			var rec := rune.relic.show_rune(id, p, size * _r(0.9, 1.1), hold, 0.8, rise, _r(-0.5, 0.5))
			if not rec.is_empty():
				rec["v"] = Vector3(0, 0.55, 0))
		rune._wait(0.3 + step * i, rune.relic.press.bind(id, p, size * 1.35, 4.2))


func _sky_cut(at: Vector3, d: Vector3) -> void:
	var b := at + d * 24.0
	rift(_line(at + d * 0.8, b, 0.18), 0.2, 0.16, 0.5)
	# 위에서 비스듬히 내려 그은 큰 불칼 하나: 앞으로 길게 뻗으며 땅에 닿는다
	var dir := Vector2(d.x, d.z)
	rune.boom.arc(at + Vector3(0, 1.5, 0), dir, 6.4, 1.6, deg_to_rad(105.0), FIRE, 0.05, 0.36, 1.35, 0.55, -2.6)
	var side := d.cross(Vector3.UP)
	for i in 16 if quality > 0 else 8:   # 칼금을 따라 달려 나가는 쇠빛 줄기들
		var f := _r(0.0, 1.0)
		rune.fling(at + d * (1.0 + 20.0 * f) + side * _r(-0.35, 0.35) + Vector3(0, _r(0.1, 1.8), 0), d * _r(26.0, 48.0), _r(0.03, 0.09), _r(0.12, 0.26), Color(1.0, 0.58, 0.24, 1.3), 0.0, 1.0, 0.07, f * 0.14)
	for i in 6:
		rune._wait(0.025 * i, rune.sfx._impact.dust.bind(at + d * (2.0 + 4.0 * i), 2, 0.4, 3.0, 1.4, 0.4, d, 0.3))
	rune.light(at + d * 3.0 + Vector3(0, 1.6, 0), STEEL, 8.0, 11.0, 0.22)
	rune._shake(0.3)


func _line(a: Vector3, b: Vector3, wob: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var side := (b - a).normalized().cross(Vector3.UP)
	var n := maxi(2, int(a.distance_to(b) / 1.3))
	for i in n + 1:
		out.append(a.lerp(b, float(i) / float(n)) + side * _r(-wob, wob))
	return out


func _sky_rift(a: Vector3, b: Vector3) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP)
	var len := a.distance_to(b)
	rift(_line(a, b, 0.3), 1.35, 0.09, 4.2)
	var n := int(len / 1.15)
	for i in n:
		var f := (float(i) + 0.5) / float(n)
		var w := sqrt(clampf(4.0 * f * (1.0 - f), 0.1, 1.0))
		for s: float in [-1.0, 1.0]:   # 양쪽 땅이 들리며 밀려난 돌판
			if _rng.randf() < 0.82:
				stone(a + d * len * f + side * s * (1.0 * w + _r(0.15, 0.45)), _r(0.8, 1.9) * (0.6 + 0.4 * w), side * s * _r(0.45, 0.9) + d * _r(-0.2, 0.2), _r(1.8, 3.4), f * 0.09)
		if i % 2 == 0:
			var p := a + d * (len * f + _r(-0.7, 0.7)) + side * _r(-0.4, 0.4)
			for k in 2:
				rune.boom.chunk(p, side * _r(-5.0, 5.0) + Vector3(0, _r(5.0, 11.0), 0), _r(0.1, 0.42), _r(1.6, 2.6), FIRE, 1.0, f * 0.09)
	var walls := maxi(2, int(len / 4.6))
	for i in walls:   # 벌어진 골짜기에서 치솟는 불의 벽: 가운데가 가장 높고, 칼이 달린 차례로 이어 솟는다
		var f := (float(i) + 0.5) / float(walls)
		var w := sqrt(clampf(4.0 * f * (1.0 - f), 0.25, 1.0))
		rune._wait(f * 0.12, rune.volume.bind(RuneFx.Vol.RIFT, a + d * len * f, d, Vector3(len / float(walls) * 0.78, 3.6 * w, 2.3 * w), _r(0.85, 1.1), 1.05, 0.8))
		rune._wait(f * 0.12 + 0.5, rune.volume.bind(RuneFx.Vol.GROUND, a + d * (len * f + _r(-1.0, 1.0)), d, Vector3(1.7, 1.1, 0.8), _r(1.6, 2.4), 0.9, 0.7))
	for f: float in [0.18, 0.5, 0.82]:
		rune.light(a + d * len * f + Vector3(0, 1.8, 0), RuneFx.FIRE_L, 8.0, 11.0, 0.9, 0.2)
		rune.burn_bodies(a + d * len * f, len * 0.2, 1.4)
	rune._shake(0.9)


# ------------------------------------------------------------------ 샛별 저격

func _star_shot(d: Vector3) -> void:
	var tip := player_view.model.bow_tip() if player_view.model != null else player_view.position + Vector3(0, 1.3, 0)
	var side := d.cross(Vector3.UP)
	for i in 22 if quality > 0 else 8:
		var f := _r(0.0, 1.0)
		rune.fling(tip + d * f * 14.0 + side * _r(-0.3, 0.3) + Vector3(0, _r(-0.3, 0.3), 0), d * _r(20.0, 44.0), _r(0.03, 0.08), _r(0.12, 0.3), Color(STAR, 1.8), 0.0, 1.2, 0.12, f * 0.2, 0.0, 0.3)
	var foot := player_view.position
	rift(PackedVector3Array([foot + d * 0.5, foot + d * 1.5 + side * 0.3, foot + d * 2.8]), 0.18, 0.06, 1.6, Color(1.0, 0.7, 0.32))
	rune.sfx._impact.dust(foot, 8, 0.5, 4.0, 1.5, 0.45, -d, 0.3)
	rune.light(tip, SUN_L, 9.0, 10.0, 0.25)
	rune._shake(0.35)


## 별이 터진다: 둥근 불덩이가 아니라 여섯 갈래 긴 빛살과 떨어지는 별 조각.
func _star_burst(at: Vector3, r: float) -> void:
	var a0 := _rng.randf() * TAU
	for k in 6:
		var o := _flat_at(a0 + TAU * float(k) / 6.0)
		var far := r * (1.5 if k % 2 == 0 else 0.95)
		if k < 3:   # 틈은 가운데를 지나 맞은편까지 이어진다(떨어진 잎 여섯처럼 보이지 않게)
			var far2 := r * (0.95 if k % 2 == 0 else 1.5)
			rift(_line(at - o * far2, at + o * far, 0.22), 0.24, 0.05, 2.2, Color(1.0, 0.72, 0.34))
		for i in 6 if quality > 0 else 3:
			rune.fling(at + Vector3(0, 0.7, 0), (o + _flat() * 0.08) * _r(14.0, 30.0) * (1.0 if k % 2 == 0 else 0.65) + Vector3(0, _r(0.0, 5.0), 0), _r(0.05, 0.13), _r(0.18, 0.4), Color(STAR, 2.2), 5.0, 2.0, 0.13)
	rune.boom.shell(at + Vector3(0, 0.3, 0), r * 0.62, Color(1.0, 0.72, 0.36), 0.36, 0.1, 1.4, 1.2, 1.7, 1.0, 0.1)
	for i in 12 if quality > 0 else 5:
		var o2 := _flat()
		rune.boom.chunk(at + Vector3(0, 0.6, 0), o2 * _r(2.0, 7.0) + Vector3(0, _r(4.0, 10.0), 0), _r(0.06, 0.24), _r(1.4, 2.4), STAR, 1.2)
	rune.burn_bodies(at, r, 1.0, SUN_L)
	rune.light(at + Vector3(0, 1.6, 0), SUN_L, 13.0, r * 2.0 + 5.0, 0.5, 0.1)
	rune._shake(0.45)


# ------------------------------------------------------------------ 하늘을 매는 시위: 하늘에서 내려온 줄이 땅에 매여 떨다 한꺼번에 튕긴다

func _string_shot(d: Vector3) -> void:
	var tip := player_view.model.bow_tip() if player_view.model != null else player_view.position + Vector3(0, 1.6, 0)
	var side := d.cross(Vector3.UP)
	for i in 8:
		var v := (d * 0.56 + Vector3.UP * 0.83 + side * lerpf(-0.4, 0.4, float(i) / 7.0)).normalized() * 60.0
		for k in 3:
			rune.fling(tip + v * 0.01 * k, v, _r(0.04, 0.09), 0.3, Color(STAR, 2.0), 0.0, 0.0, 0.09, 0.012 * i)
	rune.light(tip, SUN_L, 6.0, 8.0, 0.3)


func _strings_on(rec: Dictionary, z: Dictionary) -> void:
	var arr: Array = []
	var segs: Array = world.combat.string_segs(z)
	for j in segs.size():
		var a := _v3(segs[j][0])
		var b := _v3(segs[j][1])
		var parts: Array = []
		for k in 14:   # 줄 하나 = 처지고 떨리는 열네 마디
			var part := form._mesh(self, _cord, _cord_mat, 0.0)
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			parts.append(part)
		arr.append({"a": a, "b": b, "parts": parts, "ph": _r(0.0, 6.0), "high": _r(0.35, 1.5), "born": 0.03 * absf(float(j) - 3.5)})
	_cord_mat.set_shader_parameter(&"along", _v3(z["dir"]).normalized())
	rec.merge({"cords": arr, "pluck": 0.0, "tied": false})
	rec["light"] = rune.light(_v3(z["pos"], 2.0), SUN_L, 3.5, float(z["r"]) * 1.1, 99.0, 0.05)


func _tick_strings(rec: Dictionary, dt: float) -> void:
	var t := float(rec["t"])
	rec["pluck"] = maxf(0.0, float(rec["pluck"]) - dt * 3.2)
	var pl := float(rec["pluck"])
	var tight := smoothstep(0.42, 0.52, t)
	_cord_mat.set_shader_parameter(&"clock", _now)
	_cord_mat.set_shader_parameter(&"pluck", pl)
	for c: Dictionary in rec["cords"]:
		var a: Vector3 = c["a"]
		var b: Vector3 = c["b"]
		var d := (b - a).normalized()
		var side := d.cross(Vector3.UP)
		var fall := smoothstep(0.14 + float(c["born"]), 0.46 + float(c["born"]), t)   # 하늘에서 내려와 0.98초(동작)쯤 땅에 매인다
		var up := lerpf(15.0, float(c["high"]), fall * fall)
		var prev := Vector3.ZERO
		var parts: Array = c["parts"]
		for k in parts.size() + 1:
			var f := float(k) / float(parts.size())
			var arch := pow(sin(PI * f), lerpf(1.0, 0.4, tight))   # 매이면 끝에서 가파르게 땅으로 꽂힌다
			var shiver := sin(PI * f * 3.0 + _now * 46.0 + float(c["ph"])) * (0.02 + 0.32 * pl) + sin(PI * f * 7.0 - _now * 71.0) * 0.1 * pl
			var p := a.lerp(b, f) + Vector3(0, up * arch + 0.08 + shiver * arch * 0.6, 0) + side * (shiver * arch + (1.0 - tight) * sin(f * 6.0 + _now * 5.0) * 0.5)
			if k > 0:
				var m := parts[k - 1] as MeshInstance3D
				var v := p - prev
				var y := v.normalized()
				var x := y.cross(Vector3.UP).normalized() if absf(y.y) < 0.99 else Vector3.RIGHT
				var w := (0.06 + 0.04 * pl + 0.05 * pow(absf(f - 0.5) * 2.0, 6.0)) * smoothstep(0.1, 0.3, t)   # 매인 끝은 매듭처럼 굵다
				m.global_transform = Transform3D(Basis(x * w, y * v.length(), x.cross(y) * w), (p + prev) * 0.5)
			prev = p
		if tight > 0.5 and _rng.randf() < dt * 26.0:   # 줄에서 흘러 땅으로 떨어지는 빛 부스러기
			var g := a.lerp(b, _r(0.04, 0.96)) + Vector3(0, _r(0.5, 0.9), 0)
			rune.fling(g, d * _r(-2.0, 2.0) + Vector3(0, _r(-1.0, 0.6), 0), _r(0.03, 0.06), _r(0.3, 0.7), Color(STAR, 1.8), 5.0, 0.4, 0.06, 0.0, 0.2, 0.4)
		if pl > 0.3 and _rng.randf() < dt * 60.0:
			var q := a.lerp(b, _r(0.1, 0.9)) + Vector3(0, _r(0.3, 0.9), 0)
			rune.fling(q, side * _r(-5.0, 5.0) + Vector3(0, _r(1.0, 5.0), 0), _r(0.03, 0.06), _r(0.2, 0.5), Color(STAR, 2.0), 6.0, 1.0, 0.08)
	if tight >= 1.0 and not bool(rec["tied"]):   # 땅에 매이는 순간: 말뚝 자리마다 흙이 튀고 틈이 벌어진다
		rec["tied"] = true
		rec["pluck"] = 0.8
		for c: Dictionary in rec["cords"]:
			for p: Vector3 in [c["a"], c["b"]]:
				rune.sfx._impact.dust(p, 1, 0.3, 2.4, 1.1, 0.4, Vector3.ZERO, 0.0)
				stone(p, _r(0.8, 1.3), _flat() * 0.35, 3.6)
				stone(p + _flat() * 0.4, _r(0.4, 0.7), _flat() * 0.6, 3.6)
				for i in 3:
					rune.boom.chunk(p, _flat() * _r(1.0, 4.0) + Vector3(0, _r(3.0, 6.0), 0), _r(0.05, 0.16), 1.3, STAR, 0.7)
		rune._shake(0.3)
	var li := int(rec["light"])
	if li >= 0:
		rune._light_d[li]["e"] = 3.0 + 6.0 * pl


func _strings_snap(rec: Dictionary) -> void:
	if not rec.has("cords"):
		return
	for c: Dictionary in rec["cords"]:
		var a: Vector3 = c["a"]
		var b: Vector3 = c["b"]
		var d := (b - a).normalized()
		var side := d.cross(Vector3.UP)
		rift(_line(a.lerp(b, _r(0.05, 0.2)), a.lerp(b, _r(0.8, 0.95)), 0.2), 0.24, 0.07, 2.4, Color(1.0, 0.7, 0.32))
		for i in 16 if quality > 0 else 6:
			var p := a.lerp(b, _rng.randf()) + Vector3(0, _r(0.2, 1.0), 0)
			var s := -1.0 if _rng.randf() < 0.5 else 1.0
			rune.fling(p, side * s * _r(5.0, 16.0) + d * _r(-6.0, 6.0) + Vector3(0, _r(1.0, 8.0), 0), _r(0.04, 0.1), _r(0.2, 0.5), Color(STAR, 2.2), 9.0, 1.4, 0.12)
		for f: float in [0.3, 0.7]:
			var q := a.lerp(b, f + _r(-0.1, 0.1))
			rune.boom.shell(q, 1.1, Color(1.0, 0.72, 0.36), 0.3, 0.1, 0.9, 1.0, 1.8, 0.9, 0.1)
			rune.boom.chunk(q, _flat() * 3.0 + Vector3(0, _r(4.0, 8.0), 0), _r(0.1, 0.24), 1.7, STAR, 0.9)
	rune.light(rec["pos"] + Vector3(0, 3.0, 0), SUN_L, 14.0, 18.0, 0.5)
	rune._shake(0.7)


# ------------------------------------------------------------------ 광휘의 비: 구름 틈으로 볕이 들고 빛나는 비가 비스듬히 내린다

func _rain_on(rec: Dictionary, z: Dictionary) -> void:
	var n := Node3D.new()
	add_child(n)
	var up := Vector3(-3.4, 15.0, -2.6).normalized()
	var mats: Array = []
	for i in 5:   # 구름 틈으로 드는 볕: 굵기가 다른 부드러운 기둥 다섯(선이 아니라 넓은 빛)
		var cone := CylinderMesh.new()
		cone.top_radius = [0.9, 0.6, 1.2, 0.7, 2.6][i]
		cone.bottom_radius = [1.6, 1.1, 1.9, 1.3, 5.4][i]
		cone.height = 16.0
		cone.cap_top = false
		cone.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = BEAM
		m.set_shader_parameter(&"tint", Color(1.0, 0.76, 0.42))
		m.set_shader_parameter(&"noise3", RuneFx.NOISE3)
		m.set_shader_parameter(&"seed", 0.37 * i)
		m.set_shader_parameter(&"strength", 0.0)
		var mi := form._mesh(n, cone, m, 50.0)
		mi.basis = Basis(Quaternion(Vector3.UP, up))
		mi.position = up * 7.9 + (_flat_at(TAU * i / 4.0 + 0.5) * float(z["r"]) * _r(0.35, 0.68) if i < 4 else Vector3.ZERO)
		mats.append(m)
	rec["beams"] = n
	rec["bm"] = mats
	rec["light"] = rune.light(_v3(z["pos"], 4.0), SUN_L, 9.0, float(z["r"]) * 2.0 + 3.0, 99.0, 0.06)


func _tick_rain(rec: Dictionary, z: Dictionary, dt: float) -> void:
	var t := float(rec["t"])
	var at: Vector3 = rec["pos"]
	var r := float(z["r"])
	(rec["beams"] as Node3D).position = at
	(rec["beams"] as Node3D).rotation.y = 0.12 * sin(_now * 0.7)
	var mats: Array = rec["bm"]
	for i in mats.size():
		(mats[i] as ShaderMaterial).set_shader_parameter(&"clock", _now)
		(mats[i] as ShaderMaterial).set_shader_parameter(&"strength", (0.62 if i < 4 else 0.3) * smoothstep(0.05 * i, 0.05 * i + 0.35, t) * clampf(float(z["left"]) / 0.4, 0.0, 1.0) * (0.8 + 0.2 * sin(_now * 2.3 + i * 1.7)))
	var li := int(rec["light"])
	if li >= 0:
		rune._lights[li].position = at + Vector3(0, 3.8, 0)
	rec["acc"] = float(rec["acc"]) + dt
	var every := 0.012 if quality > 0 else 0.04
	var v := Vector3(5.2, -34.0, 4.0)
	while float(rec["acc"]) > every:   # 비 = 빛으로 달군 화살: 땅에 박혀 잠깐 식는다
		rec["acc"] = float(rec["acc"]) - every
		var p := at + _flat() * sqrt(_rng.randf()) * r
		rune.arrow_fall(p, v * _r(0.9, 1.15) + _flat() * 1.6, _r(0.9, 1.35), 0.24, _r(0.5, 1.0), Color(1.0, 0.76, 0.36), 2.4)
		rune.fling(p - v * 0.24, v, _r(0.05, 0.1), 0.24, Color(1.0, 0.8, 0.46, 2.0), 0.0, 0.0, 0.07)
		for k in 3:
			rune.fling(p + Vector3(0, 0.05, 0), _flat() * _r(0.8, 3.0) + Vector3(0, _r(1.6, 4.2), 0), _r(0.03, 0.05), _r(0.18, 0.36), Color(1.0, 0.78, 0.44, 2.0), 13.0, 0.5, 0.05, 0.24)
	rec["acc2"] = float(rec["acc2"]) + dt
	if float(rec["acc2"]) > 0.12:
		rec["acc2"] = 0.0
		var g := at + _flat() * sqrt(_rng.randf()) * r * 0.85
		rune.mark("scorch", g, _r(0.7, 1.2), 1.8, Color(1.0, 0.6, 0.22), 2.2)
		rune.boom.shell(g, _r(0.5, 0.9), Color(1.0, 0.7, 0.34), 0.26, 0.08, 0.9, 0.9, 1.7, 0.8, 0.15)
		rune.sfx._impact.dust(g, 1, 0.3, 2.4, 1.0, 0.35, Vector3.ZERO, 0.0)


# ------------------------------------------------------------------ 멸망의 화살비: 버틴 발밑이 갈라지며 다발이 솟고 → 불빛이 화살과 함께 훑고 → 기둥 화살이 땅을 쪼갠다

func _volley_up(at: Vector3, d: Vector3) -> void:
	for a: float in [0.5, 2.3, 3.9, 5.4]:
		crack(at, _flat_at(a), _r(1.1, 1.9), 0.13, 1.6, SUN_L)
	rune.boom.shell(at + d * 0.7 + Vector3(0, 1.5, 0), 0.8, Color(1.0, 0.7, 0.32), 0.26, 0.08, 0.8, 1.7, 2.0, 0.8, 0.0, Vector3.UP, 0.7)
	for i in 16 if quality > 0 else 6:
		var o := _flat()
		rune.fling(at + o * _r(0.3, 0.8) + Vector3(0, 0.1, 0), o * _r(2.5, 6.0) + Vector3(0, _r(0.6, 3.0), 0), _r(0.03, 0.06), _r(0.25, 0.5), Color(0.9, 0.62, 0.34, 1.1), 9.0, 1.5, 0.05)
	rune.light(at + Vector3(0, 2.4, 0), SUN_L, 12.0, 11.0, 0.45)
	rune._shake(0.3)


## 물결 앞머리와 함께 달리는 볕: 화살이 꽂히는 줄을 따라 불빛이 훑고, 닿은 땅이 튄다.
func _sun_curtain(e: Dictionary) -> void:
	var d := _v3(e["dir"]).normalized()
	var side := Vector3(-d.z, 0, d.x)
	var half := float(e["half"])
	_curtains.append({"o": _v3(e["pos"]), "d": d, "side": side, "half": half, "a": float(e["from"]), "b": float(e["to"]),
		"v": float(e["speed"]), "t": -float(e["delay"]), "acc": 0.0})


func _tick_curtains(dt: float) -> void:
	for i in range(_curtains.size() - 1, -1, -1):
		var c := _curtains[i]
		c["t"] = float(c["t"]) + dt
		var t := float(c["t"])
		var all := absf(float(c["a"]) - float(c["b"])) / float(c["v"])
		if t > all + 0.3:
			_curtains.remove_at(i)
			continue
		if t < -0.2:
			continue
		var at: Vector3 = (c["o"] as Vector3) + (c["d"] as Vector3) * lerpf(float(c["a"]), float(c["b"]), clampf(t / all, 0.0, 1.0))
		c["acc"] = float(c["acc"]) + dt
		if t < 0.0 or t > all or float(c["acc"]) < 0.07:
			continue
		c["acc"] = 0.0
		if fposmod(t, 0.14) < 0.075:   # 물결 머리와 함께 달리는 진짜 불빛(허공의 빛기둥은 납작한 띠로 보여 뺐다)
			rune.light(at + (c["side"] as Vector3) * _r(-0.5, 0.5) * float(c["half"]) + Vector3(0, 2.2, 0), SUN_L, 5.0, 8.0, 0.4)
		for k in 3 if quality > 0 else 1:
			var p := at + (c["side"] as Vector3) * _r(-0.65, 0.65) * float(c["half"])
			if p.distance_to(_v3(world.player.pos)) > 13.0:
				continue
			rune.sfx._impact.dust(p, 2, 0.4, 3.0, 1.1, 0.4, -(c["d"] as Vector3), 0.0)
			rune.mark("scorch", p, _r(0.8, 1.3), 2.2, Color(1.0, 0.56, 0.2), 1.6)
			for q in 2:
				rune.boom.chunk(p, -(c["d"] as Vector3) * _r(1.0, 4.0) + _flat() * 1.5 + Vector3(0, _r(2.5, 5.5), 0), _r(0.05, 0.14), _r(0.8, 1.3), FIRE, 0.25)


func _pillar_down(at: Vector3, r: float, giant: bool) -> void:
	var n := 9 if giant else 5
	var a0 := _r(0.0, TAU)
	rune._wait(0.06, func() -> void:
		shatter(at, r * 1.45, n, 0.1 + 0.03 * r, 2.6 if giant else 1.9, Color(1.0, 0.64, 0.26), a0)
		rune.boom.shell(at, r * 0.95, Color(1.0, 0.66, 0.3), 0.42, 0.12, 0.75, 1.0, 1.9, 1.0, 0.35)
		for k in (26 if giant else 9) if quality > 0 else 4:
			rune.boom.chunk(at + _flat() * r * 0.3, _flat() * _r(2.0, 5.0) * sqrt(r) + Vector3(0, _r(4.0, 8.0), 0) * sqrt(r * 0.6), _r(0.08, 0.26) * (1.8 if giant else 1.0), _r(1.3, 2.1), FIRE, 0.5)
		rune.burn_bodies(at, r, 0.9, SUN_L)
		rune.light(at + Vector3(0, 2.0, 0), SUN_L, 16.0 if giant else 10.0, r * 2.2 + 6.0, 0.7 if giant else 0.45))


func _sun_shaft(at: Vector3, r: float) -> void:
	staff._ray(at + Vector3(-3.4, 15.0, -2.6), at - Vector3(0, 0.6, 0), r * 0.95, 0.7)
	rune.boom.shell(at, r * 0.8, Color(1.0, 0.74, 0.38), 0.4, 0.14, 1.2, 0.8, 1.8, 1.0, 0.1)
	for k in 5:
		var o := _flat_at(TAU * k / 5.0 + _r(-0.3, 0.3))
		rift(PackedVector3Array([at + o * 0.2, at + o * r * 0.6 + _flat() * 0.2, at + o * r * _r(1.0, 1.4)]), 0.24, 0.07, 2.4, Color(1.0, 0.72, 0.34))
	for i in 14 if quality > 0 else 5:
		rune.boom.chunk(at + _flat() * 0.6, _flat() * _r(2.0, 6.0) + Vector3(0, _r(4.0, 9.0), 0), _r(0.07, 0.26), _r(1.4, 2.2), STAR, 1.0)
	rune.burn_bodies(at, r, 1.0, SUN_L)
	rune.light(at + Vector3(0, 2.4, 0), SUN_L, 15.0, r * 2.0 + 7.0, 0.6)
	rune._shake(0.5)


# ------------------------------------------------------------------ 예비 동작

## 힘이 모이는 모습은 기술마다 다르다: 제단 = 땅의 불씨가 칼로 빨려 오름, 겁화 = 끌린 칼끝이 땅을 긁음, 일도양단 = 숨죽임(빛이 줄어듦 없이 가는 쇠빛만),
## 천지 양단 = 머리 위 칼에 불이 감김, 샛별 = 별 부스러기가 촉으로 모임.
func _tick_prep(dt: float) -> void:
	var pl := world.player
	if pl.act != Player.Act.SKILL or player_view == null or player_view.model == null:
		_last_t = -1.0
		return
	var t := pl.act_t
	_acc += dt
	var foot := player_view.position
	match _skill(pl.skill_key):
		"hwatotbul":
			if t > 0.25 and t < 0.95:
				while _acc > 0.016:
					_acc -= 0.016
					var o := _flat() * _r(1.6, 5.0)
					var to := _blade(_rng.randf())
					var life := _r(0.25, 0.4)
					var from := foot + o + Vector3(0, 0.1, 0)
					rune.fling(from, (to - from) / life, _r(0.04, 0.08), life, Color(1.0, 0.36, 0.08, 1.0 + 0.6 * t), 0.0, 0.0, 0.02, 0.0, 0.5, 0.3)
				if fposmod(t, 0.08) < dt:
					rune.light(_blade(0.6), RuneFx.FIRE_L, 2.0 + 7.0 * t, 6.0, 0.14)
		"deulbul":
			if t > 0.58 and t < 1.02:
				var tip := _blade(1.0)
				var g := Vector3(tip.x, 0.05, tip.z)
				var back := -_v3(pl.skill_dir)
				while _acc > 0.006:
					_acc -= 0.006
					rune.fling(g, back * _r(3.0, 11.0) + _flat() * 2.0 + Vector3(0, _r(1.0, 7.0), 0), _r(0.03, 0.1), _r(0.2, 0.6), Color(1.0, 0.54, 0.16, 2.2), 12.0, 0.8, 0.08, 0.0, 0.0, 0.7)
				if _last_t < 0.0 or fposmod(t, 0.066) < dt:
					rune.mark("scorch", g, 0.75, 2.6, Color(1.0, 0.36, 0.07), 2.4)
					rune.boom.shell(g, 0.8, FIRE, 0.4, 0.14, 0.9, 1.3, 1.8, 0.8, 0.4, back, 0.5)
					rune.boom.chunk(g, back * _r(1.0, 4.0) + _flat() + Vector3(0, _r(2.0, 5.0), 0), _r(0.06, 0.18), 1.3, FIRE, 0.8)
					rune.light(g + Vector3(0, 0.8, 0), RuneFx.FIRE_L, 5.0, 5.0, 0.25)
		"hankal":
			if t > 0.15 and t < 0.46 and _acc > 0.03:   # 칼집 없는 칼을 재는 숨: 날을 훑는 쇠빛 하나
				_acc = 0.0
				rune.fling(_blade(smoothstep(0.15, 0.46, t)), Vector3(0, 0.3, 0), 0.06, 0.12, Color(0.95, 0.88, 0.76, 2.0), 0.0, 0.0, 0.05)
		"gareuma":
			if t > 0.2 and t < 0.6:
				while _acc > 0.004:
					_acc -= 0.004
					var p := _blade(_rng.randf())
					rune.fling(p + _flat() * 0.15, Vector3(_r(-0.6, 0.6), _r(1.5, 4.5), _r(-0.6, 0.6)), _r(0.1, 0.24), _r(0.16, 0.34), Color(1.0, 0.54, 0.16, 1.6 + 1.5 * t), -4.0, 1.0, 0.07, 0.0, 0.1, 0.5)
				if fposmod(t, 0.07) < dt:
					rune.light(_blade(0.7), RuneFx.FIRE_L, 3.0 + 9.0 * t, 7.0, 0.12)
		"saetbyeol":
			if t < 0.6:
				var tip2 := player_view.model.bow_tip()
				while _acc > 0.012:
					_acc -= 0.012
					var o2 := Vector3(_r(-1, 1), _r(0.0, 1.0), _r(-1, 1)).normalized() * _r(1.2, 3.4)
					var l2 := _r(0.16, 0.3)
					rune.fling(tip2 + o2, -o2 / l2, _r(0.02, 0.05), l2, Color(STAR, 1.0 + 2.0 * t), 0.0, 0.0, 0.08)
				if _last_t < 0.22 and t >= 0.22:   # 활 아래 끝이 땅에 박힘
					rune.sfx._impact.dust(foot + _v3(pl.skill_dir) * 0.5, 4, 0.3, 2.4, 1.1, 0.4, Vector3.ZERO, 0.0)
					rune._shake(0.12)
		_:
			_acc = 0.0
	_acc = minf(_acc, 0.05)
	_last_t = t


# ------------------------------------------------------------------ 매 프레임

func render(dt: float) -> void:
	_now += dt
	if world.combat == null:
		return
	_tick_prep(dt)
	_tick_curtains(dt)
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if not owns(z):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			var nw := {"kind": str(z["kind"]), "t": 0.0, "acc": 0.0, "acc2": 0.0, "light": -1, "pos": _v3(z["pos"])}
			if str(z["kind"]) == "sky_strings":
				_strings_on(nw, z)
			else:
				_rain_on(nw, z)
			_zones[id] = nw
		var rec: Dictionary = _zones[id]
		rec["t"] = float(rec["t"]) + dt
		rec["pos"] = (rec["pos"] as Vector3).lerp(_v3(z["pos"]), 1.0 - exp(-dt * 14.0))
		if str(rec["kind"]) == "sky_strings":
			_tick_strings(rec, dt)
		else:
			_tick_rain(rec, z, dt)
	for id: int in _zones.keys():
		if not seen.has(id):
			_zone_off(_zones[id])
			_zones.erase(id)
	var i := 0
	while i < _rifts.size():
		var f := _rifts[i]
		f["t"] = float(f["t"]) + dt
		var t := float(f["t"])
		var life := float(f["life"])
		if t >= life:
			(f["n"] as Node3D).queue_free()
			_rifts.remove_at(i)
			continue
		i += 1
		var m: ShaderMaterial = f["m"]
		var u := clampf(t / float(f["run"]), 0.0, 1.0)
		m.set_shader_parameter(&"clock", _now)
		m.set_shader_parameter(&"grow", u)
		m.set_shader_parameter(&"wide", smoothstep(0.0, 1.0, u) * (1.0 + 0.25 * exp(-pow((t - float(f["run"])) / 0.05, 2.0))) * (1.0 - 0.45 * smoothstep(life * 0.6, life, t)))
		m.set_shader_parameter(&"heat", (0.62 + 1.1 * exp(-maxf(t, 0.0) * 4.0)) * (1.0 - 0.85 * smoothstep(life * 0.35, life * 0.9, t)))   # 터질 땐 희게, 곧 벌겋게, 끝엔 검게 식는다
		m.set_shader_parameter(&"gain", 1.0 - smoothstep(life * 0.8, life, t))
	i = 0
	while i < _stones.size():
		var s := _stones[i]
		s["t"] = float(s["t"]) + dt
		var t := float(s["t"])
		var n := s["n"] as MeshInstance3D
		var life := float(s["life"])
		if t >= life:
			n.queue_free()
			_stones.remove_at(i)
			continue
		i += 1
		n.visible = t > 0.0
		if t <= 0.0:
			continue
		var g := smoothstep(0.0, 0.1, t) * (1.0 + 0.16 * exp(-pow((t - 0.11) / 0.05, 2.0)))
		var sink := smoothstep(life - 0.7, life, t)
		var h := float(s["h"])
		if h > 1.1:   # 화면에서 주인공 앞을 막아선 바위는 가라앉아 비켜 준다
			s["duck"] = move_toward(float(s.get("duck", 0.0)), 1.0 if _hides_hero(s["at"], h, float(s["w"])) else 0.0, dt * 5.0)
			sink = maxf(sink, sqrt(0.72 * float(s["duck"])))
		var b := Basis(Quaternion(Vector3.UP, s["up"])) * Basis(Vector3.UP, float(s["yaw"]))
		n.global_transform = Transform3D(b * Basis.from_scale(Vector3(float(s["w"]), h, float(s["w"])) * maxf(g, 0.01)), (s["at"] as Vector3) - (s["up"] as Vector3) * h * 1.05 * sink * sink)


func _hides_hero(at: Vector3, h: float, w: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or player_view == null:
		return false
	var fwd := -cam.global_basis.z * Vector3(1, 0, 1)
	var to := (player_view.global_position - at) * Vector3(1, 0, 1)
	var deep := to.dot(fwd.normalized())
	return deep > -0.4 and deep < h * 1.1 and absf(to.dot(cam.global_basis.x)) < w * 0.45 + 0.5


func _zone_off(rec: Dictionary) -> void:
	for c: Dictionary in rec.get("cords", []):
		for m: Node3D in c["parts"]:
			m.queue_free()
	if rec.has("beams"):
		(rec["beams"] as Node3D).queue_free()
	staff._light_out(int(rec["light"]), 0.3)


func clear_all() -> void:
	for id: int in _zones.keys():
		_zone_off(_zones[id])
	_zones.clear()
	for f: Dictionary in _rifts + _stones:
		(f["n"] as Node3D).queue_free()
	_rifts.clear()
	_curtains.clear()
	_stones.clear()
