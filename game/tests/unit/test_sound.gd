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
	sd.free()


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
	sd.free()


## 적 종류마다 목소리 다섯 가지(발견·평소·공격·아픔·죽음)와 공격 소리.
func test_every_enemy_kind_has_voice() -> void:
	var data := default_data()
	var w := World.new(data, 1)
	var sd := _director(w)
	for kind: String in data.balance["enemies"]:
		if kind.begins_with("_") or kind == "dummy":
			continue
		for v: String in ["vo_spot", "vo_idle", "vo_attack", "vo_hurt", "vo_death", "attack"]:
			check(sd.has_sound("enemy/%s/%s" % [SoundDirector.voice_kind(kind), v]), "적 %s %s" % [kind, v])
	sd.free()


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
	sd.free()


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
	ev.append({"kind": &"enemy_tele_cancel", "id": 999})
	ev.append({"kind": &"enemy_tele", "id": 999, "o": {"shape": "circle", "center": p, "delay": 1.0, "sky": {"what": "bone"}}})
	ev.append({"kind": &"enemy_tele", "id": 999, "o": {"shape": "circle", "center": p, "delay": 1.0, "under": {}}})
	ev.append({"kind": &"enemy_tele", "id": 999, "o": {"shape": "circle", "center": p, "delay": 1.0, "fuse": 1.1}})
	ev.append({"kind": &"enemy_tele", "id": 999, "o": {"shape": "wall", "center": p, "delay": 1.0}})
	ev.append({"kind": &"boss_strike", "id": 999, "o": {"center": p, "sky": {"what": "crystal"}}, "landed": true})
	ev.append({"kind": &"light_gain", "pos": p, "amount": 3.0, "rank": ""})
	ev.append({"kind": &"rift_voice", "id": 999, "pos": p, "text": "여기야"})
	ev.append({"kind": &"relay_lit", "pos": p, "r": 1.2, "in": 3.0})
	ev.append({"kind": &"relay_bell", "id": 999, "n": 1, "took": true, "pos": p, "text": ""})
	ev.append({"kind": &"vein_down", "i": 0, "pos": p, "why": "eat"})
	ev.append({"kind": &"vein_down", "i": 1, "pos": p, "why": "crash"})
	ev.append({"kind": &"boss_shell", "id": 999, "n": 1, "was": 0})
	ev.append({"kind": &"boss_shell", "id": 999, "n": 0, "was": 2})
	ev.append({"kind": &"lamp_set", "i": 0, "pos": p, "on": false, "why": "snuff", "light": 1, "next": 1})
	ev.append({"kind": &"lamp_set", "i": 0, "pos": p, "on": true, "why": "relight", "light": 0, "next": 0})
	ev.append({"kind": &"lamp_warm", "pos": p, "k": 1.0, "time": 1.0})
	ev.append({"kind": &"light_gain", "pos": p, "amount": 9.0, "rank": "named"})
	ev.append({"kind": &"interact_done", "id": "x", "what": "window", "pos": p, "street": "alley"})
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
	for wh: String in ["salvage", "pour", "fuse", "reread", "reread_pick"]:
		ev.append({"kind": &"crafted", "what": wh, "lit": 3, "where": "bag:0"})
	ev.append({"kind": &"crafted", "what": "pour", "lit": 10, "where": "bag:0"})
	ev.append({"kind": &"sold", "name": "", "price": 1, "shards": 1})
	ev.append({"kind": &"vault_changed", "what": "put"})
	ev.append({"kind": &"gear_locked", "where": "bag:0", "on": true})
	ev.append({"kind": &"bag_sorted"})
	ev.append({"kind": &"settle_entered", "id": "late_village", "name": "", "first": true, "home": false})
	ev.append({"kind": &"home_set", "id": "late_village", "name": ""})
	for k: StringName in [&"vigil_started", &"vigil_done", &"vigil_failed", &"place_solved", &"mark_added", &"horde_start", &"horde_wave", &"horde_done", &"horde_lost"]:
		ev.append({"kind": k, "id": "x", "pos": p, "key": "k", "text": "", "time": 1.0, "wave": 1, "of": 2, "n": 1, "name": ""})
	ev.append({"kind": &"horde_rise", "id": 1, "pos": p})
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
	sd.free()


