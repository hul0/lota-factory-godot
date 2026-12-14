extends Control
class_name HUDController

@onready var timer_label: Label = $TopCenter/TimerPanel/HBox/TimerLabel
@onready var track_label: Label = $TopCenter/TimerPanel/HBox/TrackLabel
@onready var kp_label: Label = $TopLeft/ScorePanel/VBox/KPLabel
@onready var studied_label: Label = $TopLeft/ScorePanel/VBox/StudiedLabel
@onready var carry_label: Label = $BottomLeft/CarryPanel/VBox/CarryLabel
@onready var desk_queue_label: Label = $BottomLeft/CarryPanel/VBox/DeskQueueLabel
@onready var leaderboard_panel: PanelContainer = $TopRight/LeaderboardPanel
@onready var leaderboard_list: VBoxContainer = $TopRight/LeaderboardPanel/VBox/Entries
@onready var prompt_panel: PanelContainer = $BottomCenter/VBox/PromptPanel
@onready var prompt_label: Label = $BottomCenter/VBox/PromptPanel/PromptLabel
@onready var study_panel: PanelContainer = $BottomCenter/VBox/StudyPanel
@onready var study_book_label: Label = $BottomCenter/VBox/StudyPanel/VBox/StudyBookLabel
@onready var study_progress_bar: ProgressBar = $BottomCenter/VBox/StudyPanel/VBox/StudyProgressBar
@onready var mobile_controls: MobileControls = $MobileControls

var _is_full: bool = false
var _in_desk_zone: bool = false
var _desk_queued: int = 0
var _is_studying: bool = false


func _ready() -> void:
	study_panel.visible = false
	prompt_panel.visible = false
	leaderboard_panel.visible = false


func reset_hud(track: int) -> void:
	track_label.text = MatchManager.get_track_name(track)
	update_timer(MatchManager.match_duration)
	update_knowledge(0, 0)
	update_inventory(0, 5)
	update_desk_state(false, 0)
	set_studying_active(false)


func update_timer(seconds_left: float) -> void:
	var total := maxi(ceili(seconds_left), 0)
	var mins := total / 60
	var secs := total % 60
	timer_label.text = "%02d:%02d" % [mins, secs]
	if total <= 15:
		timer_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.35))
	else:
		timer_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))


func update_knowledge(kp: int, books_studied: int) -> void:
	kp_label.text = "%d KP" % kp
	studied_label.text = "Books Studied: %d" % books_studied


func update_inventory(count: int, max_capacity: int) -> void:
	_is_full = count >= max_capacity
	carry_label.text = "Carrying: %d / %d" % [count, max_capacity]
	if _is_full:
		carry_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	else:
		carry_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	_refresh_prompt()


func update_desk_state(in_zone: bool, queued_count: int) -> void:
	_in_desk_zone = in_zone
	_desk_queued = queued_count
	desk_queue_label.text = "Desk Stack: %d" % queued_count
	_refresh_prompt()


func set_studying_active(active: bool) -> void:
	_is_studying = active
	study_panel.visible = active
	_refresh_prompt()


func update_study_progress(progress: float, book_data: Dictionary) -> void:
	study_panel.visible = true
	var title := String(book_data.get("title", "Book"))
	var kp := int(book_data.get("kp", 0))
	study_book_label.text = "Studying: %s (+%d KP)" % [title, kp]
	study_progress_bar.value = clampf(progress * 100.0, 0.0, 100.0)


func update_leaderboard(entries: Array) -> void:
	leaderboard_panel.visible = entries.size() > 1
	if not leaderboard_panel.visible:
		return

	for child in leaderboard_list.get_children():
		child.queue_free()

	for entry in entries:
		var row := Label.new()
		var rank := int(entry.get("rank", 1))
		var p_name := String(entry.get("name", "Student"))
		var kp := int(entry.get("kp", 0))
		var is_player := bool(entry.get("is_player", false))
		row.text = "#%d  %s  —  %d KP" % [rank, p_name, kp]
		row.add_theme_font_size_override("font_size", 14)
		if is_player:
			row.add_theme_color_override("font_color", Color(1.0, 0.88, 0.32))
		else:
			row.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
		leaderboard_list.add_child(row)


func _refresh_prompt() -> void:
	if _is_studying:
		prompt_panel.visible = true
		prompt_label.text = "Press [E] or [Space] to Stop Studying"
		if mobile_controls != null:
			mobile_controls.set_context_interact(true, "STOP")
	elif _in_desk_zone and _desk_queued > 0:
		prompt_panel.visible = true
		prompt_label.text = "Press [E] to Study %d Book%s at Desk" % [_desk_queued, "" if _desk_queued == 1 else "s"]
		if mobile_controls != null:
			mobile_controls.set_context_interact(true, "STUDY")
	elif _is_full:
		prompt_panel.visible = true
		prompt_label.text = "Backpack Full! Return to Your Blue Desk to Deposit"
		if mobile_controls != null:
			mobile_controls.set_context_interact(false)
	else:
		prompt_panel.visible = false
		if mobile_controls != null:
			mobile_controls.set_context_interact(false)
