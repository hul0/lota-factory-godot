extends StaticBody3D
class_name DeskSystem

signal books_deposited(owner_id: String, deposited_count: int, total_queued: int)
signal desk_stack_changed(owner_id: String, books: Array)
signal owner_zone_changed(owner_id: String, inside: bool)
signal book_stolen(owner_id: String, thief_id: String, stolen_book: Dictionary)

@export var owner_id: String = "player"
@export var owner_name: String = "You"
@export var is_player_desk: bool = true
@export var accent_color: Color = Color(0.22, 0.56, 0.96)

var owner_in_zone: bool = false
var _queued_books: Array[Dictionary] = []
var _stack_meshes: Array[Node3D] = []

@onready var desk_top_mesh: MeshInstance3D = $DeskTop
@onready var lamp_shade_mesh: MeshInstance3D = $LampShade
@onready var lamp_bulb_mesh: MeshInstance3D = $LampBulb
@onready var lamp_light: OmniLight3D = $LampLight
@onready var zone_ring_mesh: MeshInstance3D = $ZoneRing
@onready var seat_anchor: Marker3D = $SeatAnchor
@onready var desk_stack_anchor: Node3D = $DeskStackAnchor
@onready var deposit_zone: Area3D = $DepositZone
@onready var overhead_label: Label3D = $OverheadLabel
@onready var floating_popup: Label3D = $FloatingPopup
@onready var study_burst: CPUParticles3D = $StudyBurst
@onready var study_system: StudySystem = $StudySystem


func _ready() -> void:
	deposit_zone.body_entered.connect(_on_deposit_zone_body_entered)
	deposit_zone.body_exited.connect(_on_deposit_zone_body_exited)
	floating_popup.visible = false
	apply_owner_style()
	_refresh_overhead_label()


func configure(p_owner_id: String, p_owner_name: String, p_color: Color, p_is_player: bool, ks: KnowledgeSystem) -> void:
	owner_id = p_owner_id
	owner_name = p_owner_name
	accent_color = p_color
	is_player_desk = p_is_player
	if is_node_ready():
		apply_owner_style()
		_refresh_overhead_label()
	if study_system != null:
		study_system.bind(self, ks)


func reset_desk() -> void:
	_queued_books.clear()
	owner_in_zone = false
	if study_system != null:
		study_system.reset_study()
	_rebuild_desk_stack()
	_refresh_overhead_label()
	set_lamp_active(false)


func apply_owner_style() -> void:
	if not is_node_ready():
		return
	lamp_shade_mesh.material_override = MaterialPalette.get_material(accent_color, 0.5)
	zone_ring_mesh.material_override = MaterialPalette.get_material(accent_color, 0.4, 0.0, 0.35)
	desk_top_mesh.material_override = MaterialPalette.get_material(Color(0.84, 0.64, 0.42), 0.62, 0.0, 0.0, "wood")


func get_queued_count() -> int:
	return _queued_books.size()


func get_queued_books() -> Array[Dictionary]:
	return _queued_books.duplicate(true)


func peek_next_book() -> Dictionary:
	if _queued_books.is_empty():
		return {}
	return _queued_books[0].duplicate(true)


func pop_next_book() -> Dictionary:
	if _queued_books.is_empty():
		return {}
	var next_book: Dictionary = _queued_books.pop_front()
	_rebuild_desk_stack()
	_refresh_overhead_label()
	desk_stack_changed.emit(owner_id, get_queued_books())
	return next_book


func deposit_books(books: Array[Dictionary]) -> int:
	if books.is_empty():
		return 0
	for book in books:
		_queued_books.append(book.duplicate(true))
	_rebuild_desk_stack()
	_refresh_overhead_label()
	books_deposited.emit(owner_id, books.size(), _queued_books.size())
	desk_stack_changed.emit(owner_id, get_queued_books())
	if is_player_desk:
		AudioManager.play_sfx("deposit_books", 0.06)
	_show_floating_popup("+%d Books!" % books.size(), Color(0.95, 0.98, 1.0))
	return books.size()


