extends Node
class_name KnowledgeSystem

signal participant_registered(participant_id: String)
signal knowledge_changed(participant_id: String, new_kp: int, delta_kp: int, books_studied: int)
signal scores_reset()

var _scores: Dictionary = {}


func reset_all() -> void:
	_scores.clear()
	scores_reset.emit()


func register_participant(
	participant_id: String,
	display_name: String,
	is_player: bool,
	accent_color: Color,
	track: int = MatchManager.ExamTrack.JEE
) -> void:
	_scores[participant_id] = {
		"id": participant_id,
		"name": display_name,
		"is_player": is_player,
		"color": accent_color,
		"track": track,
		"kp": 0,
		"books_studied": 0,
	}
	participant_registered.emit(participant_id)
	knowledge_changed.emit(participant_id, 0, 0, 0)


func add_knowledge(participant_id: String, kp_amount: int, books_increment: int = 1) -> void:
	if not _scores.has(participant_id):
		return
	var entry: Dictionary = _scores[participant_id]
	entry["kp"] = int(entry["kp"]) + kp_amount
	entry["books_studied"] = int(entry["books_studied"]) + books_increment
	knowledge_changed.emit(participant_id, int(entry["kp"]), kp_amount, int(entry["books_studied"]))


func get_knowledge(participant_id: String) -> int:
	if not _scores.has(participant_id):
		return 0
	return int(_scores[participant_id]["kp"])


func get_entry(participant_id: String) -> Dictionary:
	if not _scores.has(participant_id):
		return {}
	return _scores[participant_id].duplicate()


func get_all_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key in _scores:
		result.append(_scores[key].duplicate())
	return result


static func evaluate_exam_result(
	track: int,
	kp: int,
	books_studied: int,
	rank: int,
	total_participants: int
) -> Dictionary:
	var is_jee := (track == MatchManager.ExamTrack.JEE)
	var track_name := "JEE" if is_jee else "NEET"
	var top_rank_ok := (total_participants <= 1 or rank == 1)

	var passed := false
	var tier_title := ""
	var institution := ""
	var subtitle := ""

	if is_jee:
		if kp >= 260 and top_rank_ok:
			passed = true
			tier_title = "AIR TOP 100 — CRACKED!"
			institution = "IIT Bombay (CSE)"
			subtitle = "You turned the entire exam hall into your personal library."
		elif kp >= 180:
			passed = true
			tier_title = "JEE ADVANCED CLEARED!"
			institution = "IIT / NIT Selection"
			subtitle = "Reference Tomes and late-night grinding paid off."
		elif kp >= 110:
			passed = true
			tier_title = "JEE MAIN QUALIFIED!"
			institution = "NIT / IIIT Seat Secured"
			subtitle = "Respectable grind—one more Reference Tome for IIT!"
		else:
			passed = false
			tier_title = "ATTEMPT FAILED"
			institution = "Drop Year Coaching Batch"
			subtitle = "Too much cardio between bookshelves, not enough desk study."
	else:
		if kp >= 260 and top_rank_ok:
			passed = true
			tier_title = "TOP RANK — CRACKED!"
			institution = "AIIMS New Delhi"
			subtitle = "Unstoppable NCERT recall under exam pressure!"
		elif kp >= 180:
			passed = true
			tier_title = "NEET UG CLEARED!"
			institution = "Government Medical College"
			subtitle = "White coat and stethoscope officially unlocked."
		elif kp >= 110:
			passed = true
			tier_title = "NEET QUALIFIED!"
			institution = "Dental / Allied Medical Seat"
			subtitle = "Solid effort—push faster for a top GMC next race!"
		else:
			passed = false
			tier_title = "ATTEMPT FAILED"
			institution = "Repeat Mock Test Series"
			subtitle = "Deposit those books at your desk before the bell rings!"

	return {
		"passed": passed,
		"tier_title": tier_title,
		"institution": institution,
		"subtitle": subtitle,
		"kp": kp,
		"books_studied": books_studied,
		"rank": rank,
		"total_participants": total_participants,
		"track_name": track_name,
	}
