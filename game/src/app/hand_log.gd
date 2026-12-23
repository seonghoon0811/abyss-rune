class_name HandLog
extends RefCounted
## 누름 기록(g1.3.398): 사람이 언제 어디를 눌렀는지를 이 PC의 파일로만 남긴다(user://hand_log.csv, 인터넷으로 보내지 않음).
## 시험 봇의 손(tests/human_hand.gd·human_habit.gd)을 성훈 님이 실제로 누르는 버릇에 맞추는 데 쓴다.
## 켤 때마다 새로 쓰고 바로 앞 판은 hand_log_prev.csv로 남긴다. 봇·촬영(override_cmd)은 적지 않는다.

const PATH := "user://hand_log.csv"
const PREV := "user://hand_log_prev.csv"
const MAX_LINES := 40000
const FLUSH_SEC := 5.0

var _buf := PackedStringArray()
var _on := false
var _lines := 0
var _next := 0.0
var _held := ""
var _task := -1


func start(header: String) -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH), ProjectSettings.globalize_path(PREV))
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	_on = true
	f.store_line("# " + header)
	f.store_line("초,한 일,커서x,커서y,나x,나y,적,적x,적y,지도,보스 싸움")


## 규칙이 돌기 바로 앞에 한 번(누름이 아직 모여 있을 때).
func take(w: World, cmd: PlayerCmd) -> void:
	if not _on:
		return
	var did := PackedStringArray()
	if cmd.move_pressed:
		did.append("move")
	if cmd.attack_pressed:
		did.append("attack")
	for k: StringName in cmd.presses:
		did.append(k)
	var held := "attack" if cmd.attack_held else ("move" if cmd.move_held else "")
	if held != _held and _held != "":
		did.append(_held + "_up")
	_held = held
	var now := float(Time.get_ticks_msec()) / 1000.0
	if not did.is_empty() and _lines < MAX_LINES:
		_lines += 1
		_buf.append(row(w, cmd, now, did))
	if now >= _next:
		_next = now + FLUSH_SEC
		flush()


static func row(w: World, cmd: PlayerCmd, now: float, did: PackedStringArray) -> String:
	var p := w.player.pos
	var near: Enemy = null
	var boss := false
	for e in w.active:
		if not e.targetable():
			continue
		boss = boss or (e.rank == "boss" and e.state != Enemy.State.IDLE)
		if near == null or e.pos.distance_squared_to(p) < near.pos.distance_squared_to(p):
			near = e
	return "%.3f,%s,%.2f,%.2f,%.2f,%.2f,%s,%s,%s,%s,%d" % [now, "+".join(did), cmd.cursor.x, cmd.cursor.y, p.x, p.y,
		near.rank if near != null else "", "%.2f" % near.pos.x if near != null else "", "%.2f" % near.pos.y if near != null else "", w.map.id, int(boss)]


func flush(wait := false) -> void:
	if _task >= 0:
		if not wait and not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if not _on or _buf.is_empty():
		return
	var text := "\n".join(_buf) + "\n"
	_buf.clear()
	_task = WorkerThreadPool.add_task(func() -> void:
		var f := FileAccess.open(PATH, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
			f.store_string(text))
	if wait:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
