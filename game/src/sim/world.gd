class_name World
extends RefCounted
## 규칙 세계. 노드·화면·입력 장치를 모른다 → 화면 없이 봇이 빠르게 돌릴 수 있다.
## step()은 정확히 1/hz초를 진행한다. 같은 시드 + 같은 명령 = 같은 결과.

var data: GameData
var rng: Rng
var wander_rng: Rng   ## 배회 몹의 다음 자리 고르기(전투 난수와 따로 — 치명타 순서가 바뀌지 않게)
var events := SimEvents.new()
var dt: float
var tick: int = 0
var time: float = 0.0

var map: MapDef
var nav: NavGrid
var zone_id: String = ""
var player: Player
var enemies: Array[Enemy] = []
var hash := SpatialHash.new(2.0)
var _by_id: Dictionary = {}          ## id → Enemy
var _packs: Dictionary = {}          ## 무리 번호 → Array[Enemy]
var kills: int = 0
var spawn_enabled := true            ## 몹 배치(시험이 끌 수 있음)
static var spawn_default := true     ## 새 World의 spawn_enabled 처음 값(단위 시험은 끄고 시작)
const REVIVE_TIME := 3.0             ## 쓰러진 뒤 귀환 지점에서 일어나기까지(초)
## 네임드 이름(몬스터 설정 2-4 · 첫 조우 대사는 아트 단계): 감염자 계통
const NAMED_NAMES := ["굶주린 순례자 엘다", "탑의 서기 이온", "갱도의 마지막 광부"]
## 밝힌 귀환 등불: "지도id/등불id" → true. 판 안에서 유지(지도를 바꿔 다시 와도 켜져 있음).
## 귀환 지점 = 지도 시작점(거점 문 앞) + 밝힌 등불(핵심 루프 3-1 「시설 없음, 이동·귀환만」).
var lit_lamps: Dictionary = {}
var _next_id: int = 1
var _pending_map: String = ""
var _exit_cool: float = 0.0
## 지상 필드 몹 다시 생김(g1.3.29, 핵심 루프 3-2 규칙 C): 무리가 줄면 거점(첫 구역)에 다녀오거나
## spawn.respawn_time(출발값 5분)이 지나면 — 먼저 오는 쪽 — 처음 배치 그대로 다시 놓는다.
## 눈앞에서 생기지 않게 플레이어가 spawn.respawn_far 밖이고 남은 무리가 제자리에 쉬고 있을 때만. 던전은 다시 생기지 않음.
var _pack_specs: Dictionary = {}     ## 무리 번호 → Spawner 무리(처음 배치)
var _pack_down_t: Dictionary = {}    ## 무리 번호 → 처음 줄어든 시각
var _camp_t: float = -1.0            ## 마지막으로 거점(첫 구역)에 들어간 시각
var _respawn_t: float = 0.0


func _init(game_data: GameData, seed_value: int, map_id: String = "") -> void:
	data = game_data
	data.set_map_seed(seed_value)   # 던전 모양도 판 시드를 따른다(같은 시드 = 같은 던전)
	rng = Rng.new(seed_value)
	wander_rng = Rng.new(seed_value * 31 + 7)
	dt = 1.0 / data.num("sim.hz")
	player = Player.new(data)
	_register(player)
	spawn_enabled = spawn_default
	load_map(map_id if map_id != "" else data.str_of("world.start_map"))


func step(cmd: PlayerCmd) -> void:
	player.save_prev()
	for e in enemies:
		e.save_prev()
	player.tick(cmd, dt, self)
	if player.strike >= 0:
		_resolve_player_strike()
	if player.skill_strike >= 0:
		_resolve_skill_strike()
	_tick_enemies()
	_check_down()
	_check_lamps()
	_check_exits()
	_check_zone()
	_check_respawn()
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
	var start_at := map.spawn
	if map.kind == "dungeon":
		# 던전에서 밝힌 등불이 있으면 다음엔 거기서 시작(지름길, 핵심 루프 10-2)
		for mk in map.markers_of("lamp"):
			if is_lamp_lit(str(mk["id"])):
				start_at = MapDef.marker_pos(mk) + Vector2(1.5, 1.5)
	var start := nav.nearest_walkable(start_at, 6.0)
	player.place(start if start != Vector2.INF else map.spawn)
	player.attack_target = -1
	_spawn_enemies()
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
			player.refill_flask()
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
	if zid != "" and map.kind == "field" and not map.zones.is_empty() and zid == str(map.zones[0].get("id", "")):
		_camp_t = time


