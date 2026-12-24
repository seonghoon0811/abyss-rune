extends TestCase
## 새 무기 그림 묶음(KitView, 12-24): 무기마다 파일을 나눠 두 스레드가 겹치지 않게. 비었으면 예전처럼 직업 무기를 빌리고,
## 채우면 모델·서기/뛰기·평타·피하기·기술·맞음 동작을 그 무기 것으로 고른다.

const KINDS := ["sns", "greataxe", "dual_axe", "dual_crossbow", "heavy_crossbow"]


func test_every_kit_kind_has_a_file() -> void:
	var d := GameData.load_default()
	for cid: String in ["berserker", "hunter"]:
		for wid: String in d.kits(cid):
			var kind := str((d.kits(cid)[wid] as Dictionary).get("kind", ""))
			if wid == d.default_weapon(cid):
				continue
			check(KitView.FILES.has(kind), "%s.%s(%s): 무기 파일 등록" % [cid, wid, kind])
	for k: String in KINDS:
		check(KitView.of(k) is Dictionary, k + ": DATA 읽힘")


func test_empty_kit_borrows_class_weapon() -> void:
	for k: String in KINDS:
		KitView._cache[k] = {}
	check(WorldView.weapon_kind("sns") == "greatsword", "빈 검과 방패 = 대검을 빌림")
	check(WorldView.weapon_kind("dual_crossbow") == "bow", "빈 쌍석궁 = 장궁을 빌림")
	check(CharacterModel.loco_of("sns").is_empty(), "빈 묶음은 서기·뛰기 칸 없음(대검 열쇠 자세)")
	var w := World.new(GameData.load_default(), 1, "test_open")
	check(ActorView.kit_clips(w.player).is_empty(), "직업 무기를 쥐면 무기 칸 없음")
	KitView._cache.clear()


func test_filled_kit_is_used() -> void:
	KitView._cache["sns"] = {
		"loco": {"idle": "sns_idle", "walk": "sns_walk", "run": "sns_run"},
		"combo": [{"anim": "sns_atk1", "from": 0.0, "hit": 0.2, "warp": [[9.0, 1.0]]}],
		"dash": {"anim": "sns_dash", "from": 0.0, "hit": 0.2, "warp": [[9.0, 1.0]]},
		"skills": {&"hwimori": {"anim": "sns_hwimori", "from": 0.0, "hit": 0.3, "warp": [[9.0, 1.0]]}},
		"stride": {"sns_run": 7.0}, "loops": ["sns_idle", "sns_run"],
		"stops": {"sns_run": [[0.0, "sns_stop_l"]]},
	}
	check(WorldView.weapon_kind("sns") == "sns", "채운 무기는 제 종류로 그림")
	check(WorldView.weapon_kind("sns", false) == "greatsword", "모닥불가처럼 무기 동작이 없는 장면은 직업 무기")
	check(str(CharacterModel.loco_of("sns")["run"]) == "sns_run", "뛰기 = 무기 것")
	check(is_equal_approx(CharacterModel.stride("sns_run"), 7.0), "무기 뛰기 빠르기")
	check((KitView.gather("loops") as Array).has("sns_run"), "되풀이 이름 모음")
	check((KitView.gather("stops") as Dictionary).has("sns_run"), "멈춤 모음")
	var d := GameData.load_default()
	d.class_id = "berserker"
	d.weapon_id = "sns"
	var w := World.new(d, 1, "test_open")
	check(w.player.weapon == "sns", "규칙의 무기 종류 = sns")
	var kc := ActorView.kit_clips(w.player)
	check(not kc.is_empty(), "검과 방패를 쥐면 무기 칸")
	check(str((kc["combo"] as Array)[0]["anim"]) == "sns_atk1", "평타 = 무기 것")
	check(str((kc["skills"] as Dictionary)[&"hwimori"]["anim"]) == "sns_hwimori", "무기 기술 = 무기 것")
	check((kc["skills"] as Dictionary).has(&"hoeri"), "무기 파일에 없는 기술은 직업 칸에서 찾음")
	KitView._cache.clear()
