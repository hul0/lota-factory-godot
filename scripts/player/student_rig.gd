extends Node3D
class_name StudentRig

enum AnimState {
	IDLE,
	WALK,
	SPRINT,
	JUMP,
	STUDY,
	STUNNED,
}

@export var accent_color: Color = Color(0.22, 0.56, 0.96)

var anim_state: AnimState = AnimState.IDLE
var move_speed_ratio: float = 0.0
var carry_count: int = 0

var _anim_time: float = 0.0
var _bonk_timer: float = 0.0
var _sprint_dust_timer: float = 0.0
var _squash_scale: Vector3 = Vector3.ONE
var _stack_meshes: Array[Node3D] = []

# Cascading spring-damper physics for the carried book stack
var _stack_tilt: Vector2 = Vector2.ZERO
var _stack_vel: Vector2 = Vector2.ZERO
var _instability_ratio: float = 0.0

@onready var body_pivot: Node3D = $BodyPivot
@onready var torso_mesh: MeshInstance3D = $BodyPivot/TorsoMesh
@onready var pocket_mesh: MeshInstance3D = $BodyPivot/PocketMesh
@onready var collar_mesh: MeshInstance3D = $BodyPivot/CollarMesh
@onready var hood_back_mesh: MeshInstance3D = $BodyPivot/HoodBackMesh
@onready var backpack_mesh: MeshInstance3D = $BodyPivot/BackpackMesh
@onready var backpack_flap: MeshInstance3D = $BodyPivot/BackpackFlap
@onready var strap_left: MeshInstance3D = $BodyPivot/StrapLeft
@onready var strap_right: MeshInstance3D = $BodyPivot/StrapRight
@onready var headband_mesh: MeshInstance3D = $BodyPivot/HeadPivot/HeadbandMesh
@onready var tail_left: MeshInstance3D = $BodyPivot/HeadPivot/TailLeft
@onready var tail_right: MeshInstance3D = $BodyPivot/HeadPivot/TailRight
@onready var brow_left: MeshInstance3D = $BodyPivot/HeadPivot/BrowLeft
@onready var brow_right: MeshInstance3D = $BodyPivot/HeadPivot/BrowRight
@onready var head_pivot: Node3D = $BodyPivot/HeadPivot
@onready var left_arm_pivot: Node3D = $BodyPivot/LeftArmPivot
@onready var right_arm_pivot: Node3D = $BodyPivot/RightArmPivot
@onready var bonk_baton: MeshInstance3D = $BodyPivot/RightArmPivot/BonkBaton
@onready var left_leg_pivot: Node3D = $BodyPivot/LeftLegPivot
@onready var right_leg_pivot: Node3D = $BodyPivot/RightLegPivot
@onready var back_stack_anchor: Node3D = $BodyPivot/BackStackAnchor
@onready var dizzy_stars: Node3D = $BodyPivot/HeadPivot/DizzyStars
@onready var landing_dust: CPUParticles3D = $LandingDust
@onready var overhead_label: Label3D = $OverheadLabel


func _ready() -> void:
	dizzy_stars.visible = false
	bonk_baton.visible = false
	apply_accent_color(accent_color)


func apply_accent_color(color: Color) -> void:
	accent_color = color
	if not is_node_ready():
		return
	var hoodie_mat := MaterialPalette.get_material(color, 0.78, 0.0, 0.0, "fabric")
	var accent_dark := MaterialPalette.get_material(color.darkened(0.24), 0.82, 0.0, 0.0, "fabric")
	var accent_light := MaterialPalette.get_material(color.lightened(0.2), 0.65)
	torso_mesh.material_override = hoodie_mat
	pocket_mesh.material_override = accent_dark
	collar_mesh.material_override = accent_light
	hood_back_mesh.material_override = accent_dark
	backpack_mesh.material_override = accent_dark
	backpack_flap.material_override = accent_light
	strap_left.material_override = accent_light
	strap_right.material_override = accent_light
	headband_mesh.material_override = accent_light
	tail_left.material_override = accent_light
	tail_right.material_override = accent_light


func set_overhead_text(text: String, text_color: Color = Color.WHITE) -> void:
	if overhead_label == null:
		return
	overhead_label.text = text
	overhead_label.modulate = text_color
	overhead_label.visible = not text.is_empty()


