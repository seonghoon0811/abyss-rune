class_name ArenaView
extends Node3D
## 싸움터 그림(g1.3.231): BossRules가 바꾼 것을 화면에 옮긴다. 규칙은 바꾸지 않고 사건만 읽는다.
##  담 — 온전 · 금 감 · 무너짐 세 모습 / 교대 자리 — 나팔이 가까우면 연둣빛으로 켜진다(보초 신호)
##  옥탑 바깥 고리 — 판석째 기울며 안개로 떨어지고, 남은 바닥에 부러진 단면이 드러난다
##  세워 둔 문짝 — 하늘에서가 아니라 드랄의 팔에서 땅으로 / 굳은 촛농 — 젖은 노란빛이 식어 뿌연 흰빛이 된다

const SIGNAL := Color(1.0, 0.56, 0.22)   ## CharacterModel.DRALL_SIGNAL
const CHUNKS := 26           ## 떨어지는 바닥 조각(한 바퀴)
const FALL_T := 2.4
const SINK := 9.0            ## 이만큼 내려가면 안개에 잠긴다

var world: World
var fx: CombatFx
var vfx: VfxKit
var shake := 0.0             ## 카메라 흔들기 요청(WorldView가 꺼내 간다)
var _mv: MapView
var _kit: EnvKit
var _covers: Dictionary = {}     ## 담 id → [온전, 금 감, 무너짐] 마디
var _jolt: Dictionary = {}       ## 담 id → 남은 흔들림(초)
var _relay_mat: ShaderMaterial
var _relay_beam: MeshInstance3D
var _relay_light: OmniLight3D
var _relay_k := 0.0
var _relay_want := 0.0
var _leaf: Node3D
var _leaf_k := 1.0
var _leaf_from := Vector3.ZERO
var _chunks: Array[Dictionary] = []   ## {n, wait, axis, spin, v}
var _fall_t := -1.0
var _rim: MeshInstance3D
var _wax: Array[Dictionary] = []      ## {n, mat, left, t}
var _t := 0.0


## 지도에 들어올 때마다: 표식대로 다시 짓는다(없는 지도에선 촛농만 맡는다).
func build(w: World, mv: MapView, combat: CombatFx, kit_fx: VfxKit) -> void:
	world = w
	fx = combat
	vfx = kit_fx
	_mv = mv
	_kit = mv.kit
	for c in get_children():
		c.queue_free()
	_covers.clear()
	_jolt.clear()
	_chunks.clear()
	_wax.clear()
	_relay_mat = null
	_leaf = null
	_rim = null
	_fall_t = -1.0
	var r := w.rules
	for c: Dictionary in r.covers:
		var set_: Array[Node3D] = []
		for v: String in ["a", "b", "c"]:
			var n := _kit.instance("bw_cover_" + v)
			n.position = _p3(c["pos"])
			n.rotation.y = -float(c["yaw"])
			add_child(n)
			set_.append(n)
		_covers[str(c["id"])] = set_
	if r.relay != Vector2.INF:
		_build_relay(r.relay)
	if r.center != Vector2.INF:
		_build_rim(r)
		_leaf = _kit.instance("bw_leaf")
		add_child(_leaf)
	sync()


## 규칙의 지금 모습 그대로(다시 들어왔을 때 · 싸움이 처음으로 돌아갔을 때).
func sync() -> void:
	var r := world.rules
	for c: Dictionary in r.covers:
		_show_cover(str(c["id"]), 2 if not bool(c["up"]) else (0 if int(c["left"]) >= int(c["hits"]) else 1))
	_relay_want = 1.0 if r.lit else 0.0
	if _leaf != null:
		_leaf.visible = r.leaf != Vector2.INF
		if _leaf.visible:
			_place_leaf()
			_leaf_k = 1.0
	if r.center != Vector2.INF:
		for ch in _chunks:
			(ch["n"] as Node3D).queue_free()
		_chunks.clear()
		_fall_t = -1.0
		_set_hole(r.fallen)
		_rail(0.0 if not r.fallen else -SINK)
	for x in _wax:
		(x["n"] as Node3D).queue_free()
	_wax.clear()


