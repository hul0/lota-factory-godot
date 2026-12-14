extends Node

signal match_started(track: int)
signal time_updated(seconds_remaining: float)
signal match_paused(is_paused: bool)
signal match_ended(track: int)
signal settings_changed()

enum ExamTrack {
	JEE,
	NEET,
}

enum MatchState {
	MENU,
	PLAYING,
	PAUSED,
	RESULTS,
}

const DEFAULT_MATCH_DURATION := 120.0

var current_state: MatchState = MatchState.MENU
var selected_track: ExamTrack = ExamTrack.JEE
var match_duration: float = DEFAULT_MATCH_DURATION
var time_remaining: float = DEFAULT_MATCH_DURATION

var mouse_sensitivity: float = 0.0032
var mobile_controls_override: int = -1 # -1 = auto, 0 = off, 1 = on
var ai_bots_enabled: bool = true

var _last_whole_second: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if current_state != MatchState.PLAYING:
		return

	time_remaining = maxf(time_remaining - delta, 0.0)
	time_updated.emit(time_remaining)

	var whole_sec := ceili(time_remaining)
	if whole_sec != _last_whole_second:
		_last_whole_second = whole_sec
		if whole_sec <= 10 and whole_sec > 0:
			AudioManager.play_sfx("countdown_tick", 0.0, -4.0)

	if time_remaining <= 0.0:
		end_match()


func start_match(track: ExamTrack, duration: float = DEFAULT_MATCH_DURATION) -> void:
	selected_track = track
	match_duration = maxf(duration, 10.0)
	time_remaining = match_duration
	_last_whole_second = ceili(time_remaining)
	get_tree().paused = false
	current_state = MatchState.PLAYING
	AudioManager.play_sfx("match_start", 0.0)
	match_started.emit(selected_track)
	time_updated.emit(time_remaining)


func toggle_pause() -> void:
	if current_state == MatchState.PLAYING:
		set_paused(true)
	elif current_state == MatchState.PAUSED:
		set_paused(false)


func set_paused(paused: bool) -> void:
	if current_state != MatchState.PLAYING and current_state != MatchState.PAUSED:
		return
	get_tree().paused = paused
	current_state = MatchState.PAUSED if paused else MatchState.PLAYING
	match_paused.emit(paused)


func end_match() -> void:
	if current_state == MatchState.RESULTS:
		return
	get_tree().paused = false
	current_state = MatchState.RESULTS
	match_ended.emit(selected_track)


func return_to_menu() -> void:
	get_tree().paused = false
	current_state = MatchState.MENU
	time_remaining = match_duration


func get_track_name(track: int = -1) -> String:
	var target := selected_track if track == -1 else track
	return "JEE" if target == ExamTrack.JEE else "NEET"


func is_mobile_ui_active() -> bool:
	if mobile_controls_override == 1:
		return true
	if mobile_controls_override == 0:
		return false
	return DisplayServer.is_touchscreen_available()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.001, 0.01)
	settings_changed.emit()


func set_mobile_controls_override(mode: int) -> void:
	mobile_controls_override = mode
	settings_changed.emit()