func set_anim_state(state: AnimState, speed_ratio: float = 0.0, carried: int = 0) -> void:
	anim_state = state
	move_speed_ratio = clampf(speed_ratio, 0.0, 1.5)
	carry_count = carried


func update_stack_physics(local_accel: Vector2, turn_rate: float, instability: float, delta: float) -> void:
	_instability_ratio = clampf(instability, 0.0, 1.0)
	# Spring-damper tilt: accelerating forward pitches stack backward (+x), turning leans sideways.
	var target_impulse := Vector2(-local_accel.y * 0.035, -local_accel.x * 0.03 - turn_rate * 0.065)
	var stiffness := lerpf(36.0, 18.0, _instability_ratio)
	var damping := lerpf(6.2, 2.8, _instability_ratio)
	var force := (target_impulse - _stack_tilt) * stiffness - _stack_vel * damping
	_stack_vel += force * delta
	_stack_tilt += _stack_vel * delta
	_stack_tilt.x = clampf(_stack_tilt.x, -0.55, 0.55)
	_stack_tilt.y = clampf(_stack_tilt.y, -0.55, 0.55)


func trigger_bonk_anim() -> void:
	_bonk_timer = 0.34
	trigger_squash(Vector3(1.14, 0.88, 1.14))


func trigger_squash(target_scale: Vector3) -> void:
	_squash_scale = target_scale


func emit_landing_dust() -> void:
	if landing_dust != null:
		landing_dust.restart()
		landing_dust.emitting = true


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
		cover.material_override = MaterialPalette.get_material(book_color, 0.52, 0.05, 0.0, "book_cover")
		book_holder.add_child(cover)

		var pages := MeshInstance3D.new()
		var page_box := BoxMesh.new()
		page_box.size = Vector3(book_size.x * 0.88, book_size.y * 0.74, book_size.z * 0.92)
		pages.mesh = page_box
		pages.position = Vector3(book_size.x * 0.05, 0.0, 0.0)
		pages.material_override = MaterialPalette.get_material(spine_color, 0.85)
		book_holder.add_child(pages)

		back_stack_anchor.add_child(book_holder)
		_stack_meshes.append(book_holder)
		y_offset += book_size.y + 0.015


