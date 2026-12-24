extends TestCase
## 저장하다 꺼져도 캐릭터와 금고가 남는다(g1.3.600). 꺼진 모습을 파일로 만들어 놓고 다시 읽는다.

const GOOD := {"v": 1, "meta": {"name": "가", "level": 3}, "growth": {}, "world": {}}


func _setup() -> void:
	SaveStore.dir = "user://test_save_store"
	for i in SaveStore.SLOTS:
		SaveStore.erase(i)
	for q: String in ["", ".tmp", ".bak", ".broken"]:
		DirAccess.remove_absolute(SaveStore.stash_path() + q)
	SaveStore._bak_at.clear()
	SaveStore.failed = false


func _done() -> void:
	_setup()
	SaveStore.dir = SaveStore.DIR


func _level(n: int) -> Dictionary:
	var d := GOOD.duplicate(true)
	d["meta"]["level"] = n
	return d


func _raw(p: String, text: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _lv(i: int) -> int:
	return int((SaveStore.read(i).get("meta", {}) as Dictionary).get("level", -1))


## 옛 판(~599)이 옛 파일을 지우고 이름을 바꾸기 직전에 꺼진 모습: .tmp만 남음.
func test_only_tmp_left() -> void:
	_setup()
	DirAccess.make_dir_recursive_absolute(SaveStore.dir)
	_raw(SaveStore.path(0) + ".tmp", JSON.stringify(_level(7)))
	check(SaveStore.exists(0), "칸이 비어 보이지 않음")
	eq(SaveStore.first_empty(), 1, "새 캐릭터가 그 칸을 덮지 않음")
	eq(_lv(0), 7, "이어 하기로 열림")
	check(SaveStore.write(0, _level(8)) and _lv(0) == 8, "그 위에 다시 저장됨")
	_done()


## 새 파일을 쓰다 꺼짐: 반만 써진 .tmp + 멀쩡한 본 파일.
func test_half_tmp() -> void:
	_setup()
	SaveStore.write(0, _level(5))
	_raw(SaveStore.path(0) + ".tmp", JSON.stringify(_level(6)).left(40))
	eq(_lv(0), 5, "앞선 저장이 그대로 열림")
	SaveStore.erase(0)
	_raw(SaveStore.path(0) + ".tmp", "{\"v\": 1, \"me")
	check(not SaveStore.exists(0), "첫 저장도 못 마친 칸은 빈 칸")
	_done()


## 본 파일이 깨짐(전원이 나가 빈 파일이 된 것): 여벌로 열리고, 깨진 파일이 여벌을 덮지 않는다.
func test_broken_main_uses_backup() -> void:
	_setup()
	SaveStore.write(0, _level(5))
	SaveStore.write(0, _level(6))
	_raw(SaveStore.path(0), "")
	eq(_lv(0), 5, "여벌로 열림")
	check(not (SaveStore.list()[0] as Dictionary).has("broken"), "목록에도 캐릭터가 보임")
	SaveStore._bak_at.clear()   # 게임을 다시 켬
	SaveStore.write(0, _level(9))
	eq(int((SaveStore._parse(SaveStore.path(0) + ".bak")["meta"] as Dictionary)["level"]), 5, "깨진 파일이 여벌을 덮지 않음")
	eq(_lv(0), 9, "새 저장이 열림")
	_done()


func test_vault_survives() -> void:
	_setup()
	var cfg: Dictionary = default_data().balance["gear"]["vault"]
	var v := SaveStore.read_vault(cfg)
	v.put({"uid": 1, "name": "시험 반지", "slot": "ring"}, 0)
	SaveStore.write_vault(v)
	SaveStore.write_vault(v)
	_raw(SaveStore.stash_path(), JSON.stringify(v.to_dict()).left(30))
	var back := SaveStore.read_vault(cfg)
	eq((back.tabs[0]["items"] as Array).size(), 1, "금고를 쓰다 꺼져도 물건이 남음")
	_done()


## 이미 있는 저장(여벌 없음)이 그대로 열리고, 뒤에서 캐릭터와 금고를 같이 쓴다.
func test_old_file_and_later() -> void:
	_setup()
	DirAccess.make_dir_recursive_absolute(SaveStore.dir)
	_raw(SaveStore.path(2), JSON.stringify(_level(12), "\t"))
	eq(_lv(2), 12, "옛 저장 열림")
	var cfg: Dictionary = default_data().balance["gear"]["vault"]
	SaveStore.write_later(2, _level(13), SaveStore.read_vault(cfg))
	SaveStore.finish()
	eq(_lv(2), 13, "뒤에서 씀")
	check(FileAccess.file_exists(SaveStore.stash_path()), "금고도 같이")
	SaveStore.erase(2)
	check(not SaveStore.exists(2) and not FileAccess.file_exists(SaveStore.path(2) + ".bak"), "지우면 여벌도 지움")
	_done()


## 못 쓰면 알린다(폴더 자리에 파일이 있어 못 만드는 경우).
func test_failure_is_told() -> void:
	_setup()
	_raw("user://test_save_block", "x")
	SaveStore.dir = "user://test_save_block"
	check(not SaveStore.write(0, _level(1)) and SaveStore.failed, "실패를 알림")
	DirAccess.remove_absolute("user://test_save_block")
	_done()


## 캐릭터 고르기: 아무도 안 고르면 삭제가 없고, 눌려도 안 지워진다. 읽을 수 없는 칸은 비워도 파일이 남는다.
func test_delete_needs_selection() -> void:
	_setup()
	SaveStore.write(0, _level(5))
	_raw(SaveStore.path(1), "{깨짐")
	var cs := CharacterSlots.new()
	cs._metas = SaveStore.list()
	cs._who = [0] as Array[int]
	cs.fresh = false
	cs.sel = -1
	eq(cs._sel_slot(), -1, "고른 캐릭터 없음")
	for k in 2:
		cs._on_button("del:0")
		cs._on_button("del:1")
	check(SaveStore.exists(0) and SaveStore.exists(1), "안 고르고 누르면 아무것도 안 지워짐")
	cs.sel = 0
	for k in 2:
		cs._on_button("del:1")
	check(SaveStore.exists(1), "고른 캐릭터가 아닌 칸은 안 지워짐")
	SaveStore.set_aside(1)
	check(not SaveStore.exists(1), "비운 칸은 빈 칸")
	var kept := 0
	for f in DirAccess.get_files_at(SaveStore.dir):
		if f.begins_with("slot_1.json.lost-"):
			kept += 1
			DirAccess.remove_absolute(SaveStore.dir + "/" + f)
	eq(kept, 1, "읽을 수 없던 파일은 남음")
	cs.free()
	_done()
