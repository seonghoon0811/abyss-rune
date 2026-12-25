class_name WaveCrest
extends Node3D
## 바닥을 타고 밀려가는 물마루 한 줄(g1.3.693). 판정은 줄 전체가 한때 — 물마루는 닿는 때에 줄 끝까지 달려가 있고, 지나간 자리는 젖은 채 마른다.

const LOOK := preload("res://src/view/shaders/wave_crest.gdshader")
const RUN := 0.42        ## 줄 끝까지 가는 초
const HIGH := 1.35       ## 마루 키(m)
const DRY := 1.5         ## 젖은 자리가 마르는 초
const RUST := Color(0.30, 0.19, 0.095)   ## 붉으면 아직 맞는 자리로 읽힌다 — 흙빛 도는 녹물

static var _lip: ArrayMesh = null

var _t := 0.0
var _hit := 0.0
var _len := 0.0
var _wide := 1.0
var _who: Enemy
var _wave := MeshInstance3D.new()
var _wet := MeshInstance3D.new()
var _wave_mat := ShaderMaterial.new()
var _wet_mat := ShaderMaterial.new()


## who = 밀어 올린 적(닿기 전에 멈추면 물도 오지 않는다).
func setup(who: Enemy, o: Dictionary, delay: float, col := RUST) -> void:
	_who = who
	_hit = delay
	_len = float(o["length"])
	var c: Vector2 = o["center"]
	var d: Vector2 = o["dir"]
	position = Vector3(c.x, 0.0, c.y)
	rotation.y = atan2(d.x, d.y)   # +Z = 나아가는 쪽
	var wide := float(o["width"])
	_wide = wide
	_wave.mesh = _lip_mesh()
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := PlaneMesh.new()
	q.size = Vector2(wide * 1.12, _len)
	q.subdivide_depth = 6
	_wet.mesh = q
	_wet.position = Vector3(0.0, 0.035, _len * 0.5)
	_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m: ShaderMaterial in [_wave_mat, _wet_mat]:
		m.shader = LOOK
		m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
		m.set_shader_parameter(&"tint", col)
	_wet_mat.set_shader_parameter(&"flat_len", _len)
	_wave.material_override = _wave_mat
	_wet.material_override = _wet_mat
	add_child(_wave)
	add_child(_wet)
	visible = false


func _process(dt: float) -> void:
	_t += dt
	var u := (_t - _hit + RUN) / RUN
	if u < 0.0:
		return
	if not visible:
		if not is_instance_valid(_who) or _who.state != Enemy.State.MOVE:
			queue_free()
			return
		visible = true
	var run := clampf(u, 0.0, 1.0)
	var left := maxf(_t - _hit, 0.0)
	var fall := clampf((u - 1.0) / 0.55, 0.0, 1.0)   # 줄 끝에서 앞으로 엎어지며 퍼진다
	_wave.position.z = _len * run - 0.5 * (1.0 - fall)
	_wave.scale = Vector3(_wide * (1.0 + 0.18 * fall), HIGH * smoothstep(0.0, 0.35, u) * (1.0 - fall * fall), minf(1.0, 0.25 + run * 1.6))
	_wave.visible = fall < 1.0
	_wet_mat.set_shader_parameter(&"reach", run)
	_wet_mat.set_shader_parameter(&"fade", 1.0 - left / DRY)
	_wave_mat.set_shader_parameter(&"fade", 1.0 - fall * fall)
	if left >= DRY:
		queue_free()


## 앞으로 말린 물마루와 뒤에 끌려오는 물 몸(뒤로 3.4 m): 옆으로 폭 1, 키 1. UV.x = 옆, UV.y = 꼬리 0 ~ 마루 0.6 ~ 앞 밑 1.
static func _lip_mesh() -> ArrayMesh:
	if _lip != null:
		return _lip
	var prof := [Vector2(-3.4, 0.0), Vector2(-2.6, 0.10), Vector2(-1.9, 0.20), Vector2(-1.3, 0.34), Vector2(-0.85, 0.52), Vector2(-0.45, 0.76), Vector2(-0.12, 0.94), Vector2(0.18, 1.0),
		Vector2(0.44, 0.92), Vector2(0.56, 0.74), Vector2(0.46, 0.56), Vector2(0.28, 0.42), Vector2(0.24, 0.22), Vector2(0.46, 0.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 25
	for i in prof.size():
		var p: Vector2 = prof[i]
		for j in cols:
			var x := float(j) / float(cols - 1) - 0.5
			var side := 1.0 - pow(absf(x) * 2.0, 2.6) * 0.72
			var ragged := 1.0 + p.y * (0.09 * sin(x * 13.0 + 0.8) + 0.05 * sin(x * 31.0))   # 마루가 고르지 않다
			st.set_uv(Vector2(x + 0.5, float(i) / float(prof.size() - 1)))
			st.add_vertex(Vector3(x, p.y * side * ragged, p.x - 0.55 * pow(absf(x) * 2.0, 2.0) + p.y * 0.10 * sin(x * 17.0)))
	for i in prof.size() - 1:
		for j in cols - 1:
			var a := i * cols + j
			for k: int in [a, a + cols, a + 1, a + 1, a + cols, a + cols + 1]:
				st.add_index(k)
	st.generate_normals()
	_lip = st.commit()
	return _lip
