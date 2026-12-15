class_name WorldView
extends Node3D
## 규칙 세계(World)를 3D 장면으로 그린다. 규칙을 바꾸지 않고 읽기만 한다.
## 지도가 바뀌면(map_loaded 소식) 지도 그림을 다시 만든다.

var world: World
var map_view: MapView
var player_view: ActorView
var _target_marker: MeshInstance3D
var _env: Environment
var _sky_light: DirectionalLight3D
var _built_map := ""


func setup(w: World) -> void:
	world = w
	_build_environment()
	map_view = MapView.new()
	add_child(map_view)
	player_view = ActorView.new()
	add_child(player_view)
	player_view.setup(world.player, world.data.num("player.height"), Color(0.62, 0.55, 0.45))
	_add_lantern(player_view)
	_build_target_marker()
	_rebuild_map()


func on_events(list: Array[Dictionary]) -> void:
	for e in list:
		if e["kind"] == &"map_loaded":
			_rebuild_map()


func render(alpha: float) -> void:
	player_view.render(alpha)
	var pl := world.player
	_target_marker.visible = pl.has_target
	if pl.has_target:
		var t := pl.move_target
		_target_marker.position = Vector3(t.x, 0.06, t.y)


## 보간된 플레이어 위치(카메라가 따라감).
func focus_point() -> Vector3:
	return player_view.position


func _rebuild_map() -> void:
	if _built_map == world.map.id:
		return
	_built_map = world.map.id
	map_view.build(world.map, world.nav)
	var dungeon := world.map.kind == "dungeon"
	# 필드: 해 없는 하늘의 흐린 빛 / 던전: 거의 어둠(불빛·랜턴이 주 광원)
	_env.ambient_light_energy = 0.85 if not dungeon else 0.5
	_env.fog_light_color = Color(0.08, 0.08, 0.1) if not dungeon else Color(0.02, 0.02, 0.03)
	_sky_light.light_energy = 0.75 if not dungeon else 0.2


func _build_environment() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.02, 0.02, 0.025)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.55, 0.57, 0.66)
	_env.ambient_light_energy = 0.42
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_density = 0.006
	_env.fog_light_color = Color(0.08, 0.08, 0.1)
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sky_light = DirectionalLight3D.new()
	_sky_light.rotation_degrees = Vector3(-62.0, -30.0, 0.0)
	_sky_light.light_energy = 0.55
	_sky_light.light_color = Color(0.75, 0.78, 0.9)
	_sky_light.shadow_enabled = true
	_sky_light.directional_shadow_max_distance = 60.0
	add_child(_sky_light)


## 룬 방랑자의 등불: 어둠 속에서 내 둘레가 가장 잘 보이게(아트 규칙: 불빛 밖은 어둠).
func _add_lantern(parent: Node3D) -> void:
	var l := OmniLight3D.new()
	l.position = Vector3(0.0, 2.6, 0.6)
	l.light_color = Color(1.0, 0.82, 0.6)
	l.light_energy = 1.3
	l.omni_range = 11.0
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	parent.add_child(l)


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
