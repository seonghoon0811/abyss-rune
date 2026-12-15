class_name ActorView
extends Node3D
## 규칙 개체 하나를 3D로 그린다. 위치·방향은 prev → 지금을 alpha로 보간.
## 사람 모델(CharacterModel)을 쓰거나, 아직 모델이 없는 개체는 캡슐로 그린다.

var entity: Entity
var model: CharacterModel
var armed := true


## 사람 모델(마네킹 + 동작). tint = 옷 색, accent = 관절·장식 색.
func setup_character(e: Entity, tint: Color, accent: Color, with_sword: bool) -> void:
	entity = e
	armed = with_sword
	model = CharacterModel.new()
	add_child(model)
	model.setup(tint, accent, with_sword)


## 모델이 아직 없는 개체용 캡슐(+ 앞쪽 표시).
func setup(e: Entity, height: float, color: Color) -> void:
	entity = e
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = e.radius
	capsule.height = height
	body.mesh = capsule
	body.material_override = mat
	body.position.y = height * 0.5
	add_child(body)
	var nose := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(e.radius * 0.9, 0.18, 0.22)
	nose.mesh = box
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = color.lightened(0.45)
	nose.material_override = nose_mat
	nose.position = Vector3(e.radius * 0.85, height * 0.72, 0.0)
	add_child(nose)


func render(alpha: float) -> void:
	var p := entity.interp_pos(alpha)
	position = Vector3(p.x, 0.0, p.y)
	rotation.y = -entity.interp_facing(alpha)
	visible = entity.alive
	if model != null:
		var spd := 0.0
		if entity is Player:
			spd = (entity as Player).cur_speed
		model.locomote(spd, armed)