## g1.3.193: 몸 기술마다 제 소리 — 칸 키가 아니라 끼운 기술 id로 고르므로 어느 칸(여기선 Q)에 끼워도 그 기술 소리가 난다.
func test_every_art_plays_its_own_sounds() -> void:
	var want := {
		"berserker": {"hoeri": ["skill/berserker/q_spin_start"], "gareum": ["skill/berserker/w_windup", "skill/berserker/w_sweep"],
			"neoseol": ["skill/berserker/neoseol_drive", "skill/berserker/neoseol_rock"],
			"chidaleum": ["skill/berserker/chidaleum_rush", "skill/berserker/chidaleum_rise"],
			"paengi": ["skill/berserker/paengi_throw", "skill/berserker/paengi_catch"],
			"kalbaram": ["skill/berserker/kalbaram_wave", "skill/berserker/kalbaram_big"],
			"me": ["skill/berserker/me_gather", "skill/berserker/me_slam"],
			"dorikkae": ["skill/berserker/dorikkae_chop", "skill/berserker/dorikkae_sweep"],
			# g1.3.289 전직 기술 넷 — 빌린 소리(소리 작업 때 전용으로 바꿈)
			"hwatotbul": ["skill/berserker/me_gather", "skill/berserker/me_slam"],
			"deulbul": ["skill/berserker/me_gather", "skill/berserker/dorikkae_sweep", "skill/berserker/kalbaram_big"],
			"hankal": ["skill/berserker/w_windup", "skill/berserker/w_sweep"],
			"gareuma": ["skill/berserker/me_gather", "skill/berserker/kalbaram_big"]},
		"hunter": {"bitsal": ["skill/hunter/q_fan"], "hwae": ["skill/hunter/w_flare_shot", "skill/hunter/w_flare_land"],
			"sonagi": ["skill/hunter/sonagi_shot", "hero/hunter/shot_pierce"],
			"deot": ["skill/hunter/deot_plant", "skill/hunter/deot_snap"],
			"dolgae": ["skill/hunter/dolgae_release"],
			"mulsujebi": ["skill/hunter/mulsujebi_shot", "skill/hunter/mulsujebi_skip"],
			"maenun": ["skill/hunter/maenun_draw", "skill/hunter/maenun_loose"],
			"jachwi": ["skill/hunter/jachwi_launch", "skill/hunter/jachwi_dive"],
			# g1.3.297 활 전직 넷 — 빌린 소리
			"saetbyeol": ["skill/hunter/r_draw", "hero/hunter/shot_pierce"], "oejul": ["skill/hunter/ult_launch"],
			"yeoubi": ["skill/hunter/w_flare_shot", "skill/hunter/ult_rain_loop"], "eoksu": ["skill/hunter/ult_launch", "skill/hunter/sonagi_shot"]},
		# g1.3.308·309 지팡이 열둘 — 다시 짠 열은 빌린 소리(소리 작업 때 전용으로 바꿈)
		"mage": {"byeorak": ["skill/mage/q_frost_write"], "doenseori": ["skill/mage/q_frost_write"], "ingeol": ["skill/mage/w_ember_write"],
			"bandi": ["skill/mage/r_chant"], "sareoreum": ["skill/mage/w_ember_write"], "geuneul": ["skill/mage/q_frost_write"],
			"haetgwi": ["skill/mage/ult_summon"], "jinggeomdari": ["skill/mage/w_ember_write"], "deungdae": ["skill/mage/e_lamp_place"],
			"boreumdal": ["skill/mage/ult_summon"], "ieumjul": ["skill/mage/r_chant"], "siltarae": ["skill/mage/ult_summon"]},
	}
	for cid: String in want:
		var pool := default_data().skill_pool(cid)
		for id: String in pool:
			if str((pool[id] as Dictionary)["kind"]) == "art":
				check((want[cid] as Dictionary).has(id), "%s.%s 소리 시험 목록에 있음" % [cid, id])
		for id: String in want[cid]:
			var d := default_data()
			d.class_id = cid
			World.release_made()   # 앞 기술의 세계를 놓는다(기술마다 따로 지어 백 곳이 넘게 쌓였다)
			var w := World.new(d, 1, "test_open")
			w.player.rune_regen = 0.0
			w.player.rune = w.player.rune_max
			check(w.player.equip_skill(&"skill_q", id), "%s를 Q에" % id)
			var sd := _director(w)
			var p := w.player.pos
			for off: Vector2 in [Vector2(6, 0), Vector2(8.5, 1.8), Vector2(10, -1.8), Vector2(12, 0.5)]:
				var en := w.add_enemy("dummy", p + off)
				en.aggro = 0.0
				en.hp_max = 1e6
				en.hp = 1e6
			var cmd := PlayerCmd.new()
			cmd.cursor = p + Vector2(6, 0)
			cmd.presses[&"skill_q"] = true
			for i in int(3.0 / w.dt):
				w.step(cmd)
				cmd.clear_presses()
				sd.tick(w.dt, false)
				sd.call("_tick_player", w.dt)
				sd.on_events(w.events.drain())
			for s: String in want[cid][id]:
				check(sd.played.has(s), "%s.%s → %s" % [cid, id, s])
			var miss: Array = sd.missing.keys().filter(func(k: Variant) -> bool: return not str(k).begins_with("enemy/dummy/"))   # 시험용 허수아비는 울음이 없음
			check(miss.is_empty(), "%s.%s 없는 소리 이름 없음 %s" % [cid, id, miss])
			sd.free()


