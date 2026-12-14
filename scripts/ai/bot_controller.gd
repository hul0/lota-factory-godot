extends CharacterBody3D
class_name BotController

enum BotState {
	SEEK_BOOK,
	RAID_DESK,
	RETURN_TO_DESK,
	STUDYING,
}

@export var participant_id: String = "bot_1"
@export var display_name: String = "Bot"
@export var accent_color: Color = Color(0.95, 0.36, 0.34)
@export var walk_speed: float = 5.4
@export var sprint_speed: float = 9.4
@export var speed_penalty_per_book: float = 0.22
@export var jump_velocity: float = 9.8
@export var gravity: float = 26.0
@export var target_carry_count: int = 4
@export var tome_bias: float = 1.25

var is_studying: bool = false
var is_sprinting: bool = false
var bonk_cooldown: float = 0.0
var steal_cooldown: float = 0.0
var stun_timer: float = 0.0
var invuln_timer: float = 0.0

var _state: BotState = BotState.SEEK_BOOK
var _book_system: BookSystem = null
var _desk: DeskSystem = null
var _all_desks: Array = []
var _combat_system: CombatSystem = null
var _knowledge_system: KnowledgeSystem = null
var _target_book: Node3D = null
var _raid_desk: DeskSystem = null
var _retarget_timer: float = 0.0
var _combat_think_timer: float = 0.5
var _stuck_timer: float = 0.0
var _strafe_timer: float = 0.0
var _strafe_sign: float = 1.0
var _was_on_floor: bool = true
var _last_pos: Vector3 = Vector3.ZERO
var _pre_study_position: Vector3 = Vector3.ZERO
var _prev_horiz_vel: Vector2 = Vector2.ZERO
var _prev_yaw: float = 0.0

@onready var rig: StudentRig = $StudentRig
@onready var inventory: InventorySystem = $InventorySystem
@onready var collision_shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group("students")
	add_to_group("bots")
	inventory.inventory_changed.connect(_on_inventory_changed)


func configure(
	p_id: String,
	p_name: String,
	p_color: Color,
	p_speed: float,
	p_carry_target: int,
	p_tome_bias: float,
	book_sys: BookSystem,
	desk: DeskSystem,
	all_desks: Array,
	combat_sys: CombatSystem,
	ks: KnowledgeSystem
) -> void:
	participant_id = p_id
	display_name = p_name
	accent_color = p_color
	walk_speed = p_speed * 0.78
	sprint_speed = p_speed * 1.28
	target_carry_count = clampi(p_carry_target, 1, inventory.max_capacity)
	tome_bias = p_tome_bias
	_book_system = book_sys
	_desk = desk
	_all_desks = all_desks
	_combat_system = combat_sys
	_knowledge_system = ks

	rig.apply_accent_color(accent_color)
	_last_pos = global_position
	_prev_yaw = rig.rotation.y
	_refresh_overhead_tag()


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
	rig.trigger_squash(Vector3(1.22, 0.78, 1.22))
	_refresh_overhead_tag()


func enter_study_seat(seat_transform: Transform3D) -> void:
	if is_studying:
		return
	_pre_study_position = global_position
	is_studying = true
	is_sprinting = false
	_state = BotState.STUDYING
	velocity = Vector3.ZERO
	collision_shape.disabled = true
	global_position = seat_transform.origin
	rig.rotation.y = seat_transform.basis.get_euler().y
	rig.set_anim_state(StudentRig.AnimState.STUDY, 0.0, inventory.get_count())
	_refresh_overhead_tag()


func exit_study_seat() -> void:
	if not is_studying:
		return
	is_studying = false
	collision_shape.disabled = false
	global_position = _pre_study_position
	_state = BotState.SEEK_BOOK
	_target_book = null
	_raid_desk = null
	_retarget_timer = 0.0
	rig.set_anim_state(StudentRig.AnimState.IDLE, 0.0, inventory.get_count())
	_refresh_overhead_tag()


