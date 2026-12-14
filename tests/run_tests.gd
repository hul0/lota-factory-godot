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
	_assert(AudioManager._streams.size() == 16, "All 16 synthesized WAV SFX clips loaded (got %d)" % AudioManager._streams.size())
	for pat in ["terrazzo", "wood", "fabric", "book_cover", "cork"]:
		_assert(MaterialPalette.get_pattern_texture(pat) != null, "Procedural texture generated: %s" % pat)


func _test_inventory_system() -> void:
	var inv := InventorySystem.new()
	var rejected := [false]
	inv.pickup_rejected_full.connect(func(): rejected[0] = true)

	for i in 5:
		_assert(inv.add_book(BookCatalog.get_book_data(BookCatalog.BookTier.NCERT)), "Add book %d succeeds" % (i + 1))

	_assert(inv.is_full(), "Inventory reports full at 5 books")
	_assert(not inv.add_book(BookCatalog.get_book_data(BookCatalog.BookTier.PYQ)), "6th book rejected when full")
	_assert(rejected[0], "pickup_rejected_full signal emitted")

	var dropped := inv.drop_books(2)
	_assert(dropped.size() == 2 and inv.get_count() == 3, "drop_books pops 2 books leaving 3")

	var deposited := inv.deposit_all()
	_assert(deposited.size() == 3, "deposit_all returns remaining 3 books")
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
	_assert(main_node.arena.get_node("PhysicsProps").get_child_count() == 12, "Arena has 12 interactive Jolt PhysicsProp nodes")

	# Test Walk speed vs Sprint speed and sprint book-spilling physics in open aisle (x = -4.8 clears podium & shelves)
	main_node.player.global_position = Vector3(-4.8, 0.0, 13.5)
	main_node.player.camera_controller.reset_view(0.0)
	main_node.player.velocity = Vector3.ZERO
	Input.action_press("move_forward")
	for _i in 35:
		await get_tree().physics_frame
	var walk_horiz := Vector2(main_node.player.velocity.x, main_node.player.velocity.z).length()
	_assert(walk_horiz > 4.0 and walk_horiz <= main_node.player.walk_speed + 0.5, "Walk mode speed bounded cleanly (%.2f m/s)" % walk_horiz)

	# Give player 5 books and sprint until books physically spill from stack instability
	main_node.player.global_position = Vector3(-4.8, 0.0, 13.5)
	main_node.player.inventory.clear()
	for _k in 5:
		main_node.player.inventory.add_book(BookCatalog.get_book_data(BookCatalog.BookTier.NCERT))
	var spilled_triggered := [false]
	main_node.player.sprint_book_spilled.connect(func(_b): spilled_triggered[0] = true)
	Input.action_press("sprint")
	var sprint_peak := 0.0
	for _i in 150:
		await get_tree().physics_frame
		var spd := Vector2(main_node.player.velocity.x, main_node.player.velocity.z).length()
		sprint_peak = maxf(sprint_peak, spd)
		if spilled_triggered[0]:
			break
	Input.action_release("sprint")
	Input.action_release("move_forward")
	_assert(sprint_peak > main_node.player.walk_speed + 2.0, "Sprint mode reaches high speed (%.2f m/s)" % sprint_peak)
	_assert(spilled_triggered[0] and main_node.player.inventory.get_count() < 5, "Sprinting with full stack spills books via physics")

	# Step remaining physics so AI bots also navigate & collect
	Input.action_press("move_forward")
	for _i in 90:
		await get_tree().physics_frame
	Input.action_release("move_forward")

	_assert(main_node.player.global_position.y >= -0.05, "Player stays grounded on arena floor (y=%.2f)" % main_node.player.global_position.y)

	# Test PhysicsProp kick & reset
	var cone: PhysicsProp = main_node.arena.get_node("PhysicsProps/Cone1")
	cone.kick(Vector3(6.0, 4.0, 0.0), Vector3(2.0, 0.0, 2.0))
	await get_tree().physics_frame
	_assert(cone.linear_velocity.length() > 1.0, "Jolt PhysicsProp responds to kick impulse")
	main_node.arena.reset_physics_props()
	_assert(cone.linear_velocity.length() < 0.01, "reset_physics_props clears velocity")

	var any_bot_activity := false
	for bot_id in main_node._bots:
		var bot: BotController = main_node._bots[bot_id]
		if bot.inventory.get_count() > 0 or main_node.knowledge_system.get_knowledge(bot_id) > 0:
			any_bot_activity = true
			break
	_assert(any_bot_activity, "AI bots actively navigated and collected/studied books")

	# Test fighting/bonking a rival student drops their books with physics & stuns them.
	var test_bot: BotController = main_node._bots["bot_1"]
	test_bot.exit_study_seat()
	test_bot.inventory.clear()
	test_bot.inventory.add_book(BookCatalog.get_book_data(BookCatalog.BookTier.NCERT))
	test_bot.inventory.add_book(BookCatalog.get_book_data(BookCatalog.BookTier.PYQ))
	test_bot.inventory.add_book(BookCatalog.get_book_data(BookCatalog.BookTier.REFERENCE_TOME))
	main_node.player.exit_study_seat()
	main_node.player.reset_combat_state()
	main_node.player.global_position = Vector3(0.0, 0.0, 12.0)
	main_node.player.rig.rotation.y = 0.0
	test_bot.global_position = Vector3(0.0, 0.0, 10.8)
	test_bot.invuln_timer = 0.0
	main_node.player.trigger_attack()
	var loose_count := 0
	for b in main_node.book_system.get_active_books():
		if b.is_loose_drop:
			loose_count += 1
	await get_tree().process_frame
	_assert(test_bot.stun_timer > 0.0, "Bonking rival stuns them")
	_assert(test_bot.inventory.get_count() == 1, "Bonked rival dropped 2 books (1 left)")
	_assert(loose_count >= 2, "Dropped books spawned into arena (loose drops=%d)" % loose_count)
	_assert(main_node.ui.hud.toast_panel.visible, "HUD combat toast displayed on bonk")

	# Test stealing from a rival student's desk.
	var rival_desk: DeskSystem = null
	for d in main_node._desks:
		if not d.is_player_desk:
			rival_desk = d
			break
	_assert(rival_desk != null, "Found rival desk for steal test")
	if rival_desk != null:
		rival_desk.deposit_books([
			BookCatalog.get_book_data(BookCatalog.BookTier.NCERT),
			BookCatalog.get_book_data(BookCatalog.BookTier.MODULE),
		])
		var pre_desk_count := rival_desk.get_queued_count()
		main_node.player.inventory.clear()
		main_node.player.reset_combat_state()
		main_node.player.global_position = rival_desk.global_position + Vector3(0.0, 0.0, 1.5)
		main_node.player.trigger_interact()
		await get_tree().process_frame
		_assert(rival_desk.get_queued_count() == pre_desk_count - 1, "Steal removed 1 book from rival desk")
		_assert(main_node.player.inventory.get_count() == 1, "Stolen book added to player backpack")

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
