extends Node
class_name LeaderboardSystem

signal rankings_updated(sorted_entries: Array)

var _knowledge_system: KnowledgeSystem = null
var _cached_rankings: Array[Dictionary] = []


func bind_knowledge_system(ks: KnowledgeSystem) -> void:
	if _knowledge_system != null:
		if _knowledge_system.knowledge_changed.is_connected(_on_knowledge_changed):
			_knowledge_system.knowledge_changed.disconnect(_on_knowledge_changed)
		if _knowledge_system.scores_reset.is_connected(_on_scores_reset):
			_knowledge_system.scores_reset.disconnect(_on_scores_reset)
		if _knowledge_system.participant_registered.is_connected(_on_participant_registered):
			_knowledge_system.participant_registered.disconnect(_on_participant_registered)

	_knowledge_system = ks
	if _knowledge_system != null:
		_knowledge_system.knowledge_changed.connect(_on_knowledge_changed)
		_knowledge_system.scores_reset.connect(_on_scores_reset)
		_knowledge_system.participant_registered.connect(_on_participant_registered)
		refresh_rankings()


func refresh_rankings() -> void:
	if _knowledge_system == null:
		_cached_rankings.clear()
		rankings_updated.emit(_cached_rankings)
		return

	var entries := _knowledge_system.get_all_entries()
	entries.sort_custom(_compare_entries)
	for i in entries.size():
		entries[i]["rank"] = i + 1
	_cached_rankings = entries
	rankings_updated.emit(_cached_rankings)


func get_rankings() -> Array[Dictionary]:
	return _cached_rankings.duplicate(true)


func get_rank_for(participant_id: String) -> int:
	for entry in _cached_rankings:
		if String(entry["id"]) == participant_id:
			return int(entry["rank"])
	return _cached_rankings.size()


func _compare_entries(a: Dictionary, b: Dictionary) -> bool:
	var kp_a := int(a["kp"])
	var kp_b := int(b["kp"])
	if kp_a != kp_b:
		return kp_a > kp_b
	var books_a := int(a["books_studied"])
	var books_b := int(b["books_studied"])
	if books_a != books_b:
		return books_a > books_b
	if bool(a["is_player"]) != bool(b["is_player"]):
		return bool(a["is_player"])
	return String(a["name"]) < String(b["name"])


func _on_knowledge_changed(_id: String, _kp: int, _delta: int, _books: int) -> void:
	refresh_rankings()


func _on_participant_registered(_id: String) -> void:
	refresh_rankings()


func _on_scores_reset() -> void:
	refresh_rankings()
