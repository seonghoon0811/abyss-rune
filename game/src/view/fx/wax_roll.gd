class_name WaxRoll
extends Node3D
## 밀려오는 촛농 벽 한 토막(g1.3.838). 판정(움직이는 벽)과 같은 빠르기로 가고, 지나간 자리에는 막이 굳었다가 갈라져 걷힌다.

const LOOK := preload("res://src/view/shaders/wax_roll.gdshader")
const HIGH := 1.25       ## 마루 키(m)
const SLUMP := 0.5       ## 끝에 닿아 주저앉는 초
const SKIN := 1.4        ## 굳은 막이 걷히는 초

static var _body: ArrayMesh = null

var _t := 0.0
var _len := 0.0
var _speed := 1.0
var _wide := 1.0
var _wave_mat := ShaderMaterial.new()
var _skin_mat := ShaderMaterial.new()
var _wave := MeshInstance3D.new()


## at = 토막 가운데가 떠나는 자리, fwd = 나아가는 쪽
func setup(at: Vector3, fwd: Vector3, wide: float, length: float, speed: float) -> void:
	_len = length
	_speed = speed
	_wide = wide
	position = at
	rotation.y = atan2(fwd.x, fwd.z)   # +Z = 나아가는 쪽
	_wave.mesh = _body_mesh()
	_wave.material_override = _wave_mat
	var film := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(wide, length)
	film.mesh = q
	film.position = Vector3(0.0, 0.04, length * 0.5)
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.material_override = _skin_mat
	for m: ShaderMaterial in [_wave_mat, _skin_mat]:
		m.shader = LOOK
		m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
		m.set_shader_parameter(&"wide", wide)
	_skin_mat.set_shader_parameter(&"flat_len", length)
	add_child(film)
	add_child(_wave)
	_place()


func _process(dt: float) -> void:
	_t += dt
	_place()


func _place() -> void:
	var gone := _len / _speed
	var run := minf(_t, gone) * _speed
	var fall := clampf((_t - gone) / SLUMP, 0.0, 1.0)
	_wave.visible = fall < 1.0
	_wave.position.z = run
	_wave.scale = Vector3(_wide, HIGH * smoothstep(0.0, 0.22, _t) * (1.0 - fall * fall) + 0.01, 1.0 + 0.5 * fall)
	_wave_mat.set_shader_parameter(&"roll", run)
	_wave_mat.set_shader_parameter(&"fade", 1.0 - fall * fall)
	_skin_mat.set_shader_parameter(&"reach", run / _len)
	_skin_mat.set_shader_parameter(&"fade", 1.0 - clampf((_t - gone) / SKIN, 0.0, 1.0))
	if _t > gone + SKIN:
		queue_free()


## 두꺼운 등과 앞으로 불룩한 배: 옆으로 폭 1, 키 1. UV.x = 옆, UV.y = 꼬리 0 ~ 앞 밑 1.
static func _body_mesh() -> ArrayMesh:
	if _body != null:
		return _body
	var prof := [Vector2(-1.9, 0.0), Vector2(-1.45, 0.16), Vector2(-1.05, 0.38), Vector2(-0.70, 0.66), Vector2(-0.38, 0.90), Vector2(-0.05, 1.0), Vector2(0.26, 0.95), Vector2(0.46, 0.78),
		Vector2(0.54, 0.56), Vector2(0.50, 0.36), Vector2(0.52, 0.18), Vector2(0.66, 0.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 41
	for i in prof.size():
		var p: Vector2 = prof[i]
		for j in cols:
			var x := float(j) / float(cols - 1) - 0.5
			var side := sqrt(maxf(1.0 - pow(absf(x) * 2.0, 5.0), 0.0))   # 양 끝은 둥글게 내려앉는다
			st.set_uv(Vector2(x + 0.5, float(i) / float(prof.size() - 1)))
			st.add_vertex(Vector3(x, p.y * side, p.x * lerpf(0.55, 1.0, side)))
	for i in prof.size() - 1:
		for j in cols - 1:
			var a := i * cols + j
			for k: int in [a, a + cols, a + 1, a + 1, a + cols, a + cols + 1]:
				st.add_index(k)
	st.generate_normals()
	_body = st.commit()
	return _body