func _physics_process(delta: float) -> void:
	if MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return

	bonk_cooldown = maxf(bonk_cooldown - delta, 0.0)
	steal_cooldown = maxf(steal_cooldown - delta, 0.0)
	invuln_timer = maxf(invuln_timer - delta, 0.0)

	if is_studying:
		rig.set_anim_state(StudentRig.AnimState.STUDY, 0.0, inventory.get_count())
		rig.update_stack_physics(Vector2.ZERO, 0.0, 0.0, delta)
		return

	if is_on_floor():
		if not _was_on_floor and velocity.y <= 0.1:
			rig.trigger_squash(Vector3(1.16, 0.82, 1.16))
			rig.emit_landing_dust()
	else:
		velocity.y -= gravity * delta
	_was_on_floor = is_on_floor()

	if stun_timer > 0.0:
		stun_timer = maxf(stun_timer - delta, 0.0)
		is_sprinting = false
		var drag := 12.0 if is_on_floor() else 3.0
		velocity.x = move_toward(velocity.x, 0.0, drag * delta)
		velocity.z = move_toward(velocity.z, 0.0, drag * delta)
		move_and_slide()
	if global_position.y < -0.5:
		global_position.y = 0.2
		velocity.y = maxf(velocity.y, 0.0)
		rig.set_anim_state(StudentRig.AnimState.STUNNED, 0.0, inventory.get_count())
		rig.update_stack_physics(Vector2.ZERO, 0.0, 0.0, delta)
		if stun_timer <= 0.0:
			_refresh_overhead_tag()
		return

	_update_state_logic(delta)
	_try_combat_actions(delta)

	var desired_target := _get_navigation_target()
	var to_target := desired_target - global_position
	var flat_dir := Vector3(to_target.x, 0.0, to_target.z)
	var dist := flat_dir.length()

	var move_dir := Vector3.ZERO
	if dist > 0.25:
		move_dir = flat_dir / dist
		if to_target.y > 0.32 and dist < 3.4 and is_on_floor():
			velocity.y = jump_velocity
			rig.trigger_squash(Vector3(0.85, 1.18, 0.85))

		var moved := Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length()
		if moved < 0.025 and is_on_floor():
			_stuck_timer += delta
			if _stuck_timer > 0.35:
				_stuck_timer = 0.0
				_strafe_timer = 0.65
				_strafe_sign = -_strafe_sign
				if is_on_wall():
					velocity.y = jump_velocity
		else:
			_stuck_timer = maxf(_stuck_timer - delta * 2.0, 0.0)

		if _strafe_timer > 0.0:
			_strafe_timer -= delta
			move_dir = move_dir.rotated(Vector3.UP, _strafe_sign * 1.25)

	_last_pos = global_position

	var carry_count := inventory.get_count()
	is_sprinting = move_dir.length_squared() > 0.01 and (carry_count <= 2 or MatchManager.time_remaining <= 15.0)
	var base_spd := sprint_speed if is_sprinting else walk_speed
	var max_spd := maxf(base_spd - float(carry_count) * speed_penalty_per_book, 3.8)
	var target_vel := move_dir * max_spd
	velocity.x = move_toward(velocity.x, target_vel.x, 36.0 * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, 36.0 * delta)
	move_and_slide()
	if global_position.y < -0.5:
		global_position.y = 0.2
		velocity.y = maxf(velocity.y, 0.0)

	var horiz_vel := Vector2(velocity.x, velocity.z)
	var horiz_speed := horiz_vel.length()
	_kick_collided_props(horiz_speed)

	if move_dir.length_squared() > 0.01:
		var target_yaw := atan2(-move_dir.x, -move_dir.z)
		rig.rotation.y = lerp_angle(rig.rotation.y, target_yaw, minf(delta * 11.0, 1.0))

	var yaw_diff := wrapf(rig.rotation.y - _prev_yaw, -PI, PI)
	var turn_rate := yaw_diff / maxf(delta, 0.001)
	_prev_yaw = rig.rotation.y
	var world_accel := (horiz_vel - _prev_horiz_vel) / maxf(delta, 0.001)
	_prev_horiz_vel = horiz_vel
	rig.update_stack_physics(world_accel.rotated(rig.rotation.y), turn_rate, 0.25 if is_sprinting else 0.0, delta)

	if not is_on_floor():
		rig.set_anim_state(StudentRig.AnimState.JUMP, horiz_speed / max_spd, carry_count)
	elif horiz_speed > 0.35:
		var anim := StudentRig.AnimState.SPRINT if is_sprinting else StudentRig.AnimState.WALK
		rig.set_anim_state(anim, horiz_speed / max_spd, carry_count)
	else:
		rig.set_anim_state(StudentRig.AnimState.IDLE, 0.0, carry_count)


func _kick_collided_props(horiz_speed: float) -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is PhysicsProp:
			var pdir := Vector3(collider.global_position.x - global_position.x, 0.0, collider.global_position.z - global_position.z)
			if pdir.length_squared() < 0.001:
				pdir = get_facing_direction()
			else:
				pdir = pdir.normalized()
			var force := horiz_speed * (1.5 if is_sprinting else 0.7)
			collider.kick(pdir * force + Vector3.UP * (1.8 if is_sprinting else 0.6), Vector3(1.5, 1.0, -1.5))


