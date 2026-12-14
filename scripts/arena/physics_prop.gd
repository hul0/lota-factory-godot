extends RigidBody3D
class_name PhysicsProp

var _spawn_transform: Transform3D
var _sfx_cooldown: float = 0.0


func _ready() -> void:
	_spawn_transform = global_transform
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _sfx_cooldown > 0.0:
		_sfx_cooldown = maxf(_sfx_cooldown - delta, 0.0)


func reset_prop() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _spawn_transform


func kick(impulse: Vector3, spin: Vector3 = Vector3.ZERO) -> void:
	apply_central_impulse(impulse)
	if spin.length_squared() > 0.001:
		apply_torque_impulse(spin)
	_play_clatter()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("students") and linear_velocity.length() > 1.8:
		_play_clatter()


func _play_clatter() -> void:
	if _sfx_cooldown > 0.0:
		return
	_sfx_cooldown = 0.35
	AudioManager.play_sfx("prop_clatter", 0.14, -7.0)