## 1초마다 줄어든 무리를 살펴 다시 놓는다(규칙 C). 무리 수만큼만 훑으므로 가볍다.
func _check_respawn() -> void:
	if map.kind != "field" or _pack_specs.is_empty():
		return
	_respawn_t -= dt
	if _respawn_t > 0.0:
		return
	_respawn_t = 1.0
	var s := data.section("spawn")
	var wait := float(s.get("respawn_time", 300.0))
	var far := float(s.get("respawn_far", 32.0))
	for pi: int in _pack_specs:
		var members: Array = _packs.get(pi, [])
		var down := false
		var resting := true
		for m: Enemy in members:
			if m.state == Enemy.State.DEAD or not m.alive:
				down = true
			elif m.state != Enemy.State.IDLE:
				resting = false
		if not down:
			continue
		if not _pack_down_t.has(pi):
			_pack_down_t[pi] = time
		var t0: float = _pack_down_t[pi]
		if not (time - t0 >= wait or _camp_t > t0):
			continue
		var pk: Dictionary = _pack_specs[pi]
		if not resting or player.pos.distance_to(pk["at"]) < far:
			continue
		for m: Enemy in members:
			m.alive = false
			_by_id.erase(m.id)
			enemies.erase(m)
		_pack_down_t.erase(pi)
		_spawn_pack(pi, pk)
		events.push(&"pack_respawned", {"pack": pi, "at": pk["at"], "count": (_packs[pi] as Array).size()})


# ------------------------------------------------------------------ 몹·전투(g1.3.0)

func enemy_by_id(eid: int) -> Enemy:
	return _by_id.get(eid)


## 무리 하나가 깨면 무리 전체가 쫓아온다(설계서 4장 무리 인식).
func wake_pack(e: Enemy) -> void:
	var members: Array = _packs.get(e.pack, [e])
	for m: Enemy in members:
		m.wake()


## 몹 하나를 바로 놓는다(시험·연출용). 무리는 혼자.
func add_enemy(kind: String, at: Vector2) -> Enemy:
	var e := Enemy.new()
	e.setup(kind, data.section("enemies")[kind], at)
	e.pack = -100 - enemies.size()
	_register(e)
	enemies.append(e)
	_by_id[e.id] = e
	_packs[e.pack] = [e]
	return e


func _spawn_enemies() -> void:
	enemies.clear()
	_by_id.clear()
	_packs.clear()
	_pack_specs.clear()
	_pack_down_t.clear()
	_camp_t = -1.0
	if not spawn_enabled:
		return
	var packs := Spawner.packs_for(map, nav, data, rng)
	for pi in packs.size():
		_pack_specs[pi] = packs[pi]
		_spawn_pack(pi, packs[pi])
	events.push(&"enemies_spawned", {"count": enemies.size(), "packs": packs.size()})


## 무리 하나를 처음 배치대로 놓는다(처음 생김·다시 생김 같은 길).
func _spawn_pack(pi: int, pk: Dictionary) -> void:
	var cfg := data.section("enemies")
	var members: Array[Enemy] = []
	for m: Dictionary in pk["mobs"]:
		var kind := str(m["kind"])
		var e := Enemy.new()
		e.setup(kind, cfg[kind], m["at"])
		e.apply_rank(str(m.get("rank", "")), data.section("spawn"), NAMED_NAMES[pi % NAMED_NAMES.size()])
		e.pack = pi
		e.facing = float(m.get("facing", 0.0))
		e.prev_facing = e.facing
		_register(e)
		enemies.append(e)
		_by_id[e.id] = e
		members.append(e)
	# 배회 무리(g1.3.38): 앞 개체가 집 둘레를 천천히 돌아다니고, 나머지는 그 곁을 따라 걷는다
	var wander := float(pk.get("wander", 0.0))
	if wander > 0.0 and not members.is_empty():
		members[0].wander_r = wander
		for k in range(1, members.size()):
			members[k].leader = members[0]
	_packs[pi] = members