func _process(delta: float) -> void:
	_anim_time += delta
	var lerp_weight := minf(delta * 15.0, 1.0)

	_squash_scale = _squash_scale.lerp(Vector3.ONE, minf(delta * 11.0, 1.0))
	body_pivot.scale = _squash_scale

	var target_body_y := 0.0
	var target_body_tilt := 0.0
	var target_body_yaw := 0.0
	var target_head_x := 0.0
	var target_l_arm := 0.0
	var target_r_arm := 0.0
	var target_l_leg := 0.0
	var target_r_leg := 0.0
	var target_brow_z := 0.0
	var tail_flutter := 0.12

	match anim_state:
		AnimState.IDLE:
			target_body_y = sin(_anim_time * 2.8) * 0.025
			target_head_x = sin(_anim_time * 1.4) * 0.04
			if carry_count > 0:
				target_l_arm = 0.42
				target_r_arm = 0.42
		AnimState.WALK:
			var stride := _anim_time * (8.2 + move_speed_ratio * 3.0)
			var amp := 0.62 * maxf(move_speed_ratio, 0.35)
			target_body_y = absf(sin(stride)) * 0.06
			target_body_tilt = 0.09 * move_speed_ratio
			target_l_leg = sin(stride) * amp
			target_r_leg = -sin(stride) * amp
			tail_flutter = 0.28
			if carry_count > 0:
				target_l_arm = 0.45 + sin(stride) * 0.1
				target_r_arm = 0.45 - sin(stride) * 0.1
			else:
				target_l_arm = -sin(stride) * amp * 0.8
				target_r_arm = sin(stride) * amp * 0.8
		AnimState.SPRINT:
			var stride := _anim_time * 16.5
			var amp := 1.05
			target_body_y = absf(sin(stride)) * 0.12
			target_body_tilt = 0.28
			target_l_leg = sin(stride) * amp
			target_r_leg = -sin(stride) * amp
			target_brow_z = -0.24
			tail_flutter = 0.85
			if carry_count > 0:
				target_l_arm = 0.65 + sin(stride) * 0.25
				target_r_arm = 0.65 - sin(stride) * 0.25
			else:
				target_l_arm = -sin(stride) * 1.0
				target_r_arm = sin(stride) * 1.0
			_sprint_dust_timer -= delta
			if _sprint_dust_timer <= 0.0:
				_sprint_dust_timer = 0.18
				emit_landing_dust()
		AnimState.JUMP:
			target_body_y = 0.04
			target_l_leg = -0.35
			target_r_leg = 0.42
			target_l_arm = -0.95 if carry_count == 0 else 0.55
			target_r_arm = -0.95 if carry_count == 0 else 0.55
			tail_flutter = 0.55
		AnimState.STUDY:
			target_body_y = -0.22 + sin(_anim_time * 6.0) * 0.015
			target_body_tilt = 0.18
			target_head_x = 0.32 + sin(_anim_time * 5.0) * 0.05
			target_l_leg = -1.25
			target_r_leg = -1.25
			target_l_arm = -0.85 + sin(_anim_time * 7.0) * 0.08
			target_r_arm = -0.85 - sin(_anim_time * 7.0) * 0.14
		AnimState.STUNNED:
			target_body_y = absf(sin(_anim_time * 12.0)) * 0.05
			target_body_tilt = sin(_anim_time * 14.0) * 0.2
			target_body_yaw = cos(_anim_time * 10.0) * 0.28
			target_head_x = -0.18
			target_l_arm = -1.25
			target_r_arm = -1.25
			target_brow_z = 0.25

	dizzy_stars.visible = (anim_state == AnimState.STUNNED)
	if dizzy_stars.visible:
		dizzy_stars.rotation.y += delta * 6.0

	if _bonk_timer > 0.0:
		_bonk_timer = maxf(_bonk_timer - delta, 0.0)
		var progress := 1.0 - (_bonk_timer / 0.34)
		bonk_baton.visible = true
		target_r_arm = lerpf(-2.2, 0.85, sin(progress * PI * 0.75))
		target_body_yaw = lerpf(-0.35, 0.45, progress)
		target_brow_z = -0.32
	else:
		bonk_baton.visible = false

	body_pivot.position.y = lerpf(body_pivot.position.y, target_body_y, lerp_weight)
	body_pivot.rotation.x = lerpf(body_pivot.rotation.x, target_body_tilt, lerp_weight)
	body_pivot.rotation.y = lerpf(body_pivot.rotation.y, target_body_yaw, lerp_weight)
	head_pivot.rotation.x = lerpf(head_pivot.rotation.x, target_head_x, lerp_weight)
	left_arm_pivot.rotation.x = lerpf(left_arm_pivot.rotation.x, target_l_arm, lerp_weight)
	right_arm_pivot.rotation.x = lerpf(right_arm_pivot.rotation.x, target_r_arm, lerp_weight)
	left_leg_pivot.rotation.x = lerpf(left_leg_pivot.rotation.x, target_l_leg, lerp_weight)
	right_leg_pivot.rotation.x = lerpf(right_leg_pivot.rotation.x, target_r_leg, lerp_weight)

	brow_left.rotation.z = lerpf(brow_left.rotation.z, target_brow_z, lerp_weight)
	brow_right.rotation.z = lerpf(brow_right.rotation.z, -target_brow_z, lerp_weight)
	tail_left.rotation.x = -0.35 - tail_flutter * 0.5 + sin(_anim_time * 14.0) * tail_flutter * 0.35
	tail_right.rotation.x = -0.35 - tail_flutter * 0.5 + cos(_anim_time * 14.0) * tail_flutter * 0.35

	# Apply cascading spring-damper physics across each carried book in the stack.
	if carry_count > 0 and back_stack_anchor != null:
		back_stack_anchor.rotation.x = _stack_tilt.x * 0.45
		back_stack_anchor.rotation.z = _stack_tilt.y * 0.45
		var wobble_freq := _anim_time * lerpf(8.0, 22.0, _instability_ratio)
		for i in _stack_meshes.size():
			var node := _stack_meshes[i]
			if not is_instance_valid(node):
				continue
			var height_factor := 1.0 + float(i) * 0.38
			var jitter := sin(wobble_freq + float(i) * 1.4) * (0.04 + _instability_ratio * 0.22) * float(i) * 0.25
			node.rotation.x = _stack_tilt.x * height_factor * 0.35
			node.rotation.z = _stack_tilt.y * height_factor * 0.4 + jitter
			node.position.x = sin(float(i) * 1.9) * 0.03 - (_stack_tilt.y * float(i) * 0.055)
			node.position.z = (_stack_tilt.x * float(i) * 0.055)