func _try_combat_actions(delta: float) -> void:
	if _combat_system == null:
		return
	_combat_think_timer -= delta
	if _combat_think_timer > 0.0:
		return
	_combat_think_timer = 0.32

	if steal_cooldown <= 0.0 and inventory.can_pickup():
		if _combat_system.attempt_steal(self, _all_desks):
			return

	if bonk_cooldown <= 0.0:
		for node in get_tree().get_nodes_in_group("students"):
			var other := node as Node3D
			if other == null or other == self or not is_instance_valid(other):
				continue
			if float(other.get("invuln_timer")) > 0.0:
				continue
			var dist := global_position.distance_to(other.global_position)
			if dist > 1.75:
				continue
			var other_inv: InventorySystem = other.get_node_or_null("InventorySystem")
			var other_carrying := other_inv.get_count() if other_inv != null else 0
			var near_my_desk: bool = _desk != null and other.global_position.distance_to(_desk.global_position) < 3.0
			if other_carrying >= 2 or near_my_desk:
				var dir: Vector3 = (other.global_position - global_position).normalized()
				rig.rotation.y = atan2(-dir.x, -dir.z)
				_combat_system.attempt_bonk(self, dir)
				bonk_cooldown = 2.6
				return


func _update_state_logic(delta: float) -> void:
	if _desk == null:
		return

	var low_time_rush := MatchManager.time_remaining <= 14.0 and (inventory.get_count() > 0 or _desk.get_queued_count() > 0)
	if _state == BotState.SEEK_BOOK or _state == BotState.RAID_DESK:
		if inventory.is_full() or inventory.get_count() >= target_carry_count or low_time_rush:
			_state = BotState.RETURN_TO_DESK
			_target_book = null
			_raid_desk = null
			_refresh_overhead_tag()
			return

		_retarget_timer -= delta
		if _state == BotState.RAID_DESK:
			if not is_instance_valid(_raid_desk) or _raid_desk.get_queued_count() <= 0:
				_state = BotState.SEEK_BOOK
				_raid_desk = null
			return

		if not is_instance_valid(_target_book) or _retarget_timer <= 0.0:
			_retarget_timer = 0.55
			var raid := _pick_raid_desk()
			if raid != null and randf() < 0.28:
				_raid_desk = raid
				_state = BotState.RAID_DESK
				return
			_target_book = _pick_best_book()
			if _target_book == null and (inventory.get_count() > 0 or _desk.get_queued_count() > 0):
				_state = BotState.RETURN_TO_DESK
	elif _state == BotState.RETURN_TO_DESK:
		if _desk.owner_in_zone and _desk.study_system.can_start_studying():
			_desk.study_system.start_studying(self)
		elif inventory.get_count() == 0 and _desk.get_queued_count() == 0:
			_state = BotState.SEEK_BOOK


func _get_navigation_target() -> Vector3:
	if _state == BotState.RETURN_TO_DESK and _desk != null:
		return _desk.global_position
	if _state == BotState.RAID_DESK and is_instance_valid(_raid_desk):
		return _raid_desk.global_position
	if is_instance_valid(_target_book):
		return _target_book.global_position
	return Vector3.ZERO


func _pick_raid_desk() -> DeskSystem:
	for desk in _all_desks:
		if not is_instance_valid(desk) or desk.owner_id == participant_id:
			continue
		if desk.get_queued_count() >= 2 and not desk.owner_in_zone:
			if global_position.distance_to(desk.global_position) <= 14.0:
				return desk
	return null


func _pick_best_book() -> Node3D:
	if _book_system == null:
		return null
	var candidates := _book_system.get_active_books()
	if candidates.is_empty():
		return null

	var best_book: Node3D = null
	var best_score: float = -1.0
	for book in candidates:
		if not is_instance_valid(book):
			continue
		var dist := global_position.distance_to(book.global_position)
		var data: Dictionary = book.get("book_data")
		var kp := float(data.get("kp", 10))
		var tier := int(data.get("tier", 0))
		var weight := tome_bias if tier >= BookCatalog.BookTier.PYQ else 1.0
		var score := (kp * weight) / (dist + 2.8)
		if score > best_score:
			best_score = score
			best_book = book
	return best_book


func _on_inventory_changed(books: Array, _max_cap: int) -> void:
	rig.update_carry_stack(books)
	_refresh_overhead_tag()


func _refresh_overhead_tag() -> void:
	if rig == null:
		return
	var kp := _knowledge_system.get_knowledge(participant_id) if _knowledge_system != null else 0
	var status := "Stunned!" if stun_timer > 0.0 else ("Studying" if is_studying else "%d/%d" % [inventory.get_count(), inventory.max_capacity])
	rig.set_overhead_text("%s\n%d KP [%s]" % [display_name, kp, status], accent_color.lightened(0.45))
