extends Node3D
class_name Main

const DESK_SCENE := preload("res://scenes/entities/study_desk.tscn")
const BOT_SCENE := preload("res://scenes/entities/bot_student.tscn")

const BOT_PROFILES := [
	{
		"id": "bot_1",
		"name": "Sharma Ji Ka Beta",
		"slot": "DeskSlots/BotDeskSlot1",
		"color": Color(0.96, 0.44, 0.42),
		"speed": 7.3,
		"carry": 4,
		"tome_bias": 1.45,
	},
	{
		"id": "bot_2",
		"name": "Chatur",
		"slot": "DeskSlots/BotDeskSlot2",
		"color": Color(0.28, 0.78, 0.58),
		"speed": 7.0,
		"carry": 5,
		"tome_bias": 1.15,
	},
	{
		"id": "bot_3",
		"name": "Topper Priya",
		"slot": "DeskSlots/BotDeskSlot3",
		"color": Color(0.96, 0.72, 0.24),
		"speed": 7.5,
		"carry": 3,
		"tome_bias": 1.30,
	},
]

var _player_desk: DeskSystem = null
var _desks: Array[DeskSystem] = []
var _bots: Dictionary = {}
var _last_track: int = MatchManager.ExamTrack.JEE

@onready var arena: Node3D = $Arena
@onready var book_system: BookSystem = $BookSystem
@onready var knowledge_system: KnowledgeSystem = $KnowledgeSystem
@onready var leaderboard_system: LeaderboardSystem = $LeaderboardSystem
@onready var combat_system: CombatSystem = $CombatSystem
@onready var desks_container: Node3D = $DesksContainer
@onready var books_container: Node3D = $BooksContainer
@onready var bots_container: Node3D = $BotsContainer
@onready var player: PlayerController = $Player
@onready var ui: UIManager = $UIManager


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	leaderboard_system.bind_knowledge_system(knowledge_system)
	book_system.setup(arena.get_node("BookSpawns"), books_container)

	MatchManager.match_started.connect(_on_match_started)
	MatchManager.time_updated.connect(_on_time_updated)
	MatchManager.match_paused.connect(_on_match_paused)
	MatchManager.match_ended.connect(_on_match_ended)

	ui.start_screen.start_requested.connect(_on_start_requested)
	ui.pause_menu.resume_requested.connect(func(): MatchManager.set_paused(false))
	ui.pause_menu.restart_requested.connect(func(): _begin_match(_last_track))
	ui.pause_menu.quit_to_menu_requested.connect(_on_quit_to_menu)
	ui.results_screen.play_again_requested.connect(func(): _begin_match(_last_track))
	ui.results_screen.change_track_requested.connect(_on_quit_to_menu)

	player.interact_pressed.connect(_on_player_interact)
	player.attack_pressed.connect(_on_player_attack)
	player.study_cancel_requested.connect(_on_player_cancel_study)
	player.sprint_book_spilled.connect(_on_player_sprint_spilled)
	player.inventory.inventory_changed.connect(_on_player_inventory_changed)
	knowledge_system.knowledge_changed.connect(_on_knowledge_changed)
	leaderboard_system.rankings_updated.connect(_on_rankings_updated)
	combat_system.bonk_landed.connect(_on_bonk_landed)
	combat_system.desk_stolen.connect(_on_desk_stolen)

	var mobile: MobileControls = ui.hud.mobile_controls
	if mobile != null:
		mobile.move_changed.connect(player.set_mobile_move)
		mobile.sprint_changed.connect(player.set_mobile_sprint)
		mobile.look_delta.connect(player.add_mobile_look)
		mobile.jump_pressed.connect(player.trigger_jump)
		mobile.interact_pressed.connect(player.trigger_interact)
		mobile.attack_pressed.connect(player.trigger_attack)
		mobile.pause_pressed.connect(func(): MatchManager.toggle_pause())

	_prepare_arena_preview()


func _process(_delta: float) -> void:
	if MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return
	ui.hud.update_bonk_cooldown(player.bonk_cooldown, CombatSystem.BONK_COOLDOWN)
	ui.hud.update_sprint_and_balance(player.is_sprinting, player.stack_instability, player.inventory.get_count())
	var steal_desk := combat_system.find_stealable_desk(player, _desks)
	ui.hud.set_steal_target(steal_desk.owner_name if steal_desk != null else "")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if MatchManager.current_state == MatchManager.MatchState.PLAYING or MatchManager.current_state == MatchManager.MatchState.PAUSED:
			MatchManager.toggle_pause()


