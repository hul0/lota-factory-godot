extends Control
class_name MobileControls

signal move_changed(direction: Vector2)
signal sprint_changed(active: bool)
signal look_delta(delta: Vector2)
signal jump_pressed()
signal interact_pressed()
signal attack_pressed()
signal pause_pressed()

@export var max_radius: float = 58.0
@export var touch_look_sensitivity: float = 0.0055

var _joy_touch_id: int = -1
var _look_touch_id: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _joy_outer_sprint: bool = false

@onready var joystick_base: Panel = $JoystickArea/JoystickBase
@onready var joystick_knob: Panel = $JoystickArea/JoystickBase/JoystickKnob
@onready var joystick_area: Control = $JoystickArea
@onready var look_area: Control = $LookArea
@onready var jump_button: Button = $ActionButtons/JumpButton
@onready var bonk_button: Button = $ActionButtons/BonkButton
@onready var sprint_button: Button = $ActionButtons/SprintButton
@onready var interact_button: Button = $ActionButtons/InteractButton
@onready var pause_button: Button = $MobilePauseButton


func _ready() -> void:
	interact_button.visible = false
	jump_button.pressed.connect(func(): jump_pressed.emit())
	bonk_button.pressed.connect(func(): attack_pressed.emit())
	sprint_button.toggled.connect(func(_on: bool): _emit_sprint_state())
	interact_button.pressed.connect(func(): interact_pressed.emit())
	pause_button.pressed.connect(func(): pause_pressed.emit())
	MatchManager.settings_changed.connect(_sync_visibility)
	_sync_visibility()


func _sync_visibility() -> void:
	visible = MatchManager.is_mobile_ui_active()
	if not visible:
		_reset_joystick()
		_look_touch_id = -1


func set_context_interact(show_btn: bool, text: String = "STUDY") -> void:
	interact_button.visible = show_btn
	interact_button.text = text


func _input(event: InputEvent) -> void:
	if not visible or MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return

	if event is InputEventScreenTouch:
		_handle_touch(event.index, event.pressed, event.position)
	elif event is InputEventScreenDrag:
		_handle_drag(event.index, event.position, event.relative)
	elif MatchManager.mobile_controls_override == 1:
		# Allow desktop mouse testing when Mobile Controls are forced On.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_handle_touch(99, event.pressed, event.position)
		elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_handle_drag(99, event.position, event.relative)


func _handle_touch(idx: int, pressed: bool, pos: Vector2) -> void:
	if pressed:
		if _joy_touch_id == -1 and joystick_area.get_global_rect().has_point(pos):
			_joy_touch_id = idx
			_joy_center = joystick_base.global_position + joystick_base.size * 0.5
			_update_joystick(pos)
		elif _look_touch_id == -1 and look_area.get_global_rect().has_point(pos):
			if not _is_over_action_button(pos):
				_look_touch_id = idx
	else:
		if idx == _joy_touch_id:
			_reset_joystick()
		elif idx == _look_touch_id:
			_look_touch_id = -1


func _handle_drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	if idx == _joy_touch_id:
		_update_joystick(pos)
	elif idx == _look_touch_id:
		look_delta.emit(rel * touch_look_sensitivity)


func _is_over_action_button(pos: Vector2) -> bool:
	if jump_button.visible and jump_button.get_global_rect().has_point(pos):
		return true
	if bonk_button.visible and bonk_button.get_global_rect().has_point(pos):
		return true
	if sprint_button.visible and sprint_button.get_global_rect().has_point(pos):
		return true
	if interact_button.visible and interact_button.get_global_rect().has_point(pos):
		return true
	if pause_button.visible and pause_button.get_global_rect().has_point(pos):
		return true
	return false


func _update_joystick(pos: Vector2) -> void:
	var offset := pos - _joy_center
	if offset.length() > max_radius:
		offset = offset.normalized() * max_radius
	var base_center := joystick_base.size * 0.5
	joystick_knob.position = base_center + offset - joystick_knob.size * 0.5
	var norm := offset / maxf(max_radius, 1.0)
	_joy_outer_sprint = norm.length() >= 0.88
	_emit_sprint_state()
	move_changed.emit(norm)


func _reset_joystick() -> void:
	_joy_touch_id = -1
	_joy_outer_sprint = false
	_emit_sprint_state()
	if joystick_base != null and joystick_knob != null:
		joystick_knob.position = joystick_base.size * 0.5 - joystick_knob.size * 0.5
	move_changed.emit(Vector2.ZERO)


func _emit_sprint_state() -> void:
	var btn_on := sprint_button != null and sprint_button.button_pressed
	sprint_changed.emit(btn_on or _joy_outer_sprint)
