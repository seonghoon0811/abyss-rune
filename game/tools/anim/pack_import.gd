@tool
extends EditorScenePostImport
## 불러올 때 동작 묶음(.glb)의 열쇠를 걷어 내고 눌러 담는다(trim_keys.gd와 같은 셈·같은 어긋남 한계). 원본 glb는 그대로 둔다.
## 쓰는 곳: 그 glb의 .import에 import_script/path로 적는다(life_moves.glb).

const Trim := preload("res://tools/anim/trim_keys.gd")


func _post_import(scene: Node) -> Object:
	for p: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		for nm: StringName in p.get_animation_library_list():
			var lib := p.get_animation_library(nm)
			var cut := Trim.trim(lib) + Trim.thin(lib)
			Trim.round_keys(lib)
			print(get_source_file(), " 뺀 열쇠 ", cut, " · 안 누른 동작 ", Trim.pack(lib), " / ", lib.get_animation_list().size())
	return scene
