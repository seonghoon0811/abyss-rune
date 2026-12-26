class_name GlyphKit
extends RefCounted
## 점등사가 쓰는 룬 돌의 몸: 열두 룬의 입체 모델을 앞면이 위로 오게 눕혀 쓴다(눕히기 = 셰이더 fx_letter).
## 글자처럼 읽히던 획 대신 룬 생김새 그대로 쓴다. 크기 1 = 반지름 1쯤.

const SHADER: Shader = preload("res://src/view/shaders/fx_letter.gdshader")
static var _made: Array[ArrayMesh] = []


static func mesh(i: int) -> ArrayMesh:
	if _made.is_empty():
		for id: String in RelicFx.IDS:
			_made.append(load("res://assets/fx/rune/%s.res" % id) as ArrayMesh)
	return _made[posmod(i, _made.size())]
