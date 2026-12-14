extends Node
class_name CombatSystem

signal bonk_landed(attacker_name: String, target_name: String, dropped_count: int, attacker_is_player: bool, target_is_player: bool)
signal desk_stolen(thief_name: String, victim_name: String, book_data: Dictionary, thief_is_player: bool, victim_is_player: bool)

const BONK_RANGE := 1.85
const BONK_COOLDOWN := 0.85
const STEAL_RANGE := 2.65
const STEAL_COOLDOWN := 0.85
const KNOCKBACK_HORIZ := 9.8
const KNOCKBACK_UP := 4.4
const STUN_DURATION := 0.72
const INVULN_DURATION := 1.15
const MAX_DROPPED_BOOKS := 2

var _book_system: BookSystem = null
var _desks: Array = []


func bind(book_sys: BookSystem, desks: Array) -> void:
	_book_system = book_sys
	_desks = desks


func attempt_bonk(attacker: Node, facing_dir: Vector3) -> bool:
	if attacker == null or not is_instance_valid(attacker):
		return false
	if attacker.get("is_studying"):
		return false
	if float(attacker.get("stun_timer")) > 0.0:
		return false
	if float(attacker.get("bonk_cooldown")) > 0.0:
		return false

	var dir := Vector3(facing_dir.x, 0.0, facing_dir.z)
	if dir.length_squared() < 0.001:
		dir = Vector3.FORWARD
	else:
		dir = dir.normalized()

	attacker.set("bonk_cooldown", BONK_COOLDOWN)
	if attacker.get("rig") != null:
		attacker.rig.trigger_bonk_anim()
	if attacker.has_method("apply_knockback"):
		attacker.apply_knockback(dir * 3.8)
	if attacker.is_in_group("player"):
		AudioManager.play_sfx("bonk_swing", 0.08, -2.0)

	var attacker_3d := attacker as Node3D
	if attacker_3d == null:
		return false
	var hit_center: Vector3 = attacker_3d.global_position + dir * 0.85
	var hit_any := false

	for node in get_tree().get_nodes_in_group("students"):
		var target := node as Node3D
		if target == null or target == attacker_3d or not is_instance_valid(target):
			continue
		if float(target.get("invuln_timer")) > 0.0:
			continue

		var flat_dist := Vector2(target.global_position.x - hit_center.x, target.global_position.z - hit_center.z).length()
		var y_diff := absf(target.global_position.y - attacker_3d.global_position.y)
		if flat_dist <= BONK_RANGE and y_diff <= 1.8:
			_apply_bonk_hit(attacker_3d, target, dir)
			hit_any = true
			break

	return hit_any


func _apply_bonk_hit(attacker: Node3D, target: Node3D, dir: Vector3) -> void:
	var target_id := String(target.get("participant_id"))
	if target.get("is_studying"):
		for desk in _desks:
			if is_instance_valid(desk) and desk.owner_id == target_id and desk.study_system != null:
				desk.study_system.stop_studying()
				break

	var knock_dir := Vector3(target.global_position.x - attacker.global_position.x, 0.0, target.global_position.z - attacker.global_position.z)
	if knock_dir.length_squared() < 0.01:
		knock_dir = dir
	else:
		knock_dir = knock_dir.normalized()

	if target.has_method("apply_stun"):
		target.apply_stun(STUN_DURATION, INVULN_DURATION)
	if target.has_method("apply_knockback"):
		target.apply_knockback(knock_dir * KNOCKBACK_HORIZ + Vector3.UP * KNOCKBACK_UP)

	var dropped_count := 0
	var target_inv: InventorySystem = target.get_node_or_null("InventorySystem")
	if target_inv != null and target_inv.get_count() > 0:
		var dropped := target_inv.drop_books(MAX_DROPPED_BOOKS)
		dropped_count = dropped.size()
		if _book_system != null and dropped_count > 0:
			_book_system.spawn_dropped_books(target.global_position + Vector3(0.0, 1.05, 0.0), dropped, knock_dir)

	if attacker.is_in_group("player") or target.is_in_group("player"):
		AudioManager.play_sfx("bonk_hit", 0.07)
		if target.is_in_group("player"):
			AudioManager.play_sfx("stun_daze", 0.04, -3.0)

	bonk_landed.emit(
		String(attacker.get("display_name")),
		String(target.get("display_name")),
		dropped_count,
		attacker.is_in_group("player"),
		target.is_in_group("player")
	)


func find_stealable_desk(thief: Node, desks: Array) -> DeskSystem:
	var thief_3d := thief as Node3D
	if thief_3d == null or not is_instance_valid(thief_3d):
		return null
	var thief_id := String(thief_3d.get("participant_id"))
	var best_desk: DeskSystem = null
	var best_dist := STEAL_RANGE

	for desk_node in desks:
		var desk := desk_node as DeskSystem
		if desk == null or not is_instance_valid(desk):
			continue
		if desk.owner_id == thief_id:
			continue
		if desk.get_queued_count() <= 0:
			continue
		var d: float = thief_3d.global_position.distance_to(desk.global_position)
		if d <= best_dist:
			best_dist = d
			best_desk = desk
	return best_desk


func attempt_steal(thief: Node, desks: Array) -> bool:
	if thief == null or not is_instance_valid(thief):
		return false
	if thief.get("is_studying") or float(thief.get("stun_timer")) > 0.0:
		return false
	if float(thief.get("steal_cooldown")) > 0.0:
		return false

	var inv: InventorySystem = thief.get_node_or_null("InventorySystem")
	if inv == null or not inv.can_pickup():
		if thief.is_in_group("player"):
			AudioManager.play_sfx("carry_full", 0.04, -2.0)
		return false

	var desk := find_stealable_desk(thief, desks)
	if desk == null:
		return false

	var thief_id := String(thief.get("participant_id"))
	var thief_name := String(thief.get("display_name"))
	var stolen := desk.steal_top_book(thief_id, thief_name)
	if stolen.is_empty():
		return false

	inv.add_book(stolen)
	thief.set("steal_cooldown", STEAL_COOLDOWN)
	if thief.is_in_group("player") or desk.is_player_desk:
		AudioManager.play_sfx("steal_book", 0.06)

	desk_stolen.emit(
		thief_name,
		desk.owner_name,
		stolen,
		thief.is_in_group("player"),
		desk.is_player_desk
	)
	return true
