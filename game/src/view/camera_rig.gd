class_name CameraRig
extends Node3D
## 고정 쿼터뷰 카메라. 각도·거리·시야각은 balance.json camera.
## 캐릭터를 화면 가운데에 고정한다(Q2 1-10: 카메라 지연 없음). follow_rate > 0이면 지수 추적.

var camera := Camera3D.new()
var _offset: Vector3
var _follow_rate: float = 0.0
var _focus: Vector3 = Vector3.ZERO
var _started := false


func setup(cfg: Dictionary) -> void:
	var pitch := deg_to_rad(float(cfg["pitch"]))
	var yaw := deg_to_rad(float(cfg["yaw"]))
	var dist := float(cfg["distance"])
	_offset = Vector3(0.0, sin(pitch) * dist, cos(pitch) * dist).rotated(Vector3.UP, yaw)
	_follow_rate = float(cfg["follow_rate"])
	camera.fov = float(cfg["fov"])
	camera.near = 0.5
	camera.far = dist * 6.0
	camera.current = true
	add_child(camera)


## 매 화면 프레임: 보간된 캐릭터 위치를 따라간다.
func follow(target: Vector3, delta: float) -> void:
	if not _started or _follow_rate <= 0.0:
		_focus = target
		_started = true
	else:
		_focus = _focus.lerp(target, 1.0 - exp(-delta * _follow_rate))
	camera.global_position = _focus + _offset
	camera.look_at(_focus, Vector3.UP)


## 화면 좌표 → 땅(높이 h) 위 점. 하늘을 가리키면 null.
func screen_to_ground(screen_pos: Vector2, h: float = 0.0) -> Variant:
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	return Plane(Vector3.UP, h).intersects_ray(origin, dir)
