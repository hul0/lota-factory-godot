extends CharacterBody3D
class_name PlayerController

signal interact_pressed()
signal attack_pressed()
signal study_cancel_requested()
signal sprint_book_spilled(spilled_books: Array)

@export var participant_id: String = "player"
@export var display_name: String = "You"
@export var walk_speed: float = 5.6
@export var sprint_speed: float = 10.6
@export var speed_penalty_per_book: float = 0.24
@export var acceleration: float = 46.0
@export var air_acceleration: float = 20.0
@export var jump_velocity: float = 9.8
@export var gravity: float = 26.0

var is_studying: bool = false
var is_sprinting: bool = false
var stack_instability: float = 0.0
var mobile_move_input: Vector2 = Vector2.ZERO
var mobile_sprint_active: bool = false

var bonk_cooldown: float = 0.0
var steal_cooldown: float = 0.0
var stun_timer: float = 0.0
var invuln_timer: float = 0.0

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _was_on_floor: bool = true
var _pre_study_position: Vector3 = Vector3.ZERO
var _prev_horiz_vel: Vector2 = Vector2.ZERO
var _prev_yaw: float = 0.0
var _tackle_cooldown: float = 0.0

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
	_prev_yaw = rig.rotation.y


func _unhandled_input(event: InputEvent) -> void:
	if MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return

	if event.is_action_pressed("interact"):
		trigger_interact()
	elif event.is_action_pressed("jump"):
		trigger_jump()
	elif event.is_action_pressed("attack"):
		trigger_attack()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			trigger_attack()


func trigger_interact() -> void:
	if stun_timer > 0.0:
		return
	if is_studying:
		study_cancel_requested.emit()
	else:
		interact_pressed.emit()


func trigger_attack() -> void:
	if is_studying or stun_timer > 0.0:
		return
	attack_pressed.emit()


func trigger_jump() -> void:
	if stun_timer > 0.0:
		return
	if is_studying:
		study_cancel_requested.emit()
		return
	_jump_buffer_timer = 0.14


func set_mobile_move(vec: Vector2) -> void:
	mobile_move_input = vec


func set_mobile_sprint(active: bool) -> void:
	mobile_sprint_active = active


func add_mobile_look(delta: Vector2) -> void:
	if camera_controller != null:
		camera_controller.add_look_delta(delta)


func get_facing_direction() -> Vector3:
	return Vector3(-sin(rig.rotation.y), 0.0, -cos(rig.rotation.y)).normalized()


func apply_knockback(impulse: Vector3) -> void:
	velocity.x += impulse.x
	velocity.z += impulse.z
	if impulse.y > 0.0:
		velocity.y = maxf(velocity.y, impulse.y)


func apply_stun(duration: float, invuln_duration: float) -> void:
	stun_timer = maxf(stun_timer, duration)
	invuln_timer = maxf(invuln_timer, invuln_duration)
	stack_instability = 0.0
	rig.trigger_squash(Vector3(1.22, 0.78, 1.22))
	if camera_controller != null:
		camera_controller.trigger_shake(0.2)


func reset_combat_state() -> void:
	bonk_cooldown = 0.0
	steal_cooldown = 0.0
	stun_timer = 0.0
	invuln_timer = 0.0
	stack_instability = 0.0
	is_sprinting = false
	_tackle_cooldown = 0.0
	if camera_controller != null:
		camera_controller.set_sprinting_fov(false)