func steal_top_book(thief_id: String, thief_name: String) -> Dictionary:
	if _queued_books.is_empty():
		return {}
	var stolen: Dictionary = _queued_books.pop_back()
	_rebuild_desk_stack()
	_refresh_overhead_label()
	desk_stack_changed.emit(owner_id, get_queued_books())
	book_stolen.emit(owner_id, thief_id, stolen)
	_show_floating_popup("STOLEN by %s!" % thief_name, Color(1.0, 0.36, 0.34))
	return stolen


func get_seat_global_transform() -> Transform3D:
	return seat_anchor.global_transform


func set_lamp_active(active: bool) -> void:
	if lamp_bulb_mesh == null:
		return
	if active:
		lamp_bulb_mesh.material_override = MaterialPalette.get_material(Color(1.0, 0.92, 0.55), 0.2, 0.0, 1.8)
	else:
		lamp_bulb_mesh.material_override = MaterialPalette.get_material(Color(0.85, 0.85, 0.8), 0.4, 0.0, 0.1)
	if lamp_light != null:
		lamp_light.light_energy = 1.65 if active else 0.22


func play_study_complete_fx(kp_gained: int) -> void:
	if study_burst != null:
		study_burst.restart()
		study_burst.emitting = true
	_show_floating_popup("+%d KP!" % kp_gained, Color(1.0, 0.88, 0.25))


func _show_floating_popup(text: String, color: Color) -> void:
	if floating_popup == null:
		return
	floating_popup.text = text
	floating_popup.modulate = color
	floating_popup.position = Vector3(0.0, 1.85, 0.0)
	floating_popup.visible = true
	var tween := create_tween()
	tween.tween_property(floating_popup, "position:y", 2.55, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(floating_popup, "modulate:a", 0.0, 0.85)
	tween.tween_callback(func(): floating_popup.visible = false)


func _rebuild_desk_stack() -> void:
	for node in _stack_meshes:
		if is_instance_valid(node):
			node.queue_free()
	_stack_meshes.clear()

	if desk_stack_anchor == null:
		return

	var y_offset: float = 0.0
	var max_visual := mini(_queued_books.size(), 14)
	for i in max_visual:
		var book_data: Dictionary = _queued_books[i]
		var size: Vector3 = book_data.get("size", Vector3(0.38, 0.1, 0.5))
		var color: Color = book_data.get("color", Color(0.2, 0.7, 0.7))
		var spine_color: Color = book_data.get("spine_color", Color.WHITE)

		var holder := Node3D.new()
		holder.position = Vector3(sin(float(i) * 1.6) * 0.02, y_offset + size.y * 0.5, 0.0)
		holder.rotation.y = cos(float(i) * 2.1) * 0.15

		var cover := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		cover.mesh = box
		cover.material_override = MaterialPalette.get_material(color, 0.6)
		holder.add_child(cover)

		var pages := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(size.x * 0.9, size.y * 0.72, size.z * 0.92)
		pages.mesh = p_box
		pages.position = Vector3(size.x * 0.04, 0.0, 0.0)
		pages.material_override = MaterialPalette.get_material(spine_color, 0.85)
		holder.add_child(pages)

		desk_stack_anchor.add_child(holder)
		_stack_meshes.append(holder)
		y_offset += size.y + 0.012


func _refresh_overhead_label() -> void:
	if overhead_label == null:
		return
	var prefix := "%s's Desk" % owner_name if owner_name != "You" else "Your Desk"
	if _queued_books.is_empty():
		overhead_label.text = prefix
	else:
		overhead_label.text = "%s (%d)" % [prefix, _queued_books.size()]
	overhead_label.modulate = accent_color.lightened(0.45)


func _on_deposit_zone_body_entered(body: Node) -> void:
	if body.get("participant_id") != owner_id:
		return
	owner_in_zone = true
	owner_zone_changed.emit(owner_id, true)
	var inv: InventorySystem = body.get_node_or_null("InventorySystem")
	if inv != null and inv.get_count() > 0:
		var deposited := inv.deposit_all()
		deposit_books(deposited)


func _on_deposit_zone_body_exited(body: Node) -> void:
	if body.get("participant_id") != owner_id:
		return
	owner_in_zone = false
	owner_zone_changed.emit(owner_id, false)
