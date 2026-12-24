class_name InputRouter
extends Node
## 마우스·키 → PlayerCmd. 키 배치는 data/input.json에서 실행 중에 InputMap으로 만든다.
## 키보드는 물리 키(physical_keycode) 기준 → 한글 입력 상태에서도 Q·W·E·R가 동작(Q2 교훈).
##
## '새로 누름'은 화면 프레임이 아니라 규칙 칸 기준으로 전달해야 한다: 144Hz 화면에서는
## 규칙 칸이 0번 도는 프레임이 있으므로, 누름은 consume()을 부를 때까지 모아 둔다.

const PRESS_ACTIONS: Array[StringName] = [
	&"skill_q", &"skill_w", &"skill_e", &"skill_r", &"ult", &"dash", &"flask", &"recall", &"interact",
]

var _rig: CameraRig
var _pending_move := false
var _pending_attack := false
var _pending: Dictionary = {}
var _last_cursor := Vector2.ZERO
## g1.3.166(성훈 님 지적 10번 「창과 게임 입력이 섞임」): 누르고 있음은 게임 화면에서 시작한 누름만 —
## 창(GUI) 위에서 누른 왼쪽 단추를 그대로 쥐고 있으면 Input.is_action_pressed가 참이라 평타가 나가고 있었다.
var _held: Dictionary = {}

## 시험·봇이 화면 입력 대신 넣는 명령(있으면 sample()이 이것을 돌려준다).
var override_cmd: PlayerCmd = null


func setup(rig: CameraRig, input_cfg: Dictionary) -> PackedStringArray:
	_rig = rig
	return build_input_map(input_cfg)


## input.json의 actions로 InputMap을 다시 만든다. 잘못된 표기는 목록으로 돌려준다.
static func build_input_map(input_cfg: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = []
	var actions: Dictionary = input_cfg.get("actions", {})
	for action_key: Variant in actions:
		var action := StringName(str(action_key))
		if str(action_key).begins_with("_"):
			continue
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action)
		for binding: Variant in actions[action_key]:
			var ev := parse_binding(str(binding))
			if ev == null:
				problems.append("%s: 모르는 키 표기 '%s'" % [action, binding])
				continue
			InputMap.action_add_event(action, ev)
	return problems


## "key:Q" · "key:Space" · "mouse:left" · "mouse:wheel_up" → InputEvent.
static func parse_binding(text: String) -> InputEvent:
	var kind := text.get_slice(":", 0)
	var name := text.substr(kind.length() + 1)
	match kind:
		"key":
			var code := OS.find_keycode_from_string(name)
			if code == KEY_NONE:
				return null
			var k := InputEventKey.new()
			k.physical_keycode = code
			return k
		"mouse":
			var buttons := {"left": MOUSE_BUTTON_LEFT, "right": MOUSE_BUTTON_RIGHT, "middle": MOUSE_BUTTON_MIDDLE,
				"wheel_up": MOUSE_BUTTON_WHEEL_UP, "wheel_down": MOUSE_BUTTON_WHEEL_DOWN}
			if not buttons.has(name):
				return null
			var m := InputEventMouseButton.new()
			m.button_index = buttons[name]
			return m
	return null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"move"):
		_pending_move = true
		_held[&"move"] = true
	if event.is_action_pressed(&"attack"):
		_pending_attack = true
		_held[&"attack"] = true
	for action in PRESS_ACTIONS:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			_pending[action] = true
			_held[action] = true


## g1.3.193(성훈 님 12-22 「아무것도 조작 안 했는데 지 맘대로 움직여」): 창이 초점을 잃거나(다른 창·캡처 도구)
## 마우스가 창 밖으로 나가면 뗀 신호를 못 받아 계속 눌린 것으로 알 수 있다 → 쥔 것·모아 둔 누름을 모두 지우고
## lost_focus를 세워 main이 이동 목표·쫓던 적도 지우게 한다. 초점이 없는 동안은 빈 명령만 낸다.
var lost_focus := false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		release_all()
	elif what == NOTIFICATION_WM_MOUSE_EXIT and not (_held.has(&"move") or _held.has(&"attack")):
		release_all()   # 마우스 단추를 쥔 채 나간 것은 그대로 둔다(g1.3.544): 창 끝을 스칠 때마다 달리다 서서 다시 눌러야 했다. 쥔 동안은 창 밖에서 떼도 뗀 신호가 온다


func release_all() -> void:
	for a: StringName in [&"move", &"attack", &"stand"] + PRESS_ACTIONS:
		if InputMap.has_action(a):
			Input.action_release(a)
	_held.clear()
	_pending.clear()
	_pending_move = false
	_pending_attack = false
	lost_focus = true


## 이 동작을 게임 화면에서 누르기 시작해 아직 쥐고 있나(떼면 — 창 위에서 떼도 — 풀림).
func _holding(action: StringName) -> bool:
	if not Input.is_action_pressed(action):
		_held.erase(action)
		return false
	return _held.has(action)


## 지금 입력 상태로 명령을 만든다(누름은 consume() 전까지 유지).
func sample() -> PlayerCmd:
	if override_cmd != null:
		return override_cmd
	var cmd := PlayerCmd.new()
	if not get_window().has_focus():
		cmd.cursor = _last_cursor
		return cmd   # 초점 없음: 아무것도 쥐지 않은 명령(커서 자리만)
	var ground: Variant = _rig.screen_to_ground(get_viewport().get_mouse_position())
	if ground is Vector3:
		var g: Vector3 = ground
		_last_cursor = Vector2(g.x, g.z)
	cmd.cursor = _last_cursor
	cmd.move_held = _holding(&"move")
	cmd.attack_held = _holding(&"attack")
	cmd.stand_held = Input.is_action_pressed(&"stand")
	cmd.move_pressed = _pending_move
	cmd.attack_pressed = _pending_attack
	cmd.presses = _pending.duplicate()
	for a: StringName in PRESS_ACTIONS:
		if InputMap.has_action(a) and _holding(a):
			cmd.holds[a] = true
	return cmd


## 규칙 칸이 한 번 이상 돌았으면 모아 둔 누름을 비운다.
func consume() -> void:
	_pending_move = false
	_pending_attack = false
	_pending.clear()


## 화면(메뉴 등)에서 누름 하나를 넣는다 — 키를 누른 것과 같다(예: 메뉴 「야영지로 돌아가기」 = recall).
func press(action: StringName) -> void:
	_pending[action] = true
