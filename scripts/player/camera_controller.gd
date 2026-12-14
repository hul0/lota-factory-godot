extends Node3D
class_name CameraController

@export var min_pitch_deg: float = -55.0
@export var max_pitch_deg: float = 18.0
@export var default_pitch_deg: float = -22.0
@export var default_yaw_deg: float = 0.0

var yaw: float = 0.0
var pitch: float = 0.0

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D


func _ready() -> void:
	yaw = deg_to_rad(default_yaw_deg)
	pitch = deg_to_rad(default_pitch_deg)
	_apply_rotation()
	MatchManager.match_started.connect(_on_match_started)
	MatchManager.match_paused.connect(_on_match_paused)
	MatchManager.match_ended.connect(_on_match_ended)
	MatchManager.settings_changed.connect(_sync_mouse_capture)


func _unhandled_input(event: InputEvent) -> void:
	if MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		add_look_delta(event.relative * MatchManager.mouse_sensitivity)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not MatchManager.is_mobile_ui_active() and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func add_look_delta(delta: Vector2) -> void:
	yaw -= delta.x
	pitch = clampf(pitch - delta.y, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	_apply_rotation()


func reset_view(yaw_deg: float = 0.0) -> void:
	yaw = deg_to_rad(yaw_deg)
	pitch = deg_to_rad(default_pitch_deg)
	_apply_rotation()


func get_flat_yaw_basis() -> Basis:
	return Basis(Vector3.UP, yaw)


func _apply_rotation() -> void:
	rotation = Vector3(pitch, yaw, 0.0)


func _on_match_started(_track: int) -> void:
	_sync_mouse_capture()


func _on_match_paused(_paused: bool) -> void:
	_sync_mouse_capture()


func _on_match_ended(_track: int) -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _sync_mouse_capture() -> void:
	if MatchManager.current_state == MatchManager.MatchState.PLAYING and not MatchManager.is_mobile_ui_active():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
