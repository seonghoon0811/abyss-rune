class_name HitchLog
extends RefCounted
## 끊김 기록(g1.3.178): 한 프레임이 유난히 길면 '그 프레임에 무엇을 했나'를 한 줄로 남긴다.
## 클라우드엔 그래픽 카드가 없어 성훈 님 PC의 끊김을 그대로 재현할 수 없다 → 게임이 스스로 재서 user://hitch_log.txt에 적는다
## (윈도우 %APPDATA%/Godot/app_userdata/심연의 룬/hitch_log.txt). 시험 도구(tests/hitch.gd)도 같은 숫자를 읽는다.
## 재는 값은 게임 진행에 쓰지 않는다. 파일 쓰기는 다른 스레드에서 몇 초에 한 번 몰아서(기록이 끊김을 만들지 않게).

const PATH := "user://hitch_log.txt"
const MIN_MS := 34.0        ## 이보다 짧으면 끊김으로 안 친다(30fps 한 프레임)
const RATIO := 2.0          ## 최근 평소 프레임의 몇 배부터
const FLUSH_SEC := 5.0
const MAX_LINES := 2000     ## 한 번 켠 동안 적는 최대 줄 수
const PIPE_KINDS := [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]

static var parts: Dictionary = {}    ## 이번 프레임: 하는 일 이름 → 걸린 마이크로초
static var counts: Dictionary = {}   ## 이번 프레임: 센 것(새 적 그림 수 등)

var to_file := false
var median := 16.0                   ## 최근 평소 프레임(ms) — 천천히 따라간다
var hitches: Array[Dictionary] = []  ## {t, ms, parts, counts, pipes, draw, gpu, where}
var frames := 0
var _last := 0
var _pipes := PackedInt64Array()
var _buf := PackedStringArray()
var _flush_t := 0.0
var _lines := 0
var _task := -1


## 일 하나가 끝났을 때: t0 = 시작 시각(Time.get_ticks_usec()).
static func add(part: StringName, t0: int) -> void:
	parts[part] = int(parts.get(part, 0)) + Time.get_ticks_usec() - t0


static func count(what: StringName, n := 1) -> void:
	counts[what] = int(counts.get(what, 0)) + n


func start(header: String) -> void:
	to_file = true
	var f := FileAccess.open(PATH, FileAccess.WRITE)   # 켤 때마다 새로(지난번 기록은 덮는다)
	if f == null:
		to_file = false
		return
	f.store_line(header)


## 본 일(main._process) 밖에서 흐른 시간도 셋으로 나눠 적는다(g1.3.475): 집 PC의 0.1~0.2초 멈춤이 어느 칸에도 안 잡혔다.
## 「뒤처리」 = 본 일 뒤 ~ 그리기 전(다른 노드·동작 재생·미룬 일), 「그리기」 = 그리기 앞~뒤, 「사이」 = 그린 뒤 ~ 다음 본 일(물리·길 찾기·창 바꿔 끼우기).
var _mark := 0
var _wired := false


func main_done() -> void:
	if not _wired:
		_wired = true
		RenderingServer.frame_pre_draw.connect(_section.bind(&"뒤처리"))
		RenderingServer.frame_post_draw.connect(_section.bind(&"그리기"))
	_mark = Time.get_ticks_usec()


func main_begin(at: int) -> void:
	if _mark > 0:
		parts[&"사이"] = int(parts.get(&"사이", 0)) + at - _mark
	_mark = 0


func _section(part: StringName) -> void:
	if _mark > 0:
		add(part, _mark)
		_mark = Time.get_ticks_usec()


## 불러오는 화면처럼 길어도 되는 구간 뒤: 다음 프레임부터 다시 잰다.
func skip() -> void:
	_last = 0
	_mark = 0
	parts.clear()
	counts.clear()


## 프레임 맨 앞에서 부른다. 지난 프레임이 길었으면 적는다. where = 지금 자리(지도·구역·싸움 중인지).
func frame(vp: RID, where: String) -> void:
	var now := Time.get_ticks_usec()
	var pipes := PackedInt64Array()
	for k: int in PIPE_KINDS:
		pipes.append(RenderingServer.get_rendering_info(k as RenderingServer.RenderingInfo))
	if _last > 0:
		frames += 1
		var ms := float(now - _last) / 1000.0
		if ms > maxf(MIN_MS, median * RATIO):
			_note(ms, pipes, vp, where)
		median = lerpf(median, clampf(ms, median * 0.5, median * 1.5), 0.05)
		_flush_t += ms / 1000.0
		if _flush_t > FLUSH_SEC:
			flush()
	_pipes = pipes
	_last = now
	parts.clear()
	counts.clear()


func _note(ms: float, pipes: PackedInt64Array, vp: RID, where: String) -> void:
	var made := PackedInt64Array()
	for i in pipes.size():
		made.append(pipes[i] - (_pipes[i] if i < _pipes.size() else pipes[i]))
	var h := {"t": float(Time.get_ticks_msec()) / 1000.0, "ms": ms, "parts": parts.duplicate(), "counts": counts.duplicate(), "pipes": made,
		"draw": RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
		"gpu": RenderingServer.viewport_get_measured_render_time_gpu(vp), "where": where}
	hitches.append(h)
	if hitches.size() > MAX_LINES:
		hitches.pop_front()
	if to_file and _lines < MAX_LINES:
		_lines += 1
		_buf.append(describe(h, median))


static func describe(h: Dictionary, usual: float) -> String:
	var ps := PackedStringArray()
	var p: Dictionary = h["parts"]
	var names := p.keys()
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return int(p[a]) > int(p[b]))
	for n: StringName in names:
		if int(p[n]) >= 500:
			ps.append("%s %.1f" % [n, float(p[n]) / 1000.0])
	var c: Dictionary = h["counts"]
	for n: StringName in c:
		ps.append("%s %d" % [n, int(c[n])])
	return "%7.1fs %6.1fms (평소 %.1f) | %s | 셰이더 %s | 그리기 준비 %.1f · GPU %.1f | %s" % [float(h["t"]), float(h["ms"]), usual,
		" · ".join(ps), ",".join(Array(h["pipes"] as PackedInt64Array).map(func(v: int) -> String: return str(v))),
		float(h["draw"]), float(h["gpu"]), str(h["where"])]


## 끊김이 아닌 한 줄(장치 이름 등).
func say(line: String) -> void:
	if to_file:
		_buf.append(line)


## 모은 줄을 다른 스레드에서 파일 끝에 붙인다. wait = 끝날 때까지 기다림(게임을 끌 때).
func flush(wait := false) -> void:
	_flush_t = 0.0
	if _task >= 0:
		if not wait and not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if not to_file or _buf.is_empty():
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
