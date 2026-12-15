class_name World
extends RefCounted
## 규칙 세계. 노드·화면·입력 장치를 모른다 → 화면 없이 봇이 빠르게 돌릴 수 있다.
## step()은 정확히 1/hz초를 진행한다. 같은 시드 + 같은 명령 = 같은 결과.

var data: GameData
var rng: Rng
var events := SimEvents.new()
var dt: float
var tick: int = 0
var time: float = 0.0

var map: MapDef
var nav: NavGrid
var zone_id: String = ""
var player: Player
## 밝힌 귀환 등불: "지도id/등불id" → true. 판 안에서 유지(지도를 바꿔 다시 와도 켜져 있음).
## 귀환 지점 = 지도 시작점(거점 문 앞) + 밝힌 등불(핵심 루프 3-1 「시설 없음, 이동·귀환만」).
var lit_lamps: Dictionary = {}
var _next_id: int = 1
var _pending_map: String = ""
var _exit_cool: float = 0.0


func _init(game_data: GameData, seed_value: int, map_id: String = "") -> void:
	data = game_data
	data.set_map_seed(seed_value)   # 던전 모양도 판 시드를 따른다(같은 시드 = 같은 던전)
	rng = Rng.new(seed_value)
	dt = 1.0 / data.num("sim.hz")
	player = Player.new(data)
	_register(player)
	load_map(map_id if map_id != "" else data.str_of("world.start_map"))


func step(cmd: PlayerCmd) -> void:
	player.save_prev()
	player.tick(cmd, dt)
	_check_lamps()
	_check_exits()
	_check_zone()
	tick += 1
	time = float(tick) * dt
	if _pending_map != "":
		var next := _pending_map
		_pending_map = ""
		load_map(next)


## 지도 바꾸기(던전 입구 등). 플레이어는 새 지도의 시작점으로.
func load_map(map_id: String) -> void:
	map = data.map(map_id)
	nav = NavGrid.for_map(map, data.num("world.nav_cell"), data.num("world.clearance"))
	player.nav = nav
	var start := nav.nearest_walkable(map.spawn, 6.0)
	player.place(start if start != Vector2.INF else map.spawn)
	_exit_cool = 1.0
	zone_id = ""
	events.push(&"map_loaded", {"id": map.id, "name": map.name})
	_check_zone()


func _check_exits() -> void:
	_exit_cool -= dt
	if _exit_cool > 0.0:
		return
	for mk in map.markers_of("exit"):
		var r := float(mk.get("r", 1.5))
		if player.pos.distance_squared_to(MapDef.marker_pos(mk)) <= r * r:
			_pending_map = str(mk["to"])
			events.push(&"exit_used", {"to": _pending_map, "name": str(mk.get("name", ""))})
			return


## 꺼진 등불(표식 type "lamp")에 가까이 가면 밝힌다 → 귀환 지점이 되고 소식(lamp_lit)을 낸다.
## 처음부터 켜진 등불(lit: true, 야영지 등)은 건너뛴다.
func _check_lamps() -> void:
	for mk in map.markers_of("lamp"):
		if bool(mk.get("lit", false)):
			continue
		var key := map.id + "/" + str(mk["id"])
		if lit_lamps.has(key):
			continue
		var r := float(mk.get("r", 2.6))
		if player.pos.distance_squared_to(MapDef.marker_pos(mk)) <= r * r:
			lit_lamps[key] = true
			events.push(&"lamp_lit", {"id": str(mk["id"]), "name": str(mk.get("name", "")), "map": map.id})


func is_lamp_lit(lamp_id: String, map_id: String = "") -> bool:
	var mid := map_id if map_id != "" else map.id
	if lit_lamps.has(mid + "/" + lamp_id):
		return true
	var m := map if mid == map.id else data.map(mid)
	for mk in m.markers_of("lamp"):
		if str(mk["id"]) == lamp_id:
			return bool(mk.get("lit", false))
	return false


## 지금 지도의 귀환 지점(시작점 + 밝힌 등불) 위치.
func return_points() -> Array[Vector2]:
	var out: Array[Vector2] = [map.spawn]
	for mk in map.markers_of("lamp"):
		if is_lamp_lit(str(mk["id"])):
			out.append(MapDef.marker_pos(mk))
	return out


func _check_zone() -> void:
	var z := map.zone_at(player.pos)
	var zid := str(z.get("id", ""))
	if zid != "" and zid != zone_id:
		zone_id = zid
		events.push(&"zone_entered", {"id": zid, "name": str(z["name"])})


func _register(e: Entity) -> void:
	e.id = _next_id
	_next_id += 1
