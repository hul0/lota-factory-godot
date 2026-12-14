extends Node

var _failures: Array[String] = []


class MockStudent extends Node3D:
	var entered: bool = false
	var exited: bool = false
	var last_seat: Transform3D

	func enter_study_seat(t: Transform3D) -> void:
		entered = true
		last_seat = t

	func exit_study_seat() -> void:
		exited = true


func _ready() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)


func _run_all() -> void:
	_test_project_config()
	_test_audio_loaded()
	_test_inventory_system()
	_test_knowledge_and_leaderboard()
	await _test_desk_and_study_system()
	await _test_main_scene_simulation()

	if _failures.is_empty():
		print("\nALL TESTS PASSED (0 failures)")
		get_tree().quit(0)
	else:
		printerr("\nTESTS FAILED: %d failure(s)" % _failures.size())
		get_tree().quit(1)


func _test_project_config() -> void:
	_assert(
		ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility",
		"Renderer preserved as gl_compatibility"
	)
	_assert(
		ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile") == "gl_compatibility",
		"Mobile renderer preserved as gl_compatibility"
	)
	_assert(
		ProjectSettings.get_setting("physics/3d/physics_engine") == "Jolt Physics",
		"Physics engine preserved as Jolt Physics"
	)


func _test_audio_loaded() -> void:
	_assert(AudioManager != null, "AudioManager autoload present")
	AudioManager.reload_clips()
	_assert(AudioManager._streams.size() == 10, "All 10 synthesized WAV SFX clips loaded (got %d)" % AudioManager._streams.size())


func _test_inventory_system() -> void:
	var inv := InventorySystem.new()
	var rejected := [false]
	inv.pickup_rejected_full.connect(func(): rejected[0] = true)

	for i in 5:
		_assert(inv.add_book(BookCatalog.get_book_data(BookCatalog.BookTier.NCERT)), "Add book %d succeeds" % (i + 1))

	_assert(inv.is_full(), "Inventory reports full at 5 books")
	_assert(not inv.add_book(BookCatalog.get_book_data(BookCatalog.BookTier.PYQ)), "6th book rejected when full")
	_assert(rejected[0], "pickup_rejected_full signal emitted")

	var deposited := inv.deposit_all()
	_assert(deposited.size() == 5, "deposit_all returns 5 books")
	_assert(inv.get_count() == 0, "Inventory empty after deposit_all")
	inv.free()


func _test_knowledge_and_leaderboard() -> void:
	var ks := KnowledgeSystem.new()
	var ls := LeaderboardSystem.new()
	ls.bind_knowledge_system(ks)

	ks.register_participant("player", "You", true, Color.BLUE, MatchManager.ExamTrack.JEE)
	ks.register_participant("bot_1", "Sharma Ji", false, Color.RED, MatchManager.ExamTrack.JEE)
	ks.register_participant("bot_2", "Priya", false, Color.GOLD, MatchManager.ExamTrack.JEE)

	ks.add_knowledge("bot_1", 190, 6)
	ks.add_knowledge("player", 275, 8)
	ks.add_knowledge("bot_2", 190, 7)

	var ranks := ls.get_rankings()
	_assert(ranks.size() == 3, "Leaderboard contains 3 entries")
	_assert(String(ranks[0]["id"]) == "player", "Player ranked #1 with 275 KP")
	_assert(String(ranks[1]["id"]) == "bot_2", "Tie-breaker ranks 7 books above 6 books")
	_assert(ls.get_rank_for("player") == 1, "get_rank_for returns 1 for player")

	var jee_top := KnowledgeSystem.evaluate_exam_result(MatchManager.ExamTrack.JEE, 275, 8, 1, 4)
	_assert(jee_top["passed"] and String(jee_top["institution"]).contains("IIT Bombay"), "JEE Rank 1 high score earns IIT Bombay")

	var neet_fail := KnowledgeSystem.evaluate_exam_result(MatchManager.ExamTrack.NEET, 70, 3, 4, 4)
	_assert(not neet_fail["passed"], "NEET low score fails attempt")

	ls.free()
	ks.free()


func _test_desk_and_study_system() -> void:
	MatchManager.start_match(MatchManager.ExamTrack.NEET, 120.0)

	var ks := KnowledgeSystem.new()
	ks.register_participant("tester", "Tester", true, Color.CYAN, MatchManager.ExamTrack.NEET)

	var desk_scene: PackedScene = load("res://scenes/entities/study_desk.tscn")
	var desk: DeskSystem = desk_scene.instantiate()
	add_child(desk)
	desk.configure("tester", "Tester", Color.CYAN, true, ks)

	var student := MockStudent.new()
	add_child(student)

	var books: Array[Dictionary] = [
		BookCatalog.get_book_data(BookCatalog.BookTier.NCERT),
		BookCatalog.get_book_data(BookCatalog.BookTier.REFERENCE_TOME),
	]
	desk.deposit_books(books)
	_assert(desk.get_queued_count() == 2, "Desk holds 2 deposited books")

	var started := desk.study_system.start_studying(student)
	_assert(started and student.entered, "Study session seated student cleanly")

	for _i in 50:
		desk.study_system._process(0.1)

	_assert(ks.get_knowledge("tester") == 55, "Desk studying awarded 55 KP (10 + 45)")
	_assert(not desk.study_system.is_studying and student.exited, "Student stood up automatically after finishing stack")

	desk.deposit_books([
		BookCatalog.get_book_data(BookCatalog.BookTier.MODULE),
		BookCatalog.get_book_data(BookCatalog.BookTier.PYQ),
	])
	desk.study_system.start_studying(student)
	desk.study_system._process(0.5)
	desk.study_system.stop_studying()
	_assert(not desk.study_system.is_studying, "Study cancelled cleanly")
	_assert(desk.get_queued_count() == 1, "Remaining queued book preserved after cancellation")

	MatchManager.return_to_menu()
	student.queue_free()
	desk.queue_free()
	ks.free()
	await get_tree().process_frame


func _test_main_scene_simulation() -> void:
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var main_node: Main = main_scene.instantiate()
	add_child(main_node)
	await get_tree().process_frame

	main_node._on_start_requested(MatchManager.ExamTrack.JEE, true)
	await get_tree().process_frame

	_assert(main_node._desks.size() == 4, "Battle Royale spawned 4 study desks")
	_assert(main_node._bots.size() == 3, "Battle Royale spawned 3 AI student bots")
	_assert(main_node.book_system.get_active_books().size() == 20, "Arena spawned 20 initial books")

	Input.action_press("move_forward")
	for _i in 210:
		await get_tree().physics_frame
	Input.action_release("move_forward")

	_assert(main_node.player.global_position.y >= -0.05, "Player stays grounded on arena floor (y=%.2f)" % main_node.player.global_position.y)

	var any_bot_activity := false
	for bot_id in main_node._bots:
		var bot: BotController = main_node._bots[bot_id]
		if bot.inventory.get_count() > 0 or main_node.knowledge_system.get_knowledge(bot_id) > 0:
			any_bot_activity = true
			break
	_assert(any_bot_activity, "AI bots actively navigated and collected/studied books")

	MatchManager.end_match()
	await get_tree().process_frame
	_assert(main_node.ui.results_screen.visible, "ResultsScreen displayed upon match end")

	# Also test Solo Practice mode cleanly
	main_node._on_start_requested(MatchManager.ExamTrack.NEET, false)
	await get_tree().process_frame
	_assert(main_node._desks.size() == 1 and main_node._bots.size() == 0, "Solo mode spawns 1 desk and 0 bots")

	main_node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
