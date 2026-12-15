class_name WorldView
extends Node3D
## 규칙 세계(World)를 3D 장면으로 그린다. 규칙을 바꾸지 않고 읽기만 한다.
## 0단계: 격자 바닥 + 빛 + 플레이어. 1단계에서 지도(필드·던전)로 바꾼다.

const GROUND_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base : source_color = vec3(0.16, 0.15, 0.14);
uniform vec3 line_small : source_color = vec3(0.21, 0.20, 0.19);
uniform vec3 line_big : source_color = vec3(0.30, 0.27, 0.22);
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float grid(vec2 p, float cell, float w) {
	vec2 g = abs(fract(p / cell - 0.5) - 0.5) * cell;
	vec2 fw = fwidth(p) * w;
	vec2 l = 1.0 - smoothstep(vec2(0.0), fw, g);
	return max(l.x, l.y);
}
void fragment() {
	vec3 c = base;
	c = mix(c, line_small, grid(wpos.xz, 1.0, 1.0));
	c = mix(c, line_big, grid(wpos.xz, 5.0, 1.6));
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
"""

var world: World
var player_view: ActorView
var _target_marker: MeshInstance3D


func setup(w: World) -> void:
	world = w
	_build_environment()
	_build_ground()
	player_view = ActorView.new()
	add_child(player_view)
	player_view.setup(world.player, world.data.num("player.height"), Color(0.62, 0.55, 0.45))
	_build_target_marker()


func render(alpha: float) -> void:
	player_view.render(alpha)
	var pl := world.player
	_target_marker.visible = pl.has_target
	if pl.has_target:
		_target_marker.position = Vector3(pl.move_target.x, 0.02, pl.move_target.y)


## 보간된 플레이어 위치(카메라가 따라감).
func focus_point() -> Vector3:
	return player_view.position


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.03, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.62)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58.0, -35.0, 0.0)
	sun.light_energy = 0.9
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	add_child(sun)


func _build_ground() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(400.0, 400.0)
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = GROUND_SHADER
	mat.shader = shader
	var ground := MeshInstance3D.new()
	ground.mesh = mesh
	ground.material_override = mat
	add_child(ground)


func _build_target_marker() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.22
	ring.outer_radius = 0.3
	ring.rings = 24
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.72, 0.42)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_target_marker = MeshInstance3D.new()
	_target_marker.mesh = ring
	_target_marker.material_override = mat
	_target_marker.scale = Vector3(1.0, 0.15, 1.0)
	_target_marker.visible = false
	add_child(_target_marker)
