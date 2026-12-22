extends TestCase
## 소리(g1.3.182): 소리 목록·파일이 있고, 규칙 세계의 소식마다 소리 감독이 목록에 있는 이름만 부르는지.
## 실제 게임에서 직업 셋으로 싸우고 걷는 점검은 tests/sound_audit.gd(그리는 창이 필요해 따로 돈다).

const ALL_WHAT := ["cache", "remains", "stele", "altar", "rubble", "cage"]


func _director(w: World) -> SoundDirector:
	var sd := SoundDirector.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(sd)
	sd.setup(w, null, null)
	return sd


func test_bank_files_exist() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	check(sd.bank.size() >= 400, "소리 목록이 400종 이상(%d)" % sd.bank.size())
	var files := 0
	for id: String in sd.bank:
		var e: Dictionary = sd.bank[id]
		var list: Array = e.get("files", [])
		check(not list.is_empty(), "%s에 파일이 있다" % id)
		for f: String in list:
			files += 1
			check(ResourceLoader.exists(f), "파일 %s" % f)
	check(files >= 1500, "파일 1,500개 이상(%d)" % files)
	sd.queue_free()


## 보스 기술마다 고유 소리(balance boss.moves 전부).
func test_every_boss_move_has_sound() -> void:
	var data := default_data()
	var w := World.new(data, 1)
	var sd := _director(w)
	var moves: Dictionary = (data.balance["boss"] as Dictionary)["moves"]
	for mv: String in moves:
		if mv.begins_with("_"):
			continue
		check(sd.has_sound("boss/move_" + mv), "보스 기술 %s 소리" % mv)
	sd.queue_free()


## 적 종류마다 목소리 다섯 가지(발견·평소·공격·아픔·죽음)와 공격 소리.
func test_every_enemy_kind_has_voice() -> void:
	var data := default_data()
	var w := World.new(data, 1)
	var sd := _director(w)
	for kind: String in data.balance["enemies"]:
		if kind.begins_with("_") or kind == "dummy":
			continue
		for v: String in ["vo_spot", "vo_idle", "vo_attack", "vo_hurt", "vo_death", "attack"]:
			check(sd.has_sound("enemy/%s/%s" % [kind, v]), "적 %s %s" % [kind, v])
	sd.queue_free()


## 직업 셋 × 목소리·대시, 바닥 7 × 걷기·뛰기.
func test_hero_sets() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for c: String in ["berserker", "hunter", "mage"]:
		for v: String in ["vo_attack", "vo_heavy", "vo_shout", "vo_hurt", "vo_hurt_big", "vo_down", "vo_dash", "vo_breath_tired", "vo_revive", "vo_drink"]:
			check(sd.has_sound("hero/%s/%s" % [c, v]), "%s %s" % [c, v])
	for surf: String in ["ash", "grass", "stone", "gravel", "wood", "ancient", "crystal"]:
		for m: String in ["walk", "run"]:
			check(sd.has_sound("hero/step_%s_%s" % [surf, m]), "발소리 %s %s" % [surf, m])
	sd.queue_free()


