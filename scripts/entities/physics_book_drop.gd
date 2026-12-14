extends RigidBody3D
class_name PhysicsBookDrop

signal collected(pickup: Node3D, collector: Node)

var spawn_index: int = -1
var book_data: Dictionary = {}
var is_loose_drop: bool = true

var _is_collected: bool = false
var _pickup_grace_timer: float = 0.6
var _despawn_timer: float = 24.0
var _full_sfx_cooldown: float = 0.0

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual_pivot: Node3D = $VisualPivot
@onready var cover_mesh: MeshInstance3D = $VisualPivot/CoverMesh
@onready var pages_mesh: MeshInstance3D = $VisualPivot/PagesMesh
@onready var spine_mesh: MeshInstance3D = $VisualPivot/SpineMesh
@onready var ribbon_mesh: MeshInstance3D = $VisualPivot/RibbonMesh
@onready var pickup_area: Area3D = $PickupArea
@onready var ring_mesh: MeshInstance3D = $PickupArea/RingMesh
@onready var value_label: Label3D = $PickupArea/ValueLabel


func _ready() -> void:
	pickup_area.body_entered.connect(_on_body_entered)
	if not book_data.is_empty():
		_apply_book_visuals()


func setup(data: Dictionary, p_spawn_index: int = -1) -> void:
	book_data = data.duplicate(true)
	spawn_index = p_spawn_index
	if is_node_ready():
		_apply_book_visuals()


func launch_drop(start_pos: Vector3, linear_impulse: Vector3, grace_seconds: float = 0.6) -> void:
	global_position = start_pos
	_pickup_grace_timer = grace_seconds
	_despawn_timer = 24.0
	apply_central_impulse(linear_impulse)
	apply_torque_impulse(Vector3(randf_range(-3.8, 3.8), randf_range(-4.5, 4.5), randf_range(-3.8, 3.8)))


func _apply_book_visuals() -> void:
	var size: Vector3 = book_data.get("size", Vector3(0.4, 0.1, 0.5))
	var color: Color = book_data.get("color", Color(0.2, 0.7, 0.7))
	var spine_color: Color = book_data.get("spine_color", Color.WHITE)
	var kp: int = int(book_data.get("kp", 10))
	var tier: int = int(book_data.get("tier", 0))

	var box_shape := BoxShape3D.new()
	box_shape.size = size * 1.18
	collision_shape.shape = box_shape

	var cover_box := BoxMesh.new()
	cover_box.size = size * 1.15
	cover_mesh.mesh = cover_box
	cover_mesh.material_override = MaterialPalette.get_material(color, 0.45, 0.08, 0.0, "book_cover")

	var pages_box := BoxMesh.new()
	pages_box.size = Vector3(size.x * 1.03, size.y * 0.84, size.z * 1.06)
	pages_mesh.mesh = pages_box
	pages_mesh.position = Vector3(size.x * 0.06, 0.0, 0.0)
	pages_mesh.material_override = MaterialPalette.get_material(spine_color, 0.85)

	var spine_box := BoxMesh.new()
	spine_box.size = Vector3(size.x * 0.18, size.y * 1.2, size.z * 1.18)
	spine_mesh.mesh = spine_box
	spine_mesh.position = Vector3(-size.x * 0.52, 0.0, 0.0)
	spine_mesh.material_override = MaterialPalette.get_material(color.darkened(0.25), 0.58)

	ribbon_mesh.material_override = MaterialPalette.get_material(Color(0.95, 0.25, 0.3), 0.65)
	ribbon_mesh.position = Vector3(0.0, -size.y * 0.25, size.z * 0.62)

	var emission := 0.5 if tier >= BookCatalog.BookTier.PYQ else 0.22
	ring_mesh.material_override = MaterialPalette.get_material(color, 0.4, 0.0, emission)

	value_label.text = "+%d KP" % kp
	value_label.modulate = color.lightened(0.35)


func _process(delta: float) -> void:
	if _is_collected:
		return
	if _full_sfx_cooldown > 0.0:
		_full_sfx_cooldown = maxf(_full_sfx_cooldown - delta, 0.0)

	if _pickup_grace_timer > 0.0:
		_pickup_grace_timer = maxf(_pickup_grace_timer - delta, 0.0)
		if _pickup_grace_timer <= 0.0:
			_try_pickup_overlapping_bodies()

	_despawn_timer -= delta
	if _despawn_timer <= 0.0:
		collected.emit(self, null)
		queue_free()
		return

	# Keep upright ring & label stable on world Y regardless of RigidBody tumble.
	pickup_area.global_rotation = Vector3.ZERO
	# Clamp inside arena walls if bounced hard
	if absf(global_position.x) > 16.2 or absf(global_position.z) > 16.2 or global_position.y < -1.0:
		global_position.x = clampf(global_position.x, -15.8, 15.8)
		global_position.z = clampf(global_position.z, -15.8, 15.8)
		global_position.y = maxf(global_position.y, 0.25)


func _try_pickup_overlapping_bodies() -> void:
	for body in pickup_area.get_overlapping_bodies():
		_on_body_entered(body)
		if _is_collected:
			return


func _on_body_entered(body: Node) -> void:
	if _is_collected or _pickup_grace_timer > 0.0:
		return
	if MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return
	if not body.is_in_group("students"):
		return
	if "is_studying" in body and body.is_studying:
		return
	if "stun_timer" in body and body.stun_timer > 0.0:
		return

	var inv: InventorySystem = body.get_node_or_null("InventorySystem")
	if inv == null:
		return

	if inv.add_book(book_data):
		_is_collected = true
		if body.is_in_group("player"):
			AudioManager.play_sfx("pickup_book", 0.08)
		collected.emit(self, body)
		queue_free()
	else:
		if body.is_in_group("player") and _full_sfx_cooldown <= 0.0:
			_full_sfx_cooldown = 1.1
			AudioManager.play_sfx("carry_full", 0.05, -2.0)
