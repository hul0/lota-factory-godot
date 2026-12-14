extends Area3D
class_name BookPickup

signal collected(pickup: BookPickup, collector: Node)

var spawn_index: int = -1
var book_data: Dictionary = {}
var is_loose_drop: bool = false

var _base_y: float = 0.45
var _time: float = 0.0
var _is_collected: bool = false
var _full_sfx_cooldown: float = 0.0
var _pickup_grace_timer: float = 0.0
var _despawn_timer: float = -1.0

var _is_bouncing: bool = false
var _drop_velocity: Vector3 = Vector3.ZERO
var _floor_y: float = 0.0

@onready var visual_pivot: Node3D = $VisualPivot
@onready var cover_mesh: MeshInstance3D = $VisualPivot/CoverMesh
@onready var pages_mesh: MeshInstance3D = $VisualPivot/PagesMesh
@onready var spine_mesh: MeshInstance3D = $VisualPivot/SpineMesh
@onready var ribbon_mesh: MeshInstance3D = $VisualPivot/RibbonMesh
@onready var ring_mesh: MeshInstance3D = $RingMesh
@onready var value_label: Label3D = $ValueLabel


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_time = randf() * TAU
	if not book_data.is_empty():
		_apply_book_visuals()


func setup(data: Dictionary, p_spawn_index: int) -> void:
	book_data = data.duplicate(true)
	spawn_index = p_spawn_index
	if is_node_ready():
		_apply_book_visuals()


func launch_drop(start_pos: Vector3, impulse: Vector3, grace_seconds: float = 0.55) -> void:
	is_loose_drop = true
	spawn_index = -1
	global_position = start_pos
	_floor_y = 0.0
	_drop_velocity = impulse
	_is_bouncing = true
	_pickup_grace_timer = grace_seconds
	_despawn_timer = 24.0


func _apply_book_visuals() -> void:
	var size: Vector3 = book_data.get("size", Vector3(0.4, 0.1, 0.5))
	var color: Color = book_data.get("color", Color(0.2, 0.7, 0.7))
	var spine_color: Color = book_data.get("spine_color", Color.WHITE)
	var kp: int = int(book_data.get("kp", 10))
	var tier: int = int(book_data.get("tier", 0))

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

	visual_pivot.scale = Vector3.ONE * 0.15
	var tween := create_tween()
	tween.tween_property(visual_pivot, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _is_collected:
		return
	_time += delta
	if _full_sfx_cooldown > 0.0:
		_full_sfx_cooldown = maxf(_full_sfx_cooldown - delta, 0.0)
	if _pickup_grace_timer > 0.0:
		_pickup_grace_timer = maxf(_pickup_grace_timer - delta, 0.0)

	if _despawn_timer > 0.0:
		_despawn_timer -= delta
		if _despawn_timer <= 0.0:
			collected.emit(self, null)
			queue_free()
			return

	if _is_bouncing:
		_drop_velocity.y -= 24.0 * delta
		global_position += _drop_velocity * delta
		# Keep inside arena perimeter walls
		global_position.x = clampf(global_position.x, -15.8, 15.8)
		global_position.z = clampf(global_position.z, -15.8, 15.8)
		if global_position.y <= _floor_y:
			global_position.y = _floor_y
			if absf(_drop_velocity.y) > 2.2:
				_drop_velocity.y = absf(_drop_velocity.y) * 0.45
				_drop_velocity.x *= 0.65
				_drop_velocity.z *= 0.65
			else:
				_is_bouncing = false
				_drop_velocity = Vector3.ZERO
				_try_pickup_overlapping_bodies()

	visual_pivot.position.y = _base_y + sin(_time * 2.8) * 0.09
	visual_pivot.rotation.y += delta * 1.45


func _try_pickup_overlapping_bodies() -> void:
	if _pickup_grace_timer > 0.0:
		return
	for body in get_overlapping_bodies():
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
