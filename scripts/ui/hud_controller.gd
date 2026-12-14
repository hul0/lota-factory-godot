extends Control
class_name HUDController

@onready var timer_label: Label = $TopCenter/TimerPanel/HBox/TimerLabel
@onready var track_label: Label = $TopCenter/TimerPanel/HBox/TrackLabel
@onready var kp_label: Label = $TopLeft/ScorePanel/VBox/KPLabel
@onready var studied_label: Label = $TopLeft/ScorePanel/VBox/StudiedLabel
@onready var rank_label: Label = $TopLeft/ScorePanel/VBox/RankLabel
@onready var carry_label: Label = $BottomLeft/CarryPanel/VBox/CarryLabel
@onready var carry_pips_row: HBoxContainer = $BottomLeft/CarryPanel/VBox/CarryPipsRow
@onready var desk_queue_label: Label = $BottomLeft/CarryPanel/VBox/DeskQueueLabel
@onready var sprint_mode_label: Label = $BottomLeft/CarryPanel/VBox/BalanceRow/SprintModeLabel
@onready var balance_bar: ProgressBar = $BottomLeft/CarryPanel/VBox/BalanceRow/BalanceBar
@onready var bonk_bar: ProgressBar = $BottomLeft/CarryPanel/VBox/BonkRow/BonkBar
@onready var bonk_status_label: Label = $BottomLeft/CarryPanel/VBox/BonkRow/BonkLabel
@onready var sprint_lines: SprintLines = $SprintLines
@onready var leaderboard_panel: PanelContainer = $TopRight/LeaderboardPanel
@onready var leaderboard_list: VBoxContainer = $TopRight/LeaderboardPanel/VBox/Entries
@onready var prompt_panel: PanelContainer = $BottomCenter/VBox/PromptPanel
@onready var prompt_label: Label = $BottomCenter/VBox/PromptPanel/PromptLabel
@onready var study_panel: PanelContainer = $BottomCenter/VBox/StudyPanel
@onready var study_book_label: Label = $BottomCenter/VBox/StudyPanel/VBox/StudyBookLabel
@onready var study_progress_bar: ProgressBar = $BottomCenter/VBox/StudyPanel/VBox/StudyProgressBar
@onready var toast_panel: PanelContainer = $ToastCenter/ToastPanel
@onready var toast_label: Label = $ToastCenter/ToastPanel/ToastLabel
@onready var mobile_controls: MobileControls = $MobileControls

var _is_full: bool = false
var _in_desk_zone: bool = false
var _desk_queued: int = 0
var _is_studying: bool = false
var _steal_target_name: String = ""
var _toast_timer: float = 0.0
var _pip_panels: Array[Panel] = []


func _ready() -> void:
	study_panel.visible = false
	prompt_panel.visible = false
	leaderboard_panel.visible = false
	toast_panel.visible = false
	_build_carry_pips(5)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_panel.visible = false


func _build_carry_pips(max_capacity: int) -> void:
	for child in carry_pips_row.get_children():
		child.queue_free()
	_pip_panels.clear()
	for i in max_capacity:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(32, 14)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.2, 0.25, 0.34, 0.9)
		sb.corner_radius_top_left = 4
		sb.corner_radius_top_right = 4
		sb.corner_radius_bottom_right = 4
		sb.corner_radius_bottom_left = 4
		pip.add_theme_stylebox_override("panel", sb)
		carry_pips_row.add_child(pip)
		_pip_panels.append(pip)


func reset_hud(track: int) -> void:
	track_label.text = MatchManager.get_track_name(track)
	update_timer(MatchManager.match_duration)
	update_knowledge(0, 0)
	update_inventory_books([], 5)
	update_desk_state(false, 0)
	set_studying_active(false)
	set_steal_target("")
	update_bonk_cooldown(0.0, 0.85)
	update_sprint_and_balance(false, 0.0, 0)
	toast_panel.visible = false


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


func update_inventory_books(books: Array, max_capacity: int) -> void:
	if _pip_panels.size() != max_capacity:
		_build_carry_pips(max_capacity)

	_is_full = books.size() >= max_capacity
	carry_label.text = "Backpack: %d / %d" % [books.size(), max_capacity]
	if _is_full:
		carry_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	else:
		carry_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))

	for i in _pip_panels.size():
		var sb: StyleBoxFlat = _pip_panels[i].get_theme_stylebox("panel")
		if i < books.size():
			var c: Color = books[i].get("color", Color(0.25, 0.78, 0.68))
			sb.bg_color = c
		else:
			sb.bg_color = Color(0.18, 0.22, 0.31, 0.9)

	_refresh_prompt()