## 다른 가지에서 들어올 몬스터·탄·나는 적도 소리가 갖춰져 있는지(director 표 기준).
func test_director_tables_have_sounds() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for k: String in SoundDirector.MATERIAL:
		if k == "dummy":
			continue   # 허수아비는 목소리 없음(creak)
		for v: String in ["vo_spot", "vo_idle", "vo_attack", "vo_hurt", "vo_death", "attack"]:
			check(sd.has_sound("enemy/%s/%s" % [SoundDirector.voice_kind(k), v]), "%s %s" % [k, v])
	for k: String in SoundDirector.BIG:
		check(sd.has_sound("enemy/%s/step" % k), "%s 발소리" % k)
	for look: String in SoundDirector.SHOT_LOOK.values():
		check(sd.has_sound("enemy/shot/%s_fire" % look) and sd.has_sound("enemy/shot/%s_end" % look), "탄 %s" % look)
	for id: String in SoundDirector.FLY.values() + SoundDirector.BLAST.values() + SoundDirector.LOOT_DROP + ["enemy/blast_crystal"]:
		check(sd.has_sound(id), id)
	for b: String in ["abbey", "under"]:
		check(sd.has_sound("amb/bed/" + b), "바탕 " + b)
	for st: String in ["late_village", "hanui_camp", "sunken_folk", "survey_camp"]:   # 거점(PR #18 지도 settle 표시)
		check(sd.has_sound("emit/settle/" + st), "거점 생활 " + st)
	# g1.3.234: 몸 재질별 발소리, 대심연, 숨등
	for k: String in SoundDirector.MATERIAL:
		check(sd.has_sound(SoundDirector.step_id(k)), "발소리 " + k)
	for id: String in ["amb/bed/abyss_sand", "amb/bed/abyss_quiet", "music/abyss_vista", "music/sting_abyss_still", "emit/abyss_window",
			"world/abyss_window_off", "hero/breath_take", "hero/breath_take_big", "hero/breath_full", "hero/breath_refill"]:
		check(sd.has_sound(id), id)
	sd.free()


## 적 장판 스레드 g1.3.225 닿는 길(하늘·땅속·늦게 터짐·벽): 예고와 박힘 소리가 모두 있고, 하늘 공격의 떨어지는 소리는
## 박히기 SKY_FALL초 앞에서 시작한다(귀로 「곧 여기」).
func test_reach_sounds() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for what: String in ["bone", "crystal", "rock"]:
		check(sd.has_sound("reach/sky_fall_" + what) and sd.has_sound("reach/sky_land_" + what), "하늘 " + what)
	for id: String in ["reach/sky_launch", "reach/under_run", "reach/under_burst", "reach/fuse_plant", "reach/fuse_blast", "reach/wall_rise"]:
		check(sd.has_sound(id), id)
	check(sd.reach_land_id({"sky": {"what": "bone"}}) == "reach/sky_land_bone", "뼈 박힘")
	check(sd.reach_land_id({"sky": {"what": "lava"}}) == "reach/sky_land_rock", "모르는 하늘 것은 돌")
	check(sd.reach_land_id({"under": {}}) == "reach/under_burst", "땅속")
	check(sd.reach_land_id({"fuse": 1.1}) == "reach/fuse_blast", "화약")
	check(sd.reach_land_id({"shape": "circle"}) == "", "보통 장판은 그대로")
	for mv: String in ["bone_rain", "crystal_fall", "rune_tide", "under_maw", "late_charge"]:
		check(sd.has_sound("boss/move_" + mv), "새 보스 기술 " + mv)
	var moves: Dictionary = ((default_data().balance as Dictionary).get("boss", {}) as Dictionary).get("moves", {})
	for mv: String in moves:
		if not mv.begins_with("_"):
			check(sd.has_sound("boss/move_" + mv), "보스 기술 " + mv)
	sd.free()