## 플레이어 타격 순간: 부채꼴 안 적을 모두 벤다(공간 해시로 후보만).
func _resolve_player_strike() -> void:
	var h: Dictionary = player.combo_hits[player.strike]
	var rng_m := float(h["range"])
	var half := deg_to_rad(float(h["arc"])) * 0.5
	var knock := float(h.get("knock", 0.0))
	var hit_n := 0
	var killed := 0
	for c in hash.query(player.pos, rng_m + player.radius, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable():
			continue
		var d := e.pos - player.pos
		if d.length() - e.radius > rng_m + player.radius:
			continue
		if d.length_squared() > 0.04 and absf(angle_difference(player.swing_dir.angle(), d.angle())) > half + atan2(e.radius, d.length()):
			continue
		var is_crit := rng.chance(player.crit)
		var amount := player.base_dmg * float(h["mul"]) * player.dmg_mul() * (player.crit_mul if is_crit else 1.0)
		var dir := d.normalized() if d.length_squared() > 1e-6 else player.swing_dir
		var died := e.take_hit(amount, dir, knock)
		wake_pack(e)
		hit_n += 1
		events.push(&"hit", {"id": e.id, "dmg": amount, "crit": is_crit, "pos": e.pos, "dir": dir, "died": died,
			"combo": player.strike})
		if died:
			killed += 1
			_on_kill(e, dir)
	if hit_n > 0:
		var cb := data.section("combo")
		player.add_rune(minf(float(cb["rune_gain"]) + float(cb["rune_extra"]) * float(hit_n - 1), float(cb["rune_max"])))
	events.push(&"swing", {"combo": player.strike, "dir": player.swing_dir, "hits": hit_n, "kills": killed})


## 적 하나를 쓰러뜨렸을 때(평타·스킬·자동 칸 공통): 처치 수 · 물약 충전 · 경험치(레벨이 오르면 level_up 사건).
func _on_kill(e: Enemy, dir: Vector2) -> void:
	kills += 1
	player.on_kill()
	events.push(&"enemy_died", {"id": e.id, "kind": e.kind, "pos": e.pos, "dir": dir})
	var gr := data.section("growth")
	var mul := 1.0
	if e.rank == "named":
		mul = float(gr["named_xp"])
	elif e.rank == "boss":
		mul = float(gr["boss_xp"])
	var gain := float(e.exp_value) * mul
	var ups := player.add_xp(gain)
	if ups > 0:
		events.push(&"level_up", {"level": player.level, "pos": player.pos, "hp": float(gr["hp_per_level"]) * ups,
			"dmg": float(gr["dmg_per_level"]) * ups})


## 스킬 판정 순간(임시 Q·W·E·R·F): 원(둘레) 또는 띠(앞으로 뻗음·돌진해 지나온 길) 안의 적을 벤다.
func _resolve_skill_strike() -> void:
	var key := player.skill_key
	var def: Dictionary = player.skills[key]
	var shape := str(def.get("shape", "circle"))
	var knock := float(def.get("knock", 0.0))
	var mul := float(def.get("mul", 1.0))
	var a := player.pos
	var b := player.pos
	var reach := 0.0
	if shape == "line":
		if def.has("dash"):   # 돌진 베기: 출발점부터 지금 자리 조금 앞까지 지나온 길
			a = player.skill_from
			b = player.pos + player.skill_dir * 1.0
		else:                 # 대지 가르기: 몸 앞에서 앞으로 뻗는 띠
			a = player.pos + player.skill_dir * 0.4
			b = player.pos + player.skill_dir * float(def.get("length", 6.0))
		reach = float(def.get("width", 2.0)) * 0.5
	else:
		reach = float(def.get("radius", 3.0))
	var center := (a + b) * 0.5
	var query_r := (b - a).length() * 0.5 + reach + 1.0
	var hit_n := 0
	var killed := 0
	for c in hash.query(center, query_r, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable():
			continue
		var near := Geometry2D.get_closest_point_to_segment(e.pos, a, b) if shape == "line" else player.pos
		if e.pos.distance_to(near) - e.radius > reach:
			continue
		var is_crit := rng.chance(player.crit)
		var amount := player.base_dmg * mul * player.dmg_mul() * (player.crit_mul if is_crit else 1.0)
		var away := e.pos - (near if shape == "line" else player.pos)
		if shape == "line":   # 띠에 맞으면 앞으로 밀리며 옆으로 비킨다
			away = player.skill_dir * 0.6 + (away.normalized() if away.length_squared() > 1e-6 else Vector2.ZERO) * 0.4
		var dir := away.normalized() if away.length_squared() > 1e-6 else player.skill_dir
		var died := e.take_hit(amount, dir, knock)
		wake_pack(e)
		hit_n += 1
		events.push(&"hit", {"id": e.id, "dmg": amount, "crit": is_crit, "pos": e.pos, "dir": dir, "died": died,
			"combo": 2, "skill": key})
		if died:
			killed += 1
			_on_kill(e, dir)
	if def.has("buff"):
		player.buff_t = float(def["buff"])
		player.buff_dmg = float(def.get("buff_dmg", 0.0))
		player.buff_speed = float(def.get("buff_speed", 0.0))
	if def.has("gain"):
		player.add_rune(float(def["gain"]))
	events.push(&"skill_strike", {"key": key, "i": player.skill_strike, "from": a, "to": b, "pos": player.pos,
		"dir": player.skill_dir, "radius": reach, "hits": hit_n, "kills": killed})


func _tick_enemies() -> void:
	hash.clear()
	for e in enemies:
		if e.state != Enemy.State.DEAD:
			hash.insert(e)
	for e in enemies:
		var before := e.state
		e.tick(dt, self)
		if e.state == Enemy.State.WINDUP and before != Enemy.State.WINDUP:
			events.push(&"enemy_windup", {"id": e.id})
		if e.strike_now:
			_resolve_enemy_strike(e)
	# 겹침 풀기: 이웃 몹·플레이어와 몸이 겹치지 않게(밀린 자리가 벽이면 그대로)
	for e in enemies:
		if e.state == Enemy.State.DEAD:
			continue
		var keep := e.pos
		for c in hash.query(e.pos, e.radius, 1.2):
			if c != e and (c as Enemy).state != Enemy.State.DEAD:
				e.separate(c, 0.5)
		if player.act != Player.Act.DOWN:
			if e.heavy() and player.act != Player.Act.DASH:
				_block_player(e)
			else:
				e.separate(player, 1.0)
		if not nav.walkable(e.pos):
			e.pos = keep
	# 죽은 몸은 3초 뒤 치운다
	for i in range(enemies.size() - 1, -1, -1):
		var e := enemies[i]
		if e.state == Enemy.State.DEAD and e.respawn < 0.0 and e.dead_t > 3.0:
			e.alive = false
			_by_id.erase(e.id)
			enemies.remove_at(i)


## 무거운 몸(정예·네임드·보스, g1.3.34): 주인공이 몸으로 밀어도 꿈쩍하지 않고, 주인공이 막힌다.
## 주인공을 밀어낼 자리가 벽이면 그때만 적을 민다(벽과 거구 사이에 끼어 겹친 채 남지 않게).
## 대시 중에는 막지 않는다(구르기가 몸에 걸려 멈추지 않게) — 대시가 끝나면 그 자리에서 밀려난다.
func _block_player(e: Enemy) -> void:
	var d := player.pos - e.pos
	var min_d := e.radius + player.radius
	var l2 := d.length_squared()
	if l2 >= min_d * min_d:
		return
	var l := sqrt(l2)
	var n := d / l if l > 1e-4 else Vector2.from_angle(e.facing + PI)
	var to := e.pos + n * min_d
	if nav.walkable(to):
		player.pos = to
	else:
		e.separate(player, 1.0)


## 몹 타격 순간: 닿는 거리·부채꼴 안이면 피해(대시 무적이면 피함).
func _resolve_enemy_strike(e: Enemy) -> void:
	var d := player.pos - e.pos
	var gap := d.length() - e.radius - player.radius
	var ok := gap <= e.reach + 0.25 and absf(angle_difference(e.attack_dir.angle(), d.angle())) <= deg_to_rad(e.arc) * 0.5 + 0.2
	var landed := ok and player.take_hit(e.dmg)
	events.push(&"enemy_strike", {"id": e.id, "landed": landed})
	if landed:
		events.push(&"player_hurt", {"dmg": e.dmg, "from": e.pos, "hp": player.hp})
		if player.act == Player.Act.DOWN:
			events.push(&"player_down", {})


## 쓰러지면 REVIVE_TIME 뒤 가장 가까운 귀환 지점에서 일어나고, 몹은 제자리로 돌아간다.
func _check_down() -> void:
	if player.act != Player.Act.DOWN or player.down_t < REVIVE_TIME:
		return
	var best := map.spawn
	for p in return_points():
		if p.distance_squared_to(player.pos) < best.distance_squared_to(player.pos):
			best = p
	var at := nav.nearest_walkable(best + Vector2(1.5, 1.5), 6.0)
	player.revive_at(at if at != Vector2.INF else best)
	for e in enemies:
		e.go_home()
	events.push(&"player_revived", {"at": player.pos})


func _register(e: Entity) -> void:
	e.id = _next_id
	_next_id += 1
