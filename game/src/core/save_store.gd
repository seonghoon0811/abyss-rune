class_name SaveStore
extends RefCounted
## 캐릭터 슬롯 저장(5단계 성장 v2 9-13 「레벨·단련·룬·도감·장비 저장」 · 옛 웹판 v0.10.59 로비 = 슬롯 4).
## 슬롯 하나 = user://saves/slot_N.json 하나. 윈도우판은 %APPDATA%/Godot/app_userdata/심연의 룬/saves,
## 웹판은 브라우저 저장소(IndexedDB).
## 쓰는 동안 꺼져도 캐릭터가 남는다(g1.3.600): 새 글을 .tmp에 끝까지 쓰고 확인한 뒤 옛 파일 위로 이름을 바꾼다(옛 파일을 먼저 지우지 않음).
## 그 전에 읽히는 옛 파일을 .bak으로 떠 둔다(BAK_MS마다). 읽을 때는 본 파일 → .tmp → .bak 가운데 처음으로 읽히는 것.
##
## 파일 모양: {"v": 1, "game": 판 번호, "meta": {name, class, level, place, play_time, saved_at, created_at},
##             "growth": Growth.to_dict(), "world": World.save_state()}

const DIR := "user://saves"
const SLOTS := 4
const VERSION := 1

static var dir := DIR   ## 시험은 다른 폴더를 쓴다
static var _task := -1    ## 뒤에서 쓰는 중인 저장(WorkerThreadPool)
static var failed := false   ## 마지막 쓰기가 안 됐다(디스크 가득 참·쓰기 막힘) — main이 보고 화면에 알린 뒤 끈다
const BAK_MS := 60000   ## 여벌을 새로 뜨는 사이(처음 쓸 때는 늘 뜸)
static var _bak_at := {}   ## 파일 → 마지막으로 여벌을 뜬 때


## 뒤에서 쓰기(g1.3.178): 노는 중 저장이 디스크·백신 검사를 기다리며 화면을 멈추지 않게. 글로 바꾸기까지는 여기서(세계가 바뀌기 전),
## 파일 쓰기만 다른 스레드에서. 읽기·지우기·끄기는 finish()로 끝난 것을 보고 한다.
## 금고(vault)를 같이 주면 캐릭터와 잇달아 쓴다 — 맡기거나 찾은 직후 꺼져 물건이 양쪽에서 빠지는 틈을 줄임.
static func write_later(i: int, d: Dictionary, vault: Vault = null) -> void:
	finish()
	var text := JSON.stringify(d, "\t")
	var stash := JSON.stringify(vault.to_dict(), "\t") if vault != null else ""
	_task = WorkerThreadPool.add_task(func() -> void:
		_write_text(i, text)
		if stash != "":
			_put(stash_path(), stash))


static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func path(i: int) -> String:
	return "%s/slot_%d.json" % [dir, i]


static func exists(i: int) -> bool:
	finish()
	return FileAccess.file_exists(path(i)) or not _best(path(i)).is_empty()


## 본 파일 → 쓰다 만 새 파일 → 여벌 가운데 처음으로 읽히는 것({} = 읽히는 것이 없음).
static func _best(p: String) -> Dictionary:
	for q: String in [p, p + ".tmp", p + ".bak"]:
		var d := _parse(q)
		if not d.is_empty():
			return d
	return {}