## 맵·구역마다 바탕 소리와 가끔 들리는 소리(g1.3.423): 들판 지도의 모든 구역이 있는 바탕을 고르고, 가끔 소리 목록의 이름이 다 있다.
func test_place_beds_and_spice() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for pw: Array in SoundDirector.PLACE_WORD:
		check(sd.has_sound("amb/bed/" + str(pw[1])), "바탕 " + str(pw[1]))
	for bed: String in SoundDirector.SPICE:
		check(sd.has_sound("amb/bed/" + bed), "가끔 목록의 바탕 " + bed)
		for it: Array in SoundDirector.SPICE[bed]:
			check(sd.has_sound("amb/one/" + str(it[0])), "가끔 소리 amb/one/" + str(it[0]))
	for th: String in SoundDirector.SPICE_THEME:
		for it: Array in SoundDirector.SPICE_THEME[th]:
			check(sd.has_sound("amb/one/" + str(it[0])), "가끔 소리 amb/one/" + str(it[0]))
	check(SoundDirector.place_bed("갈대 습지") == "lake", "갈대 습지 → 호숫가")
	check(SoundDirector.place_bed("소금 마른 못") == "salt", "소금 못 → 소금 벌판")
	check(SoundDirector.place_bed("사냥꾼 솔숲") == "dark_wood", "솔숲 → 어두운 숲")
	check(SoundDirector.place_bed("밭머리 마을") == "town", "마을")
	var seen := {}
	for f: String in DirAccess.get_files_at("res://data/maps"):
		if not f.ends_with(".json"):
			continue
		var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/" + f))
		if str(m.get("kind", "")) != "field":
			continue
		for z: Dictionary in m.get("zones", []):
			var b := SoundDirector.place_bed(str(z.get("name", "")))
			seen[b] = true
			check(sd.has_sound("amb/bed/" + b), "%s %s → %s" % [f, z.get("name", ""), b])
	check(seen.size() >= 10, "들판 지도들이 바탕 %d가지를 씀" % seen.size())
	sd.queue_free()


## 주인공 목소리 남·여(g1.3.425): 세 직업 모두 남(hero/<직업>/vo_*)과 여(hero/<직업>/f/vo_*) 목소리가 같은 가짓수로 있고,
## vo()가 성별에 따라 고른다(기본 남, --voice=f 또는 Player.gender = "f"면 여).
func test_hero_voice_male_female() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for c: String in ["berserker", "hunter", "mage"]:
		for k: String in ["vo_attack", "vo_heavy", "vo_shout", "vo_hurt", "vo_hurt_big", "vo_down", "vo_dash",
				"vo_breath_tired", "vo_revive", "vo_drink"]:
			check(sd.has_sound("hero/%s/%s" % [c, k]), "남 %s %s" % [c, k])
			check(sd.has_sound("hero/%s/f/%s" % [c, k]), "여 %s %s" % [c, k])
	sd.voice_gender = "m"
	check(sd.vo("vo_hurt", "mage") == "hero/mage/vo_hurt", "기본 = 남 목소리")
	sd.voice_gender = "f"
	check(sd.vo("vo_hurt", "mage") == "hero/mage/f/vo_hurt", "여 목소리 고름")
	sd.queue_free()


