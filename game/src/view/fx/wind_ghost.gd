class_name WindGhost
extends Node3D
## 바람 잔상 하나(유령 보법·백 개의 그림자): 지금 주인공의 자세를 그대로 굳힌 몸. 모델을 통째로 새로 만들지 않고
## 뼈대 자세만 베끼고 메시·살붙임은 같이 쓴다(값이 싸다). 쇠뇌도 든 채로 남는다.

const SHADER: Shader = preload("res://src/view/shaders/fx_windbody.gdshader")

var mat: ShaderMaterial
var t := 0.0
var out_t := -1.0        ## 풀리기 시작한 뒤 지난 초
var out_life := 0.5
var flash := 0.0
var back := Vector3.RIGHT


static func take(model: CharacterModel, at: Transform3D, go_back: Vector3, tint: Color) -> WindGhost:
	var g := WindGhost.new()
	g.back = go_back
	g.mat = ShaderMaterial.new()
	g.mat.shader = SHADER
	g.mat.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	g.mat.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	g.mat.set_shader_parameter(&"back", go_back)
	g.mat.set_shader_parameter(&"home", at.origin)
	g.top_level = true
	g.transform = at
	var src := model.skeleton
	var sk := Skeleton3D.new()
	g.add_child(sk)
	sk.transform = model.global_transform.affine_inverse() * src.global_transform
	for i in src.get_bone_count():
		sk.add_bone(src.get_bone_name(i))
	for i in src.get_bone_count():
		sk.set_bone_parent(i, src.get_bone_parent(i))
		sk.set_bone_rest(i, src.get_bone_rest(i))
		sk.set_bone_pose(i, src.get_bone_pose(i))
	var inv := src.global_transform.affine_inverse()
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or CharacterModel._is_line(mi):
			continue
		var c := MeshInstance3D.new()
		c.mesh = mi.mesh
		c.material_override = g.mat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.lod_bias = 0.35
		sk.add_child(c)
		if mi.skin != null:
			c.skin = mi.skin
			c.skeleton = NodePath("..")
			c.transform = inv * mi.global_transform
		else:   # 손에 든 것·허리에 찬 것: 그 자리에 굳힘
			c.transform = inv * mi.global_transform
	return g


func leave(life := 0.5) -> void:
	if out_t < 0.0:
		out_t = 0.0
		out_life = life


## 다 풀렸으면 참.
func tick(dt: float, now: float) -> bool:
	t += dt
	flash = maxf(flash - dt * 7.0, 0.0)
	var f := smoothstep(0.0, 0.12, t) * 0.92
	if out_t >= 0.0:
		out_t += dt
		f *= 1.0 - smoothstep(0.0, 1.0, out_t / out_life)
	mat.set_shader_parameter(&"form", f)
	mat.set_shader_parameter(&"flash", flash)
	mat.set_shader_parameter(&"clock", now)
	return out_t >= out_life
