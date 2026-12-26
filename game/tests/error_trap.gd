class_name ErrorTrap
extends Logger
## 시험 도중의 스크립트 오류를 모은다. 오류가 나면 그 시험 함수는 거기서 끊기는데, 남은 확인을 안 한 채 통과로 세어졌다(g1.3.964).

var _lock := Mutex.new()
var _found: PackedStringArray = []


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	if error_type != ERROR_TYPE_SCRIPT:
		return
	_lock.lock()
	_found.append("%s (%s:%d %s)" % [rationale if rationale != "" else code, file.get_file(), line, function])
	_lock.unlock()


## 지금까지 모은 것을 넘기고 비운다.
func take() -> PackedStringArray:
	_lock.lock()
	var out := _found.duplicate()
	_found.clear()
	_lock.unlock()
	return out