static func _parse(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var j := JSON.new()   # parse_string은 깨진 글마다 오류를 찍는다
	if j.parse(FileAccess.get_file_as_string(p)) != OK or not j.data is Dictionary:
		return {}
	return j.data


## 슬롯 i 전체(없거나 깨졌으면 {}).
static func read(i: int) -> Dictionary:
	if not exists(i):
		return {}
	var v := _best(path(i))
	return v if int(v.get("v", 0)) >= 1 else {}


## 슬롯 목록 화면용: 슬롯마다 meta({} = 빈 슬롯, {"broken": true} = 읽을 수 없는 파일).
static func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in SLOTS:
		if not exists(i):
			out.append({})
			continue
		var d := read(i)
		out.append(d.get("meta", {}) as Dictionary if not d.is_empty() else {"broken": true})
	return out


static func first_empty() -> int:
	for i in SLOTS:
		if not exists(i):
			return i
	return -1


## 쓰기. 성공하면 true.
static func write(i: int, d: Dictionary) -> bool:
	finish()
	return _write_text(i, JSON.stringify(d, "\t"))


static func _write_text(i: int, text: String) -> bool:
	if i < 0 or i >= SLOTS:
		return false
	return _put(path(i), text)


static func _put(p: String, text: String) -> bool:
	var ok := _put_safe(p, text)
	if not ok:
		failed = true
	return ok


static func _put_safe(p: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var tmp := p + ".tmp"
	if FileAccess.file_exists(p):
		var now := Time.get_ticks_msec()
		if not _bak_at.has(p) or now - int(_bak_at[p]) >= BAK_MS:
			# 읽히는 옛 파일만 여벌로. 깨진 파일은 덮어쓰기 전에 따로 남긴다(되살릴 수 있게)
			var keep := p + (".bak" if not _parse(p).is_empty() else ".broken")
			if DirAccess.copy_absolute(p, keep) == OK:
				_bak_at[p] = now
	elif not _parse(tmp).is_empty():   # 옛 판이 이름을 바꾸다 꺼져 .tmp만 남은 것: 덮어쓰기 전에 여벌로
		DirAccess.copy_absolute(tmp, p + ".bak")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("저장 실패: %s (%d)" % [tmp, FileAccess.get_open_error()])
		return false
	f.store_string(text)
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK or FileAccess.get_file_as_bytes(tmp).size() != text.to_utf8_buffer().size():   # 디스크가 차서 덜 써짐
		push_warning("저장 실패: %s 덜 써짐 (%d)" % [tmp, err])
		DirAccess.remove_absolute(tmp)
		return false
	err = DirAccess.rename_absolute(tmp, p)   # 옛 파일을 한 번에 갈아 끼움
	if err != OK:
		push_warning("저장 실패: %s 이름 바꾸기 (%d)" % [p, err])
	return err == OK


## 보관함(두르간 「맡기기」, g1.3.186): 캐릭터 모두가 함께 쓰는 짐 — 디아블로4·POE2처럼 계정 단위. dir/stash.json 하나.
static func stash_path() -> String:
	return "%s/stash.json" % dir


## 룬 금고(g1.3.199): 탭 있는 창고. 옛 한 판 보관함 파일도 읽어 옮김(Vault.from_dict).
static func read_vault(cfg: Dictionary) -> Vault:
	finish()
	return Vault.from_dict(_best(stash_path()), cfg)


static func write_vault(vault: Vault) -> bool:
	finish()
	return _put(stash_path(), JSON.stringify(vault.to_dict(), "\t"))


## 읽을 수 없는 칸을 비운다. 파일은 지우지 않고 .lost-<때>를 붙여 남긴다(되살릴 수 있게).
static func set_aside(i: int) -> void:
	finish()
	var at := int(Time.get_unix_time_from_system())
	for q: String in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(path(i) + q):
			DirAccess.rename_absolute(path(i) + q, "%s%s.lost-%d" % [path(i), q, at])
	_bak_at.erase(path(i))


static func erase(i: int) -> void:
	finish()
	for q: String in ["", ".tmp", ".bak", ".broken"]:
		if FileAccess.file_exists(path(i) + q):
			DirAccess.remove_absolute(path(i) + q)
	_bak_at.erase(path(i))


## 지금 세계를 저장 묶음으로(장소 이름은 화면에 보이는 구역 이름).
static func pack(w: World, version: String, created_at: int, place: String) -> Dictionary:
	var g := w.player.growth
	return {"v": VERSION, "game": version,
		"meta": {"name": w.save_name, "class": w.player.class_id, "level": g.level, "place": place,
			"play_time": g.play_time, "saved_at": int(Time.get_unix_time_from_system()), "created_at": created_at},
		"growth": g.to_dict(), "world": w.save_state()}


## 저장 묶음으로 세계를 되살린다: 직업 → 성장 → 세계 상태(지도·자리·등불·거점·기록) 순서.
static func apply(w: World, d: Dictionary) -> void:
	var meta: Dictionary = d.get("meta", {})
	w.save_name = str(meta.get("name", ""))
	var cid := str(meta.get("class", w.player.class_id))
	if cid != w.player.class_id:
		w.set_class(cid)
	w.load_weapon(str((d.get("growth", {}) as Dictionary).get("weapon", "")))   # 저장한 무기의 평타·걸음으로 몸부터
	var g := Growth.new(w.data.balance.get("growth", {}) as Dictionary, w.player.class_id)
	g.set_open_all(false)
	g.gear_cfg = w.data.balance.get("gear", {})   # 장비 판 8 옛 저장 옮기기가 룬 줄 표를 봄(12-23)
	g.load_dict(d.get("growth", {}) as Dictionary)
	w.player.set_growth(g)
	w.load_state(d.get("world", {}) as Dictionary)