func _prepare_arena_preview() -> void:
	_setup_participants(MatchManager.ExamTrack.JEE)
	book_system.reset_and_spawn_all()
	ui.show_menu()


func _on_start_requested(track: int, bots_enabled: bool) -> void:
	MatchManager.ai_bots_enabled = bots_enabled
	_begin_match(track)


func _begin_match(track: int) -> void:
	_last_track = track
	_setup_participants(track)
	book_system.reset_and_spawn_all()
	MatchManager.start_match(track, MatchManager.match_duration)


func _setup_participants(track: int) -> void:
	for desk in _desks:
		if is_instance_valid(desk):
			desk.queue_free()
	_desks.clear()
	_player_desk = null

	for bot in bots_container.get_children():
		bot.queue_free()
	_bots.clear()

	knowledge_system.reset_all()
	if arena.has_method("reset_physics_props"):
		arena.reset_physics_props()
	player.exit_study_seat()
	player.reset_combat_state()
	player.inventory.clear()

	var player_color := Color(0.22, 0.56, 0.96)
	knowledge_system.register_participant(player.participant_id, player.display_name, true, player_color, track)

	var player_slot: Marker3D = arena.get_node("DeskSlots/PlayerDeskSlot")
	_player_desk = _spawn_desk(player_slot, player.participant_id, player.display_name, player_color, true)
	_player_desk.owner_zone_changed.connect(_on_player_desk_zone_changed)
	_player_desk.desk_stack_changed.connect(_on_player_desk_stack_changed)
	_player_desk.study_system.study_state_changed.connect(_on_player_study_state_changed)
	_player_desk.study_system.study_progress.connect(_on_player_study_progress)

	# Place player right beside their desk facing the center of the arena.
	var spawn_offset := player_slot.global_transform.basis * Vector3(0.0, 0.0, -1.7)
	player.global_position = player_slot.global_position + spawn_offset
	player.velocity = Vector3.ZERO
	player.rig.rotation.y = player_slot.rotation.y
	player.camera_controller.reset_view(rad_to_deg(player_slot.rotation.y))

	if MatchManager.ai_bots_enabled:
		for profile in BOT_PROFILES:
			var bot_id := String(profile["id"])
			var bot_name := String(profile["name"])
			var bot_color: Color = profile["color"]
			var slot: Marker3D = arena.get_node(String(profile["slot"]))
			knowledge_system.register_participant(bot_id, bot_name, false, bot_color, track)
			var bot_desk := _spawn_desk(slot, bot_id, bot_name, bot_color, false)

			var bot: BotController = BOT_SCENE.instantiate()
			bots_container.add_child(bot)
			var bot_offset := slot.global_transform.basis * Vector3(0.0, 0.0, -1.7)
			bot.global_position = slot.global_position + bot_offset
			bot.rig.rotation.y = slot.rotation.y
			bot.configure(
				bot_id,
				bot_name,
				bot_color,
				float(profile["speed"]),
				int(profile["carry"]),
				float(profile["tome_bias"]),
				book_system,
				bot_desk,
				_desks,
				combat_system,
				knowledge_system
			)
			_bots[bot_id] = bot

	combat_system.bind(book_system, _desks)
	leaderboard_system.refresh_rankings()


func _spawn_desk(slot: Marker3D, owner_id: String, owner_name: String, color: Color, is_player: bool) -> DeskSystem:
	var desk: DeskSystem = DESK_SCENE.instantiate()
	desks_container.add_child(desk)
	desk.global_transform = slot.global_transform
	desk.configure(owner_id, owner_name, color, is_player, knowledge_system)
	_desks.append(desk)
	return desk


func _on_match_started(track: int) -> void:
	ui.show_playing(track)
	leaderboard_system.refresh_rankings()


func _on_time_updated(seconds_left: float) -> void:
	ui.hud.update_timer(seconds_left)


func _on_match_paused(paused: bool) -> void:
	ui.show_paused(paused)


