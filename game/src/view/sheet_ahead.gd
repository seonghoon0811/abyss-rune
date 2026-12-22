class_name SheetAhead
extends RefCounted
## 들판 다음 장 미리 짓기: 걸어서 이어지는 길(표식 type "walk")에 가까워지면 그 장의 지도 읽기·걷기 격자·3D 그림·작은 지도 그림을
## 뒤(다른 실)에서 지어 둔다 → 경계를 넘는 순간 불러오는 화면도 멈춤도 없다. 늦으면 main이 불러오는 화면을 띄우고 기다린다(finish).

const NEAR := 220.0        ## 이만큼 가까워지면 짓기 시작(달려서 약 34초)
const ATTACH_USEC := 2000  ## 한 프레임에 화면에 붙이는 데 쓰는 시간
const KEEP := 3            ## 지어 둔 장은 지금 장까지 이만큼만 남긴다(한 장 화면 약 260MB)

var id := ""               ## 짓고 있는 장
var _th: Thread
var _got: Dictionary = {}  ## 뒤에서 채우는 결과
var _mv: MapView
var _kids: Array[Node] = []
var _cell := 0.25
var _clear := 0.4


## 아직 세울 사람·짐승 수(-1 = 뒤에서 짓는 중)
func left() -> int:
	return -1 if _th != null or _mv == null else _mv.late_left()


func busy() -> bool:
	return id != ""


## 지금 자리에서 다음에 지을 장("" = 없음). built = 이미 지은 장.
static func want(w: World, built: Dictionary) -> String:
	var best := ""
	var near := NEAR
	for mk in w.map.markers_of("walk"):
		var d := MapDef.marker_pos(mk).distance_to(w.player.pos)
		if d < near and not built.has(str(mk["to"])):
			near = d
			best = str(mk["to"])
	return best


func start(data: GameData, map_id: String, mv: MapView, minimap: Minimap) -> void:
	id = map_id
	_mv = mv
	_mv.behind = true
	_got = {}
	_cell = data.num("world.nav_cell")
	_clear = data.num("world.clearance")
	var known: MapDef = data.map(map_id) if data.has_map(map_id) else null
	_th = Thread.new()
	_th.start(_work.bind(data, map_id, known, minimap), Thread.PRIORITY_LOW)


func _work(data: GameData, map_id: String, known: MapDef, minimap: Minimap) -> void:
	var m := known if known != null else data.read_map(map_id)
	var g := NavGrid.new()
	g.build(m, _cell, _clear)
	Spawner.warm(m, g)
	if minimap != null and not minimap.has_base(map_id):
		_got["base"] = minimap.make_base(m, g)
	_mv.build(m, g)
	for c in _mv.get_children():   # 붙이기도 한꺼번에 하면 한 번 멈칫한다 → 묶음마다 떼어 두었다가 나누어 붙인다(tick)
		_kids.append(c)
		_mv.remove_child(c)
	_got["map"] = m
	_got["nav"] = g


## 프레임마다 한 번. 다 지었으면 그림을 돌려준다(그 전에는 null).
func tick(data: GameData, parent: Node, minimap: Minimap) -> MapView:
	if id == "" or (_th != null and _th.is_alive()):
		return null
	if _th != null:
		_th.wait_to_finish()
		_th = null
		NavGrid.adopt(data.adopt_map(_got["map"]), _got["nav"])
		if _got.has("base"):
			minimap.adopt(id, _got["base"])
		_mv.visible = false
		parent.add_child(_mv)
		return null
	var t := Time.get_ticks_usec()
	while not _kids.is_empty():
		_mv.add_child(_kids.pop_front())
		if Time.get_ticks_usec() - t > ATTACH_USEC:
			return null
	if not _mv.finish_step():
		return null
	id = ""
	return _mv


## 기다려서라도 지금 끝낸다(경계를 넘었는데 덜 지었을 때 · 게임을 끌 때).
func finish(data: GameData, parent: Node, minimap: Minimap) -> MapView:
	if id == "":
		return null
	if _th != null:
		_join()
	var mv: MapView = null
	while mv == null:
		mv = tick(data, parent, minimap)
	return mv


## 뒤에서 짓는 것이 끝나기를 기다린다. 뒤의 실이 메시·그림을 만들며 본 실의 그리기 차례를 기다리는 때가 있어,
## 그냥 wait_to_finish로 자면 서로를 기다리다 영영 멈춘다(g1.3.330 전 확인) → 기다리는 동안 그리기 명령을 비워 준다.
func _join() -> void:
	while _th.is_alive():
		RenderingServer.force_sync()
		OS.delay_msec(1)
	_th.wait_to_finish()


## 짓던 것을 버린다(게임을 끌 때).
func drop() -> void:
	if _th != null:
		_join()
		_th = null
	for c in _kids:
		c.free()
	_kids.clear()
	if id != "" and _mv != null and not _mv.is_inside_tree():
		_mv.free()
	id = ""
