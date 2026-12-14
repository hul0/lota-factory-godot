extends Node
class_name StudySystem

signal study_state_changed(owner_id: String, is_studying: bool)
signal study_progress(owner_id: String, progress: float, current_book: Dictionary)
signal book_completed(owner_id: String, book_data: Dictionary, kp_gained: int)

var is_studying: bool = false
var current_book: Dictionary = {}
var elapsed_time: float = 0.0
var duration: float = 1.0

var _desk: Node = null
var _knowledge_system: KnowledgeSystem = null
var _student: Node = null
var _page_flip_timer: float = 0.0


func bind(desk: Node, ks: KnowledgeSystem) -> void:
	_desk = desk
	_knowledge_system = ks


func reset_study() -> void:
	if is_studying and is_instance_valid(_student) and _student.has_method("exit_study_seat"):
		_student.exit_study_seat()
	is_studying = false
	current_book.clear()
	elapsed_time = 0.0
	duration = 1.0
	_student = null
	_page_flip_timer = 0.0
	if _desk != null:
		_desk.set_lamp_active(false)
		study_state_changed.emit(_desk.owner_id, false)


func has_books_to_study() -> bool:
	if _desk == null:
		return false
	return not current_book.is_empty() or _desk.get_queued_count() > 0


func can_start_studying() -> bool:
	return not is_studying and has_books_to_study()


func start_studying(student: Node) -> bool:
	if _desk == null or is_studying or not has_books_to_study():
		return false

	_student = student
	is_studying = true
	_page_flip_timer = 0.35

	if current_book.is_empty():
		_load_next_book()

	if current_book.is_empty():
		is_studying = false
		_student = null
		return false

	if is_instance_valid(_student) and _student.has_method("enter_study_seat"):
		_student.enter_study_seat(_desk.get_seat_global_transform())

	_desk.set_lamp_active(true)
	study_state_changed.emit(_desk.owner_id, true)
	study_progress.emit(_desk.owner_id, elapsed_time / maxf(duration, 0.01), current_book)
	return true


func stop_studying() -> void:
	if not is_studying:
		return
	is_studying = false
	if is_instance_valid(_student) and _student.has_method("exit_study_seat"):
		_student.exit_study_seat()
	_student = null
	# Reset partial progress on unfinished book so player must commit to finish it,
	# while keeping the book safely on top of the desk.
	elapsed_time = 0.0
	if _desk != null:
		_desk.set_lamp_active(false)
		study_state_changed.emit(_desk.owner_id, false)


func _process(delta: float) -> void:
	if not is_studying or _desk == null:
		return
	if MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return
	if current_book.is_empty():
		if not _load_next_book():
			stop_studying()
			return

	elapsed_time += delta
	_page_flip_timer -= delta
	if _page_flip_timer <= 0.0:
		_page_flip_timer = 0.65
		if _desk.is_player_desk:
			AudioManager.play_sfx("page_flip", 0.1, -4.0)

	var ratio := clampf(elapsed_time / maxf(duration, 0.01), 0.0, 1.0)
	study_progress.emit(_desk.owner_id, ratio, current_book)

	if elapsed_time >= duration:
		var finished := current_book.duplicate(true)
		var kp_gain := int(finished.get("kp", 10))
		current_book.clear()
		elapsed_time = 0.0

		if _knowledge_system != null:
			_knowledge_system.add_knowledge(_desk.owner_id, kp_gain, 1)
		if _desk.is_player_desk:
			AudioManager.play_sfx("knowledge_gain", 0.06)
		_desk.play_study_complete_fx(kp_gain)
		book_completed.emit(_desk.owner_id, finished, kp_gain)

		if not _load_next_book():
			stop_studying()


func _load_next_book() -> bool:
	if _desk == null:
		return false
	var next: Dictionary = _desk.pop_next_book()
	if next.is_empty():
		return false
	current_book = next
	duration = maxf(float(current_book.get("read_time", 1.5)), 0.4)
	elapsed_time = 0.0
	return true
