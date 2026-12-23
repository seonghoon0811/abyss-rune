class_name SaveStore
extends RefCounted
## 캐릭터 슬롯 저장(5단계 성장 v2 9-13 「레벨·단련·룬·도감·장비 저장」 · 옛 웹판 v0.10.59 로비 = 슬롯 4).
## 슬롯 하나 = user://saves/slot_N.json 하나. 윈도우판은 %APPDATA%/Godot/app_userdata/심연의 룬/saves,
## 웹판은 브라우저 저장소(IndexedDB). 쓰는 동안 꺼져도 깨지지 않게 임시 파일에 쓴 뒤 이름을 바꾼다.
##
## 파일 모양: {"v": 1, "game": 판 번호, "meta": {name, class, level, place, play_time, saved_at, created_at},
##             "growth": Growth.to_dict(), "world": World.save_state()}

const DIR := "user://saves"
const SLOTS := 4
const VERSION := 1

static var dir := DIR   ## 시험은 다른 폴더를 쓴다
static var _task := -1    ## 뒤에서 쓰는 중인 저장(WorkerThreadPool)


## 뒤에서 쓰기(g1.3.178): 노는 중 저장이 디스크·백신 검사를 기다리며 화면을 멈추지 않게. 글로 바꾸기까지는 여기서(세계가 바뀌기 전),
## 파일 쓰기만 다른 스레드에서. 읽기·지우기·끄기는 finish()로 끝난 것을 보고 한다.
static func write_later(i: int, d: Dictionary) -> void:
	finish()
	var text := JSON.stringify(d, "\t")
	_task = WorkerThreadPool.add_task(func() -> void: _write_text(i, text))


static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func path(i: int) -> String:
	return "%s/slot_%d.json" % [dir, i]


static func exists(i: int) -> bool:
	finish()
	return FileAccess.file_exists(path(i))


## 슬롯 i 전체(없거나 깨졌으면 {}).
static func read(i: int) -> Dictionary:
	if not exists(i):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path(i)))
	if not v is Dictionary or int((v as Dictionary).get("v", 0)) < 1:
		return {}
	return v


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
	DirAccess.make_dir_recursive_absolute(dir)
	var tmp := path(i) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("저장 실패: %s (%d)" % [tmp, FileAccess.get_open_error()])
		return false
	f.store_string(text)
	f.close()
	var da := DirAccess.open(dir)
	if da == null:
		return false
	if da.file_exists(path(i).get_file()):
		da.remove(path(i).get_file())
	return da.rename(tmp.get_file(), path(i).get_file()) == OK


## 보관함(두르간 「맡기기」, g1.3.186): 캐릭터 모두가 함께 쓰는 짐 — 디아블로4·POE2처럼 계정 단위. dir/stash.json 하나.
static func stash_path() -> String:
	return "%s/stash.json" % dir


## 룬 금고(g1.3.199): 탭 있는 창고. 옛 한 판 보관함 파일도 읽어 옮김(Vault.from_dict).
static func read_vault(cfg: Dictionary) -> Vault:
	var v: Variant = null
	if FileAccess.file_exists(stash_path()):
		v = JSON.parse_string(FileAccess.get_file_as_string(stash_path()))
	return Vault.from_dict(v, cfg)


static func write_vault(vault: Vault) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(stash_path(), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(vault.to_dict(), "\t"))
	f.close()
	return true


static func read_stash() -> Array:
	if not FileAccess.file_exists(stash_path()):
		return []
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(stash_path()))
	if v is Dictionary and (v as Dictionary).get("items", null) is Array:
		return ((v as Dictionary)["items"] as Array).duplicate(true)
	return []


static func write_stash(items: Array) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(stash_path(), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"v": 1, "items": items}, "\t"))
	f.close()
	return true


static func erase(i: int) -> void:
	finish()
	var da := DirAccess.open(dir)
	if da != null and da.file_exists(path(i).get_file()):
		da.remove(path(i).get_file())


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