static func _p3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _show_cover(id: String, k: int) -> void:
	var s: Array = _covers.get(id, [])
	for i in s.size():
		(s[i] as Node3D).visible = i == k


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"arena_reset":
			if _mv != null:
				sync()
		&"cover_hit":
			var id := str(e["id"])
			_show_cover(id, 1)
			_jolt[id] = 0.45
			_burst(e["pos"], 1.0, e["dir"])
			shake = maxf(shake, 0.42)
		&"cover_down":
			_show_cover(str(e["id"]), 2)
			_burst(e["pos"], 1.5, Vector2.ZERO)
			shake = maxf(shake, 0.3)
		&"relay_lit":
			_relay_want = 1.0
			fx.shock(_p3(e["pos"], 0.12), 2.6, 0.8, SIGNAL)
		&"relay_bell":
			_relay_want = 0.0
			var p: Vector2 = e["pos"]
			for i in 3:
				fx.shock(_p3(p, 0.12), 5.0 + 4.0 * i, 0.9, SIGNAL if bool(e["took"]) else SIGNAL * 0.55, 0.16 * i)
		&"edge_fall":
			_drop_edge()
		&"leaf_set":
			_drop_leaf()
		&"wax_hard":
			_add_wax(e["pos"], float(e["r"]), float(e["time"]))


## 돌 튐 + 먼지.
func _burst(at: Vector2, k: float, dir: Vector2) -> void:
	var p := _p3(at)
	if fx.impact != null:
		fx.impact.slam(p, dir if dir != Vector2.ZERO else Vector2.RIGHT, 1.6 * k)
		for i in 7:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0)
			fx.impact.dust(p + a * 0.8 + Vector3(0, 0.6, 0), 1, 0.4, 2.4 * k, 1.6 * k, 0.7, a + Vector3.UP * 0.5)
	if vfx != null:
		vfx.sparks(p + Vector3(0, 1.0, 0), Vector3(-dir.x, 0.8, -dir.y), Color(1.0, 0.8, 0.5), 14, 7.0, 55.0)


# ------------------------------------------------------------------ 교대 자리

func _build_relay(at: Vector2) -> void:
	var n := _kit.instance("bw_relay")
	n.position = _p3(at)
	add_child(n)
	# 드랄의 성문과 같은 홈(rune_groove): 끌로 끊어 판 둥근 획 셋과 여섯 갈래. 켜지면 홈 바닥의 딱지가 갈라져 달아오른다(g1.3.881 — 고른 빛 고리와 원통은 네온으로 읽혔다)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band: Array in [[0.60, 0.045, 6], [1.15, 0.040, 10], [1.34, 0.055, 12]]:   # 반지름 · 반폭 · 획 수
		var r := float(band[0])
		var strokes := int(band[2])
		for i in strokes:
			var from := TAU * (float(i) + 0.05) / strokes
			_stroke(st, r, from, TAU * 0.90 / strokes, float(band[1]))
	for i in 6:   # 여섯 갈래 자리
		var d := Vector2.from_angle(TAU * i / 6.0)
		_groove(st, d * 0.70, d * 1.06, d.orthogonal() * 0.045, 0.045, 0.18, 0.0, 1.0)
	_relay_mat = ShaderMaterial.new()
	_relay_mat.shader = CharacterModel.GROOVE_SHADER
	_relay_mat.set_shader_parameter(&"power", 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _relay_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = _p3(at, 0.115)
	add_child(mi)
	# 멀리서도 보이게 자리에서 피어오르는 기운
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_relay_beam = BossFx.breath(0, q, SIGNAL, 0.37)
	_relay_beam.position = _p3(at, 1.6)
	_relay_beam.scale = Vector3(3.0, 3.2, 3.0)
	add_child(_relay_beam)
	_relay_light = OmniLight3D.new()
	_relay_light.light_color = SIGNAL
	_relay_light.omni_range = 6.0
	_relay_light.position = _p3(at, 1.4)
	_relay_light.light_energy = 0.0
	add_child(_relay_light)


## 둥근 획 하나: 반지름 r, from에서 turn만큼, 반폭 w. 눈길로 깊이를 셈하도록 UV는 획 전체를 하나로 잰다.
func _stroke(st: SurfaceTool, r: float, from: float, turn: float, w: float) -> void:
	var half := r * turn * 0.5
	for k in 6:
		var a := Vector2.from_angle(from + turn * float(k) / 6.0)
		var b := Vector2.from_angle(from + turn * float(k + 1) / 6.0)
		_quad(st, [a * (r - w), a * (r + w), b * (r + w), b * (r - w)], w, half, float(k) / 6.0, float(k + 1) / 6.0)


func _groove(st: SurfaceTool, a: Vector2, b: Vector2, side: Vector2, w: float, half: float, v0: float, v1: float) -> void:
	_quad(st, [a - side, a + side, b + side, b - side], w, half, v0, v1)


func _quad(st: SurfaceTool, p: Array[Vector2], w: float, half: float, v0: float, v1: float) -> void:
	var uv := [Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)]
	var up := (p[1] - p[0]).cross(p[2] - p[0]) > 0.0   # 위에서 보이는 쪽으로 감는다
	for k: int in ([0, 1, 2, 0, 2, 3] if up else [0, 2, 1, 0, 3, 2]):
		st.set_normal(Vector3.UP)
		st.set_uv(uv[k])
		st.set_uv2(Vector2(w, 1.0 - half))
		st.add_vertex(Vector3(p[k].x, 0.0, p[k].y))