func enter_study_seat(seat_transform: Transform3D) -> void:
	if is_studying:
		return
	_pre_study_position = global_position
	is_studying = true
	is_sprinting = false
	stack_instability = 0.0
	velocity = Vector3.ZERO
	collision_shape.disabled = true
	global_position = seat_transform.origin
	rig.rotation.y = seat_transform.basis.get_euler().y
	rig.set_anim_state(StudentRig.AnimState.STUDY, 0.0, inventory.get_count())
	if camera_controller != null:
		camera_controller.set_sprinting_fov(false)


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

	bonk_cooldown = maxf(bonk_cooldown - delta, 0.0)
	steal_cooldown = maxf(steal_cooldown - delta, 0.0)
	invuln_timer = maxf(invuln_timer - delta, 0.0)
	_tackle_cooldown = maxf(_tackle_cooldown - delta, 0.0)

	if is_studying:
		rig.set_anim_state(StudentRig.AnimState.STUDY, 0.0, inventory.get_count())
		rig.update_stack_physics(Vector2.ZERO, 0.0, 0.0, delta)
		return

	var landed_hard := false
	if is_on_floor():
		if not _was_on_floor and velocity.y <= 0.1:
			rig.trigger_squash(Vector3(1.16, 0.82, 1.16))
			rig.emit_landing_dust()
			landed_hard = true
		_coyote_timer = 0.12
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= gravity * delta
	_was_on_floor = is_on_floor()

	if stun_timer > 0.0:
		stun_timer = maxf(stun_timer - delta, 0.0)
		is_sprinting = false
		camera_controller.set_sprinting_fov(false)
		var drag := 12.0 if is_on_floor() else 3.0
		velocity.x = move_toward(velocity.x, 0.0, drag * delta)
		velocity.z = move_toward(velocity.z, 0.0, drag * delta)
		move_and_slide()
	if global_position.y < -0.5:
		global_position.y = 0.2
		velocity.y = maxf(velocity.y, 0.0)
		rig.set_anim_state(StudentRig.AnimState.STUNNED, 0.0, inventory.get_count())
		rig.update_stack_physics(Vector2.ZERO, 0.0, 0.0, delta)
		return

	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		rig.trigger_squash(Vector3(0.85, 1.18, 0.85))

	var keyboard_input := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var raw_input := keyboard_input if keyboard_input.length_squared() > 0.01 else mobile_move_input
	if raw_input.length() > 1.0:
		raw_input = raw_input.normalized()

	var wants_sprint := Input.is_action_pressed("sprint") or mobile_sprint_active
	is_sprinting = wants_sprint and raw_input.length() > 0.25
	camera_controller.set_sprinting_fov(is_sprinting)

	var cam_basis := camera_controller.get_flat_yaw_basis()
	var move_dir := (cam_basis * Vector3(raw_input.x, 0.0, raw_input.y))
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized() * raw_input.length()

	var carry_count := inventory.get_count()
	var base_spd := sprint_speed if is_sprinting else walk_speed
	var max_speed := maxf(base_spd - float(carry_count) * speed_penalty_per_book, 3.8)
	var target_vel := move_dir * max_speed
	var accel := acceleration if is_on_floor() else air_acceleration

	velocity.x = move_toward(velocity.x, target_vel.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, accel * delta)

	move_and_slide()
	if global_position.y < -0.5:
		global_position.y = 0.2
		velocity.y = maxf(velocity.y, 0.0)

	var horiz_vel := Vector2(velocity.x, velocity.z)
	var horiz_speed := horiz_vel.length()

	if move_dir.length_squared() > 0.01:
		var target_yaw := atan2(-move_dir.x, -move_dir.z)
		rig.rotation.y = lerp_angle(rig.rotation.y, target_yaw, minf(delta * 13.0, 1.0))

	var yaw_diff := wrapf(rig.rotation.y - _prev_yaw, -PI, PI)
	var turn_rate := yaw_diff / maxf(delta, 0.001)
	_prev_yaw = rig.rotation.y

	var world_accel := (horiz_vel - _prev_horiz_vel) / maxf(delta, 0.001)
	_prev_horiz_vel = horiz_vel
	var local_accel := world_accel.rotated(rig.rotation.y)

	var hit_wall_or_student := _apply_collision_impulses(horiz_speed)
	_update_stack_stability(delta, horiz_speed, turn_rate, landed_hard, hit_wall_or_student)
	rig.update_stack_physics(local_accel, turn_rate, stack_instability, delta)

	if not is_on_floor():
		rig.set_anim_state(StudentRig.AnimState.JUMP, horiz_speed / max_speed, carry_count)
	elif horiz_speed > 0.35:
		var state := StudentRig.AnimState.SPRINT if is_sprinting else StudentRig.AnimState.WALK
		rig.set_anim_state(state, horiz_speed / max_speed, carry_count)
	else:
		rig.set_anim_state(StudentRig.AnimState.IDLE, 0.0, carry_count)


func _update_stack_stability(delta: float, horiz_speed: float, turn_rate: float, landed_hard: bool, bumped: bool) -> void:
	var carry_count := inventory.get_count()
	if carry_count < 2:
		stack_instability = maxf(stack_instability - 0.9 * delta, 0.0)
		return

	if is_sprinting and horiz_speed > walk_speed + 0.8:
		var rate := 0.22 * float(carry_count - 1)
		if absf(turn_rate) > 1.8:
			rate += absf(turn_rate) * 0.14
		stack_instability += rate * delta
		if landed_hard:
			stack_instability += 0.34
		if bumped:
			stack_instability += 0.24
	else:
		stack_instability = maxf(stack_instability - 0.72 * delta, 0.0)

	stack_instability = clampf(stack_instability, 0.0, 1.2)
	if stack_instability >= 1.0:
		var drop_count := 2 if carry_count >= 4 else 1
		var spilled := inventory.drop_books(drop_count)
		stack_instability = 0.32
		if not spilled.is_empty():
			AudioManager.play_sfx("book_spill", 0.07)
			rig.trigger_squash(Vector3(1.18, 0.84, 1.18))
			if camera_controller != null:
				camera_controller.trigger_shake(0.14)
			sprint_book_spilled.emit(spilled)


func _apply_collision_impulses(horiz_speed: float) -> bool:
	var bumped := false
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is PhysicsProp:
			var pdir := Vector3(collider.global_position.x - global_position.x, 0.0, collider.global_position.z - global_position.z)
			if pdir.length_squared() < 0.001:
				pdir = get_facing_direction()
			else:
				pdir = pdir.normalized()
			var force := horiz_speed * (1.75 if is_sprinting else 0.75)
			var up := 2.6 if is_sprinting else 0.7
			var spin := Vector3(randf_range(-2.2, 2.2), randf_range(-2.2, 2.2), randf_range(-2.2, 2.2))
			collider.kick(pdir * force + Vector3.UP * up, spin)
		elif collider is Node and collider.is_in_group("students"):
			bumped = true
			var push := Vector3(global_position.x - collider.global_position.x, 0.0, global_position.z - collider.global_position.z)
			if push.length_squared() > 0.001:
				var pdir := push.normalized()
				velocity.x += pdir.x * 2.8
				velocity.z += pdir.z * 2.8
				# Sprint Tackle: slamming into a rival at sprint speed shoves them back!
				if is_sprinting and horiz_speed > 8.0 and _tackle_cooldown <= 0.0 and float(collider.get("invuln_timer")) <= 0.0:
					_tackle_cooldown = 1.2
					if collider.has_method("apply_knockback"):
						collider.apply_knockback(-pdir * 7.2 + Vector3.UP * 3.0)
					if collider.has_method("apply_stun"):
						collider.apply_stun(0.38, 1.0)
					AudioManager.play_sfx("bonk_hit", 0.1, -4.0)
					if camera_controller != null:
						camera_controller.trigger_shake(0.12)
		elif is_on_wall() and is_sprinting:
			bumped = true
	return bumped


func _on_inventory_changed(books: Array, _max_cap: int) -> void:
	rig.update_carry_stack(books)
