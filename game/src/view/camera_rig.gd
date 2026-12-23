class_name CameraRig
extends Node3D
## 고정 쿼터뷰 카메라. 각도·거리·시야각은 balance.json camera.
## 캐릭터를 화면 가운데에 고정한다(Q2 1-10). follow_rate > 0이면 용수철 추적(SpringFollow) — 12(약 0.08초 뒤따름). 0이면 주인공이
## 출발·멈춤·대시하는 순간 화면 전체가 한 프레임에 툭 움직였다(성훈 님 12-22 「더 부드럽게」).
## g1.3.47 확대·축소(마우스 휠, POE2·라스트 에포크식): 거리만 zoom_min~zoom_max배로 부드럽게 바꾼다(각도 그대로).

## 땅 위 글자·체력 막대·그림자·안개는 카메라가 18m일 때 맞춘 값이다. 기본 거리를 바꾸면(g1.3.365, 23m) 이만큼 곱해 화면에서 같은 크기로 보이게 한다
const TUNED_DIST := 18.0
static var text_k := 1.0
## 그림자가 닿아야 하는 거리 배(1 = 55도·18m일 때 화면 맨 위 땅까지). 눕힐수록 화면 위쪽 땅이 멀어진다(g1.3.408).
static var reach_k := 1.0
const TUNED_REACH := 23.8


## 카메라에서 화면 맨 위 가운데 땅까지의 깊이(m)
static func top_depth(pitch_deg: float, dist: float, fov_deg: float) -> float:
	var up := deg_to_rad(pitch_deg - fov_deg * 0.5)   # 화면 맨 위로 나가는 선이 땅과 이루는 각
	return dist * sin(deg_to_rad(pitch_deg)) / maxf(sin(up), 0.1) * cos(deg_to_rad(fov_deg * 0.5))

var camera := Camera3D.new()
var _offset: Vector3
var _follow_rate: float = 0.0
var _focus: Vector3 = Vector3.ZERO
var _started := false
var _yaw := 0.0
var _dist := 1.0
var _spring := SpringFollow.new()
var _shake := 0.0        ## 흔들림 세기(m) — 매 프레임 빠르게 잦아든다
var _shake_t := 0.0
var zoom := 1.0           ## 목표 배율(1 = 기본 거리). 휠 한 칸 = zoom_step
var _zoom_cur := 1.0
var _zoom_min := 1.0
var _zoom_max := 1.0
var _zoom_step := 0.08
var _base_far := 100.0
var base_fov := 38.0       ## 게임 시야각(캐릭터 고르는 자리가 잠깐 바꿨다 돌려놓는다)


## 글자를 짓기 전에(WorldView.setup 첫머리) 부른다.
static func tune(cfg: Dictionary) -> void:
	text_k = float(cfg["distance"]) / TUNED_DIST
	reach_k = top_depth(float(cfg["pitch"]), float(cfg["distance"]), float(cfg["fov"])) / TUNED_REACH


func setup(cfg: Dictionary) -> void:
	var dist := float(cfg["distance"])
	_yaw = deg_to_rad(float(cfg["yaw"]))
	_dist = dist
	set_pitch(float(cfg["pitch"]))
	_follow_rate = float(cfg["follow_rate"])
	_zoom_min = float(cfg.get("zoom_min", 1.0))
	_zoom_max = float(cfg.get("zoom_max", 1.0))
	_zoom_step = float(cfg.get("zoom_step", 0.08))
	base_fov = float(cfg["fov"])
	camera.fov = base_fov
	camera.near = 0.5
	_base_far = dist * 6.0
	camera.far = _base_far * _zoom_max
	camera.current = true
	add_child(camera)


## 내려다보는 각도(도). 거리·방향은 그대로.
func set_pitch(deg: float) -> void:
	var pitch := deg_to_rad(deg)
	_offset = Vector3(0.0, sin(pitch) * _dist, cos(pitch) * _dist).rotated(Vector3.UP, _yaw)


## 매 화면 프레임: 보간된 캐릭터 위치를 따라간다.
func follow(target: Vector3, delta: float) -> void:
	if not _started or _follow_rate <= 0.0 or _focus.distance_squared_to(target) > 36.0:   # 6m 넘게 = 지도 바꿈·귀환 → 바로
		_spring.snap(target)
		_focus = target
		_started = true
	else:
		_focus = _spring.step(target, 1.0 / _follow_rate, delta)
	var jitter := Vector3.ZERO
	if _shake > 0.001:
		_shake_t += delta
		_shake = move_toward(_shake, 0.0, delta * (1.2 + _shake * 6.0))
		# 부드러운 떨림(두 사인파) — 무작위 튐보다 눈이 덜 피곤하다
		jitter = (camera.global_basis.x * sin(_shake_t * 61.0) + camera.global_basis.y * sin(_shake_t * 47.0 + 1.3)) * _shake
	_zoom_cur = lerpf(_zoom_cur, zoom, 1.0 - exp(-delta * 10.0))
	camera.global_position = _focus + _offset * _zoom_cur + jitter
	camera.look_at(_focus + jitter, Vector3.UP)


## target을 가운데 둔 게임 카메라의 자리(흔들림 없이) — 다른 카메라 움직임을 여기까지 잇는 데 쓴다.
func pose(target: Vector3) -> Transform3D:
	return Transform3D(Basis(), target + _offset * _zoom_cur).looking_at(target, Vector3.UP)


## 다음 follow를 그 자리에 바로 맞춘다(뒤따라 미끄러지지 않게).
func snap() -> void:
	_started = false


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
