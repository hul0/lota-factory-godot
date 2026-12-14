extends CharacterBody3D
class_name PlayerController

signal interact_pressed()
signal study_cancel_requested()

@export var participant_id: String = "player"
@export var display_name: String = "You"
@export var base_speed: float = 7.8
@export var speed_penalty_per_book: float = 0.22
@export var acceleration: float = 42.0
@export var air_acceleration: float = 18.0
@export var jump_velocity: float = 9.6
@export var gravity: float = 26.0

var is_studying: bool = false
var mobile_move_input: Vector2 = Vector2.ZERO

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _pre_study_position: Vector3 = Vector3.ZERO

@onready var rig: StudentRig = $StudentRig
@onready var camera_controller: CameraController = $CameraRig
@onready var inventory: InventorySystem = $InventorySystem
@onready var collision_shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group("students")
	add_to_group("player")
	rig.apply_accent_color(Color(0.22, 0.56, 0.96))
	rig.set_overhead_text(display_name, Color(0.88, 0.96, 1.0))
	inventory.inventory_changed.connect(_on_inventory_changed)


func _unhandled_input(event: InputEvent) -> void:
	if MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return

	if event.is_action_pressed("interact"):
		trigger_interact()
	elif event.is_action_pressed("jump"):
		trigger_jump()


func trigger_interact() -> void:
	if is_studying:
		study_cancel_requested.emit()
	else:
		interact_pressed.emit()


func trigger_jump() -> void:
	if is_studying:
		study_cancel_requested.emit()
		return
	_jump_buffer_timer = 0.14


func set_mobile_move(vec: Vector2) -> void:
	mobile_move_input = vec


func add_mobile_look(delta: Vector2) -> void:
	if camera_controller != null:
		camera_controller.add_look_delta(delta)


func enter_study_seat(seat_transform: Transform3D) -> void:
	if is_studying:
		return
	_pre_study_position = global_position
	is_studying = true
	velocity = Vector3.ZERO
	collision_shape.disabled = true
	global_position = seat_transform.origin
	rig.rotation.y = seat_transform.basis.get_euler().y
	rig.set_anim_state(StudentRig.AnimState.STUDY, 0.0, inventory.get_count())


func exit_study_seat() -> void:
	if not is_studying:
		return
	is_studying = false
	collision_shape.disabled = false
	global_position = _pre_study_position
	rig.set_anim_state(StudentRig.AnimState.IDLE, 0.0, inventory.get_count())


func _physics_process(delta: float) -> void:
	if MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return

	if is_studying:
		rig.set_anim_state(StudentRig.AnimState.STUDY, 0.0, inventory.get_count())
		return

	if is_on_floor():
		_coyote_timer = 0.12
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= gravity * delta

	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0

	var keyboard_input := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var raw_input := keyboard_input if keyboard_input.length_squared() > 0.01 else mobile_move_input
	if raw_input.length() > 1.0:
		raw_input = raw_input.normalized()

	var cam_basis := camera_controller.get_flat_yaw_basis()
	var move_dir := (cam_basis * Vector3(raw_input.x, 0.0, raw_input.y))
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized() * raw_input.length()

	var max_speed := maxf(base_speed - float(inventory.get_count()) * speed_penalty_per_book, 4.8)
	var target_vel := move_dir * max_speed
	var accel := acceleration if is_on_floor() else air_acceleration

	velocity.x = move_toward(velocity.x, target_vel.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, accel * delta)

	move_and_slide()

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if move_dir.length_squared() > 0.01:
		var target_yaw := atan2(-move_dir.x, -move_dir.z)
		rig.rotation.y = lerp_angle(rig.rotation.y, target_yaw, minf(delta * 12.0, 1.0))

	if not is_on_floor():
		rig.set_anim_state(StudentRig.AnimState.JUMP, horiz_speed / max_speed, inventory.get_count())
	elif horiz_speed > 0.35:
		rig.set_anim_state(StudentRig.AnimState.RUN, horiz_speed / max_speed, inventory.get_count())
	else:
		rig.set_anim_state(StudentRig.AnimState.IDLE, 0.0, inventory.get_count())


func _on_inventory_changed(books: Array, _max_cap: int) -> void:
	rig.update_carry_stack(books)