func update_desk_state(in_zone: bool, queued_count: int) -> void:
	_in_desk_zone = in_zone
	_desk_queued = queued_count
	desk_queue_label.text = "Desk Stack: %d" % queued_count
	_refresh_prompt()


func set_steal_target(target_name: String) -> void:
	if _steal_target_name == target_name:
		return
	_steal_target_name = target_name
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


func update_bonk_cooldown(remaining: float, max_cd: float) -> void:
	if remaining <= 0.01:
		bonk_bar.value = 100.0
		bonk_status_label.text = "Bonk [F/Click]: READY"
		bonk_status_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.65))
	else:
		var pct := clampf((1.0 - (remaining / maxf(max_cd, 0.01))) * 100.0, 0.0, 100.0)
		bonk_bar.value = pct
		bonk_status_label.text = "Bonk: %.1fs" % remaining
		bonk_status_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.38))


func update_sprint_and_balance(is_sprinting: bool, instability: float, carry_count: int) -> void:
	var stability_pct := clampf((1.0 - instability) * 100.0, 0.0, 100.0)
	balance_bar.value = stability_pct

	var fill_sb: StyleBoxFlat = balance_bar.get_theme_stylebox("fill")
	if instability >= 0.72:
		sprint_mode_label.text = "WOBBLING! RELEASE SHIFT!"
		sprint_mode_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.34))
		if fill_sb != null:
			fill_sb.bg_color = Color(1.0, 0.32, 0.28)
	elif is_sprinting:
		sprint_mode_label.text = "SPRINTING" if carry_count < 2 else "SPRINT (Stack Risk!)"
		sprint_mode_label.add_theme_color_override("font_color", Color(0.42, 0.88, 1.0))
		if fill_sb != null:
			fill_sb.bg_color = Color(0.98, 0.72, 0.22) if instability > 0.35 else Color(0.26, 0.82, 0.96)
	else:
		sprint_mode_label.text = "WALK [Shift: Sprint]"
		sprint_mode_label.add_theme_color_override("font_color", Color(0.84, 0.92, 0.98))
		if fill_sb != null:
			fill_sb.bg_color = Color(0.24, 0.84, 0.52)

	if sprint_lines != null:
		sprint_lines.set_intensity(1.0 if is_sprinting else 0.0)


func show_event_toast(msg: String, accent: Color = Color(1.0, 0.9, 0.45)) -> void:
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", accent)
	toast_panel.visible = true
	_toast_timer = 2.4


func update_leaderboard(entries: Array) -> void:
	leaderboard_panel.visible = entries.size() > 1
	rank_label.visible = entries.size() > 1
	if not leaderboard_panel.visible:
		return

	for child in leaderboard_list.get_children():
		child.queue_free()

	for entry in entries:
		var is_player := bool(entry.get("is_player", false))
		var rank := int(entry.get("rank", 1))
		if is_player:
			rank_label.text = "Rank #%d / %d" % [rank, entries.size()]

		var row_box := HBoxContainer.new()
		row_box.add_theme_constant_override("separation", 8)

		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(10, 14)
		var dot_sb := StyleBoxFlat.new()
		dot_sb.bg_color = entry.get("color", Color.WHITE)
		dot_sb.corner_radius_top_left = 4
		dot_sb.corner_radius_top_right = 4
		dot_sb.corner_radius_bottom_right = 4
		dot_sb.corner_radius_bottom_left = 4
		dot.add_theme_stylebox_override("panel", dot_sb)
		row_box.add_child(dot)

		var row := Label.new()
		var p_name := String(entry.get("name", "Student"))
		var kp := int(entry.get("kp", 0))
		row.text = "#%d %s — %d KP" % [rank, p_name, kp]
		row.add_theme_font_size_override("font_size", 14)
		if is_player:
			row.add_theme_color_override("font_color", Color(1.0, 0.88, 0.32))
		else:
			row.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
		row_box.add_child(row)
		leaderboard_list.add_child(row_box)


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
	elif not _steal_target_name.is_empty():
		if _is_full:
			prompt_panel.visible = true
			prompt_label.text = "Backpack Full! Deposit before stealing from %s" % _steal_target_name
			if mobile_controls != null:
				mobile_controls.set_context_interact(false)
		else:
			prompt_panel.visible = true
			prompt_label.text = "Press [E] to Steal a Book from %s's Desk!" % _steal_target_name
			if mobile_controls != null:
				mobile_controls.set_context_interact(true, "STEAL")
	elif _is_full:
		prompt_panel.visible = true
		prompt_label.text = "Backpack Full! Return to Your Blue Desk to Deposit"
		if mobile_controls != null:
			mobile_controls.set_context_interact(false)
	else:
		prompt_panel.visible = false
		if mobile_controls != null:
			mobile_controls.set_context_interact(false)