## 적 몸 소리(g1.3.426): 모든 적 종류가 제 쓰러짐 소리를 갖고(FOE_BODY), 움직임 표의 소리가 다 있다.
func test_foe_body_fall_and_move() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for kind: String in SoundDirector.MATERIAL:
		if kind == "dummy":
			continue
		check(SoundDirector.FOE_BODY.has(kind), "쓰러짐 몸 표에 " + kind)
		check(sd.has_sound("enemy/fall_" + str(SoundDirector.FOE_BODY.get(kind, "x"))), "쓰러짐 소리 " + kind)
	for kind: String in SoundDirector.FOE_MOVE:
		check(sd.has_sound("enemy/move_" + str(SoundDirector.FOE_MOVE[kind])), "움직임 소리 " + kind)
	check(sd.has_sound("enemy/fall_heavy"), "큰 몸 땅 울림")
	check(sd.has_sound("enemy/dummy/attack"), "허수아비 공격 소리(전엔 없어 경고)")
	# g1.3.463: 모든 적 종류가 빌리지 않은 제 목소리·공격 소리를 가짐(징발군 여섯 포함)
	check(SoundDirector.VOICE_AS.is_empty(), "목소리 빌려 쓰기 없음")
	for kind: String in SoundDirector.MATERIAL:
		if kind == "dummy":
			continue
		for wh: String in ["vo_spot", "vo_attack", "vo_hurt", "vo_death", "attack"]:
			check(sd.has_sound("enemy/%s/%s" % [kind, wh]), "제 소리 %s %s" % [kind, wh])
	sd.queue_free()


## 싸움 음악(g1.3.427): 보스 곡 다섯·보통 싸움 곡 둘이 있고, 보스 곡은 보스 종류에 맞게 고르며, 무리에 붙으면 싸움 곡이 켜진다.
func test_fight_and_boss_music() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for t: String in ["boss", "boss_named", "boss_great", "boss_p2", "boss_rift", "fight", "fight_deep"]:
		check(sd.has_sound("music/" + t), "곡 " + t)
	var en := Enemy.new()
	en.rank = "named"
	check(SoundDirector.boss_track(en, "crypt") == "boss_named", "네임드 → 날 선 곡")
	en.rank = "boss"
	en.act_boss = true
	check(SoundDirector.boss_track(en, "crypt") == "boss_great", "막 끝 보스 → 무거운 곡")
	en.act_boss = false
	check(SoundDirector.boss_track(en, "rift") == "boss_rift", "균열 보스 → 결정 곡")
	check(SoundDirector.boss_track(en, "crypt") == "boss", "보통 보스 곡")
	# 무리 셋이 쫓아오면 1.2초 뒤 싸움 곡, 조용해지고 8초 뒤 꺼짐
	w.enemies.clear()
	for k in 3:
		var e := Enemy.new()
		e.kind = "husk"
		e.pos = w.player.pos + Vector2(4.0 + k, 0)
		e.state = Enemy.State.CHASE
		w.enemies.append(e)
	for k in 20:
		sd._tick_fight(0.1)
	check(sd._fight_track.begins_with("fight"), "무리에 붙으면 싸움 곡")
	w.enemies.clear()
	for k in 50:
		sd._tick_fight(0.1)
	check(sd._fight_track.begins_with("fight"), "5초 조용해도 아직 켜 둠")
	for k in 60:
		sd._tick_fight(0.1)
	check(sd._fight_track.begins_with("fight"), "11초 조용해도 아직 켜 둠(무리 사이 쉬는 틈에 곡이 바뀌지 않게, 502)")
	for k in 50:
		sd._tick_fight(0.1)
	check(sd._fight_track == "", "15초 넘게 조용하면 끔")
	sd.queue_free()


## 무기마다 타격음·무엇에 맞았는지(g1.3.428): 무기 넷+둘이 제 맞히는 결을 갖고, 주인공 피격음이 때린 것에 따라 갈린다.
func test_weapon_hits_and_hurt_kinds() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for wk: String in SoundDirector.WEAPON_HIT:
		for m: String in ["flesh", "husk", "metal", "stone", "crystal", "wood"]:
			check(sd.has_sound("hit/%s_%s" % [SoundDirector.WEAPON_HIT[wk], m]), "%s → %s" % [wk, m])
	w.player.weapon = "greataxe"
	check(sd.hit_kind() == "axe", "양손도끼 → 도끼 타격음")
	w.player.weapon = "sns"
	check(sd.hit_kind() == "sword", "검과 방패 → 한손검 타격음")
	for k: String in ["claw", "blade", "blunt", "crystal", "pierce", "blast"]:
		check(sd.has_sound("hero/hurt_" + k), "피격음 " + k)
	check(sd.hurt_kind_id({"how": "shot"}) == "hero/hurt_pierce", "탄 → 살 박힘")
	check(sd.hurt_kind_id({"how": "area"}) == "hero/hurt_blast", "장판 → 휩쓸림")
	check(sd.hurt_kind_id({}) == "hero/hurt_body", "모르면 예전 타격")
	check(sd.has_sound("hero/shield_block"), "방패 막기")
	sd.queue_free()


