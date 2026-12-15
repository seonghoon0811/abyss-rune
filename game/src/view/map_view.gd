class_name MapView
extends Node3D
## 지도(MapDef) → 3D 그레이박스. 규칙은 바꾸지 않고 모양·look만 읽어 그린다.
##  바닥: look별로 모양을 삼각형으로 합쳐 한 덩어리씩(그리기 호출 수 최소화)
##  가장자리: 걷기 격자 바깥 테두리에 바위(필드)·벽(던전)을 MultiMesh로 깐다
##  가림 방지: 카메라 쪽(남쪽) 가장자리는 낮게 → 캐릭터가 벽 뒤에 숨지 않음(Q2 northGap 규칙)
##  랜드마크: 멀리서도 보이는 큰 형태 + 불빛
## 무작위 배치는 연출 난수(지도 id로 시드)만 쓴다 → 규칙 결과와 무관, 매번 같은 모양.

const GROUND_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(0.3, 0.3, 0.3);
uniform float grid_amt = 0.05;
uniform float noise_amt = 0.18;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float grid(vec2 p, float cell) {
	vec2 g = abs(fract(p / cell - 0.5) - 0.5) * cell;
	vec2 fw = fwidth(p);
	vec2 l = 1.0 - smoothstep(vec2(0.0), fw * 1.2, g);
	return max(l.x, l.y);
}
void fragment() {
	float n = vnoise(wpos.xz * 0.35) * 0.6 + vnoise(wpos.xz * 1.7) * 0.4;
	vec3 c = tint * (1.0 - noise_amt + n * noise_amt * 2.0);
	c = mix(c, c * 1.35, grid(wpos.xz, 5.0) * grid_amt * 4.0);
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
"""

## look → (색, 높이). 높이는 겹치는 바닥끼리 깜빡이지 않게 층을 나눈다.
const LOOKS := {
	"grass": [Color(0.24, 0.26, 0.18), 0.00],
	"farm": [Color(0.30, 0.24, 0.16), 0.00],
	"stone": [Color(0.34, 0.33, 0.31), 0.01],
	"ash": [Color(0.27, 0.25, 0.25), 0.00],
	"trail": [Color(0.40, 0.34, 0.25), 0.02],
	"road": [Color(0.55, 0.46, 0.32), 0.03],
	"crypt": [Color(0.30, 0.30, 0.34), 0.00],
}

var map: MapDef
var nav: NavGrid
var _vr := RandomNumberGenerator.new()
var _materials: Dictionary = {}


func build(m: MapDef, grid: NavGrid) -> void:
	map = m
	nav = grid
	_vr.seed = hash(m.id)
	for c in get_children():
		c.queue_free()
	_build_void()
	_build_ground()
	_build_edges()
	_build_blocks()
	_build_landmarks()
	_build_markers()


# ------------------------------------------------------------------ 바닥

func _build_void() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = map.bounds.size + Vector2(240, 240)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(map.bounds.get_center().x, -0.05, map.bounds.get_center().y)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.055) if map.kind == "field" else Color(0.02, 0.02, 0.025)
	mat.roughness = 1.0
	mi.material_override = mat
	add_child(mi)


## 바닥은 look별 + CHUNK m 조각별로 나눠 만든다: 화면 밖 조각은 그리지 않고(시야 잘라내기),
## 불빛도 닿는 조각만 다시 그리게 된다(큰 한 덩어리면 불빛마다 지도 전체를 다시 그림).
const CHUNK := 24.0

func _build_ground() -> void:
	var tools: Dictionary = {}   ## "look|cx|cy" → SurfaceTool
	for s in map.areas:
		var spec: Array = LOOKS.get(s.look, [Color(0.3, 0.3, 0.3), 0.0])
		var tris := PackedVector2Array()
		_shape_tris(tris, s)
		for i in range(0, tris.size(), 3):
			var c := (tris[i] + tris[i + 1] + tris[i + 2]) / 3.0
			var key := "%s|%d|%d" % [s.look, floori(c.x / CHUNK), floori(c.y / CHUNK)]
			if not tools.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_normal(Vector3.UP)
				tools[key] = st
			_tri(tools[key] as SurfaceTool, tris[i], tris[i + 1], tris[i + 2], float(spec[1]))
	for key: String in tools:
		var look_name := key.get_slice("|", 0)
		var spec2: Array = LOOKS.get(look_name, [Color(0.3, 0.3, 0.3), 0.0])
		var mi := MeshInstance3D.new()
		mi.mesh = (tools[key] as SurfaceTool).commit()
		mi.material_override = _ground_mat(look_name, spec2[0] as Color)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _ground_mat(look_name: String, col: Color) -> ShaderMaterial:
	if _materials.has(look_name):
		return _materials[look_name]
	var shader := Shader.new()
	shader.code = GROUND_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tint", col)
	mat.set_shader_parameter("grid_amt", 0.06 if look_name != "road" else 0.0)
	_materials[look_name] = mat
	return mat


## 모양 → 2D 삼각형 목록(세 점씩). 큰 다각형은 잘게 나눠야 조각별로 나뉘므로 CHUNK보다 큰 삼각형은 쪼갠다.
func _shape_tris(out: PackedVector2Array, s: MapShape) -> void:
	var raw := PackedVector2Array()
	match s.kind:
		MapShape.Kind.CIRCLE:
			_disc_tris(raw, s.center, s.r)
		MapShape.Kind.RECT:
			raw.append_array([s.rmin, Vector2(s.rmax.x, s.rmin.y), s.rmax, s.rmin, s.rmax, Vector2(s.rmin.x, s.rmax.y)])
		MapShape.Kind.POLY:
			var idx := Geometry2D.triangulate_polygon(s.pts)
			for i in idx:
				raw.append(s.pts[i])
		MapShape.Kind.PATH:
			for i in s.pts.size() - 1:
				var a := s.pts[i]
				var b := s.pts[i + 1]
				var n := (b - a).normalized().orthogonal() * s.half_w
				raw.append_array([a + n, b + n, b - n, a + n, b - n, a - n])
			for p in s.pts:
				_disc_tris(raw, p, s.half_w)
	for i in range(0, raw.size(), 3):
		_split_tri(out, raw[i], raw[i + 1], raw[i + 2], 0)


func _split_tri(out: PackedVector2Array, a: Vector2, b: Vector2, c: Vector2, depth: int) -> void:
	var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
	if longest <= CHUNK * 0.5 or depth > 8:
		out.append_array([a, b, c])
		return
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ca := (c + a) * 0.5
	_split_tri(out, a, ab, ca, depth + 1)
	_split_tri(out, ab, b, bc, depth + 1)
	_split_tri(out, ca, bc, c, depth + 1)
	_split_tri(out, ab, bc, ca, depth + 1)


func _disc_tris(out: PackedVector2Array, c: Vector2, r: float) -> void:
	var seg := clampi(int(r * 3.0), 12, 48)
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		out.append_array([c, c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a1), sin(a1)) * r])


func _tri(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, y: float) -> void:
	# 감는 방향을 한쪽으로 맞춘다(바닥 셰이더는 양면이라 보이는 데는 지장 없음, 그림자·법선 일관성용).
	if (b - a).cross(c - a) > 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(Vector3(a.x, y, a.y))
	st.add_vertex(Vector3(b.x, y, b.y))
	st.add_vertex(Vector3(c.x, y, c.y))


# ------------------------------------------------------------------ 가장자리(바위·벽)

func _build_edges() -> void:
	var dungeon := map.kind == "dungeon"
	var spots: Array[Transform3D] = []
	var step := 1.3 if not dungeon else 1.0
	var box := map.bounds.grow(3.0)
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + _vr.randf_range(-0.3, 0.3), y + _vr.randf_range(-0.3, 0.3))
			# 지도 바깥 테두리에만(안쪽 장애물·랜드마크 둘레에는 깔지 않음)
			if not map.inside_areas(p) and _near_inside(p, 1.6):
				spots.append(_edge_transform(p, dungeon))
			x += step
		y += step
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _edge_mesh(dungeon)
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.21, 0.2) if not dungeon else Color(0.2, 0.2, 0.23)
	mat.roughness = 0.95
	mmi.material_override = mat
	add_child(mmi)


func _near_inside(p: Vector2, r: float) -> bool:
	if not nav.inside_raw(p + Vector2(r, 0)) and not nav.inside_raw(p - Vector2(r, 0)) \
			and not nav.inside_raw(p + Vector2(0, r)) and not nav.inside_raw(p - Vector2(0, r)):
		# 빠른 거름: 네 방향 모두 바깥이면 대부분 멀리 떨어진 곳
		for a in 4:
			var q := p + Vector2(cos(TAU * (a + 0.5) / 4.0), sin(TAU * (a + 0.5) / 4.0)) * r
			if map.inside_areas(q):
				return true
		return false
	return true


## 카메라 쪽 가장자리(북쪽에 걸을 곳이 있는 바위)는 낮게: 캐릭터를 가리지 않게.
func _edge_transform(p: Vector2, dungeon: bool) -> Transform3D:
	var occludes := false
	for d: float in [1.5, 3.0, 4.5, 6.0]:
		if map.inside_areas(p - Vector2(0, d)):
			occludes = true
			break
	var hgt: float
	if dungeon:
		hgt = 0.5 if occludes else 4.0
	else:
		hgt = _vr.randf_range(0.4, 0.8) if occludes else _vr.randf_range(1.8, 4.2)
	var wid := _vr.randf_range(1.2, 2.0) if not dungeon else 1.05
	var basis := Basis(Vector3.UP, _vr.randf_range(0, TAU) if not dungeon else 0.0).scaled(Vector3(wid, hgt, wid))
	return Transform3D(basis, Vector3(p.x, hgt * 0.5 - 0.05, p.y))


func _edge_mesh(dungeon: bool) -> Mesh:
	if dungeon:
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		return b
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 7
	s.rings = 3
	return s


# ------------------------------------------------------------------ 안쪽 장애물

func _build_blocks() -> void:
	for b in map.blocks:
		if b.look in ["tower", "house", "gate", "brazier", "altar"]:
			continue  # 랜드마크는 따로 그림
		var node := _block_node(b)
		if node != null:
			add_child(node)


func _block_node(b: MapShape) -> Node3D:
	var h := maxf(b.height, 0.3)
	match b.look:
		"tree":
			var root := Node3D.new()
			root.position = _v3(b.center)
			root.add_child(_mesh(_cyl(0.25, 0.35, h * 0.45), Color(0.18, 0.13, 0.1), Vector3(0, h * 0.22, 0)))
			root.add_child(_mesh(_cone(b.r * 1.8, h * 0.7), Color(0.12, 0.15, 0.1), Vector3(0, h * 0.62, 0)))
			return root
		"pillar":
			return _mesh(_cyl(b.r, b.r * 1.1, h), Color(0.32, 0.31, 0.34), _v3(b.center) + Vector3(0, h * 0.5, 0))
		"wall", "fence", "coffin":
			var size := Vector3(b.rmax.x - b.rmin.x, h, b.rmax.y - b.rmin.y)
			var col := Color(0.3, 0.28, 0.26) if b.look == "wall" else (Color(0.25, 0.2, 0.15) if b.look == "fence" else Color(0.28, 0.27, 0.3))
			var mid := (b.rmin + b.rmax) * 0.5
			return _mesh(_box(size), col, Vector3(mid.x, h * 0.5, mid.y))
		"rock", "bones":
			var m := SphereMesh.new()
			m.radius = b.r
			m.height = h * 2.0
			m.radial_segments = 8
			m.rings = 4
			var col2 := Color(0.27, 0.26, 0.25) if b.look == "rock" else Color(0.5, 0.48, 0.42)
			var node := _mesh(m, col2, _v3(b.center))
			node.rotation.y = _vr.randf_range(0, TAU)
			return node
	if b.kind == MapShape.Kind.CIRCLE:
		return _mesh(_cyl(b.r, b.r, h), Color(0.3, 0.3, 0.3), _v3(b.center) + Vector3(0, h * 0.5, 0))
	return null


# ------------------------------------------------------------------ 랜드마크

func _build_landmarks() -> void:
	for lm in map.landmarks:
		var at := Vector2(float(lm["at"][0]), float(lm["at"][1]))
		var h := float(lm.get("h", 4.0))
		var root := Node3D.new()
		root.position = _v3(at)
		add_child(root)
		match str(lm.get("look", "")):
			"tower":
				var r := float(lm.get("r", 3.0))
				root.add_child(_mesh(_cyl(r * 0.85, r, h * 0.7), Color(0.33, 0.31, 0.29), Vector3(0, h * 0.35, 0)))
				var top := _mesh(_cyl(r * 0.8, r * 0.85, h * 0.3), Color(0.3, 0.28, 0.27), Vector3(r * 0.25, h * 0.82, 0))
				top.rotation.z = 0.25  # 무너져 기운 윗단
				root.add_child(top)
				_light(root, Vector3(0, h + 0.5, 0), Color(1.0, 0.6, 0.3), 1.2, 14.0)
			"house":
				var sz: Array = lm["size"]
				var sx := float(sz[0])
				var sz2 := float(sz[1])
				root.add_child(_mesh(_box(Vector3(sx, h * 0.6, sz2)), Color(0.3, 0.25, 0.2), Vector3(0, h * 0.3, 0)))
				var roof := PrismMesh.new()
				roof.size = Vector3(sx + 1.0, h * 0.45, sz2 + 1.0)
				root.add_child(_mesh(roof, Color(0.2, 0.15, 0.12), Vector3(0, h * 0.6 + h * 0.22, 0)))
				_light(root, Vector3(sx * 0.3, 1.6, sz2 * 0.5 + 0.6), Color(1.0, 0.55, 0.25), 1.0, 8.0)
			"gate":
				var sz3: Array = lm["size"]
				var gw := float(sz3[0])
				var gd := float(sz3[1])
				for side: float in [-1.0, 1.0]:
					root.add_child(_mesh(_box(Vector3(1.4, h, gd + 0.4)), Color(0.34, 0.32, 0.3), Vector3(side * (gw * 0.5 + 0.7), h * 0.5, 0)))
				# 문 위 들보: 카메라 쪽을 가리지 않게 북쪽으로 조금 물림
				root.add_child(_mesh(_box(Vector3(gw + 2.8, 1.2, 1.2)), Color(0.3, 0.28, 0.27), Vector3(0, h - 0.6, -gd * 0.3)))
				_light(root, Vector3(0, 3.0, 2.2), Color(1.0, 0.6, 0.3), 1.0, 9.0)
			"brazier":
				var r2 := float(lm.get("r", 2.0))
				root.add_child(_mesh(_cyl(r2 * 0.35, r2 * 0.5, h * 0.6), Color(0.25, 0.23, 0.22), Vector3(0, h * 0.3, 0)))
				root.add_child(_mesh(_cyl(r2, r2 * 0.55, h * 0.3), Color(0.28, 0.25, 0.22), Vector3(0, h * 0.75, 0)))
				var flame := _mesh(_cone(r2 * 0.8, h * 0.8), Color(1.0, 0.55, 0.15), Vector3(0, h * 1.25, 0))
				(flame.material_override as StandardMaterial3D).emission_enabled = true
				(flame.material_override as StandardMaterial3D).emission = Color(1.0, 0.45, 0.1)
				(flame.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0
				root.add_child(flame)
				_light(root, Vector3(0, h * 1.4, 0), Color(1.0, 0.55, 0.2), 2.2, maxf(r2 * 6.0, 9.0))
			"altar":
				var r3 := float(lm.get("r", 2.0))
				root.add_child(_mesh(_cyl(r3, r3 * 1.1, h * 0.5), Color(0.25, 0.24, 0.28), Vector3(0, h * 0.25, 0)))
				var rune := _mesh(_cyl(r3 * 0.6, r3 * 0.6, 0.1), Color(0.5, 0.35, 0.9), Vector3(0, h * 0.5 + 0.06, 0))
				(rune.material_override as StandardMaterial3D).emission_enabled = true
				(rune.material_override as StandardMaterial3D).emission = Color(0.45, 0.3, 1.0)
				(rune.material_override as StandardMaterial3D).emission_energy_multiplier = 2.0
				root.add_child(rune)
				_light(root, Vector3(0, h + 1.0, 0), Color(0.55, 0.4, 1.0), 1.6, 12.0)


# ------------------------------------------------------------------ 표식(입구·보상·쉼터)

func _build_markers() -> void:
	for mk in map.markers:
		var at := MapDef.marker_pos(mk)
		var root := Node3D.new()
		root.position = _v3(at)
		add_child(root)
		match str(mk["type"]):
			"exit":
				var r := float(mk.get("r", 2.0))
				var ring := TorusMesh.new()
				ring.inner_radius = r * 0.8
				ring.outer_radius = r
				var rm := _mesh(ring, Color(0.4, 0.6, 1.0), Vector3(0, 0.08, 0))
				rm.scale = Vector3(1, 0.1, 1)
				_glow(rm, Color(0.35, 0.55, 1.0), 2.5)
				root.add_child(rm)
				var hole := _mesh(_cyl(r * 0.75, r * 0.75, 0.05), Color(0.0, 0.0, 0.0), Vector3(0, 0.05, 0))
				root.add_child(hole)
				for side: float in [-1.0, 1.0]:
					root.add_child(_mesh(_box(Vector3(0.8, 3.6, 0.8)), Color(0.3, 0.3, 0.34), Vector3(side * (r + 0.6), 1.8, -r * 0.6)))
				root.add_child(_mesh(_box(Vector3(r * 2.0 + 2.4, 0.8, 0.9)), Color(0.28, 0.28, 0.32), Vector3(0, 3.8, -r * 0.6)))
				_light(root, Vector3(0, 2.5, 0), Color(0.45, 0.6, 1.0), 1.8, 10.0)
			"reward":
				var kind := str(mk.get("reward", ""))
				var col := Color(0.95, 0.75, 0.3)
				if kind == "rune_altar":
					col = Color(0.55, 0.45, 1.0)
				elif kind == "named" or kind == "boss":
					col = Color(1.0, 0.35, 0.3)
				var stone := _mesh(_box(Vector3(1.4, 0.9, 1.0)), Color(0.3, 0.28, 0.26), Vector3(0, 0.45, 0))
				root.add_child(stone)
				var top := _mesh(_box(Vector3(1.0, 0.12, 0.6)), col, Vector3(0, 0.96, 0))
				_glow(top, col, 2.0)
				root.add_child(top)
				_light(root, Vector3(0, 2.0, 0), col, 1.2, 7.0)
			"rest":
				_light(root, Vector3(0, 2.0, 0), Color(1.0, 0.7, 0.4), 1.4, 9.0)


# ------------------------------------------------------------------ 도우미

func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


func _mesh(m: Mesh, col: Color, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	mi.material_override = mat
	mi.position = at
	return mi


func _glow(mi: MeshInstance3D, col: Color, energy: float) -> void:
	var mat := mi.material_override as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy


func _light(parent: Node3D, at: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	parent.add_child(l)


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 14
	return c


func _cone(r: float, h: float) -> CylinderMesh:
	return _cyl(0.0, r, h)
