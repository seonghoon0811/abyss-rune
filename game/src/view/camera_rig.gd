class_name CameraRig
extends Node3D
## 고정 쿼터뷰 카메라. 각도·거리·시야각은 balance.json camera.
## 캐릭터를 화면 가운데에 고정한다(Q2 1-10: 카메라 지연 없음). follow_rate > 0이면 지수 추적.
## g1.3.47 확대·축소(마우스 휠, POE2·라스트 에포크식): 거리만 zoom_min~zoom_max배로 부드럽게 바꾼다(각도 그대로).

var camera := Camera3D.new()
var _offset: Vector3
var _follow_rate: float = 0.0
var _focus: Vector3 = Vector3.ZERO
var _started := false
var _shake := 0.0        ## 흔들림 세기(m) — 매 프레임 빠르게 잦아든다
var _shake_t := 0.0
var zoom := 1.0           ## 목표 배율(1 = 기본 거리). 휠 한 칸 = zoom_step
var _zoom_cur := 1.0
var _zoom_min := 1.0
var _zoom_max := 1.0
var _zoom_step := 0.08
var _base_far := 100.0
## 웅장한 자리(기획서 20, 시트 12 「웅장한_자리」): 발밑이 열리는 곳에서 카메라가 저절로 물러난다. 조작은 빼앗지 않는다.
var vista := 0.0            ## 0 = 평소, 1 = 다 물러남(WorldView가 매 프레임 넣음)
var vista_zoom := 2.2       ## 다 물러났을 때 거리 배율
var vista_tilt := 13.0       ## 다 물러났을 때 덜 내려다보는 각(도) — 화면 위쪽에 먼 곳이 더 든다
var vista_shift := Vector3.ZERO   ## 다 물러났을 때 바라보는 점을 옮기는 만큼(m)


func setup(cfg: Dictionary) -> void:
	var pitch := deg_to_rad(float(cfg["pitch"]))
	var yaw := deg_to_rad(float(cfg["yaw"]))
	var dist := float(cfg["distance"])
	_offset = Vector3(0.0, sin(pitch) * dist, cos(pitch) * dist).rotated(Vector3.UP, yaw)
	_follow_rate = float(cfg["follow_rate"])
	_zoom_min = float(cfg.get("zoom_min", 1.0))
	_zoom_max = float(cfg.get("zoom_max", 1.0))
	_zoom_step = float(cfg.get("zoom_step", 0.08))
	camera.fov = float(cfg["fov"])
	camera.near = 0.5
	_base_far = dist * 6.0
	camera.far = _base_far * _zoom_max
	camera.current = true
	add_child(camera)


## 매 화면 프레임: 보간된 캐릭터 위치를 따라간다.
func follow(target: Vector3, delta: float) -> void:
	if not _started or _follow_rate <= 0.0:
		_focus = target
		_started = true
	else:
		_focus = _focus.lerp(target, 1.0 - exp(-delta * _follow_rate))
	var jitter := Vector3.ZERO
	if _shake > 0.001:
		_shake_t += delta
		_shake = move_toward(_shake, 0.0, delta * (1.2 + _shake * 6.0))
		# 부드러운 떨림(두 사인파) — 무작위 튐보다 눈이 덜 피곤하다
		jitter = (camera.global_basis.x * sin(_shake_t * 61.0) + camera.global_basis.y * sin(_shake_t * 47.0 + 1.3)) * _shake
	_zoom_cur = lerpf(_zoom_cur, zoom, 1.0 - exp(-delta * 10.0))
	var off := _offset * _zoom_cur
	var look := _focus
	if vista > 0.001:
		var flat := Vector3(_offset.x, 0.0, _offset.z).normalized()
		off = off.rotated(flat.cross(Vector3.UP).normalized(), deg_to_rad(-vista_tilt * vista)) * lerpf(1.0, vista_zoom / maxf(_zoom_cur, 0.1), vista)
		look += vista_shift * vista
	camera.global_position = look + off + jitter
	camera.look_at(look + jitter, Vector3.UP)


## 지도마다 보이는 거리(대심연은 300m 아래 도시까지). 0 = 보통.
func set_far(m: float) -> void:
	camera.far = m if m > 0.0 else _base_far * _zoom_max


## 휠 한 칸: dir = -1 가까이(확대), +1 멀리(축소).
func zoom_by(dir: int) -> void:
	zoom = clampf(zoom + float(dir) * _zoom_step, _zoom_min, _zoom_max)


## 흔들기(타격·피격). 세기 m(0.1 = 작게, 0.4 = 크게). 겹치면 큰 쪽.
func shake(amount: float) -> void:
	if amount > _shake:
		_shake = amount


## 화면 좌표 → 땅(높이 h) 위 점. 하늘을 가리키면 null.
func screen_to_ground(screen_pos: Vector2, h: float = 0.0) -> Variant:
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	return Plane(Vector3.UP, h).intersects_ray(origin, dir)
