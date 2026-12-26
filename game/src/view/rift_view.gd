class_name RiftView
extends Node3D
## 균열의 어미 싸움의 물건들(g1.3.245): 한쪽에서 부르는 사람 목소리(글자와 번지는 고리) · 어미가 꺼지고 솟는 검은 웅덩이.
## 규칙은 정하지 않는다(BossRules.voice, balance boss.rules.rift_mother.voices).

const VOICE := 2.0              ## 목소리가 떠 있는 시간(초)
const POOL := 1.7               ## 웅덩이가 남는 시간(초)

var view: EnemyView
var _lamp: OmniLight3D
var _live: Array[Dictionary] = []
var _sunk := false
static var _ring: ShaderMaterial
static var _hole: ShaderMaterial


func setup(v: EnemyView) -> void:
	view = v
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.8, 0.74, 1.0)
	_lamp.light_energy = 4.4
	_lamp.light_volumetric_fog_energy = 0.0   # 등이 안개를 비추면 보스 앞에 뿌연 막이 낀다(g1.3.639)
	_lamp.omni_range = 13.0
	_lamp.shadow_enabled = false
	add_child(_lamp)


func owns(id: int) -> bool:
	return is_instance_valid(view) and view.enemy != null and view.enemy.id == id


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"rift_voice":
			var p: Vector2 = e["pos"]
			var root := Node3D.new()
			root.position = Vector3(p.x, 0.0, p.y)
			add_child(root)
			var l := Label3D.new()
			l.text = str(e["text"])
			l.font = UiKit.serif()
			l.font_size = 54
			l.pixel_size = 0.0085 * CameraRig.text_k
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.modulate = Color(0.95, 0.92, 0.84)
			l.outline_modulate = Color(0.03, 0.02, 0.05, 0.9)
			l.outline_size = 14
			l.position.y = 1.7
			root.add_child(l)
			_live.append({"node": root, "label": l, "ring": _disc(root, 3.6, _ring_mat()), "t": 0.0, "end": VOICE})
		&"enemy_blink":
			if owns(int(e["id"])):
				_pool(e["to"])


func _pool(p: Vector2) -> void:
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.0, p.y)
	add_child(root)
	_live.append({"node": root, "ring": _disc(root, 3.1, _hole_mat()), "t": 0.0, "end": POOL})


func _process(delta: float) -> void:
	if not is_instance_valid(view) or view.enemy == null:
		return
	var e := view.enemy
	var f := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = view.global_position + f * 2.6 + Vector3(1.4, 5.4, 1.4)
	var down := e.state == Enemy.State.MOVE and str(e.move.get("id", "")).begins_with("rm_call") and e.state_t > 0.15
	if down and not _sunk:
		_pool(e.pos)
	_sunk = down
	_lamp.light_energy = move_toward(_lamp.light_energy, 0.0 if e.veil else 9.0, delta * 20.0)
	for i in range(_live.size() - 1, -1, -1):
		var it := _live[i]
		it["t"] = float(it["t"]) + delta
		var u := float(it["t"]) / float(it["end"])
		if u >= 1.0:
			(it["node"] as Node3D).queue_free()
			_live.remove_at(i)
			continue
		(it["ring"] as MeshInstance3D).set_instance_shader_parameter("u", u)
		if it.has("label"):
			var l := it["label"] as Label3D
			var a := smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.75, 1.0, u))
			l.modulate.a = a
			l.outline_modulate.a = 0.9 * a
			l.position = Vector3(0.0, 1.7 + 0.35 * u, 0.0)
			_below_bar(l)


## 화면 위 끝에서 나는 목소리가 보스 이름 막대에 겹치면 글만 화면 아래쪽으로 내린다(g1.3.303). 자리 고리는 그대로 둔다.
func _below_bar(l: Label3D) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var edge := get_viewport().get_visible_rect().size.y * 0.2
	for i in 14:
		if cam.unproject_position(l.global_position).y >= edge:
			return
		l.global_position -= cam.global_basis.y * 0.35


func _disc(root: Node3D, r: float, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * r * 2.0
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.05
	root.add_child(mi)
	return mi


## 목소리가 번지는 물결 셋: 바깥으로 갈수록 엷다.
static func _ring_mat() -> ShaderMaterial:
	if _ring == null:
		_ring = _mat("""
	float w = 0.0;
	for (int i = 0; i < 3; i++) {
		float at = u * 1.7 - float(i) * 0.22;
		w += smoothstep(0.045, 0.0, abs(d - at)) * step(0.0, at) * (1.0 - clamp(at, 0.0, 1.0));
	}
	ALBEDO = vec3(0.86, 0.82, 0.95);
	ALPHA = w * 0.7;""")
	return _ring


## 검은 웅덩이: 가장자리가 일그러져 벌어졌다 아문다.
static func _hole_mat() -> ShaderMaterial:
	if _hole == null:
		_hole = _mat("""
	float a = atan(p.y, p.x);
	float open = smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.6, 1.0, u));
	float edge = open * (0.8 + 0.07 * sin(a * 5.0 + u * 9.0) + 0.05 * sin(a * 11.0 - u * 14.0));
	float rim = smoothstep(0.09, 0.0, abs(d - edge)) * open;
	ALBEDO = mix(vec3(0.004, 0.002, 0.008), vec3(0.3, 0.16, 0.42), rim);
	ALPHA = max(smoothstep(edge, edge - 0.06, d) * 0.96, rim * 0.8);""")
	return _hole


static func _mat(body: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;\ninstance uniform float u = 0.0;\nvoid fragment() {\n\tvec2 p = UV * 2.0 - 1.0;\n\tfloat d = length(p);" + body + "\n}\n"
	var m := ShaderMaterial.new()
	m.shader = s
	m.render_priority = -1
	return m