# ------------------------------------------------------------------ 옥탑

## 부러진 단면: 남는 바닥 둘레를 따라 울퉁불퉁하게 안개까지 내려가는 돌벽(무너지기 전엔 바닥이 덮는다).
func _build_rim(r: BossRules) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 72
	var top := PackedVector3Array()
	var ledge := PackedVector3Array()
	var low := PackedVector3Array()
	for i in n:
		var d := Vector2.from_angle(TAU * i / n)
		top.append(_p3(r.center + d * (r.edge_r + rng.randf_range(0.15, 0.8)), -0.02))
		ledge.append(_p3(r.center + d * (r.edge_r - rng.randf_range(0.1, 0.9)), -rng.randf_range(0.5, 1.1)))
		low.append(_p3(r.center + d * (r.edge_r - rng.randf_range(0.6, 1.6)), -7.0))
	for i in n:
		var j := (i + 1) % n
		for f: Array in [[top[i], top[j], ledge[j]], [top[i], ledge[j], ledge[i]], [ledge[i], ledge[j], low[j]], [ledge[i], low[j], low[i]],
				[_p3(r.center, -0.06), top[j], top[i]]]:
			var a: Vector3 = f[0]
			var b: Vector3 = f[1]
			var c: Vector3 = f[2]
			var nn := (c - a).cross(b - a).normalized()
			for v: Vector3 in [a, b, c]:
				st.set_color(Color(0.8, 0.8, 0.82))
				st.set_normal(nn)
				st.add_vertex(v)
	_rim = MeshInstance3D.new()
	_rim.mesh = st.commit()
	var m := (_kit.named("abbey_stone") as ShaderMaterial)
	_rim.material_override = m
	_rim.visible = false
	add_child(_rim)


func _set_hole(on: bool) -> void:
	var r := world.rules
	if _rim != null:
		_rim.visible = on
	if _mv.halls == null:
		return
	var keep := 34.0
	var yaw := 45.0
	for mk in world.map.markers_of("edge"):
		keep = float(mk.get("keep", 34.0))
		yaw = float(mk.get("keep_yaw", 45.0))
	for m: ShaderMaterial in _mv.halls._floor_mats:
		m.set_shader_parameter("fall_r", r.edge_r + 0.45 if on else 0.0)
		m.set_shader_parameter("fall_c", r.center)
		m.set_shader_parameter("fall_dir", Vector2.from_angle(deg_to_rad(yaw)))
		m.set_shader_parameter("fall_cos", cos(deg_to_rad(keep * 0.5)))


## 옥탑 난간(표식 edge의 가운데를 품은 건물)을 y만큼 내린다.
func _rail(y: float) -> void:
	if _mv.halls == null:
		return
	for hl in _mv.halls.halls:
		if hl.parapet and hl.depth(world.rules.center) > 0.0:
			for mi: MeshInstance3D in _mv.halls.parts.get(hl.id, []):
				mi.position.y = y
				mi.visible = y > -SINK + 0.1