## 소리가 없던 소식들(g1.3.429): 표의 소리가 다 있고, 게임이 내는 소식 가운데 표에도 match에도 없는 것이 남지 않는다
## (일부러 소리를 안 내는 소식은 SILENT_OK에 이유와 함께).
const SILENT_OK := ["rack_set", "pegs_set", "seal_set", "homes_set", "hound_named", "off_back", "floor_set", "ice_set", "graves_set", "grave_push", "grave_lids", "enemies_spawned", "enemy_say", "enemy_windup", "exit_near", "flag_set", "places_changed", "loot_gone",
	"quest_line_end", "arena_reset", "horde_end", "beam_tick", "foe_cue", "form_tether",
	"panel_start", "loads_set", "load_nine", "altar_set", "stakes_set", "pipes_set", "cages_set", "bales_set", "case_set", "king_doors", "king_door_go", "ear_miss", "wet_gone", "rime_gone", "hole_shut"]   # beam_tick = 빛줄기 켜진 동안 매 칸(켜짐·꺼짐 소리가 따로), form_tether = 번개 고삐 줄이 매 틱, *_set·panel_start·load_nine = 보스 물건을 차리는 소식(소리는 그 기술의 소리에 있음), foe_cue = 몸짓만(소리는 troop_horn·troop_draw·troop_form이 냄)


func test_every_event_has_a_sound() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for k: StringName in SoundDirector.EVENT_SND:
		check(sd.has_sound(str(SoundDirector.EVENT_SND[k][0])), "소식 %s → %s" % [k, SoundDirector.EVENT_SND[k][0]])
	var src := FileAccess.get_file_as_string("res://src/audio/sound_director.gd")
	var pushed := {}
	var re := RegEx.create_from_string('events\\.push\\(&"([a-z_0-9]+)"')
	for dir: String in ["res://src/sim", "res://src/app", "res://src/view"]:
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(dir + "/" + f)):
					pushed[m.get_string(1)] = true
	var missing: Array = []
	for k: String in pushed:
		if not SoundDirector.EVENT_SND.has(StringName(k)) and src.find('&"%s"' % k) < 0 and not SILENT_OK.has(k):
			missing.append(k)
	check(missing.is_empty(), "소리 없는 소식: %s" % [missing])
	sd.queue_free()


## 보스·이름 있는 적의 기술(g1.3.314·315·376): 빌린 소리(MOVE_LIKE) 없이 제 소리가 있고, 박자를 맞춰 구운 것은 마지막 판정 시각까지 닿는다
## (tools/audio/r_bossrule.py가 balance 판정 박자를 읽어 굽는다 — 박자를 바꾸면 build.py --only boss/move_ 로 다시 구울 것).
func test_boss_moves_have_own_timed_sounds() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sound_bank.json"))
	var sounds: Dictionary = raw.get("sounds", {})
	var bal: Dictionary = default_data().balance
	var moves: Dictionary = ((bal.get("boss", {}) as Dictionary).get("moves", {}) as Dictionary).duplicate()
	moves.merge((bal.get("named", {}) as Dictionary).get("moves", {}))
	for mv: String in moves:
		if mv.begins_with("_"):
			continue
		var id := "boss/move_" + mv
		check(sounds.has(id), "제 소리 " + id)
		if not sounds.has(id) or not ("timed" in str(sounds[id].get("desc", "")) or "판정 박자" in str(sounds[id].get("desc", ""))):
			continue
		var last := 0.0
		for st: Dictionary in (moves[mv] as Dictionary).get("strikes", []):
			last = maxf(last, float(st.get("t", 0.0)))
		var s := load(str((sounds[id]["files"] as Array)[0])) as AudioStream
		check(s != null and s.get_length() + 0.5 >= last, "%s 길이 %.2f초 ≥ 마지막 판정 %.2f초 − 0.5" % [id, s.get_length() if s else 0.0, last])


