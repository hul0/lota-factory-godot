extends Control
class_name ResultsScreen

signal play_again_requested()
signal change_track_requested()

@onready var track_badge: Label = $CenterContainer/Panel/Margin/VBox/TrackBadge
@onready var tier_label: Label = $CenterContainer/Panel/Margin/VBox/TierLabel
@onready var institution_label: Label = $CenterContainer/Panel/Margin/VBox/InstitutionLabel
@onready var subtitle_label: Label = $CenterContainer/Panel/Margin/VBox/SubtitleLabel
@onready var stats_label: Label = $CenterContainer/Panel/Margin/VBox/StatsLabel
@onready var standings_box: VBoxContainer = $CenterContainer/Panel/Margin/VBox/StandingsBox
@onready var play_again_btn: Button = $CenterContainer/Panel/Margin/VBox/ButtonRow/PlayAgainButton
@onready var menu_btn: Button = $CenterContainer/Panel/Margin/VBox/ButtonRow/MenuButton


func _ready() -> void:
	play_again_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click", 0.02)
		play_again_requested.emit()
	)
	menu_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click", 0.02)
		change_track_requested.emit()
	)


func display_results(outcome: Dictionary, rankings: Array) -> void:
	var passed := bool(outcome.get("passed", false))
	var track_name := String(outcome.get("track_name", "JEE"))
	var kp := int(outcome.get("kp", 0))
	var books := int(outcome.get("books_studied", 0))
	var rank := int(outcome.get("rank", 1))
	var total := int(outcome.get("total_participants", 1))

	track_badge.text = "%s FINAL EXAMINATION RESULT" % track_name
	tier_label.text = String(outcome.get("tier_title", ""))
	institution_label.text = String(outcome.get("institution", ""))
	subtitle_label.text = String(outcome.get("subtitle", ""))

	if passed:
		tier_label.add_theme_color_override("font_color", Color(0.38, 0.96, 0.58))
		AudioManager.play_sfx("exam_pass", 0.0)
	else:
		tier_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38))
		AudioManager.play_sfx("exam_fail", 0.0)

	if total > 1:
		stats_label.text = "Knowledge Score: %d KP   |   Books Studied: %d   |   Rank: #%d / %d" % [kp, books, rank, total]
	else:
		stats_label.text = "Knowledge Score: %d KP   |   Books Studied: %d" % [kp, books]

	for child in standings_box.get_children():
		child.queue_free()

	standings_box.visible = rankings.size() > 1
	if standings_box.visible:
		var header := Label.new()
		header.text = "FINAL BATCH STANDINGS"
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.add_theme_color_override("font_color", Color(1.0, 0.85, 0.28))
		header.add_theme_font_size_override("font_size", 15)
		standings_box.add_child(header)

		for entry in rankings:
			var row := Label.new()
			row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.text = "#%d  %s — %d KP (%d books)" % [
				int(entry.get("rank", 1)),
				String(entry.get("name", "Student")),
				int(entry.get("kp", 0)),
				int(entry.get("books_studied", 0)),
			]
			if bool(entry.get("is_player", false)):
				row.add_theme_color_override("font_color", Color(1.0, 0.9, 0.36))
			standings_box.add_child(row)
