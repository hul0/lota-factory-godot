extends Control
class_name PauseMenu

signal resume_requested()
signal restart_requested()
signal quit_to_menu_requested()

@onready var resume_btn: Button = $CenterContainer/Panel/Margin/VBox/ResumeButton
@onready var restart_btn: Button = $CenterContainer/Panel/Margin/VBox/RestartButton
@onready var quit_btn: Button = $CenterContainer/Panel/Margin/VBox/QuitButton
@onready var sensitivity_slider: HSlider = $CenterContainer/Panel/Margin/VBox/SensRow/SensSlider
@onready var mute_check: CheckButton = $CenterContainer/Panel/Margin/VBox/MuteCheck
@onready var mobile_option: OptionButton = $CenterContainer/Panel/Margin/VBox/MobileRow/MobileOption


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	resume_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click", 0.02)
		resume_requested.emit()
	)
	restart_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click", 0.02)
		restart_requested.emit()
	)
	quit_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click", 0.02)
		quit_to_menu_requested.emit()
	)
	sensitivity_slider.value = MatchManager.mouse_sensitivity * 1000.0
	sensitivity_slider.value_changed.connect(func(v: float):
		MatchManager.set_mouse_sensitivity(v / 1000.0)
	)
	mute_check.button_pressed = AudioManager.muted
	mute_check.toggled.connect(func(on: bool):
		AudioManager.set_muted(on)
	)
	mobile_option.clear()
	mobile_option.add_item("Auto", 0)
	mobile_option.add_item("Always On", 1)
	mobile_option.add_item("Always Off", 2)
	_sync_mobile_option()
	mobile_option.item_selected.connect(_on_mobile_option_selected)


func _sync_mobile_option() -> void:
	match MatchManager.mobile_controls_override:
		1:
			mobile_option.selected = 1
		0:
			mobile_option.selected = 2
		_:
			mobile_option.selected = 0


func _on_mobile_option_selected(idx: int) -> void:
	match idx:
		1:
			MatchManager.set_mobile_controls_override(1)
		2:
			MatchManager.set_mobile_controls_override(0)
		_:
			MatchManager.set_mobile_controls_override(-1)
