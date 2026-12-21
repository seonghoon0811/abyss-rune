class_name HeroPreview
extends SubViewport
## 캐릭터 창 가운데 3D 몸(g1.3.127, 기준서 knowledge/claude/캐릭터-짐-창-기준서-v1.md 3-1):
## 디아블로4·로스트아크처럼 실제 내 캐릭터를 세우되, 우리 컨셉대로 「제 허리 등불 하나로만」 비춘다 — 둘레는 잿빛 어둠,
## 색은 등불 빛에만(아트 규칙). 뒤에서 아주 옅은 달빛 테두리가 실루엣만 잡는다. 창이 열려 있을 때만 그린다.

const SIZE := Vector2i(420, 620)

var model: CharacterModel
var cls := ""
var turn := -0.42          ## 몸 돌림(라디안) — 창에서 끌면 돈다
var _pivot: Node3D
var _lamp: OmniLight3D


func setup() -> void:
	own_world_3d = true
	transparent_bg = true
	size = SIZE
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.44, 0.48)   # 잿빛 — 채도 없는 바탕 빛
	e.ambient_light_energy = 0.07
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 4.0
	we.environment = e
	add_child(we)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0.0, 1.0, 3.75)
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.92, 0.0))
	cam.current = true
	# 뒤 왼쪽 위 차가운 달빛: 어깨·망토 가장자리만 잡는다(몸 앞은 등불만)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.6, 0.66, 0.78)
	moon.light_energy = 1.5
	moon.rotation_degrees = Vector3(-22.0, 140.0, 0.0)
	add_child(moon)
	# 아래 앞에서 아주 옅은 잿빛 되비침(땅이 등불을 되쏘는 빛) — 얼굴이 새까매지지 않게
	var bounce := DirectionalLight3D.new()
	bounce.light_color = Color(0.55, 0.5, 0.45)
	bounce.light_energy = 0.08
	bounce.rotation_degrees = Vector3(35.0, 10.0, 0.0)
	add_child(bounce)
	_pivot = Node3D.new()
	add_child(_pivot)


## 직업(무기)이 바뀌었을 때만 몸을 다시 짓는다.
func build(class_id: String, weapon_kind: String, light: Color) -> void:
	if class_id == cls and model != null:
		return
	cls = class_id
	if model != null:
		model.queue_free()
	if _lamp != null:
		_lamp.queue_free()
	model = CharacterModel.new()
	_pivot.add_child(model)
	model.setup(true, "hero", weapon_kind)
	model.rotation.y = -PI * 0.5   # 모델 앞(+X) → 사진기 쪽(+Z)
	var socket := model.add_belt_lantern()
	_lamp = OmniLight3D.new()
	_lamp.light_color = light
	_lamp.light_energy = 0.7
	_lamp.omni_range = 2.2
	_lamp.omni_attenuation = 2.2
	_lamp.shadow_enabled = false
	_pivot.add_child(_lamp)
	# 등불 자리(허리)에서 조금 앞으로 띄워 몸이 등불 빛을 받게(게임에서는 제 몸을 태우지 않게 몸 층을 빼지만, 여기서는 몸을 비추는 것이 목적)
	_lamp.position = Vector3(0.38, 0.92, 0.18)
	if socket != null:
		_lamp.set_meta("socket", socket)
	_pivot.rotation.y = turn


func set_live(on: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if model != null:
		model.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func spin(dx: float) -> void:
	turn = wrapf(turn + dx * 0.012, -PI, PI)
	if _pivot != null:
		_pivot.rotation.y = turn
