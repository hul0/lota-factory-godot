extends Node3D
class_name ArenaController

@onready var floor_mesh: MeshInstance3D = $Geometry/Floor/MeshInstance3D
@onready var center_carpet: MeshInstance3D = $Geometry/CenterCarpet
@onready var trophy_pivot: Node3D = $Geometry/CenterPillar/TrophyPivot
@onready var physics_props_root: Node3D = $PhysicsProps


func _ready() -> void:
	floor_mesh.material_override = MaterialPalette.get_material(Color(0.96, 0.94, 0.89), 0.45, 0.04, 0.0, "terrazzo")
	center_carpet.material_override = MaterialPalette.get_material(Color(0.24, 0.36, 0.58), 0.86, 0.0, 0.0, "fabric")


func _process(delta: float) -> void:
	if trophy_pivot != null:
		trophy_pivot.rotation.y += delta * 1.1
		trophy_pivot.position.y = 1.15 + sin(Time.get_ticks_msec() * 0.003) * 0.06


func reset_physics_props() -> void:
	if physics_props_root == null:
		return
	for child in physics_props_root.get_children():
		if child is PhysicsProp:
			child.reset_prop()
