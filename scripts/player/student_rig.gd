extends Node3D
class_name StudentRig

enum AnimState {
	IDLE,
	RUN,
	JUMP,
	STUDY,
}

@export var accent_color: Color = Color(0.22, 0.56, 0.96)

var anim_state: AnimState = AnimState.IDLE
var move_speed_ratio: float = 0.0
var carry_count: int = 0

var _anim_time: float = 0.0
var _stack_meshes: Array[Node3D] = []

@onready var body_pivot: Node3D = $BodyPivot
@onready var torso_mesh: MeshInstance3D = $BodyPivot/TorsoMesh
@onready var backpack_mesh: MeshInstance3D = $BodyPivot/BackpackMesh
@onready var headband_mesh: MeshInstance3D = $BodyPivot/HeadPivot/HeadbandMesh
@onready var head_pivot: Node3D = $BodyPivot/HeadPivot
@onready var left_arm_pivot: Node3D = $BodyPivot/LeftArmPivot
@onready var right_arm_pivot: Node3D = $BodyPivot/RightArmPivot
@onready var left_leg_pivot: Node3D = $BodyPivot/LeftLegPivot
@onready var right_leg_pivot: Node3D = $BodyPivot/RightLegPivot
@onready var back_stack_anchor: Node3D = $BodyPivot/BackStackAnchor
@onready var overhead_label: Label3D = $OverheadLabel


func _ready() -> void:
	apply_accent_color(accent_color)


func apply_accent_color(color: Color) -> void:
	accent_color = color
	if not is_node_ready():
		return
	var hoodie_mat := MaterialPalette.get_material(color, 0.72)
	var pack_mat := MaterialPalette.get_material(color.darkened(0.24), 0.82)
	var band_mat := MaterialPalette.get_material(color.lightened(0.18), 0.65)
	torso_mesh.material_override = hoodie_mat
	backpack_mesh.material_override = pack_mat
	headband_mesh.material_override = band_mat


func set_overhead_text(text: String, text_color: Color = Color.WHITE) -> void:
	if overhead_label == null:
		return
	overhead_label.text = text
	overhead_label.modulate = text_color
	overhead_label.visible = not text.is_empty()


func set_anim_state(state: AnimState, speed_ratio: float = 0.0, carried: int = 0) -> void:
	anim_state = state
	move_speed_ratio = clampf(speed_ratio, 0.0, 1.0)
	carry_count = carried


func update_carry_stack(books: Array) -> void:
	carry_count = books.size()
	for node in _stack_meshes:
		if is_instance_valid(node):
			node.queue_free()
	_stack_meshes.clear()

	if back_stack_anchor == null:
		return

	var y_offset: float = 0.0
	for i in books.size():
		var book_data: Dictionary = books[i]
		var book_size: Vector3 = book_data.get("size", Vector3(0.38, 0.1, 0.5))
		var book_color: Color = book_data.get("color", Color(0.2, 0.7, 0.7))
		var spine_color: Color = book_data.get("spine_color", Color.WHITE)

		var book_holder := Node3D.new()
		var wobble_x := sin(float(i) * 1.9) * 0.03
		var wobble_yaw := cos(float(i) * 2.3) * 0.12
		book_holder.position = Vector3(wobble_x, y_offset + book_size.y * 0.5, 0.0)
		book_holder.rotation.y = wobble_yaw

		var cover := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = book_size
		cover.mesh = box
		cover.material_override = MaterialPalette.get_material(book_color, 0.62)
		book_holder.add_child(cover)

		var pages := MeshInstance3D.new()
		var page_box := BoxMesh.new()
		page_box.size = Vector3(book_size.x * 0.9, book_size.y * 0.72, book_size.z * 0.92)
		pages.mesh = page_box
		pages.position = Vector3(book_size.x * 0.04, 0.0, 0.0)
		pages.material_override = MaterialPalette.get_material(spine_color, 0.85)
		book_holder.add_child(pages)

		back_stack_anchor.add_child(book_holder)
		_stack_meshes.append(book_holder)
		y_offset += book_size.y + 0.015


func _process(delta: float) -> void:
	_anim_time += delta
	var lerp_weight := minf(delta * 14.0, 1.0)

	var target_body_y := 0.0
	var target_body_tilt := 0.0
	var target_head_x := 0.0
	var target_l_arm := 0.0
	var target_r_arm := 0.0
	var target_l_leg := 0.0
	var target_r_leg := 0.0

	match anim_state:
		AnimState.IDLE:
			target_body_y = sin(_anim_time * 2.8) * 0.025
			target_head_x = sin(_anim_time * 1.4) * 0.04
			if carry_count > 0:
				target_l_arm = 0.42
				target_r_arm = 0.42
		AnimState.RUN:
			var stride := _anim_time * (9.5 + move_speed_ratio * 4.5)
			var amp := 0.75 * maxf(move_speed_ratio, 0.35)
			target_body_y = absf(sin(stride)) * 0.08
			target_body_tilt = 0.14 * move_speed_ratio
			target_l_leg = sin(stride) * amp
			target_r_leg = -sin(stride) * amp
			if carry_count > 0:
				target_l_arm = 0.45 + sin(stride) * 0.12
				target_r_arm = 0.45 - sin(stride) * 0.12
			else:
				target_l_arm = -sin(stride) * amp * 0.85
				target_r_arm = sin(stride) * amp * 0.85
		AnimState.JUMP:
			target_body_y = 0.04
			target_l_leg = -0.35
			target_r_leg = 0.42
			target_l_arm = -0.95 if carry_count == 0 else 0.55
			target_r_arm = -0.95 if carry_count == 0 else 0.55
		AnimState.STUDY:
			target_body_y = -0.22 + sin(_anim_time * 6.0) * 0.015
			target_body_tilt = 0.18
			target_head_x = 0.32 + sin(_anim_time * 5.0) * 0.05
			target_l_leg = -1.25
			target_r_leg = -1.25
			target_l_arm = -0.85 + sin(_anim_time * 7.0) * 0.08
			target_r_arm = -0.85 - sin(_anim_time * 7.0) * 0.14

	body_pivot.position.y = lerpf(body_pivot.position.y, target_body_y, lerp_weight)
	body_pivot.rotation.x = lerpf(body_pivot.rotation.x, target_body_tilt, lerp_weight)
	head_pivot.rotation.x = lerpf(head_pivot.rotation.x, target_head_x, lerp_weight)
	left_arm_pivot.rotation.x = lerpf(left_arm_pivot.rotation.x, target_l_arm, lerp_weight)
	right_arm_pivot.rotation.x = lerpf(right_arm_pivot.rotation.x, target_r_arm, lerp_weight)
	left_leg_pivot.rotation.x = lerpf(left_leg_pivot.rotation.x, target_l_leg, lerp_weight)
	right_leg_pivot.rotation.x = lerpf(right_leg_pivot.rotation.x, target_r_leg, lerp_weight)

	if carry_count > 0 and back_stack_anchor != null:
		var sway_z := sin(_anim_time * 8.0) * 0.04 * move_speed_ratio
		back_stack_anchor.rotation.z = lerpf(back_stack_anchor.rotation.z, sway_z, lerp_weight)