## 수도원(PR #15) 보스 오르엔·네임드 13명 기술 — 그 가지가 합쳐지면 balance boss.moves·named.moves로 들어온다(g1.3.196).
const ABBEY_MOVES := ["lamp_sweep", "ash_wave", "lamp_slam", "rune_reap", "wick_turn", "lights_out", "nm_swing2", "mill_roll", "mill_drop", "ladle_splash", "pot_spin", "tally", "page_fan", "step_back", "pounce", "pounce_on", "hook_rake", "pole_sweep", "crow_call", "feather_rain", "grave_row", "grave_wake", "stone_toss", "ring_throw", "ring_dance", "wick_net", "wick_pull", "wick_knot", "wick_burn", "beam_sweep", "light_step", "lamp_flash", "ash_mold", "ash_pool", "ash_wall", "ember_breath", "ember_steps", "ember_rain", "ember_core", "chisel3", "boulder", "grain_split", "stone_ring", "quarry_fall", "many_hands", "chorus", "name_call", "hush", "last_name"]


func test_abbey_moves_and_rune_tell_have_sounds() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for mv: String in ABBEY_MOVES:
		check(sd.has_sound("boss/move_" + mv), "수도원 기술 " + mv)
	var named: Dictionary = (default_data().balance as Dictionary).get("named", {})
	for mv: String in (named.get("moves", {}) as Dictionary):
		if not mv.begins_with("_"):
			check(sd.has_sound("boss/move_" + mv), "네임드 기술 " + mv)
	check(sd.has_sound("tell/rune_hold") and sd.has_sound("tell/rune_cut"), "적 룬 예고")
	for k: String in SoundDirector.RUNE_TELL:
		check(SoundDirector.MATERIAL.has(k), "룬 예고 적 " + k)
	sd.free()


## 적 룬 예고: 준비 동작에 들어서면 울리고, windup × RUNE_CUT에서 끊긴다(끊긴 뒤가 피할 때).
func test_rune_tell_cuts_at_lock() -> void:
	var was := World.spawn_default
	World.spawn_default = true
	var w := World.new(default_data(), 1)
	World.spawn_default = was
	var sd := _director(w)
	check(not w.enemies.is_empty(), "적이 있다")
	if w.enemies.is_empty():
		sd.free()
		return
	var en: Enemy = w.enemies[0]
	en.kind = "brute"
	en.windup = 0.95
	en.pos = w.player.pos + Vector2(3, 0)
	en.state = Enemy.State.WINDUP
	en.state_t = 0.0
	var key := "rt%d" % en.id
	var on_at := -1.0
	var off_at := -1.0
	var t := 0.0
	var prev := int(Enemy.State.CHASE)
	while t < 0.95:
		sd.rune_tell_update(en, int(en.state), prev, Vector3.INF)
		prev = int(en.state)
		var has := sd._loops.has(key)
		if has and on_at < 0.0:
			on_at = t
		if not has and on_at >= 0.0 and off_at < 0.0:
			off_at = t
		t += 0.016
		en.state_t = t
	check(on_at >= 0.0 and on_at < 0.05, "준비에 들어서자 룬 음이 남(%.3f)" % on_at)
	check(absf(off_at - 0.95 * SoundDirector.RUNE_CUT) < 0.04, "몸 방향이 굳는 순간 끊김(%.3f)" % off_at)
	check(int(sd.played.get("tell/rune_cut", 0)) == 1, "끊기는 딸깍 한 번")
	sd.free()


## 자주 나는 소리(g1.3.235): 섞은 주머니 — 한 바퀴(파일 수만큼) 안에서는 같은 파일이 두 번 안 나오고,
## 바퀴가 바뀔 때도 방금 것이 바로 다시 나오지 않는다. 발소리·평타·맞는 소리는 변형이 넉넉해야 한다.
func test_frequent_sounds_do_not_repeat() -> void:
	var w := World.new(default_data(), 1)
	var sd := _director(w)
	for id: String in ["hero/step_ash_walk", "hit/blade_husk", "hero/berserker/swing1", "hero/hurt_body", "loot/pickup"]:
		var files: Array = (sd.bank[id] as Dictionary)["files"]
		check(files.size() >= 8, "%s 변형 %d개" % [id, files.size()])
		var prev := ""
		for cycle in 3:
			var seen := {}
			for j in files.size():
				var f: String = sd._pick_file(id)
				check(not seen.has(f), "%s 한 바퀴 안 되풀이" % id)
				check(f != prev, "%s 바로 되풀이" % id)
				seen[f] = true
				prev = f
	sd.free()
