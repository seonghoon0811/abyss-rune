class_name PlayerCmd
extends RefCounted
## 한 규칙 칸 동안의 플레이어 명령. 입력 장치(마우스·키)를 모르는 형태라
## 사람 입력(InputRouter)과 봇(tests/bot.gd)이 같은 명령을 만든다.

var cursor: Vector2 = Vector2.ZERO  ## 커서가 가리키는 땅 좌표(미터)
var move_held: bool = false         ## 이동 버튼을 누르고 있음
var move_pressed: bool = false      ## 이번 칸에 이동 버튼을 새로 누름
var attack_held: bool = false
var attack_pressed: bool = false
var stand_held: bool = false        ## 제자리 공격(Shift)
var target_id: int = -1             ## 커서 아래 적(-1 = 없음)
var use_id: int = -1                ## 커서 아래 상호작용 항목 번호(g1.3.126, Interacts.items — -1 = 없음)
var loot_id: int = -1               ## 커서 아래 바닥 장비 id(g1.3.186, Loot.drops — -1 = 없음)
var presses: Dictionary = {}        ## StringName → true: 이번 칸에 새로 누른 스킬 키
var holds: Dictionary = {}          ## StringName → true: 누르고 있는 스킬 키(회오리처럼 누르는 동안 이어지는 기술)


func pressed(action: StringName) -> bool:
	return presses.has(action)


func held(action: StringName) -> bool:
	return holds.has(action) or presses.has(action)


## 한 프레임에 규칙 칸이 여러 번 돌 때, '새로 누름'은 첫 칸에만 적용한다.
func clear_presses() -> void:
	move_pressed = false
	attack_pressed = false
	presses.clear()


func copy() -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	c.move_held = move_held
	c.move_pressed = move_pressed
	c.attack_held = attack_held
	c.attack_pressed = attack_pressed
	c.stand_held = stand_held
	c.target_id = target_id
	c.use_id = use_id
	c.loot_id = loot_id
	c.presses = presses.duplicate()
	c.holds = holds.duplicate()
	return c