func _on_match_ended(track: int) -> void:
	for desk in _desks:
		if is_instance_valid(desk) and desk.study_system != null:
			desk.study_system.stop_studying()

	var rankings := leaderboard_system.get_rankings()
	var player_entry := knowledge_system.get_entry(player.participant_id)
	var rank := leaderboard_system.get_rank_for(player.participant_id)
	var outcome := KnowledgeSystem.evaluate_exam_result(
		track,
		int(player_entry.get("kp", 0)),
		int(player_entry.get("books_studied", 0)),
		rank,
		maxi(rankings.size(), 1)
	)
	ui.show_results(outcome, rankings)


func _on_quit_to_menu() -> void:
	MatchManager.return_to_menu()
	_prepare_arena_preview()


func _on_player_interact() -> void:
	if _player_desk != null and _player_desk.owner_in_zone and _player_desk.study_system.can_start_studying():
		_player_desk.study_system.start_studying(player)
		return
	combat_system.attempt_steal(player, _desks)


func _on_player_attack() -> void:
	combat_system.attempt_bonk(player, player.get_facing_direction())


func _on_player_sprint_spilled(spilled_books: Array) -> void:
	var typed: Array[Dictionary] = []
	for b in spilled_books:
		typed.append(b)
	book_system.spawn_dropped_books(
		player.global_position + Vector3(0.0, 1.35, 0.0),
		typed,
		-player.get_facing_direction()
	)
	ui.hud.show_event_toast(
		"Sprinted too fast! Dropped %d book%s!" % [typed.size(), "" if typed.size() == 1 else "s"],
		Color(1.0, 0.54, 0.32)
	)


func _on_player_cancel_study() -> void:
	if _player_desk != null and _player_desk.study_system.is_studying:
		_player_desk.study_system.stop_studying()


func _on_player_inventory_changed(books: Array, max_cap: int) -> void:
	ui.hud.update_inventory_books(books, max_cap)


func _on_bonk_landed(attacker_name: String, target_name: String, dropped_count: int, attacker_is_player: bool, target_is_player: bool) -> void:
	if attacker_is_player:
		if dropped_count > 0:
			ui.hud.show_event_toast("Bonked %s! Dropped %d book%s!" % [target_name, dropped_count, "" if dropped_count == 1 else "s"], Color(0.45, 0.96, 0.65))
		else:
			ui.hud.show_event_toast("Bonked %s!" % target_name, Color(1.0, 0.88, 0.38))
	elif target_is_player:
		ui.hud.show_event_toast("%s bonked you! Dropped %d book%s!" % [attacker_name, dropped_count, "" if dropped_count == 1 else "s"], Color(1.0, 0.42, 0.38))


func _on_desk_stolen(thief_name: String, victim_name: String, book_data: Dictionary, thief_is_player: bool, victim_is_player: bool) -> void:
	var title := String(book_data.get("title", "Book"))
	if thief_is_player:
		ui.hud.show_event_toast("Stole %s from %s's desk!" % [title, victim_name], Color(1.0, 0.88, 0.35))
	elif victim_is_player:
		ui.hud.show_event_toast("%s stole %s from your desk!" % [thief_name, title], Color(1.0, 0.42, 0.38))


func _on_player_desk_zone_changed(_owner_id: String, inside: bool) -> void:
	if _player_desk == null:
		return
	ui.hud.update_desk_state(inside, _player_desk.get_queued_count())


func _on_player_desk_stack_changed(_owner_id: String, books: Array) -> void:
	if _player_desk == null:
		return
	ui.hud.update_desk_state(_player_desk.owner_in_zone, books.size())


func _on_player_study_state_changed(_owner_id: String, active: bool) -> void:
	ui.hud.set_studying_active(active)


func _on_player_study_progress(_owner_id: String, progress: float, book_data: Dictionary) -> void:
	ui.hud.update_study_progress(progress, book_data)


func _on_knowledge_changed(participant_id: String, new_kp: int, _delta: int, books_studied: int) -> void:
	if participant_id == player.participant_id:
		ui.hud.update_knowledge(new_kp, books_studied)
	elif _bots.has(participant_id):
		var bot: BotController = _bots[participant_id]
		if is_instance_valid(bot):
			bot._refresh_overhead_tag()


func _on_rankings_updated(entries: Array) -> void:
	ui.hud.update_leaderboard(entries)
