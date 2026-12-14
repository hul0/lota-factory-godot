extends Node
class_name BookSystem

signal book_spawned(pickup: Node3D)
signal book_picked_up(book_data: Dictionary, collector: Node)

const BOOK_SCENE := preload("res://scenes/entities/book.tscn")
const DROP_BOOK_SCENE := preload("res://scenes/entities/physics_book_drop.tscn")

var _spawn_slots: Array[Dictionary] = []
var _active_books: Array[Node3D] = []
var _container: Node3D = null


func setup(spawn_parent: Node3D, pickups_container: Node3D) -> void:
	_container = pickups_container
	_spawn_slots.clear()

	if spawn_parent == null:
		return

	var markers := spawn_parent.get_children()
	for i in markers.size():
		var marker := markers[i]
		if not (marker is Node3D):
			continue
		var tier: int = int(marker.get_meta("tier", BookCatalog.BookTier.NCERT))
		_spawn_slots.append({
			"index": _spawn_slots.size(),
			"position": (marker as Node3D).global_position,
			"tier": tier,
			"cooldown": 0.0,
			"occupied": false,
		})


func reset_and_spawn_all() -> void:
	for book in _active_books:
		if is_instance_valid(book):
			book.queue_free()
	_active_books.clear()

	for slot in _spawn_slots:
		slot["occupied"] = false
		slot["cooldown"] = 0.0
		_spawn_at_slot(slot)


func _process(delta: float) -> void:
	if MatchManager.current_state != MatchManager.MatchState.PLAYING:
		return

	for slot in _spawn_slots:
		if bool(slot["occupied"]):
			continue
		slot["cooldown"] = float(slot["cooldown"]) - delta
		if float(slot["cooldown"]) <= 0.0:
			_spawn_at_slot(slot)


func get_active_books() -> Array[Node3D]:
	var valid: Array[Node3D] = []
	for b in _active_books:
		if is_instance_valid(b):
			valid.append(b)
	_active_books = valid
	return _active_books


func _spawn_at_slot(slot: Dictionary) -> void:
	if _container == null:
		return
	var data := BookCatalog.get_book_data(int(slot["tier"]))
	var pickup: BookPickup = BOOK_SCENE.instantiate()
	_container.add_child(pickup)
	pickup.global_position = slot["position"]
	pickup.setup(data, int(slot["index"]))
	pickup.collected.connect(_on_pickup_collected)
	slot["occupied"] = true
	_active_books.append(pickup)
	book_spawned.emit(pickup)


func spawn_dropped_books(origin: Vector3, books: Array[Dictionary], forward_dir: Vector3) -> void:
	if _container == null or books.is_empty():
		return
	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if flat_fwd.length_squared() < 0.01:
		flat_fwd = Vector3.FORWARD
	else:
		flat_fwd = flat_fwd.normalized()

	for i in books.size():
		var pickup: PhysicsBookDrop = DROP_BOOK_SCENE.instantiate()
		_container.add_child(pickup)
		var angle := (float(i) - 0.5 * float(books.size() - 1)) * 0.95 + randf_range(-0.35, 0.35)
		var scatter_dir := flat_fwd.rotated(Vector3.UP, angle)
		var impulse := scatter_dir * randf_range(3.2, 5.2) + Vector3.UP * randf_range(3.6, 5.4)
		pickup.setup(books[i], -1)
		pickup.launch_drop(origin + Vector3(0.0, float(i) * 0.14, 0.0), impulse, 0.65)
		pickup.collected.connect(_on_pickup_collected)
		_active_books.append(pickup)
		book_spawned.emit(pickup)


func _on_pickup_collected(pickup: Node3D, collector: Node) -> void:
	var idx := int(pickup.get("spawn_index"))
	if idx >= 0 and idx < _spawn_slots.size():
		var slot := _spawn_slots[idx]
		slot["occupied"] = false
		var data: Dictionary = pickup.get("book_data")
		slot["cooldown"] = float(data.get("respawn_time", 6.0))
	_active_books.erase(pickup)
	if collector != null:
		book_picked_up.emit(pickup.get("book_data"), collector)
