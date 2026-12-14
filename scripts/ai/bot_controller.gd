extends CharacterBody3D
class_name BotController

enum BotState {
	SEEK_BOOK,
	RETURN_TO_DESK,
	STUDYING,
}

@export var participant_id: String = "bot_1"
@export var display_name: String = "Bot"
@export var accent_color: Color = Color(0.95, 0.36, 0.34)
@export var move_speed: float = 7.2
@export var speed_penalty_per_book: float = 0.2
@export var jump_velocity: float = 9.6
@export var gravity: float = 26.0
@export var target_carry_count: int = 4
@export var tome_bias: float = 1.25

var is_studying: bool = false
var _state: BotState = BotState.SEEK_BOOK
var _book_system: BookSystem = null
var _desk: DeskSystem = null
var _knowledge_system: KnowledgeSystem = null
var _target_book: BookPickup = null
var _retarget_timer: float = 0.0
var _stuck_timer: float = 0.0
var _strafe_timer: float = 0.0
var _strafe_sign: float = 1.0
var _last_pos: Vector3 = Vector3.ZERO
var _pre_study_position: Vector3 = Vector3.ZERO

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
	ks: KnowledgeSystem
) -> void:
	participant_id = p_id
	display_name = p_name
	accent_color = p_color
	move_speed = p_speed
	target_carry_count = clampi(p_carry_target, 1, inventory.max_capacity)
	tome_bias = p_tome_bias
	_book_system = book_sys
	_desk = desk
	_knowledge_system = ks

	rig.apply_accent_color(accent_color)
	_last_pos = global_position
	_refresh_overhead_tag()


func enter_study_seat(seat_transform: Transform3D) -> void:
	if is_studying:
		return
	_pre_study_position = global_position
	is_studying = true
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
	_retarget_timer = 0.0
	rig.set_anim_state(StudentRig.AnimState.IDLE, 0.0, inventory.get_count())
	_refresh_overhead_tag()


func _physics_process(delta: float) -> void:
	if MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return

	if is_studying:
		rig.set_anim_state(StudentRig.AnimState.STUDY, 0.0, inventory.get_count())
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	_update_state_logic(delta)

	var desired_target := _get_navigation_target()
	var to_target := desired_target - global_position
	var flat_dir := Vector3(to_target.x, 0.0, to_target.z)
	var dist := flat_dir.length()

	var move_dir := Vector3.ZERO
	if dist > 0.25:
		move_dir = flat_dir / dist
		# Jump onto podium steps when target is noticeably higher and close.
		if to_target.y > 0.32 and dist < 3.4 and is_on_floor():
			velocity.y = jump_velocity

		# Stuck recovery: jump or steer laterally around bookshelves/pillars.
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

	var max_spd := maxf(move_speed - float(inventory.get_count()) * speed_penalty_per_book, 4.6)
	var target_vel := move_dir * max_spd
	velocity.x = move_toward(velocity.x, target_vel.x, 34.0 * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, 34.0 * delta)
	move_and_slide()

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if move_dir.length_squared() > 0.01:
		var target_yaw := atan2(-move_dir.x, -move_dir.z)
		rig.rotation.y = lerp_angle(rig.rotation.y, target_yaw, minf(delta * 11.0, 1.0))

	if not is_on_floor():
		rig.set_anim_state(StudentRig.AnimState.JUMP, horiz_speed / max_spd, inventory.get_count())
	elif horiz_speed > 0.35:
		rig.set_anim_state(StudentRig.AnimState.RUN, horiz_speed / max_spd, inventory.get_count())
	else:
		rig.set_anim_state(StudentRig.AnimState.IDLE, 0.0, inventory.get_count())


func _update_state_logic(delta: float) -> void:
	if _desk == null:
		return

	var low_time_rush := MatchManager.time_remaining <= 14.0 and (inventory.get_count() > 0 or _desk.get_queued_count() > 0)
	if _state == BotState.SEEK_BOOK:
		if inventory.is_full() or inventory.get_count() >= target_carry_count or low_time_rush:
			_state = BotState.RETURN_TO_DESK
			_target_book = null
			_refresh_overhead_tag()
			return

		_retarget_timer -= delta
		if not is_instance_valid(_target_book) or _retarget_timer <= 0.0:
			_retarget_timer = 0.5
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
	if is_instance_valid(_target_book):
		return _target_book.global_position
	return Vector3.ZERO


func _pick_best_book() -> BookPickup:
	if _book_system == null:
		return null
	var candidates := _book_system.get_active_books()
	if candidates.is_empty():
		return null

	var best_book: BookPickup = null
	var best_score: float = -1.0
	for book in candidates:
		if not is_instance_valid(book):
			continue
		var dist := global_position.distance_to(book.global_position)
		var kp := float(book.book_data.get("kp", 10))
		var tier := int(book.book_data.get("tier", 0))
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
	var status := "Studying" if is_studying else "%d/%d" % [inventory.get_count(), inventory.max_capacity]
	rig.set_overhead_text("%s\n%d KP [%s]" % [display_name, kp, status], accent_color.lightened(0.45))
