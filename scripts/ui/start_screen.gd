extends Control
class_name StartScreen

signal start_requested(track: int, bots_enabled: bool)

var _selected_track: int = MatchManager.ExamTrack.JEE
var _bots_enabled: bool = true

@onready var jee_button: Button = $CenterContainer/Panel/Margin/VBox/TrackRow/JEEButton
@onready var neet_button: Button = $CenterContainer/Panel/Margin/VBox/TrackRow/NEETButton
@onready var royale_button: Button = $CenterContainer/Panel/Margin/VBox/ModeRow/RoyaleButton
@onready var solo_button: Button = $CenterContainer/Panel/Margin/VBox/ModeRow/SoloButton
@onready var dur_90_btn: Button = $CenterContainer/Panel/Margin/VBox/DurationRow/Dur90Button
@onready var dur_120_btn: Button = $CenterContainer/Panel/Margin/VBox/DurationRow/Dur120Button
@onready var dur_180_btn: Button = $CenterContainer/Panel/Margin/VBox/DurationRow/Dur180Button
@onready var track_desc_label: Label = $CenterContainer/Panel/Margin/VBox/TrackDescLabel
@onready var start_button: Button = $CenterContainer/Panel/Margin/VBox/StartButton


func _ready() -> void:
	jee_button.pressed.connect(func(): _select_track(MatchManager.ExamTrack.JEE))
	neet_button.pressed.connect(func(): _select_track(MatchManager.ExamTrack.NEET))
	royale_button.pressed.connect(func(): _select_mode(true))
	solo_button.pressed.connect(func(): _select_mode(false))
	dur_90_btn.pressed.connect(func(): _select_duration(90.0))
	dur_120_btn.pressed.connect(func(): _select_duration(120.0))
	dur_180_btn.pressed.connect(func(): _select_duration(180.0))
	start_button.pressed.connect(_on_start_pressed)
	_select_track(_selected_track)
	_select_mode(MatchManager.ai_bots_enabled)
	_select_duration(MatchManager.match_duration)


func _select_track(track: int) -> void:
	_selected_track = track
	AudioManager.play_sfx("ui_click", 0.03, -4.0)
	var is_jee := (track == MatchManager.ExamTrack.JEE)
	jee_button.button_pressed = is_jee
	neet_button.button_pressed = not is_jee
	if is_jee:
		track_desc_label.text = "JEE Track: Out-study rivals to land IIT Bombay / NIT selection!"
	else:
		track_desc_label.text = "NEET Track: Master NCERT stacks to secure AIIMS / GMC selection!"


func _select_mode(bots_enabled: bool) -> void:
	_bots_enabled = bots_enabled
	MatchManager.ai_bots_enabled = bots_enabled
	royale_button.button_pressed = bots_enabled
	solo_button.button_pressed = not bots_enabled
	AudioManager.play_sfx("ui_click", 0.03, -4.0)


func _select_duration(seconds: float) -> void:
	MatchManager.match_duration = seconds
	dur_90_btn.button_pressed = is_equal_approx(seconds, 90.0)
	dur_120_btn.button_pressed = is_equal_approx(seconds, 120.0)
	dur_180_btn.button_pressed = is_equal_approx(seconds, 180.0)
	AudioManager.play_sfx("ui_click", 0.03, -4.0)


func _on_start_pressed() -> void:
	AudioManager.play_sfx("ui_click", 0.02)
	start_requested.emit(_selected_track, _bots_enabled)