## 소식을 흘려 넣어 없는 이름을 부르지 않는지(상호작용·시설·적 새 동작·보스 기술 전부).
func test_events_call_known_sounds() -> void:
	var data := default_data()
	var was := World.spawn_default
	World.spawn_default = true   # 적 하나를 소식 주인으로 쓰려고
	var w := World.new(data, 1)
	World.spawn_default = was
	var sd := _director(w)
	var p := w.player.pos
	var ev: Array[Dictionary] = []
	for wh: String in ALL_WHAT:
		ev.append({"kind": &"interact_start", "id": "x", "what": wh, "name": "", "time": 1.0})
		ev.append({"kind": &"interact_hit", "id": "x", "what": wh, "pos": p, "left": 1})
		ev.append({"kind": &"interact_done", "id": "x", "what": wh, "pos": p})
		ev.append({"kind": &"interact_broken", "id": "x", "what": wh, "pos": p})
	ev.append({"kind": &"interact_cancel", "id": "x"})
	ev.append({"kind": &"interact_guarded", "id": "x", "name": "", "left": 2})
	ev.append({"kind": &"npc_talk", "who": "sera", "name": "", "greet": "", "pos": p})
	ev.append({"kind": &"npc_talk_end", "who": "sera", "why": ""})
	ev.append({"kind": &"embers_offered", "n": 10, "up": true, "stage": 1, "offered": 10, "slots": 1})
	ev.append({"kind": &"oath_set", "id": "a", "on": true, "count": 1, "slots": 1})
	ev.append({"kind": &"oath_set", "id": "a", "on": false, "count": 0, "slots": 1})
	ev.append({"kind": &"bought", "id": "a", "name": "", "price": 1, "shards": 0})
	ev.append({"kind": &"shards_gained", "n": 3, "pos": p, "source": ""})
	ev.append({"kind": &"rune_gained", "id": "a", "key": "k", "name": "", "desc": ""})
	ev.append({"kind": &"player_pulled", "from": p, "to": p})
	for g in 4:
		ev.append({"kind": &"loot_drop", "id": g, "pos": p, "from": p, "grade": g, "name": ""})
	ev.append({"kind": &"loot_pick", "id": 0, "pos": p, "grade": 1, "name": ""})
	ev.append({"kind": &"bag_full", "pos": p})
	ev.append({"kind": &"forged", "where": "bag:0", "what": "temper", "line": 0, "cost": 1, "name": ""})
	ev.append({"kind": &"forged", "where": "bag:0", "what": "salvage", "shards": 2})
	ev.append({"kind": &"stash_changed", "put": "a"})
	ev.append({"kind": &"door_opened", "id": "d", "name": "", "pos": p})
	ev.append({"kind": &"locked", "id": "d", "text": ""})
	check(not w.enemies.is_empty(), "적이 있다")
	var en: Enemy = w.enemies[0] if not w.enemies.is_empty() else null
	if en != null:
		ev.append({"kind": &"enemy_blink", "id": en.id, "from": p, "to": p})
		ev.append({"kind": &"enemy_summoned", "id": en.id, "by": en.id, "pos": p})
		ev.append({"kind": &"shot_fired", "id": 7, "from": en.id, "pos": p, "dir": Vector2.RIGHT})
		ev.append({"kind": &"shot_end", "id": 7, "pos": p, "why": "hit"})
		ev.append({"kind": &"enemy_blast", "id": en.id, "pos": p, "r": 2.0})
		for mv: String in (data.balance["boss"] as Dictionary)["moves"]:
			if not mv.begins_with("_"):
				ev.append({"kind": &"boss_move", "id": en.id, "move": mv, "phase": 1})
		ev.append({"kind": &"enemy_died", "id": en.id, "pos": p, "dir": Vector2.RIGHT})
	sd.on_events(ev)
	check(sd.missing.is_empty(), "없는 소리 이름을 부르지 않는다 %s" % [sd.missing.keys()])
	check(sd.played.size() >= 20, "소식에 소리가 났다(%d가지)" % sd.played.size())
	sd.queue_free()


## 다른 가지에서 들어올 몬스터·탄·나는 적도 소리가 갖춰져 있는지(director 표 기준).
func test_director_tables_have_sounds() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for k: String in SoundDirector.MATERIAL:
		if k == "dummy":
			continue   # 허수아비는 목소리 없음(creak)
		for v: String in ["vo_spot", "vo_idle", "vo_attack", "vo_hurt", "vo_death", "attack"]:
			check(sd.has_sound("enemy/%s/%s" % [k, v]), "%s %s" % [k, v])
	for k: String in SoundDirector.BIG:
		check(sd.has_sound("enemy/%s/step" % k), "%s 발소리" % k)
	for look: String in SoundDirector.SHOT_LOOK.values():
		check(sd.has_sound("enemy/shot/%s_fire" % look) and sd.has_sound("enemy/shot/%s_end" % look), "탄 %s" % look)
	for id: String in SoundDirector.FLY.values() + SoundDirector.BLAST.values() + SoundDirector.LOOT_DROP + ["enemy/blast_crystal"]:
		check(sd.has_sound(id), id)
	for b: String in ["abbey", "under"]:
		check(sd.has_sound("amb/bed/" + b), "바탕 " + b)
	sd.queue_free()