## 바깥 고리가 판석째 떨어진다: 조각마다 조금씩 늦게, 안쪽 모서리부터 꺼지며.
func _drop_edge() -> void:
	var r := world.rules
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mat: Material = null
	if _mv.halls != null and not _mv.halls._floor_mats.is_empty():
		mat = (_mv.halls._floor_mats[0] as ShaderMaterial).duplicate()   # 무너지기 전 무늬 그대로(구멍 없이)
		(mat as ShaderMaterial).set_shader_parameter("fall_r", 0.0)
	var side := _kit.named("abbey_stone")
	var south := PI * 0.25
	for mk in world.map.markers_of("edge"):
		south = deg_to_rad(float(mk.get("keep_yaw", 45.0)))
	var a := south + deg_to_rad(17.0)
	var span := TAU - deg_to_rad(34.0)
	for i in CHUNKS:
		var a0 := a + span * i / CHUNKS
		var a1 := a + span * (i + 1) / CHUNKS
		var cut := r.edge_r + rng.randf_range(2.0, 3.6)
		for band: Array in [[r.edge_r + 0.3, cut], [cut, r.outer_r + 0.2]]:
			var n := _slab(r.center, a0, a1, float(band[0]), float(band[1]), mat, side)
			add_child(n)
			var out := Vector2.from_angle((a0 + a1) * 0.5)
			var from_boss := absf(angle_difference((a0 + a1) * 0.5, south + PI)) / PI
			_chunks.append({"n": n, "wait": rng.randf_range(0.0, 0.3) + 0.4 * from_boss + (0.12 if band[0] == cut else 0.0),
				"axis": Vector3(-out.y, 0, out.x).rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)), "spin": rng.randf_range(0.35, 1.1), "y0": n.position.y})
	_fall_t = 0.0
	_set_hole(true)
	shake = maxf(shake, 0.85)
	for i in 16:
		var d := Vector2.from_angle(TAU * i / 16.0)
		if fx.impact != null:
			fx.impact.dust(_p3(r.center + d * (r.edge_r + 0.6), 0.1), 2, 0.6, 2.6, 2.4, 1.3, Vector3(d.x, 0.7, d.y))


## 고리 한 조각(두께 0.6m). 마디 원점 = 조각 가운데.
func _slab(c: Vector2, a0: float, a1: float, r0: float, r1: float, top: Material, side: Material) -> Node3D:
	var mid := c + Vector2.from_angle((a0 + a1) * 0.5) * (r0 + r1) * 0.5
	var q: Array[Vector2] = []
	for i in 4:
		q.append(c + Vector2.from_angle(lerpf(a0, a1, i / 3.0)) * r1 - mid)
	q.append(c + Vector2.from_angle(a1) * r0 - mid)
	q.append(c + Vector2.from_angle(a0) * r0 - mid)
	var n := Node3D.new()
	n.position = _p3(mid)
	for part in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if part == 0:
			for i in range(1, q.size() - 1):
				for v: Vector2 in [q[0], q[i], q[i + 1]]:
					st.set_color(Color.WHITE)
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(v.x, 0.03, v.y))
		else:
			for i in q.size():
				var u := q[i]
				var w := q[(i + 1) % q.size()]
				var nn := Vector3((w - u).y, 0, -(w - u).x).normalized()
				for v: Vector3 in [Vector3(u.x, 0.02, u.y), Vector3(w.x, 0.02, w.y), Vector3(w.x * 0.86, -0.6, w.y * 0.86), Vector3(u.x, 0.02, u.y), Vector3(w.x * 0.86, -0.6, w.y * 0.86), Vector3(u.x * 0.86, -0.6, u.y * 0.86)]:
					st.set_color(Color(0.8, 0.8, 0.82))
					st.set_normal(nn)
					st.add_vertex(v)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = top if part == 0 and top != null else side
		n.add_child(mi)
	return n


# ------------------------------------------------------------------ 문짝·촛농

func _place_leaf() -> void:
	var r := world.rules
	_leaf.position = _p3(r.leaf)
	_leaf.rotation = Vector3(0, atan2(r.leaf_dir.x, r.leaf_dir.y), 0)


func _drop_leaf() -> void:
	if _leaf == null:
		return
	_place_leaf()
	_leaf.visible = true
	_leaf_k = 0.0
	var p := _p3(world.rules.leaf)
	fx.shock(p + Vector3(0, 0.1, 0), 3.4, 0.5, Color(0.9, 0.88, 0.8))
	_burst(world.rules.leaf, 1.3, Vector2.ZERO)
	shake = maxf(shake, 0.5)


func _add_wax(at: Vector2, r: float, t: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at)
	var rim := PackedVector2Array()
	for i in 20:
		rim.append(Vector2.from_angle(TAU * i / 20.0) * r * rng.randf_range(0.82, 1.12))
	for i in 20:   # 가장자리가 도톰한 굳은 웅덩이
		var a := rim[i]
		var b := rim[(i + 1) % 20]
		for f: Array in [[Vector3.ZERO + Vector3(0, 0.05, 0), Vector3(a.x * 0.86, 0.07, a.y * 0.86), Vector3(b.x * 0.86, 0.07, b.y * 0.86)],
				[Vector3(a.x * 0.86, 0.07, a.y * 0.86), Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y)], [Vector3(a.x * 0.86, 0.07, a.y * 0.86), Vector3(b.x, 0.0, b.y), Vector3(b.x * 0.86, 0.07, b.y * 0.86)]]:
			for v: Vector3 in f:
				st.set_normal(Vector3(v.x * 0.5, 1.0, v.z * 0.5).normalized() if v.y < 0.06 and v.length() > 0.1 else Vector3.UP)
				st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.72, 0.46)
	m.roughness = 0.25
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(1.0, 0.62, 0.24)
	m.emission_energy_multiplier = 0.8
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = _p3(at, 0.06)
	add_child(mi)
	_wax.append({"n": mi, "mat": m, "left": t, "t": 0.0})


func _process(delta: float) -> void:
	_t += delta
	for id: String in _jolt.keys():
		_jolt[id] = float(_jolt[id]) - delta
		var k := maxf(float(_jolt[id]), 0.0)
		for n: Node3D in _covers.get(id, []):
			n.rotation.z = sin(_t * 70.0) * 0.05 * k
		if k <= 0.0:
			_jolt.erase(id)
	if _relay_mat != null:
		_relay_k = move_toward(_relay_k, _relay_want, delta * (3.0 if _relay_want > 0.0 else 1.2))
		var beat := 0.75 + 0.25 * sin(_t * 9.0)
		_relay_mat.set_shader_parameter(&"power", 0.10 + 2.4 * _relay_k * beat)
		(_relay_beam.material_override as ShaderMaterial).set_shader_parameter(&"power", 0.55 * _relay_k * beat)
		_relay_beam.visible = _relay_k > 0.01
		_relay_light.light_energy = 2.4 * _relay_k * beat
	if _leaf != null and _leaf.visible and _leaf_k < 1.0:   # 팔에서 내려와 땅에 박힌다
		_leaf_k = minf(_leaf_k + delta / 0.16, 1.0)
		_leaf.position.y = 0.9 * (1.0 - _leaf_k * _leaf_k)
	if _fall_t >= 0.0:
		_fall_t += delta
		_rail(-SINK * pow(clampf((_fall_t - 0.15) / 1.5, 0.0, 1.0), 2.0))
		for ch in _chunks:
			var t := _fall_t - float(ch["wait"])
			var n: Node3D = ch["n"]
			if t > 0.0:
				n.position.y = float(ch["y0"]) - 0.25 * minf(t * 6.0, 1.0) - 5.2 * maxf(t - 0.12, 0.0) * maxf(t - 0.12, 0.0)
				n.basis = Basis((ch["axis"] as Vector3).normalized(), float(ch["spin"]) * t * t)
			n.visible = n.position.y > -SINK
		if _fall_t > FALL_T:
			_fall_t = -1.0
			for ch in _chunks:
				(ch["n"] as Node3D).queue_free()
			_chunks.clear()
	for i in range(_wax.size() - 1, -1, -1):
		var x := _wax[i]
		x["left"] = float(x["left"]) - delta
		x["t"] = float(x["t"]) + delta
		var m: StandardMaterial3D = x["mat"]
		var cool := smoothstep(0.0, 1.0, float(x["t"]))
		m.albedo_color = Color(Color(0.86, 0.72, 0.46).lerp(Color(0.8, 0.77, 0.69), cool), clampf(float(x["left"]) / 0.8, 0.0, 1.0))
		m.emission_energy_multiplier = 0.8 * (1.0 - cool)
		m.roughness = lerpf(0.25, 0.6, cool)
		if float(x["left"]) <= 0.0:
			(x["n"] as Node3D).queue_free()
			_wax.remove_at(i)
